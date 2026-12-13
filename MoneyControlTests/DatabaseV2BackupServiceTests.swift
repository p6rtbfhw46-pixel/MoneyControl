import Foundation
import SwiftData
import Testing
@testable import MoneyControl

@MainActor
struct DatabaseV2BackupServiceTests {
    @Test
    func v2BackupRoundTripPreservesCoreRecords() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let account = SpendAccountV2(name: "Main", currencyCode: "EUR", minorUnitScale: 2, initialBalanceMinorUnits: 1_000)
        context.insert(account)
        let period = MonthlyPeriodV2(periodKey: 202612, year: 2026, month: 12)
        context.insert(period)
        let expense = MonthlyTransactionV2(
            occurrenceIdentity: "manual::backup",
            periodID: period.id,
            periodKey: period.periodKey,
            occurrenceKey: "manual::backup",
            scheduledDate: .now,
            descriptionText: "Expense",
            scheduledAmountMinorUnits: 250,
            currencyCode: "EUR",
            kind: "expense",
            accountID: account.id
        )
        expense.wholeMonthExpense = true
        context.insert(expense)
        try context.save()

        let data = try SpendWiseV2BackupService(context: context).exportData()
        try SpendWiseV2BackupService(context: context).importData(data)

        #expect(try context.fetch(FetchDescriptor<SpendAccountV2>()).count == 1)
        #expect(try context.fetch(FetchDescriptor<MonthlyPeriodV2>()).count == 1)
        #expect(try context.fetch(FetchDescriptor<MonthlyTransactionV2>()).count == 1)
        #expect(try context.fetch(FetchDescriptor<MonthlyTransactionV2>()).first?.wholeMonthExpense == true)
        #expect(try context.fetch(FetchDescriptor<MonthlyTransactionV2>()).first?.occurrenceIdentity == "manual::backup")
    }

    @Test
    func failedV2RestoreRollsBackBeforeReplacingTheExistingStore() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let account = SpendAccountV2(name: "Existing", currencyCode: "EUR", minorUnitScale: 2, initialBalanceMinorUnits: 1_000)
        context.insert(account)
        try context.save()

        let envelope = SpendWiseV2BackupEnvelope(
            format: SpendWiseV2BackupEnvelope.formatIdentifier,
            version: SpendWiseV2BackupEnvelope.currentVersion,
            createdAt: .now,
            records: [SpendWiseV2BackupRecord(type: "unsupported", fields: [:])]
        )
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(envelope)

        do {
            try SpendWiseV2BackupService(context: context).importData(data)
            #expect(Bool(false), "O restore inválido deveria falhar")
        } catch {
            #expect(error as? SpendWiseV2BackupError == .unknownRecord("unsupported"))
        }

        let accounts = try context.fetch(FetchDescriptor<SpendAccountV2>())
        #expect(accounts.count == 1)
        #expect(accounts.first?.name == "Existing")
        #expect(accounts.first?.currentBalanceMinorUnits == 1_000)
    }

    @Test
    func restoreKeepsPausedSalaryAndRejectsAnUnknownFormatBeforeReplacingIt() throws {
        let calendar = Calendar.current
        let now = Date()
        let current = try #require(calendar.dateInterval(of: .month, for: now)?.start)
        let first = try #require(calendar.date(byAdding: .month, value: -2, to: current))
        let account = SpendAccount(name: "Conta", initialBalance: 0, isPrimary: true)
        let salary = MoneyTransaction(title: "Vencimento", day: 1, monthStart: first, amount: 100,
            kind: "income", repeatsEveryMonth: true, recurrenceType: "monthly",
            recurrenceDisabledFromMonthStart: current, accountID: account.id)
        let source = SpendWiseBackup(transactions: [BackupTransaction(transaction: salary)], payments: [],
            paymentHistory: [], exclusions: [], spendAccounts: [BackupSpendAccount(account: account)])
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let file = try encoder.encode(source)
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let backup = SpendWiseV2BackupService(context: context)
        try backup.importData(file)
        let series = try #require(context.fetch(FetchDescriptor<RecurringTransactionV2>()).first)
        #expect(series.status == "inactive")
        #expect(series.endsAt == nil)
        #expect(try context.fetchCount(FetchDescriptor<MonthlyTransactionV2>()) == 2)
        var unknown = try #require(JSONSerialization.jsonObject(with: file) as? [String: Any])
        unknown["version"] = SpendWiseBackup.currentVersion + 1
        #expect(throws: BackupError.self) { try backup.importData(JSONSerialization.data(withJSONObject: unknown)) }
        try RecurringTransactionServiceV2(context: context).activate(id: salary.id)
        #expect(try context.fetchCount(FetchDescriptor<MonthlyTransactionV2>()) == 14)
        #expect(try context.fetch(FetchDescriptor<SpendAccountV2>()).first?.currentBalanceMinorUnits == 20_000)
    }

    @Test
    func legacyImportKeepsPaidRecurringOccurrenceAndDoesNotDuplicateIt() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let calendar = Calendar.autoupdatingCurrent
        let monthStart = calendar.date(from: calendar.dateComponents([.year, .month], from: .now))!

        let account = SpendAccount(name: "Principal", initialBalance: 1_000, isPrimary: true)
        let legacyTransaction = MoneyTransaction(
            title: "Renda",
            day: 5,
            monthStart: monthStart,
            amount: 100,
            kind: "income",
            repeatsEveryMonth: true,
            isPaid: false,
            recurrenceType: "monthly",
            recurrenceMonth: 5,
            accountID: account.id
        )
        let legacyPayment = PaymentHistoryEntry(
            transactionID: legacyTransaction.id,
            monthStart: monthStart,
            occurrenceDay: 5,
            amount: 100,
            paidAt: monthStart,
            accountID: account.id
        )
        let source = SpendWiseBackup(
            transactions: [BackupTransaction(transaction: legacyTransaction)],
            payments: [],
            paymentHistory: [BackupPaymentHistoryEntry(entry: legacyPayment)],
            exclusions: [],
            spendAccounts: [BackupSpendAccount(account: account)]
        )

        try SpendWiseV2BackupService(context: context).importLegacyData(source)

        let recurring = try context.fetch(FetchDescriptor<RecurringTransactionV2>())
        let transactions = try context.fetch(FetchDescriptor<MonthlyTransactionV2>())
        let currentPeriod = V2PeriodKey(date: monthStart, calendar: calendar).rawValue
        let current = try #require(transactions.first { $0.periodKey == currentPeriod })
        let histories = try context.fetch(FetchDescriptor<PaymentHistoryEntryV2>())

        #expect(recurring.count == 1)
        #expect(transactions.count == 13)
        #expect(Set(transactions.map(\.occurrenceIdentity)).count == transactions.count)
        #expect(current.paidOrReceivedAmountMinorUnits == 10_000)
        #expect(current.status == "paid")
        #expect(histories.count == 1)
        #expect(histories.first?.transactionID == current.id)
    }

    @Test
    func restoreReconcilesAggregatePaymentAndPreviouslyCreditedSalary() throws {
        let calendar = Calendar.current
        let month = try #require(calendar.date(from: DateComponents(year: 2020, month: 1, day: 1)))
        let account = SpendAccount(name: "Conta", initialBalance: 200, isPrimary: true)
        let salary = MoneyTransaction(title: "Vencimento", day: 1, monthStart: month, amount: 100,
            kind: "income", accountID: account.id)
        let bill = MoneyTransaction(title: "Fatura", day: 1, monthStart: month, amount: 50,
            kind: "expense", accountID: account.id)
        let payment = ExpensePayment(transactionID: bill.id, monthStart: month, amountPaid: 20, occurrenceDay: nil)
        let credit = AccountMovement(accountID: account.id, transactionID: salary.id, date: month,
            type: "income", amount: 100, note: "")
        let source = SpendWiseBackup(transactions: [salary, bill].map(BackupTransaction.init),
            payments: [BackupPayment(payment: payment)], paymentHistory: [], exclusions: [],
            spendAccounts: [BackupSpendAccount(account: account)], accountMovements: [BackupAccountMovement(movement: credit)])
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let restore = SpendWiseV2BackupService(context: context)
        try restore.importData(encoder.encode(source))
        func assertRestored() throws {
            let reopened = ModelContext(container)
            let rows = try reopened.fetch(FetchDescriptor<MonthlyTransactionV2>())
            let income = try #require(rows.first { $0.kind == "income" })
            let expense = try #require(rows.first { $0.kind == "expense" })
            #expect(income.paidOrReceivedAmountMinorUnits == 10_000)
            #expect(income.status == "paid")
            #expect(expense.paidOrReceivedAmountMinorUnits == 2_000)
            #expect(expense.status == "partiallyPaid")
            #expect(try reopened.fetch(FetchDescriptor<SpendAccountV2>()).first?.currentBalanceMinorUnits == 28_000)
            #expect(try reopened.fetchCount(FetchDescriptor<AccountMovementV2>()) == 2)
            let summary = try #require(reopened.fetch(FetchDescriptor<MonthlySummaryV2>()).first { $0.periodKey == 202001 })
            #expect(summary.unpaidExpensesMinorUnits == 3_000)
        }
        try assertRestored()
        let protectedBackup = try restore.exportEncryptedData(password: "fixture-password")
        let envelope = try JSONDecoder().decode(EncryptedSpendWiseBackup.self, from: protectedBackup)
        let contents = try envelope.decrypt(password: "fixture-password")
        #expect(try restore.detectBackupKind(contents) == .v2)
        try restore.importData(contents)
        try assertRestored()
        try MonthlyTransactionServiceV2(context: context).delete(transactionID: salary.id)
        #expect(try context.fetch(FetchDescriptor<SpendAccountV2>()).first?.currentBalanceMinorUnits == 18_000)
    }

    @Test
    func restoreAllocatesWeeklyPaymentToTheCorrectMondays() throws {
        let calendar = Calendar.current
        let august = try #require(calendar.date(from: DateComponents(year: 2026, month: 8, day: 1)))
        let september = try #require(calendar.date(byAdding: .month, value: 1, to: august))
        let account = SpendAccount(name: "Conta", initialBalance: 200, isPrimary: true)
        let bill = MoneyTransaction(title: "Semanal", day: 2, monthStart: august, amount: 25,
            kind: "expense", repeatsEveryMonth: true, recurrenceType: "weekly",
            recurrenceEndMonthStart: september, accountID: account.id)
        let payment = ExpensePayment(transactionID: bill.id, monthStart: august, amountPaid: 95)
        let source = SpendWiseBackup(transactions: [BackupTransaction(transaction: bill)],
            payments: [BackupPayment(payment: payment)], paymentHistory: [], exclusions: [],
            spendAccounts: [BackupSpendAccount(account: account)])
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        try SpendWiseV2BackupService(context: context).importLegacyData(source)
        let rows = try context.fetch(FetchDescriptor<MonthlyTransactionV2>(sortBy: [SortDescriptor(\.scheduledDate)]))
        #expect(rows.map(\.paidOrReceivedAmountMinorUnits) == [2500, 2500, 2500, 2000, 0])
        #expect(rows.map { calendar.component(.day, from: $0.scheduledDate) } == [3, 10, 17, 24, 31])
        #expect(try context.fetch(FetchDescriptor<SpendAccountV2>()).first?.currentBalanceMinorUnits == 10_500)
    }

    @Test(arguments: [false, true])
    func paidSalaryWithoutItsCashMovementIsRestoredExactlyOnce(withHistory: Bool) throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let account = SpendAccountV2(name: "Conta", currencyCode: "EUR", minorUnitScale: 2,
                                     initialBalanceMinorUnits: 500, currentBalanceMinorUnits: 10_500)
        let period = MonthlyPeriodV2(periodKey: 202601, year: 2026, month: 1)
        let date = try #require(V2PeriodKey(rawValue: period.periodKey).startDate)
        let receipt = MonthlyTransactionV2(occurrenceIdentity: "missing-entry", periodID: period.id,
            periodKey: period.periodKey, occurrenceKey: "missing-entry", scheduledDate: date, descriptionText: "Vencimento",
            scheduledAmountMinorUnits: 10_000, paidOrReceivedAmountMinorUnits: withHistory ? 0 : 10_000,
            currencyCode: "EUR", kind: "income", status: withHistory ? "projected" : "paid", accountID: account.id)
        let receiptID = receipt.id
        context.insert(account)
        context.insert(period)
        context.insert(receipt)
        if withHistory {
            context.insert(PaymentHistoryEntryV2(transactionID: receiptID, periodKey: period.periodKey,
                amountMinorUnits: 10_000, currencyCode: "EUR", paidAt: date, accountID: account.id,
                operationID: "original-salary", effectID: "original-salary"))
        }
        try context.save()
        let backup = SpendWiseV2BackupService(context: context)
        for _ in 0..<2 {
            try backup.importData(backup.exportData())
            #expect(try context.fetch(FetchDescriptor<SpendAccountV2>()).first?.currentBalanceMinorUnits == 10_500)
            #expect(try context.fetchCount(FetchDescriptor<AccountMovementV2>()) == 1)
            #expect(try context.fetchCount(FetchDescriptor<PaymentHistoryEntryV2>()) == 1)
            #expect(try context.fetch(FetchDescriptor<MonthlyTransactionV2>()).first?.status == "paid")
        }
        try MonthlyTransactionServiceV2(context: context).delete(transactionID: receiptID)
        #expect(try ModelContext(container).fetch(FetchDescriptor<SpendAccountV2>()).first?.currentBalanceMinorUnits == 500)
    }

    @Test
    func nativeRestoreUsesExistingCreditBeforeSettlingPastSalary() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let account = SpendAccountV2(name: "Conta", currencyCode: "EUR", minorUnitScale: 2, initialBalanceMinorUnits: 500)
        let period = MonthlyPeriodV2(periodKey: 202601, year: 2026, month: 1)
        let date = try #require(V2PeriodKey(rawValue: 202601).startDate)
        context.insert(account)
        context.insert(period)
        try context.save()
        let salary = try MonthlyTransactionServiceV2(context: context).create(occurrenceIdentity: "salary",
            periodKey: period.periodKey, periodID: period.id, occurrenceKey: "salary", scheduledDate: date,
            description: "Vencimento", amountMinorUnits: 10_000, currencyCode: "EUR", kind: "income", accountID: account.id)
        let historyID = try #require(context.fetch(FetchDescriptor<PaymentHistoryEntryV2>()).first?.id)
        salary.paidOrReceivedAmountMinorUnits = 0
        salary.status = "projected"
        account.currentBalanceMinorUnits = 500
        try context.save()
        let backup = SpendWiseV2BackupService(context: context)
        try backup.importData(backup.exportData())
        let restored = ModelContext(container)
        #expect(try restored.fetch(FetchDescriptor<MonthlyTransactionV2>()).first?.status == "paid")
        #expect(try restored.fetch(FetchDescriptor<SpendAccountV2>()).first?.currentBalanceMinorUnits == 10_500)
        #expect(try restored.fetchCount(FetchDescriptor<AccountMovementV2>()) == 1)
        #expect(try restored.fetch(FetchDescriptor<PaymentHistoryEntryV2>()).first?.id == historyID)
    }

    @Test
    func nativeRestoreKeepsPlanningItemTypeAndLinkedMovement() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let plan = PlanningV2(name: "Viagem")
        plan.type = "travel"
        plan.totalBudgetMinorUnits = 100000
        let type = PlanningItemTypeV2(planningID: plan.id, name: "Viagem de comboio", icon: "tram", isCustom: true)
        let item = PlanningItemV2(planningID: plan.id, title: "Lisboa", targetAmountMinorUnits: 2000, currencyCode: "EUR")
        item.itemTypeID = type.id
        item.sortOrder = 2.5
        let saving = SavingAccountV2(name: "Férias", currencyCode: "EUR")
        let expense = SavingMovementV2(effectID: "withdraw", operationID: "plan", savingAccountID: saving.id,
            amountMinorUnits: -500, currencyCode: "EUR", kind: "withdrawal", occurredAt: .now)
        let movement = PlanningMovementV2(effectID: "bilhete", operationID: "plan", planningID: plan.id,
            planningItemID: item.id, amountMinorUnits: 500, currencyCode: "EUR", occurredAt: .now, kind: "saving")
        movement.savingID = saving.id
        movement.savingEffectID = expense.effectID
        context.insert(plan)
        context.insert(type)
        context.insert(item)
        context.insert(saving)
        context.insert(expense)
        context.insert(movement)
        try context.save()
        let service = SpendWiseV2BackupService(context: context)
        try service.importData(service.exportData())
        let restored = ModelContext(container)
        #expect(try restored.fetch(FetchDescriptor<PlanningV2>()).first?.totalBudgetMinorUnits == 100000)
        let restoredType = try #require(restored.fetch(FetchDescriptor<PlanningItemTypeV2>()).first)
        let restoredItem = try #require(restored.fetch(FetchDescriptor<PlanningItemV2>()).first)
        #expect(restoredType.name == "Viagem de comboio")
        #expect(restoredItem.itemTypeID == restoredType.id)
        #expect(restoredItem.sortOrder == 2.5)
        let restoredMovement = try #require(restored.fetch(FetchDescriptor<PlanningMovementV2>()).first)
        #expect(restoredMovement.planningItemID == restoredItem.id)
        #expect(restoredMovement.savingEffectID == "withdraw")
    }

    @Test
    func deleteAllDataRemovesTheV2Store() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let account = SpendAccountV2(name: "Principal", currencyCode: "EUR", minorUnitScale: 2)
        context.insert(account)
        context.insert(RecurringTransactionV2(
            stableIdentity: "recurring::delete",
            revisionID: "revision-1",
            startsAt: .now,
            frequency: "monthly",
            occurrenceDay: 1,
            descriptionText: "Recorrente",
            amountMinorUnits: 1_000,
            currencyCode: "EUR",
            minorUnitScale: 2,
            kind: "expense",
            accountID: account.id
        ))
        try context.save()

        try SpendWiseV2BackupService(context: context).deleteAllData()

        #expect(try context.fetch(FetchDescriptor<SpendAccountV2>()).isEmpty)
        #expect(try context.fetch(FetchDescriptor<RecurringTransactionV2>()).isEmpty)
        #expect(try context.fetch(FetchDescriptor<MonthlyTransactionV2>()).isEmpty)
        #expect(try context.fetch(FetchDescriptor<MonthlyPeriodV2>()).isEmpty)
    }
}
