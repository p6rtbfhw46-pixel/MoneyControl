import Foundation
import SwiftData
import Testing
@testable import MoneyControl

@MainActor
struct DatabaseV2SummaryAndIntegrityTests {
    @Test
    func summarySeparatesProjectedAndActualValues() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)

        let period = MonthlyPeriodV2(periodKey: 202612, year: 2026, month: 12)
        let income = MonthlyTransactionV2(
            occurrenceIdentity: "income::202612",
            periodID: period.id,
            periodKey: period.periodKey,
            occurrenceKey: "income::202612",
            scheduledDate: Date(),
            descriptionText: "Income",
            scheduledAmountMinorUnits: 2000,
            paidOrReceivedAmountMinorUnits: 1500,
            currencyCode: "EUR",
            kind: "income"
        )
        let expense = MonthlyTransactionV2(
            occurrenceIdentity: "expense::202612",
            periodID: period.id,
            periodKey: period.periodKey,
            occurrenceKey: "expense::202612",
            scheduledDate: Date(),
            descriptionText: "Expense",
            scheduledAmountMinorUnits: 900,
            paidOrReceivedAmountMinorUnits: 400,
            currencyCode: "EUR",
            kind: "expense",
            category: "needs"
        )

        context.insert(period)
        context.insert(income)
        context.insert(expense)
        try context.save()

        try MonthlySummaryServiceV2(context: context).rebuildSummary(
            periodKey: 202612,
            openingBalanceMinorUnits: 100
        )

        let summary = try context.fetch(FetchDescriptor<MonthlySummaryV2>()).first
        #expect(summary?.projectedIncomeMinorUnits == 2000)
        #expect(summary?.receivedIncomeMinorUnits == 1500)
        #expect(summary?.projectedExpensesMinorUnits == 900)
        #expect(summary?.paidExpensesMinorUnits == 400)
        #expect(summary?.projectedClosingBalanceMinorUnits == 1200)
        #expect(summary?.actualClosingBalanceMinorUnits == 1200)
    }

    @Test
    func latePaymentChangesTheEffectiveMonthAndCarriesForwardAfterReversal() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let calendar = Calendar.current
        let january = try #require(calendar.date(from: DateComponents(year: 2080, month: 1, day: 10)))
        let february = try #require(calendar.date(byAdding: .month, value: 1, to: january))
        let account = SpendAccountV2(name: "Conta", currencyCode: "EUR", minorUnitScale: 2,
                                     initialBalanceMinorUnits: 20000)
        let period = MonthlyPeriodV2(periodKey: 208001, year: 2080, month: 1)
        context.insert(account)
        context.insert(period)
        try context.save()
        let transactions = MonthlyTransactionServiceV2(context: context)
        let row = try transactions.create(occurrenceIdentity: "bill", periodKey: period.periodKey, periodID: period.id,
            occurrenceKey: "bill", scheduledDate: january, description: "Despesa", amountMinorUnits: 2000,
            currencyCode: "EUR", kind: "expense", accountID: account.id)
        try PaymentServiceV2(context: context).recordPayment(transactionID: row.id, accountID: account.id,
            amountMinorUnits: 2000, operationID: "late", effectID: "late", occurredAt: february)
        context.insert(MonthlyPeriodV2(periodKey: 208003, year: 2080, month: 3))
        try MonthlySummaryServiceV2(context: context).rebuildSummary(periodKey: 208003)

        func snapshot(_ month: Int) throws -> MonthlySummaryV2? {
            try MonthlySummaryV2Repository(context: ModelContext(container)).summary(periodKey: month)
        }
        #expect(try snapshot(208001)?.actualClosingBalanceMinorUnits == 20000)
        #expect(try snapshot(208002)?.actualClosingBalanceMinorUnits == 18000)
        #expect(try snapshot(208003)?.openingBalanceMinorUnits == 18000)
        try transactions.reversePayment(effectID: "late")
        #expect(try snapshot(208002)?.actualClosingBalanceMinorUnits == 20000)
        #expect(try snapshot(208003)?.actualClosingBalanceMinorUnits == 20000)
    }

    @Test
    func integrityServiceDetectsAndRebuildsPersistedBalance() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let account = SpendAccountV2(
            name: "Main",
            currencyCode: "EUR",
            minorUnitScale: 2,
            initialBalanceMinorUnits: 1000,
            currentBalanceMinorUnits: 999
        )
        context.insert(account)
        context.insert(AccountMovementV2(
            effectID: "effect-1",
            operationID: "operation-1",
            effectRole: "income",
            accountID: account.id,
            amountMinorUnits: 250,
            currencyCode: "EUR",
            occurredAt: Date(),
            kind: "incomeReceived"
        ))
        try context.save()

        let service = DataIntegrityServiceV2(context: context)
        let before = try service.reconcileSpendAccount(id: account.id)
        #expect(before.isConsistent == false)
        #expect(before.reconstructedBalanceMinorUnits == 1250)

        try service.rebuildSpendAccount(id: account.id)

        let after = try service.reconcileSpendAccount(id: account.id)
        #expect(after.isConsistent)
    }
}
