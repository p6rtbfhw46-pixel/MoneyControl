import Foundation
import SwiftData
import Testing
@testable import MoneyControl

@MainActor
struct DatabaseV2RecurringTransactionServiceTests {
    @Test
    func newPastSchedulesStartAtNextOccurrenceOnly() throws {
        let december = Date.monthStart(month: 12, year: 2026)
        let today = december.date(day: 13)
        func request(_ mode: TransactionEditorMode, _ month: Date) -> V2TransactionEditorRequest {
            V2TransactionEditorRequest(mode: mode, periodKey: V2PeriodKey(date: month, calendar: .current).rawValue,
                title: "Teste", amountMinorUnits: 10000, currencyCode: "EUR", minorUnitScale: 2,
                kind: mode == .salary ? "income" : "expense", scheduledDate: month)
        }
        let salary = request(.salary, december)
        #expect(salary.seriesStart(recurrence: .monthly, selectedMonth: 12, day: 1, today: today) == december.nextMonthStart)
        #expect(salary.seriesStart(recurrence: .monthly, selectedMonth: 12, day: 13, today: today) == today)
        #expect(salary.seriesStart(recurrence: .weekly, selectedMonth: 12, day: 2, today: today) == december.date(day: 14))
        let bill = request(.monthlyExpense, december)
        #expect(bill.seriesStart(recurrence: .annual, selectedMonth: 12, day: 1, today: today)
                == Date.monthStart(month: 12, year: 2027))
        #expect(bill.seriesStart(recurrence: .annual, selectedMonth: 12, day: 0, today: today) == december)

        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let bank = SpendAccountV2(name: "Conta", currencyCode: "EUR", minorUnitScale: 2)
        context.insert(bank)
        let month = Date().monthStart
        let service = RecurringTransactionServiceV2(context: context)
        for (mode, frequency) in [(TransactionEditorMode.salary, RecurrenceType.monthly), (.monthlyExpense, .annual)] {
            let editor = request(mode, month)
            let start = editor.seriesStart(recurrence: frequency, selectedMonth: month.monthNumber,
                                           day: 1, today: month.date(day: 13))
            _ = try service.create(startsAt: start, endsAt: nil, frequency: frequency.rawValue,
                occurrenceDay: 1, occurrenceWeekday: nil, description: "Teste", amountMinorUnits: 10000,
                currencyCode: "EUR", kind: editor.kind, category: nil, accountID: bank.id, budgetPeriodRule: nil)
        }
        let rows = try context.fetch(FetchDescriptor<MonthlyTransactionV2>())
        #expect(rows.allSatisfy { $0.scheduledDate >= month.nextMonthStart })
        #expect(rows.filter { $0.kind == "income" }.count == 12)
        #expect(rows.filter { $0.kind == "expense" }.map(\.scheduledDate) == [Date.monthStart(
            month: month.monthNumber, year: Calendar.current.component(.year, from: month) + 1)])
        #expect(bank.currentBalanceMinorUnits == 0)
        #expect(try context.fetchCount(FetchDescriptor<AccountMovementV2>()) == 0)
    }

    @Test
    func hypotheticalYearUsesActiveFrequenciesAndLinkedCreditWithoutPosting() throws {
        let december = Date.monthStart(month: 12, year: 2026)
        let bank = UUID()
        let credit = UUID()
        func plan(_ frequency: String, _ value: Int64, income: Bool = false) -> RecurringTransactionV2 {
            RecurringTransactionV2(stableIdentity: UUID().uuidString, revisionID: "1",
                startsAt: Date.monthStart(month: 12, year: 2027), frequency: frequency, occurrenceWeekday: frequency == "weekly" ? 2 : nil,
                descriptionText: "Teste", amountMinorUnits: value, currencyCode: "EUR", minorUnitScale: 2,
                kind: income ? "income" : "expense", accountID: bank)
        }
        let salary = plan("monthly", 100000, income: true)
        let payment = plan("monthly", 10000)
        payment.linkedCreditID = credit
        let bonus = plan("annual", 30000, income: true)
        bonus.budgetPeriodRule = "nextMonth"
        let inactive = plan("monthly", 99999)
        inactive.status = "inactive"
        let expired = plan("monthly", 99999)
        expired.endsAt = december.previousMonthStart
        let simulation = RecurringYearSimulation(plans: [salary, payment, bonus, inactive, expired,
            plan("quarterly", 2000), plan("semiannual", 5000), plan("annual", 20000), plan("weekly", 1000)], now: december)
        #expect(simulation.details.count == 12)
        #expect(simulation.details.first?.income == 1300)
        #expect(simulation.details.last?.income == 1000)
        for detail in simulation.details {
            let month = detail.month.monthNumber
            var expected = 100 + 10 * detail.month.days(matchingWeekday: 2).count
            if month.isMultiple(of: 3) { expected += 20 }
            if month.isMultiple(of: 6) { expected += 50 }
            if month == 12 { expected += 200 }
            #expect(detail.expenses == Double(expected))
        }
        #expect(simulation.payments(for: credit, excluding: []) == 1200)
        #expect(simulation.payments(for: credit, excluding: [1, 12]) == 1000)
        #expect(simulation.payments(for: bank, excluding: []) == 0)
    }

    @Test
    func annualExpenseMovesToFlexibleMonthAndSurvivesRestore() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let current = V2PeriodKey(date: .now, calendar: .current)
        let target = current.addingMonths(2)
        let bank = SpendAccountV2(name: "Conta", currencyCode: "EUR", minorUnitScale: 2)
        context.insert(bank)
        let service = RecurringTransactionServiceV2(context: context)
        let series = try service.create(startsAt: Date().monthStart, endsAt: nil, frequency: "annual",
            occurrenceDay: 1, occurrenceWeekday: nil, description: "Seguro", amountMinorUnits: 12000,
            currencyCode: "EUR", kind: "expense", category: "needs", accountID: bank.id, budgetPeriodRule: nil)
        let id = series.id
        func editor(_ start: Date, _ day: Int?) -> V2TransactionEditorRequest {
            V2TransactionEditorRequest(recurringTransactionID: id, seriesEditStart: start.monthStart,
                mode: .monthlyExpense, periodKey: V2PeriodKey(date: start, calendar: .current).rawValue,
                title: "Seguro", amountMinorUnits: 12000, currencyCode: "EUR", minorUnitScale: 2,
                kind: "expense", scheduledDate: start, frequency: "annual", occurrenceDay: day)
        }
        let december = Date.monthStart(month: 12, year: 2026)
        #expect(editor(december, 1).seriesStart(recurrence: .annual, selectedMonth: 2, day: 0,
            today: december.date(day: 12)) == Date.monthStart(month: 2, year: 2027))
        let start = editor(series.startsAt, 1).seriesStart(recurrence: .annual, selectedMonth: target.month, day: 0)
        #expect(start == Date.monthStart(month: target.month, year: target.year))
        let draft = V2TransactionEditorDraft(title: "Seguro", value: 120, kind: "expense", category: "needs",
            expenseName: nil, incomeDescription: nil, linkedCreditID: nil, linkedSavingID: nil,
            autoMarkPaidOnDay: false, customIconBrandName: nil, customIconBrandDomain: nil, customIconURL: nil,
            scheduledDate: start, accountID: bank.id, frequency: "annual", occurrenceDay: nil,
            occurrenceWeekday: nil, endsAt: nil, budgetPeriodKey: nil, budgetPeriodRule: nil,
            wholeMonthExpense: true, markAsPaid: false)
        try draft.save(in: context, currencyCode: "EUR", scale: 2, transactionID: nil, recurringID: id,
                       isRecurring: true, seriesEditStart: Date().monthStart)
        try RecurrenceGenerationServiceV2(context: context).ensureCurrentWindow()
        let summaries = MonthlySummaryV2Repository(context: context)
        #expect(try summaries.summary(periodKey: current.rawValue)?.projectedExpensesMinorUnits == 0)
        #expect(try summaries.summary(periodKey: target.rawValue)?.projectedExpensesMinorUnits == 12000)
        let backup = SpendWiseV2BackupService(context: context)
        try backup.importData(backup.exportData())
        let restored = ModelContext(container)
        let saved = try #require(restored.fetch(FetchDescriptor<RecurringTransactionV2>()).first)
        #expect(saved.startsAt == start)
        #expect(editor(saved.startsAt, saved.occurrenceDay).seriesDay == 0)
        let rows = try restored.fetch(FetchDescriptor<MonthlyTransactionV2>())
        #expect(rows.count == 1)
        #expect(rows.first?.scheduledDate == start)
        #expect(rows.first?.wholeMonthExpense == true)
        #expect(try restored.fetchCount(FetchDescriptor<AccountMovementV2>()) == 0)
    }
    @Test
    func intervalExpensesStartInChosenMonthAndKeepPaidHistory() throws {
        for recurrence in [RecurrenceType.semiannual, .quarterly, .annual] {
            let container = try SpendWiseV2PreviewContainer.makeInMemory()
            let context = ModelContext(container)
            let current = V2PeriodKey(date: .now, calendar: .current)
            let start = Date().monthStart
            let bank = SpendAccountV2(name: "Conta", currencyCode: "EUR", minorUnitScale: 2, initialBalanceMinorUnits: 20000)
            context.insert(bank)
            let service = RecurringTransactionServiceV2(context: context)
            let series = try service.create(startsAt: start, endsAt: nil, frequency: recurrence.rawValue,
                occurrenceDay: 1, occurrenceWeekday: nil, description: "Seguro", amountMinorUnits: 12000,
                currencyCode: "EUR", kind: "expense", category: "needs", autoMarkPaidOnDay: true,
                accountID: bank.id, budgetPeriodRule: nil)
            let first = current.addingMonths(8)
            let anchor = Date.firstRecurringOccurrenceDate(recurrence: recurrence, recurrenceMonth: first.month,
                day: 0, onOrAfter: start.nextMonthStart, today: start)
            #expect(anchor == Date.monthStart(month: first.month, year: first.year))
            try service.update(id: series.id, effectiveFrom: start.nextMonthStart, startsAt: anchor,
                description: "Seguro", amountMinorUnits: 13000, frequency: recurrence.rawValue,
                occurrenceDay: nil, occurrenceWeekday: nil, endsAt: nil, kind: "expense", category: "needs",
                accountID: bank.id, budgetPeriodRule: nil)
            let generator = RecurrenceGenerationServiceV2(context: context)
            try generator.ensureCurrentWindow(now: anchor)
            try generator.ensureCurrentWindow(now: anchor)
            let rows = try context.fetch(FetchDescriptor<MonthlyTransactionV2>())
            let future = rows.filter { $0.periodKey > current.rawValue }
            let expected = stride(from: 0, through: 12, by: recurrence.intervalInMonths).map {
                first.addingMonths($0).rawValue
            }
            #expect(future.map(\.periodKey).sorted() == expected)
            #expect(future.allSatisfy { $0.wholeMonthExpense == true && $0.scheduledAmountMinorUnits == 13000 })
            #expect(rows.first { $0.periodKey == current.rawValue }?.paidOrReceivedAmountMinorUnits == 12000)
            #expect(bank.currentBalanceMinorUnits == 8000)
            #expect(try context.fetchCount(FetchDescriptor<AccountMovementV2>()) == 1)
        }
    }

    @Test
    func futureSeriesActionsPreserveCurrentMonthThroughRestore() throws {
        let calendar = Calendar.current
        let now = Date()
        let current = V2PeriodKey(date: now, calendar: calendar)
        let next = current.addingMonths(1)
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let service = RecurringTransactionServiceV2(context: context, calendar: calendar)
        let account = SpendAccountV2(name: "Conta", currencyCode: "EUR", minorUnitScale: 2)
        context.insert(account)
        let start = try #require(calendar.dateInterval(of: .month, for: now)?.start)
        let series = try service.create(startsAt: start, endsAt: nil, frequency: "monthly",
            occurrenceDay: 1, occurrenceWeekday: nil, description: "Vencimento", amountMinorUnits: 10000,
            currencyCode: "EUR", kind: "income", category: nil, accountID: account.id, budgetPeriodRule: nil)
        let seriesID = series.id
        func rows() throws -> [MonthlyTransactionV2] {
            try context.fetch(FetchDescriptor<MonthlyTransactionV2>(predicate: #Predicate { $0.recurringTransactionID == seriesID }))
        }
        let receiptID = try #require(rows().first { $0.periodKey == current.rawValue }?.id)
        #expect(account.currentBalanceMinorUnits == 10000)
        try service.deactivate(id: seriesID)
        #expect(try rows().map(\.id) == [receiptID])
        try service.activate(id: seriesID)
        try service.activate(id: seriesID)
        #expect(try rows().count == 13)
        try service.update(id: seriesID, effectiveFrom: next.startDate, description: "Atualizado",
            amountMinorUnits: 12500, frequency: "monthly", occurrenceDay: 10, occurrenceWeekday: nil,
            endsAt: nil, kind: "income", category: nil, accountID: account.id, budgetPeriodRule: nil)
        #expect(try rows().first { $0.id == receiptID }?.scheduledAmountMinorUnits == 10000)
        #expect(try rows().filter { $0.periodKey >= next.rawValue }.allSatisfy { $0.scheduledAmountMinorUnits == 12500 })
        let backup = SpendWiseV2BackupService(context: context)
        try backup.importData(backup.exportData())
        #expect(try context.fetch(FetchDescriptor<RecurringTransactionV2>()).first?.resumePeriodKey == next.rawValue)
        try service.deleteFuture(id: seriesID)
        try service.activate(id: seriesID)
        #expect(try rows().map(\.id) == [receiptID])
        #expect(try context.fetch(FetchDescriptor<SpendAccountV2>()).first?.currentBalanceMinorUnits == 10000)
        #expect(try context.fetchCount(FetchDescriptor<AccountMovementV2>()) == 1)
    }

    @Test
    func recurringSavingsAndDebtPostOnlyToTheSelectedAssets() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let assets = AssetAccountServiceV2(context: context)
        let bank = SpendAccountV2(name: "Conta", currencyCode: "EUR", minorUnitScale: 2, initialBalanceMinorUnits: 50_000)
        context.insert(bank)
        let otherSaving = try assets.createSavingAccount(name: "Viagem", initialBalanceMinorUnits: 0, currencyCode: "EUR", details: "Roma")
        let saving = try assets.createSavingAccount(name: "Viagem", initialBalanceMinorUnits: 1000, currencyCode: "EUR", details: "Paris")
        let card = try assets.createCreditAccount(name: "Cartão", initialDebtMinorUnits: 10_000, currencyCode: "EUR", details: "A")
        let otherCard = try assets.createCreditAccount(name: "Cartão", initialDebtMinorUnits: 0, currencyCode: "EUR", details: "B")
        let series = RecurringTransactionServiceV2(context: context)
        for deposit in [true, false] {
            _ = try series.create(startsAt: Date().monthStart, endsAt: nil, frequency: "monthly", occurrenceDay: 1,
                occurrenceWeekday: nil, description: deposit ? "Paris" : "A", amountMinorUnits: deposit ? 2500 : 3000,
                currencyCode: "EUR", kind: "expense", category: ExpenseCategory.savingsAndDebt.rawValue,
                expenseName: deposit ? "Poupança" : "Amortização de dívida",
                linkedCreditID: deposit ? nil : card.id, linkedSavingID: deposit ? saving.id : nil,
                autoMarkPaidOnDay: true, accountID: bank.id, budgetPeriodRule: nil)
        }
        #expect(saving.currentBalanceMinorUnits == 3500)
        #expect(card.currentBalanceMinorUnits == 7000)
        #expect(bank.currentBalanceMinorUnits == 44_500)
        #expect(otherSaving.currentBalanceMinorUnits == 0)
        #expect(otherCard.currentBalanceMinorUnits == 0)
        let next = Date().nextMonthStart
        let automatic = AutomaticPaymentServiceV2(context: context)
        #expect(try automatic.settleDueTransactions(now: next) == 2)
        #expect(try automatic.settleDueTransactions(now: next) == 0)
        #expect(saving.currentBalanceMinorUnits == 6000)
        #expect(card.currentBalanceMinorUnits == 4000)
        #expect(bank.currentBalanceMinorUnits == 39_000)
        let savingID = saving.id
        let cardID = card.id
        let backup = SpendWiseV2BackupService(context: context)
        try backup.importData(backup.exportData())
        let restored = ModelContext(container)
        let deposits = try SavingAccountV2Repository(context: restored).account(id: savingID)
        let debt = try CreditAccountV2Repository(context: restored).account(id: cardID)
        #expect(deposits?.currentBalanceMinorUnits == 6000)
        #expect(debt?.currentBalanceMinorUnits == 4000)
        let movements = try restored.fetch(FetchDescriptor<AccountMovementV2>())
        #expect(movements.count == 4)
        for movement in movements where movement.occurredAt >= next {
            try MonthlyTransactionServiceV2(context: restored).reversePayment(effectID: movement.effectID)
        }
        #expect(deposits?.currentBalanceMinorUnits == 3500)
        #expect(debt?.currentBalanceMinorUnits == 7000)
        #expect(try restored.fetch(FetchDescriptor<SpendAccountV2>()).first?.currentBalanceMinorUnits == 44_500)
    }

    @Test
    func createRecurringDefinitionPersistsAndGeneratesWindow() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let service = RecurringTransactionServiceV2(context: context, calendar: calendar)

        let recurring = try service.create(
            startsAt: calendar.date(from: DateComponents(year: 2026, month: 12, day: 5))!,
            endsAt: nil,
            frequency: "monthly",
            occurrenceDay: 5,
            occurrenceWeekday: nil,
            description: "Renda",
            amountMinorUnits: 120_000,
            currencyCode: "EUR",
            kind: "expense",
            category: "needs",
            accountID: nil,
            budgetPeriodRule: nil
        )

        #expect(recurring.status == "active")
        #expect(try context.fetch(FetchDescriptor<RecurringTransactionV2>()).count == 1)
        #expect(try context.fetch(FetchDescriptor<MonthlyTransactionV2>()).count == 13)
    }

    @Test
    func deactivateRemovesOnlyFutureUnmodifiedProjectedOccurrences() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let service = RecurringTransactionServiceV2(context: context, calendar: calendar)

        let recurring = try service.create(
            startsAt: calendar.date(from: DateComponents(year: 2026, month: 12, day: 1))!,
            endsAt: nil,
            frequency: "monthly",
            occurrenceDay: 1,
            occurrenceWeekday: nil,
            description: "Renda",
            amountMinorUnits: 120_000,
            currencyCode: "EUR",
            kind: "expense",
            category: "needs",
            accountID: nil,
            budgetPeriodRule: nil
        )

        try service.deactivate(id: recurring.id)

        let remaining = try context.fetch(FetchDescriptor<MonthlyTransactionV2>())
        #expect(remaining.allSatisfy { $0.scheduledDate <= Date() })
        #expect(try context.fetch(FetchDescriptor<RecurringTransactionV2>()).first?.status == "inactive")
    }

    @Test
    func updateRegeneratesFutureOccurrencesWithNewDefinition() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let service = RecurringTransactionServiceV2(context: context, calendar: calendar)

        let recurring = try service.create(
            startsAt: calendar.date(from: DateComponents(year: 2026, month: 12, day: 1))!,
            endsAt: nil,
            frequency: "monthly",
            occurrenceDay: 1,
            occurrenceWeekday: nil,
            description: "Vencimento",
            amountMinorUnits: 100_000,
            currencyCode: "EUR",
            kind: "income",
            category: nil,
            accountID: nil,
            budgetPeriodRule: nil
        )

        let destination = SpendAccountV2(name: "Conta", currencyCode: "EUR", minorUnitScale: 2)
        context.insert(destination)
        try service.update(
            id: recurring.id,
            description: "Vencimento atualizado",
            amountMinorUnits: 125_000,
            frequency: "monthly",
            occurrenceDay: 15,
            occurrenceWeekday: nil,
            endsAt: nil,
            kind: "income",
            category: nil,
            accountID: destination.id,
            budgetPeriodRule: "nextMonth"
        )

        let future = try context.fetch(FetchDescriptor<MonthlyTransactionV2>())
            .filter { $0.scheduledDate > Date() }
        #expect(!future.isEmpty)
        #expect(future.allSatisfy { $0.accountID == destination.id })
        #expect(future.allSatisfy { $0.budgetPeriodKey == V2PeriodKey(rawValue: $0.periodKey).addingMonths(1).rawValue })
        #expect(future.allSatisfy { calendar.component(.day, from: $0.scheduledDate) == 15 })
        #expect(future.allSatisfy { $0.scheduledAmountMinorUnits == 125_000 })
        #expect(future.allSatisfy { $0.descriptionText == "Vencimento atualizado" })
        let lastBudget = try #require(future.compactMap(\.budgetPeriodKey).max())
        #expect(try MonthlySummaryV2Repository(context: context).summary(periodKey: lastBudget)?.projectedIncomeMinorUnits == 125_000)
    }

    @Test
    func recurringServiceRejectsInvalidScheduleValues() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let service = RecurringTransactionServiceV2(context: context)
        let start = Date(timeIntervalSince1970: 1_700_000_000)

        #expect(throws: RecurringTransactionServiceV2Error.invalidFrequency) {
            try service.create(
                startsAt: start,
                endsAt: nil,
                frequency: "daily",
                occurrenceDay: 1,
                occurrenceWeekday: nil,
                description: "Inválida",
                amountMinorUnits: 100,
                currencyCode: "EUR",
                kind: "expense",
                category: nil,
                accountID: nil,
                budgetPeriodRule: nil
            )
        }
        #expect(throws: RecurringTransactionServiceV2Error.invalidOccurrenceWeekday) {
            try service.create(
                startsAt: start,
                endsAt: nil,
                frequency: "weekly",
                occurrenceDay: nil,
                occurrenceWeekday: 8,
                description: "Inválida",
                amountMinorUnits: 100,
                currencyCode: "EUR",
                kind: "expense",
                category: nil,
                accountID: nil,
                budgetPeriodRule: nil
            )
        }
        #expect(throws: RecurringTransactionServiceV2Error.invalidEndDate) {
            try service.create(
                startsAt: start,
                endsAt: start.addingTimeInterval(-1),
                frequency: "monthly",
                occurrenceDay: 1,
                occurrenceWeekday: nil,
                description: "Inválida",
                amountMinorUnits: 100,
                currencyCode: "EUR",
                kind: "expense",
                category: nil,
                accountID: nil,
                budgetPeriodRule: nil
            )
        }
    }
}
