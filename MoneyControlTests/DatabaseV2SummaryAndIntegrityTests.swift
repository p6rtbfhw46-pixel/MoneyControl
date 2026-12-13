import Foundation
import SwiftData
import Testing
@testable import MoneyControl

@MainActor
struct DatabaseV2SummaryAndIntegrityTests {
    // Deterministic values documented in DATABASE_V1_BASELINE_REFERENCE.md, executed only on V2.
    @Test
    func augustReferenceBudgetAndActualBalance() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let calendar = Calendar.current
        func day(_ value: Int) throws -> Date {
            try #require(calendar.date(from: DateComponents(year: 2026, month: 8, day: value)))
        }
        let bank = SpendAccountV2(name: "Main", currencyCode: "EUR", minorUnitScale: 2)
        context.insert(bank)
        let august = try day(1)
        let end = try day(31)
        context.insert(RecurringTransactionV2(stableIdentity: "weekly", revisionID: "1", startsAt: august,
            endsAt: end, frequency: "weekly", occurrenceWeekday: 2, descriptionText: "Weekly",
            amountMinorUnits: 2500, currencyCode: "EUR", minorUnitScale: 2, kind: "expense", accountID: bank.id))
        try context.save()
        try RecurrenceGenerationServiceV2(context: context).refreshAfterInactivity(now: end)
        let weekly = try MonthlyTransactionV2Repository(context: context).allTransactions(periodKey: 202608)
            .sorted { $0.scheduledDate < $1.scheduledDate }
        #expect(weekly.map { calendar.component(.day, from: $0.scheduledDate) } == [3, 10, 17, 24, 31])
        let summary = try #require(try MonthlySummaryV2Repository(context: context).summary(periodKey: 202608))
        #expect(summary.unpaidExpensesMinorUnits == 12500)
        let service = MonthlyTransactionServiceV2(context: context)
        let payments = PaymentServiceV2(context: context)
        func add(_ id: String, _ date: Date, _ units: Int64, _ kind: String, budget: Int? = nil) throws -> MonthlyTransactionV2 {
            try service.create(occurrenceIdentity: id, periodKey: 202608, periodID: summary.periodID,
                occurrenceKey: id, scheduledDate: date, description: id, amountMinorUnits: units,
                currencyCode: "EUR", kind: kind, accountID: bank.id, budgetPeriodKey: budget)
        }
        func pay(_ row: MonthlyTransactionV2, _ units: Int64, _ id: String) throws {
            try payments.recordPayment(transactionID: row.id, accountID: bank.id, amountMinorUnits: units,
                operationID: id, effectID: id, occurredAt: row.scheduledDate)
        }
        _ = try add("income-salary", august, 100000, "income")
        let rent = try add("expense-rent", day(5), 50000, "expense")
        try pay(rent, 12000, "first")
        try pay(rent, 8000, "second")
        #expect(rent.status == "partiallyPaid")
        #expect(rent.scheduledAmountMinorUnits - rent.paidOrReceivedAmountMinorUnits == 30000)
        #expect(bank.currentBalanceMinorUnits == 80000)
        for (index, row) in weekly.prefix(4).enumerated() {
            try pay(row, index == 3 ? 2000 : 2500, "weekly-\(index)")
        }
        #expect(weekly.map(\.paidOrReceivedAmountMinorUnits) == [2500, 2500, 2500, 2000, 0])
        #expect(summary.unpaidExpensesMinorUnits == 33000)
        _ = try add("income-next-month", day(15), 50000, "income", budget: 202610)
        #expect(bank.currentBalanceMinorUnits == 120500)
        #expect(summary.projectedIncomeMinorUnits == 100000)
        #expect(summary.actualClosingBalanceMinorUnits == 120500)
        #expect(try MonthlySummaryV2Repository(context: context).summary(periodKey: 202610)?.projectedIncomeMinorUnits == 50000)
        #expect(try DataIntegrityServiceV2(context: context).reconcileSpendAccount(id: bank.id).isConsistent)
    }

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
