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
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let service = SpendWiseV2BackupService(context: context)
        context.insert(RecurringTransactionV2(stableIdentity: "salary", revisionID: "one", startsAt: Date().monthStart,
            frequency: "monthly", occurrenceDay: 1, descriptionText: "Vencimento", amountMinorUnits: 10_000,
            currencyCode: "EUR", minorUnitScale: 2, kind: "income", status: "paused"))
        try context.save()
        let data = try service.exportData()
        try service.importData(data)
        try RecurrenceGenerationServiceV2(context: context).ensureCurrentWindow()
        #expect(try context.fetchCount(FetchDescriptor<MonthlyTransactionV2>()) == 0)
        var unknown = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        unknown["version"] = SpendWiseV2BackupEnvelope.currentVersion + 1
        for rejected in [try JSONSerialization.data(withJSONObject: unknown), Data(#"{"transactions":[],"payments":[]}"#.utf8)] {
            #expect(throws: SpendWiseV2BackupError.invalidFormat) { try service.importData(rejected) }
            #expect(try ModelContext(container).fetch(FetchDescriptor<RecurringTransactionV2>()).first?.status == "paused")
        }
    }

    @Test
    func nativeImportKeepsPaidRecurringOccurrenceAndDoesNotDuplicateIt() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let account = SpendAccountV2(name: "Conta", currencyCode: "EUR", minorUnitScale: 2, initialBalanceMinorUnits: 20_000)
        context.insert(account)
        context.insert(RecurringTransactionV2(stableIdentity: "rent", revisionID: "one", startsAt: Date().monthStart,
            frequency: "monthly", occurrenceDay: 1, descriptionText: "Renda", amountMinorUnits: 10_000,
            currencyCode: "EUR", minorUnitScale: 2, kind: "expense", accountID: account.id))
        try context.save()
        let recurrence = RecurrenceGenerationServiceV2(context: context)
        try recurrence.ensureCurrentWindow()
        let row = try #require(context.fetch(FetchDescriptor<MonthlyTransactionV2>(
            sortBy: [SortDescriptor(\.scheduledDate)])).first)
        let id = row.id
        try PaymentServiceV2(context: context).recordPayment(transactionID: id, accountID: account.id,
            amountMinorUnits: 10_000, operationID: "rent", effectID: "rent")
        let service = SpendWiseV2BackupService(context: context)
        let data = try service.exportData()
        for _ in 0..<2 {
            try service.importData(data)
            try recurrence.ensureCurrentWindow()
            let transactions = try context.fetch(FetchDescriptor<MonthlyTransactionV2>())
            #expect(transactions.count == 13)
            #expect(Set(transactions.map(\.occurrenceIdentity)).count == 13)
            #expect(transactions.first { $0.id == id }?.status == "paid")
            #expect(try context.fetch(FetchDescriptor<PaymentHistoryEntryV2>()).map(\.transactionID) == [id])
            #expect(try context.fetch(FetchDescriptor<SpendAccountV2>()).first?.currentBalanceMinorUnits == 10_000)
        }
    }

    @Test
    func restoreReconcilesAggregatePaymentAndPreviouslyCreditedSalary() throws {
        let calendar = Calendar.current
        let month = try #require(calendar.date(from: DateComponents(year: 2020, month: 1, day: 1)))
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let account = SpendAccountV2(name: "Conta", currencyCode: "EUR", minorUnitScale: 2,
            initialBalanceMinorUnits: 20_000, currentBalanceMinorUnits: 28_000)
        let period = MonthlyPeriodV2(periodKey: 202001, year: 2020, month: 1)
        let salary = MonthlyTransactionV2(occurrenceIdentity: "salary", periodID: period.id, periodKey: 202001,
            occurrenceKey: "salary", scheduledDate: month, descriptionText: "Vencimento",
            scheduledAmountMinorUnits: 10_000, currencyCode: "EUR", kind: "income", accountID: account.id)
        let bill = MonthlyTransactionV2(occurrenceIdentity: "bill", periodID: period.id, periodKey: 202001,
            occurrenceKey: "bill", scheduledDate: month, descriptionText: "Fatura", scheduledAmountMinorUnits: 5_000,
            paidOrReceivedAmountMinorUnits: 2_000, currencyCode: "EUR", kind: "expense", accountID: account.id)
        let salaryID = salary.id
        let billID = bill.id
        context.insert(account)
        context.insert(period)
        context.insert(salary)
        context.insert(bill)
        context.insert(AccountMovementV2(effectID: "salary", operationID: "salary", effectRole: "income",
            accountID: account.id, transactionID: salaryID, amountMinorUnits: 10_000, currencyCode: "EUR",
            occurredAt: month, kind: "incomeReceived"))
        try context.save()
        let restore = SpendWiseV2BackupService(context: context)
        try restore.importData(restore.exportData())
        func assertRestored() throws {
            let reopened = ModelContext(container)
            let rows = try reopened.fetch(FetchDescriptor<MonthlyTransactionV2>())
            let income = try #require(rows.first { $0.kind == "income" })
            let expense = try #require(rows.first { $0.kind == "expense" })
            #expect(income.paidOrReceivedAmountMinorUnits == 10_000)
            #expect(income.status == "paid")
            #expect(expense.paidOrReceivedAmountMinorUnits == 2_000)
            #expect(expense.status == "partiallyPaid")
            let history = try reopened.fetch(FetchDescriptor<PaymentHistoryEntryV2>()).filter { $0.transactionID == expense.id }
            #expect(history.map(\.amountMinorUnits) == [2_000])
            #expect(try reopened.fetch(FetchDescriptor<SpendAccountV2>()).first?.currentBalanceMinorUnits == 28_000)
            #expect(try reopened.fetchCount(FetchDescriptor<AccountMovementV2>()) == 2)
            let summary = try #require(reopened.fetch(FetchDescriptor<MonthlySummaryV2>()).first { $0.periodKey == 202001 })
            #expect(summary.unpaidExpensesMinorUnits == 3_000)
        }
        try assertRestored()
        let protectedBackup = try restore.exportEncryptedData(password: "fixture-password")
        let envelope = try JSONDecoder().decode(EncryptedSpendWiseBackup.self, from: protectedBackup)
        let contents = try envelope.decrypt(password: "fixture-password")
        try restore.validateBackup(contents)
        try restore.importData(contents)
        try assertRestored()
        try MonthlyTransactionServiceV2(context: context).delete(transactionID: salaryID)
        #expect(try context.fetch(FetchDescriptor<SpendAccountV2>()).first?.currentBalanceMinorUnits == 18_000)
        let model = CurrentAccountV2ViewModel(context: context)
        #expect(model.reverseLatestPayment(transactionID: billID, periodKey: 202001))
        #expect(model.snapshot?.accountBalances.first?.currentBalanceMinorUnits == 20_000)
        #expect(model.snapshot?.summary?.unpaidExpensesMinorUnits == 5_000)
    }

    @Test
    func restorePreservesWeeklyPaymentsOnTheirOwnMondays() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let start = try #require(V2PeriodKey(rawValue: 202608).startDate)
        let account = SpendAccountV2(name: "Conta", currencyCode: "EUR", minorUnitScale: 2, initialBalanceMinorUnits: 10_000)
        context.insert(account)
        context.insert(RecurringTransactionV2(stableIdentity: "weekly", revisionID: "one", startsAt: start,
            frequency: "weekly", occurrenceWeekday: 2, descriptionText: "Semanal", amountMinorUnits: 2_500,
            currencyCode: "EUR", minorUnitScale: 2, kind: "expense", accountID: account.id))
        try context.save()
        try RecurrenceGenerationServiceV2(context: context).ensureCurrentWindow(now: start)
        let query = FetchDescriptor<MonthlyTransactionV2>(predicate: #Predicate { $0.periodKey == 202608 },
            sortBy: [SortDescriptor(\.scheduledDate)])
        let amounts: [Int64] = [2_500, 2_500, 2_500, 2_000, 0]
        for (row, amount) in zip(try context.fetch(query), amounts) where amount > 0 {
            try PaymentServiceV2(context: context).recordPayment(transactionID: row.id, accountID: account.id,
                amountMinorUnits: amount, operationID: row.occurrenceIdentity, effectID: row.occurrenceIdentity, occurredAt: row.scheduledDate)
        }
        let service = SpendWiseV2BackupService(context: context)
        try service.importData(service.exportData())
        let restored = try context.fetch(query)
        #expect(restored.map { Calendar.current.component(.day, from: $0.scheduledDate) } == [3, 10, 17, 24, 31])
        #expect(restored.map(\.paidOrReceivedAmountMinorUnits) == amounts)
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

    @Test(arguments: [false, true])
    func restoreReconstructsMissingPartialPaymentHistoryAndAllowsReversal(missingBoth: Bool) throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let period = MonthlyPeriodV2(periodKey: 202601, year: 2026, month: 1)
        let date = try #require(V2PeriodKey(rawValue: period.periodKey).startDate)
        let account = SpendAccountV2(name: "Conta", currencyCode: "EUR", minorUnitScale: 2,
                                     initialBalanceMinorUnits: 10_000, isPrimary: true)
        context.insert(period)
        context.insert(account)
        try context.save()
        let bill = try MonthlyTransactionServiceV2(context: context).create(occurrenceIdentity: "bill",
            periodKey: period.periodKey, periodID: period.id, occurrenceKey: "bill", scheduledDate: date,
            description: "Água", amountMinorUnits: 5_000, currencyCode: "EUR", kind: "expense", accountID: account.id)
        let billID = bill.id
        let accountID = account.id
        let payments = PaymentServiceV2(context: context)
        for index in 1...2 {
            try payments.recordPayment(transactionID: billID, accountID: accountID,
                amountMinorUnits: Int64(index * 1000), operationID: "op-\(index)", effectID: "payment-\(index)",
                note: "Parcela \(index)", occurredAt: date.addingTimeInterval(Double(index * 60)))
        }
        let latest = try #require(context.fetch(FetchDescriptor<PaymentHistoryEntryV2>()).first { $0.effectID == "payment-2" })
        let historyID = latest.id
        context.delete(latest)
        if missingBoth {
            let first = try #require(context.fetch(FetchDescriptor<PaymentHistoryEntryV2>()).first { $0.effectID == "payment-1" })
            context.delete(first)
        }
        try context.save()
        let backup = SpendWiseV2BackupService(context: context)
        try backup.importData(backup.exportData())
        try backup.importData(backup.exportData())
        let reopened = ModelContext(container)
        let entries = try reopened.fetch(FetchDescriptor<PaymentHistoryEntryV2>())
        #expect(entries.count == 2)
        #expect(entries.first { $0.id == historyID }?.note == "Parcela 2")
        let model = CurrentAccountV2ViewModel(context: reopened)
        model.reload(periodKey: 202601)
        let request = try model.paymentRequest(transactionID: billID, accountID: accountID)
        #expect(request.latestEffectID == "payment-2")
        #expect(request.remainingAmountMinorUnits == 2_000)
        #expect(model.reverseLatestPayment(transactionID: billID, periodKey: 202601))
        #expect(model.snapshot?.accountBalances.first?.currentBalanceMinorUnits == 9_000)
        #expect(model.snapshot?.summary?.unpaidExpensesMinorUnits == 4_000)
        #expect(model.reverseLatestPayment(transactionID: billID, periodKey: 202601))
        #expect(model.snapshot?.accountBalances.first?.currentBalanceMinorUnits == 10_000)
        #expect(try reopened.fetchCount(FetchDescriptor<AccountMovementV2>()) == 0)
        #expect(try reopened.fetchCount(FetchDescriptor<PaymentHistoryEntryV2>()) == 0)
        #expect(try reopened.fetchCount(FetchDescriptor<AuditLogEntryV2>()) == 0)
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
