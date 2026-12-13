import Foundation
import SwiftData
import Testing
@testable import MoneyControl

@MainActor
struct DatabaseV2TransactionServiceTests {
    @Test
    func analyticsGroupsByExpenseTypeAndOnlyListsRecordedYears() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let analytics = AnalyticsV2ViewModel(context: context)
        analytics.reload()
        #expect(analytics.transactionYears.isEmpty)
        func add(_ year: Int, _ month: Int, _ name: String, _ type: String?, _ paid: Int64) throws -> MonthlyTransactionV2 {
            let key = year * 100 + month
            let period = try MonthlyPeriodV2Repository(context: context).periodOrCreate(periodKey: key, year: year, month: month)
            let row = MonthlyTransactionV2(occurrenceIdentity: name, periodID: period.id, periodKey: key,
                occurrenceKey: name, scheduledDate: Date.monthStart(month: month, year: year), descriptionText: name,
                scheduledAmountMinorUnits: 1000, paidOrReceivedAmountMinorUnits: paid, currencyCode: "EUR",
                kind: "expense", status: paid == 1000 ? "paid" : (paid == 0 ? "projected" : "partiallyPaid"),
                category: "wants", expenseName: type)
            context.insert(row)
            return row
        }
        _ = try add(2023, 5, "Old", "Subscriptions", 0)
        let cancelled = try add(2024, 4, "Cancelled", "Subscriptions", 0)
        cancelled.isCancelled = true
        let excluded = try add(2025, 3, "Excluded", "Subscriptions", 0)
        excluded.isExcluded = true
        _ = try add(2026, 6, "Music", " Subscrições ", 1000)
        let film = try add(2026, 6, "Film", "Subscriptions", 125)
        _ = try add(2026, 6, "News", "Subscriptions", 0)
        _ = try add(2026, 6, "Missing type", nil, 0)
        _ = try add(2026, 7, "July", "Subscriptions", 500)
        try context.save()
        analytics.reload()
        #expect(analytics.transactionYears == [2023, 2026])
        let june = [Date.monthStart(month: 6, year: 2026)]
        let groups = analytics.expenseTypePoints(in: june)
        #expect(groups.count == 2)
        let subscriptions = try #require(groups.first)
        #expect(subscriptions.title == AppStrings.text(.subscriptionsThisMonth))
        #expect(subscriptions.amount == 30)
        #expect(subscriptions.paidAmount == 11.25)
        #expect(subscriptions.unpaidAmount == 18.75)
        let lines = analytics.expenseDetailLines(title: subscriptions.title, category: .wants, months: june)
        #expect(lines.map(\.name) == ["Film", "Music", "News"])
        #expect(lines.allSatisfy { $0.icon == "play.rectangle.fill" })
        #expect(lines.reduce(0) { $0 + $1.paidAmount } == subscriptions.paidAmount)
        let annual = analytics.expenseTypePoints(in: MoneyCalculationService.monthsInYear(2026))
        #expect(annual.first?.amount == 40)
        #expect(annual.first?.unpaidAmount == 23.75)
        film.paidOrReceivedAmountMinorUnits = 300
        try context.save()
        analytics.reload()
        #expect(analytics.expenseTypePoints(in: june).first?.paidAmount == 13)
    }

    @Test
    func createIsIdempotentAndRebuildsPersistedSummary() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let period = MonthlyPeriodV2(periodKey: 202612, year: 2026, month: 12)
        context.insert(period)
        try context.save()

        let service = MonthlyTransactionServiceV2(context: context)
        let first = try service.create(
            occurrenceIdentity: "one-off::202612::coffee",
            periodKey: period.periodKey,
            periodID: period.id,
            occurrenceKey: "one-off::202612::coffee",
            scheduledDate: Date(timeIntervalSince1970: 1_700_000_000),
            description: "Café",
            amountMinorUnits: 450,
            currencyCode: "EUR",
            kind: "expense"
        )
        let second = try service.create(
            occurrenceIdentity: first.occurrenceIdentity,
            periodKey: period.periodKey,
            periodID: period.id,
            occurrenceKey: first.occurrenceKey,
            scheduledDate: first.scheduledDate,
            description: "Não duplicar",
            amountMinorUnits: 9_999,
            currencyCode: "EUR",
            kind: "expense"
        )

        let summary = try context.fetch(
            FetchDescriptor<MonthlySummaryV2>(predicate: #Predicate { $0.periodKey == 202612 })
        ).first
        let transactions = try context.fetch(FetchDescriptor<MonthlyTransactionV2>())

        #expect(first.id == second.id)
        #expect(transactions.count == 1)
        #expect(summary?.projectedExpensesMinorUnits == 450)
        #expect(summary?.unpaidExpensesMinorUnits == 450)
    }

    @Test(arguments: [false, true])
    func scheduledIncomeReconcilesBalanceAcrossEditsAndDeletion(recurring: Bool) throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        let future = try #require(calendar.date(byAdding: .month, value: 1, to: today))
        let key = V2PeriodKey(date: today, calendar: calendar)
        let period = MonthlyPeriodV2(periodKey: key.rawValue, year: key.year, month: key.month)
        let account = SpendAccountV2(name: "Conta", currencyCode: "EUR", minorUnitScale: 2,
                                     initialBalanceMinorUnits: 500, isPrimary: true)
        context.insert(period)
        context.insert(account)
        try context.save()
        let service = MonthlyTransactionServiceV2(context: context)
        let row = try service.create(occurrenceIdentity: "salary", periodKey: key.rawValue,
                                     periodID: period.id, occurrenceKey: "salary", scheduledDate: today,
                                     description: "Vencimento", amountMinorUnits: 10_000,
                                     currencyCode: "EUR", kind: "income", accountID: account.id,
                                     recurringTransactionID: recurring ? UUID() : nil)
        #expect(row.status == "paid")
        #expect(account.currentBalanceMinorUnits == 10_500)
        func edit(_ amount: Int64, _ date: Date) throws {
            try service.update(transactionID: row.id, description: "Vencimento", amountMinorUnits: amount,
                               kind: "income", category: nil, scheduledDate: date, accountID: account.id)
        }
        let analytics = AnalyticsV2ViewModel(context: context)
        analytics.reload()
        let posted = try analytics.dailyCashChanges(from: today, through: future, today: today)
        #expect(posted[today]?.amount == 100)
        #expect(posted[today]?.markerTitle == "Vencimento")
        let firstPosting = try #require(context.fetch(FetchDescriptor<AccountMovementV2>()).first)
        let firstPostingID = firstPosting.persistentModelID
        try edit(10_000, today.addingTimeInterval(60))
        #expect(try context.fetch(FetchDescriptor<AccountMovementV2>()).first?.persistentModelID == firstPostingID)
        try edit(8_000, today)
        #expect(account.currentBalanceMinorUnits == 8_500)
        try edit(12_500, today)
        #expect(account.currentBalanceMinorUnits == 13_000)
        try edit(12_500, future)
        #expect(row.status == "projected")
        #expect(row.periodKey == V2PeriodKey(date: future, calendar: calendar).rawValue)
        #expect(account.currentBalanceMinorUnits == 500)
        let projected = try analytics.dailyCashChanges(from: today, through: future, today: today)
        #expect(projected[today] == nil)
        #expect(projected[future]?.amount == 125)
        let automatic = AutomaticPaymentServiceV2(context: context)
        #expect(try automatic.settleDueTransactions(now: today) == 0)
        #expect(try automatic.settleDueTransactions(now: future) == 1)
        #expect(try automatic.settleDueTransactions(now: future) == 0)
        #expect(account.currentBalanceMinorUnits == 13_000)
        try service.delete(transactionID: row.id)
        let reopened = ModelContext(container)
        #expect(try reopened.fetch(FetchDescriptor<SpendAccountV2>()).first?.currentBalanceMinorUnits == 500)
        #expect(try reopened.fetchCount(FetchDescriptor<AccountMovementV2>()) == 0)
        #expect(try reopened.fetchCount(FetchDescriptor<PaymentHistoryEntryV2>()) == 0)
    }

    @Test
    func recurringSalarySurvivesReopeningAndMovingAnOccurrence() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("isolated.sqlite")
        let today = Calendar.current.startOfDay(for: .now)
        let future = try #require(Calendar.current.date(byAdding: .month, value: 1, to: today))
        let key = V2PeriodKey(date: today, calendar: .current).rawValue
        let identity: String
        do {
            let container = try SpendWiseV2PreviewContainer.makePersistent(at: url)
            let context = ModelContext(container)
            let account = SpendAccountV2(name: "Conta", currencyCode: "EUR", minorUnitScale: 2)
            context.insert(account)
            try context.save()
            _ = try RecurringTransactionServiceV2(context: context).create(startsAt: today, endsAt: nil,
                frequency: "monthly", occurrenceDay: Calendar.current.component(.day, from: today),
                occurrenceWeekday: nil, description: "Vencimento", amountMinorUnits: 10_000,
                currencyCode: "EUR", kind: "income", category: nil, accountID: account.id, budgetPeriodRule: nil)
            let row = try #require(context.fetch(FetchDescriptor<MonthlyTransactionV2>()).first { $0.periodKey == key })
            identity = row.occurrenceIdentity
            #expect(row.status == "paid")
            #expect(account.currentBalanceMinorUnits == 10_000)
            try MonthlyTransactionServiceV2(context: context).update(transactionID: row.id,
                description: "Vencimento", amountMinorUnits: 13_000, kind: "income", category: nil,
                scheduledDate: future, accountID: account.id)
        }
        let container = try SpendWiseV2PreviewContainer.makePersistent(at: url)
        let context = ModelContext(container)
        try RecurrenceGenerationServiceV2(context: context).ensureCurrentWindow(now: today)
        #expect(try AutomaticPaymentServiceV2(context: context).settleDueTransactions(now: today) == 0)
        let occurrences = try context.fetch(FetchDescriptor<MonthlyTransactionV2>())
        #expect(occurrences.count == 13)
        let edited = try #require(occurrences.first { $0.occurrenceIdentity == identity })
        #expect(edited.periodKey == V2PeriodKey(date: future, calendar: .current).rawValue)
        #expect(edited.scheduledAmountMinorUnits == 13_000)
        #expect(try context.fetch(FetchDescriptor<SpendAccountV2>()).first?.currentBalanceMinorUnits == 0)
    }

    @Test
    func salaryOnTheTenthCreditsTheChosenAccountAtTheStartOfDay() throws {
        let calendar = Calendar.current
        let date = try #require(calendar.date(from: DateComponents(year: 2090, month: 6, day: 10, hour: 15)))
        let morning = calendar.startOfDay(for: date)
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let first = SpendAccountV2(name: "Primeira", currencyCode: "EUR", minorUnitScale: 2)
        let second = SpendAccountV2(name: "Segunda", currencyCode: "EUR", minorUnitScale: 2)
        let period = MonthlyPeriodV2(periodKey: 209006, year: 2090, month: 6)
        context.insert(first)
        context.insert(second)
        context.insert(period)
        try context.save()
        let service = MonthlyTransactionServiceV2(context: context)
        let receipt = try service.create(occurrenceIdentity: "salary-on-10", periodKey: 209006, periodID: period.id,
            occurrenceKey: "salary-on-10", scheduledDate: date, description: "Vencimento", amountMinorUnits: 10000,
            currencyCode: "EUR", kind: "income", accountID: first.id)
        let timer = AutomaticPaymentServiceV2(context: context)
        #expect(try timer.settleDueTransactions(now: morning.addingTimeInterval(-1)) == 0)
        #expect(try timer.settleDueTransactions(now: morning) == 1)
        #expect(first.currentBalanceMinorUnits == 10000)
        let yesterday = try #require(calendar.date(byAdding: .day, value: -1, to: .now))
        try service.update(transactionID: receipt.id, description: "Vencimento", amountMinorUnits: 12000,
            kind: "income", category: nil, scheduledDate: yesterday, accountID: second.id)
        #expect(first.currentBalanceMinorUnits == 0)
        #expect(second.currentBalanceMinorUnits == 12000)
        #expect(receipt.status == "paid")
        try service.delete(transactionID: receipt.id)
        #expect(second.currentBalanceMinorUnits == 0)
    }

    @Test
    func linkedSavingsPaymentReversesAndMissingAssetRollsBackCash() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let account = SpendAccountV2(name: "Conta", currencyCode: "EUR", minorUnitScale: 2, initialBalanceMinorUnits: 10000)
        let saving = SavingAccountV2(name: "Poupança", currencyCode: "EUR")
        let key = V2PeriodKey(date: .now, calendar: .current)
        let period = MonthlyPeriodV2(periodKey: key.rawValue, year: key.year, month: key.month)
        context.insert(account)
        context.insert(saving)
        context.insert(period)
        try context.save()
        let service = MonthlyTransactionServiceV2(context: context)
        let row = try service.create(occurrenceIdentity: "saving", periodKey: key.rawValue, periodID: period.id,
            occurrenceKey: "saving", scheduledDate: .now, description: "Reforço", amountMinorUnits: 2000,
            currencyCode: "EUR", kind: "expense", linkedSavingID: saving.id, accountID: account.id)
        let payments = PaymentServiceV2(context: context)
        try payments.recordPayment(transactionID: row.id, accountID: account.id, amountMinorUnits: 1000,
            operationID: "one", effectID: "one")
        #expect(account.currentBalanceMinorUnits == 9000)
        #expect(saving.currentBalanceMinorUnits == 1000)
        try service.reversePayment(effectID: "one")
        #expect(account.currentBalanceMinorUnits == 10000)
        #expect(saving.currentBalanceMinorUnits == 0)
        row.linkedSavingID = UUID()
        try context.save()
        #expect(throws: AssetMovementServiceV2Error.self) {
            try payments.recordPayment(transactionID: row.id, accountID: account.id, amountMinorUnits: 1000,
                operationID: "two", effectID: "two")
        }
        let reopened = ModelContext(container)
        #expect(try reopened.fetch(FetchDescriptor<SpendAccountV2>()).first?.currentBalanceMinorUnits == 10000)
        #expect(try reopened.fetchCount(FetchDescriptor<AccountMovementV2>()) == 0)
        #expect(try reopened.fetchCount(FetchDescriptor<PaymentHistoryEntryV2>()) == 0)
    }
}
