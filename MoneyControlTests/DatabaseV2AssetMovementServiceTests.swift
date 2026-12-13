import Foundation
import SwiftData
import Testing
@testable import MoneyControl

@MainActor
struct DatabaseV2AssetMovementServiceTests {
    @Test
    func creditPurchasesJoinOrdinaryExpensesAndSurviveReopening() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let service = AssetMovementServiceV2(context: context)
        let bank = SpendAccountV2(name: "Banco", currencyCode: "EUR", minorUnitScale: 2, initialBalanceMinorUnits: 50000)
        context.insert(bank)
        let card = try AssetAccountServiceV2(context: context).createCreditAccount(name: "Cartão",
            initialDebtMinorUnits: 2000, currencyCode: "EUR")
        let month = Date.monthStart(month: 6, year: 2024)
        let analytics = AnalyticsV2ViewModel(context: context)
        func purchase(_ id: String, _ name: String, _ value: Int64, destination: UUID? = nil) throws {
            try service.createCreditEntry(creditID: card.id, amount: value, kind: .debtIncrease,
                date: month, note: id, category: "needs", expenseName: name, accountID: destination,
                paid: false, operationID: id)
        }
        for _ in 0...1 { try purchase("Mercado", "Supermercado", 3500) }
        analytics.reload()
        #expect(analytics.transactionYears == [2024])
        #expect(bank.currentBalanceMinorUnits == 50000)
        #expect(try context.fetchCount(FetchDescriptor<MonthlyTransactionV2>()) == 0)
        try purchase("Dinheiro", "Cash Advance / Levantamento", 1000, destination: bank.id)
        try purchase("Transferir", "Transferência de saldo", 500, destination: bank.id)
        let period = try MonthlyPeriodV2Repository(context: context).periodOrCreate(periodKey: 202406, year: 2024, month: 6)
        let groceries = AppStrings.expenseTypeTitle("Alimentação: compras de supermercado", category: .needs)
        _ = try MonthlyTransactionServiceV2(context: context).create(occurrenceIdentity: "cash", periodKey: 202406,
            periodID: period.id, occurrenceKey: "cash", scheduledDate: month, description: "Fruta",
            amountMinorUnits: 500, currencyCode: "EUR", kind: "expense", category: "needs", expenseName: groceries)
        analytics.reload()
        let groups = analytics.expenseTypePoints(in: [month])
        #expect(groups.count == 1)
        let group = try #require(groups.first)
        #expect(group.title == groceries && group.amount == 40 && group.paidAmount == 35 && group.unpaidAmount == 5)
        let lines = analytics.expenseDetailLines(title: groceries, category: .needs, months: [month])
        #expect(lines.count == 2)
        #expect(lines.contains { $0.name.contains("Mercado") && $0.name.contains("Cartão") })
        #expect(lines.reduce(0) { $0 + $1.amount } == 40)
        try service.createCreditEntry(creditID: card.id, amount: 4000, kind: .payment, date: month.nextMonthStart,
            note: "Pagamento", category: "savingsAndDebt", expenseName: "Amortização de dívidas",
            accountID: bank.id, paid: true, operationID: "pay")
        analytics.reload()
        #expect(analytics.expenseTypePoints(in: [month.nextMonthStart]).first?.amount == 5)
        #expect(analytics.expenseTypePoints(in: MoneyCalculationService.monthsInYear(2024)).reduce(0) { $0 + $1.amount } == 45)
        let backup = SpendWiseV2BackupService(context: context)
        try backup.importData(backup.exportData())
        let restored = ModelContext(container)
        let reopened = AnalyticsV2ViewModel(context: restored)
        reopened.reload()
        #expect(reopened.expenseTypePoints(in: [month]) == groups)
        let editor = AssetMovementServiceV2(context: restored)
        try editor.updateCreditMovement(effectID: "credit-entry::Mercado", amountMinorUnits: 2500,
            kind: "debtIncrease", operationID: "edit", occurredAt: month, expenseCategory: "wants", expenseName: "Viagens")
        reopened.reload()
        #expect(reopened.expenseTypePoints(in: [month]).first?.category == .wants)
        #expect(reopened.expenseTypePoints(in: [month]).first?.amount == 25)
        try editor.deleteCreditMovement(effectID: "credit-entry::Mercado", operationID: "remove")
        reopened.reload()
        #expect(reopened.expenseTypePoints(in: [month]).first?.amount == 5)
        #expect(reopened.expenseTypePoints(in: [month.nextMonthStart]).first?.amount == 40)
    }

    @Test
    func creditShortcutSupportsPendingPaidAndCashAdvanceAfterReopening() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let service = AssetMovementServiceV2(context: context)
        let credit = try AssetAccountServiceV2(context: context).createCreditAccount(name: "Cartão",
            initialDebtMinorUnits: 10_000, currencyCode: "EUR")
        let account = SpendAccountV2(name: "Conta", currencyCode: "EUR", minorUnitScale: 2, initialBalanceMinorUnits: 5_000)
        context.insert(account)
        try context.save()
        let creditID = credit.id
        let accountID = account.id
        func post(_ id: String, _ kind: CreditMovementKind, _ paid: Bool, _ destination: UUID?) throws {
            try service.createCreditEntry(creditID: creditID, amount: 1_000, kind: kind, date: .now, note: id,
                category: "needs", expenseName: "Cash", accountID: destination, paid: paid, operationID: id)
        }
        #expect(throws: AssetMovementServiceV2Error.invalidAmount) { try post("bad", .debtIncrease, false, UUID()) }
        for _ in 0..<2 { try post("pending", .payment, false, accountID) }
        #expect(account.currentBalanceMinorUnits == 5_000)
        #expect(credit.currentBalanceMinorUnits == 10_000)
        for _ in 0..<2 { try post("paid", .payment, true, accountID) }
        #expect(account.currentBalanceMinorUnits == 4_000)
        #expect(credit.currentBalanceMinorUnits == 9_000)
        for _ in 0..<2 { try post("cash", .debtIncrease, false, accountID) }
        #expect(account.currentBalanceMinorUnits == 5_000)
        #expect(credit.currentBalanceMinorUnits == 10_000)
        let backup = SpendWiseV2BackupService(context: context)
        try backup.importData(backup.exportData())
        let restored = ModelContext(container)
        let assets = AssetMovementServiceV2(context: restored)
        let cash = try #require(try restored.fetch(FetchDescriptor<CreditMovementV2>()).first { $0.operationID == "cash" })
        #expect(cash.expenseName == "Cash")
        let bank = try #require(try restored.fetch(FetchDescriptor<SpendAccountV2>()).first)
        let card = try #require(try restored.fetch(FetchDescriptor<CreditAccountV2>()).first)
        try assets.updateCreditMovement(effectID: cash.effectID, amountMinorUnits: 500, kind: "debtIncrease", operationID: "edit")
        #expect(bank.currentBalanceMinorUnits == 4_500)
        #expect(card.currentBalanceMinorUnits == 9_500)
        try assets.deleteCreditMovement(effectID: cash.effectID, operationID: "cancel")
        #expect(bank.currentBalanceMinorUnits == 4_000)
        #expect(card.currentBalanceMinorUnits == 9_000)
        let transactions = try restored.fetch(FetchDescriptor<MonthlyTransactionV2>())
        #expect(transactions.count == 2)
        let paid = try #require(transactions.first { $0.descriptionText == "paid" })
        try MonthlyTransactionServiceV2(context: restored).delete(transactionID: paid.id)
        #expect(bank.currentBalanceMinorUnits == 5_000)
        #expect(card.currentBalanceMinorUnits == 10_000)
        #expect(try DataIntegrityServiceV2(context: restored).reconcileSpendAccount(id: accountID).isConsistent)
    }
    @Test(arguments: [true, false])
    func withdrawalAsIncomeIsAtomicAcrossEditsRestoreAndDeletion(fromIncome: Bool) throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let service = AssetMovementServiceV2(context: context)
        let saving = try AssetAccountServiceV2(context: context).createSavingAccount(name: "Viagem",
            initialBalanceMinorUnits: 10_000, currencyCode: "EUR")
        let account = SpendAccountV2(name: "Conta", currencyCode: "EUR", minorUnitScale: 2, initialBalanceMinorUnits: 500)
        context.insert(account)
        try context.save()
        let savingID = saving.id
        let accountID = account.id
        func post(_ amount: Int64, operation: String, destination: UUID?, date: Date = .now) throws {
            try service.saveSavingEntry(savingID: savingID, effectID: "holiday", operationID: operation,
                amountMinorUnits: amount, kind: .withdrawal, note: "Hotel", date: date,
                incomeAccountID: destination, editing: operation != "create")
        }
        for _ in 0..<2 { try post(3_000, operation: "create", destination: accountID) }
        #expect(saving.currentBalanceMinorUnits == 7_000)
        #expect(account.currentBalanceMinorUnits == 3_500)
        #expect(throws: AssetMovementServiceV2Error.invalidAmount) {
            try post(2_500, operation: "bad", destination: UUID())
        }
        #expect(!context.hasChanges)
        #expect(saving.currentBalanceMinorUnits == 7_000)
        try post(2_000, operation: "edit", destination: accountID)
        #expect(saving.currentBalanceMinorUnits == 8_000)
        #expect(account.currentBalanceMinorUnits == 2_500)
        try post(2_000, operation: "future", destination: accountID, date: Date().nextMonthStart)
        #expect(account.currentBalanceMinorUnits == 500)
        try post(2_000, operation: "today", destination: accountID)
        #expect(account.currentBalanceMinorUnits == 2_500)
        let backup = SpendWiseV2BackupService(context: context)
        try backup.importData(backup.exportData())
        #expect(try service.withdrawalIncome(effectID: "holiday")?.accountID == accountID)
        if fromIncome {
            let income = try #require(try service.withdrawalIncome(effectID: "holiday"))
            let transactions = MonthlyTransactionServiceV2(context: context)
            func edit(_ amount: Int64) throws {
                try transactions.update(transactionID: income.id, description: "Hotel", amountMinorUnits: amount,
                    kind: "income", category: nil, scheduledDate: .now, accountID: accountID)
            }
            #expect(throws: AssetMovementServiceV2Error.invalidAmount) { try edit(10_001) }
            #expect(!context.hasChanges)
            try edit(4_000)
            #expect(income.linkedSavingID == savingID)
            #expect(try context.fetch(FetchDescriptor<SavingAccountV2>()).first?.currentBalanceMinorUnits == 6_000)
            #expect(try context.fetch(FetchDescriptor<SpendAccountV2>()).first?.currentBalanceMinorUnits == 4_500)
            try transactions.delete(transactionID: income.id)
        } else {
            try service.deleteSavingMovement(effectID: "holiday", operationID: "undo")
        }
        let reopened = ModelContext(container)
        #expect(try reopened.fetch(FetchDescriptor<SavingAccountV2>()).first?.currentBalanceMinorUnits == 10_000)
        #expect(try reopened.fetch(FetchDescriptor<SpendAccountV2>()).first?.currentBalanceMinorUnits == 500)
        #expect(try reopened.fetchCount(FetchDescriptor<MonthlyTransactionV2>()) == 0)
        #expect(try reopened.fetchCount(FetchDescriptor<AccountMovementV2>()) == 0)
    }

    @Test
    func creditAndSavingBalancesUseReconciliableHistories() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let credit = CreditAccountV2(name: "Credit", currencyCode: "EUR")
        let saving = SavingAccountV2(name: "Saving", currencyCode: "EUR")
        context.insert(credit)
        context.insert(saving)
        try context.save()

        let service = AssetMovementServiceV2(context: context)
        try service.recordCreditMovement(
            accountID: credit.id,
            amountMinorUnits: 500,
            kind: "payment",
            operationID: "credit-operation",
            effectID: "credit-effect"
        )
        try service.recordSavingMovement(
            accountID: saving.id,
            amountMinorUnits: 800,
            kind: "deposit",
            operationID: "saving-operation",
            effectID: "saving-effect"
        )
        try service.recordSavingMovement(
            accountID: saving.id,
            amountMinorUnits: 800,
            kind: "deposit",
            operationID: "saving-operation",
            effectID: "saving-effect"
        )

        let creditMovements = try context.fetch(FetchDescriptor<CreditMovementV2>())
        let savingMovements = try context.fetch(FetchDescriptor<SavingMovementV2>())
        let auditEntries = try context.fetch(FetchDescriptor<AuditLogEntryV2>())
        #expect(credit.currentBalanceMinorUnits == 500)
        #expect(saving.currentBalanceMinorUnits == 800)
        #expect(creditMovements.count == 1)
        #expect(savingMovements.count == 1)
        #expect(auditEntries.count == 2)
        #expect(Set(auditEntries.map(\.eventIdentity)) == ["credit::credit-effect", "saving::saving-effect"])
    }

    @Test
    func movementEditsAndDeletesAdjustPersistedBalancesAtomically() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let credit = CreditAccountV2(name: "Credit", currencyCode: "EUR")
        let saving = SavingAccountV2(name: "Saving", currencyCode: "EUR")
        context.insert(credit)
        context.insert(saving)
        try context.save()

        let service = AssetMovementServiceV2(context: context)
        try service.recordCreditMovement(accountID: credit.id, amountMinorUnits: 500, kind: "expense", operationID: "c-create", effectID: "c-effect")
        try service.recordSavingMovement(accountID: saving.id, amountMinorUnits: 800, kind: "deposit", operationID: "s-create", effectID: "s-effect")

        try service.updateCreditMovement(effectID: "c-effect", amountMinorUnits: 900, kind: "expense", operationID: "c-update")
        try service.updateSavingMovement(effectID: "s-effect", amountMinorUnits: 1_200, kind: "deposit", operationID: "s-update")
        #expect(credit.currentBalanceMinorUnits == 900)
        #expect(saving.currentBalanceMinorUnits == 1_200)

        try service.deleteCreditMovement(effectID: "c-effect", operationID: "c-delete")
        try service.deleteSavingMovement(effectID: "s-effect", operationID: "s-delete")
        #expect(credit.currentBalanceMinorUnits == 0)
        #expect(saving.currentBalanceMinorUnits == 0)
        #expect(try context.fetch(FetchDescriptor<CreditMovementV2>()).isEmpty)
        #expect(try context.fetch(FetchDescriptor<SavingMovementV2>()).isEmpty)
    }
}
