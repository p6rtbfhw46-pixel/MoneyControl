import Foundation
import SwiftData
import Testing
@testable import MoneyControl

@MainActor
struct DatabaseV2PaymentServiceTests {
    @Test
    func partialPaymentsUpdateBalanceAndCreateOneEffectPerOperation() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)

        let period = MonthlyPeriodV2(periodKey: 202612, year: 2026, month: 12)
        let account = SpendAccountV2(
            name: "Main",
            currencyCode: "EUR",
            minorUnitScale: 2
        )
        let transaction = MonthlyTransactionV2(
            occurrenceIdentity: "one-off::202612",
            periodID: period.id,
            periodKey: period.periodKey,
            occurrenceKey: "one-off::202612",
            scheduledDate: Date(),
            descriptionText: "Expense",
            scheduledAmountMinorUnits: 1000,
            currencyCode: "EUR",
            kind: "expense"
        )

        context.insert(period)
        context.insert(account)
        context.insert(transaction)
        try context.save()

        let service = PaymentServiceV2(context: context)
        try service.recordPayment(
            transactionID: transaction.id,
            accountID: account.id,
            amountMinorUnits: 400,
            operationID: "operation-1",
            effectID: "effect-1"
        )
        try service.recordPayment(
            transactionID: transaction.id,
            accountID: account.id,
            amountMinorUnits: 600,
            operationID: "operation-2",
            effectID: "effect-2"
        )
        try service.recordPayment(
            transactionID: transaction.id,
            accountID: account.id,
            amountMinorUnits: 600,
            operationID: "operation-2",
            effectID: "effect-2"
        )

        let movements = try context.fetch(FetchDescriptor<AccountMovementV2>())
        let paymentHistory = try context.fetch(FetchDescriptor<PaymentHistoryEntryV2>())
        let auditEntries = try context.fetch(FetchDescriptor<AuditLogEntryV2>())
        let summaries = try context.fetch(FetchDescriptor<MonthlySummaryV2>())
        #expect(transaction.paidOrReceivedAmountMinorUnits == 1000)
        #expect(transaction.status == "paid")
        #expect(account.currentBalanceMinorUnits == -1000)
        #expect(movements.count == 2)
        #expect(movements.map(\.operationID).sorted() == ["operation-1", "operation-2"])
        #expect(paymentHistory.count == 2)
        #expect(paymentHistory.map(\.effectID).sorted() == ["effect-1", "effect-2"])
        #expect(paymentHistory.map(\.amountMinorUnits).sorted() == [400, 600])
        #expect(auditEntries.count == 2)
        #expect(Set(auditEntries.map(\.eventIdentity)) == ["payment::effect-1", "payment::effect-2"])
        #expect(summaries.count == 1)
        #expect(summaries.first?.paidExpensesMinorUnits == 1000)
        #expect(summaries.first?.unpaidExpensesMinorUnits == 0)
    }

    @Test
    func paymentRejectsCurrencyMismatchWithoutChangingBalances() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let account = SpendAccountV2(
            name: "Conta EUR",
            currencyCode: "EUR",
            minorUnitScale: 2,
            initialBalanceMinorUnits: 0
        )
        let period = MonthlyPeriodV2(periodKey: 202612, year: 2026, month: 12)
        context.insert(account)
        context.insert(period)
        try context.save()
        let transaction = try MonthlyTransactionServiceV2(context: context).create(
            occurrenceIdentity: "currency::transaction",
            periodKey: period.periodKey,
            periodID: period.id,
            occurrenceKey: "currency::transaction",
            scheduledDate: Date(),
            description: "Dólares",
            amountMinorUnits: 100,
            currencyCode: "USD",
            kind: "expense",
            accountID: account.id
        )

        #expect(throws: PaymentServiceV2Error.currencyMismatch("USD", "EUR")) {
            try PaymentServiceV2(context: context).recordPayment(
                transactionID: transaction.id,
                accountID: account.id,
                amountMinorUnits: 50,
                operationID: "currency::operation",
                effectID: "currency::effect"
            )
        }
        #expect(account.currentBalanceMinorUnits == 0)
        #expect(transaction.paidOrReceivedAmountMinorUnits == 0)
    }

    @Test
    func reversingPaymentRestoresBalanceAndRemovesItsEffects() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let period = MonthlyPeriodV2(periodKey: 202612, year: 2026, month: 12)
        let account = SpendAccountV2(name: "Main", currencyCode: "EUR", minorUnitScale: 2)
        let transaction = MonthlyTransactionV2(
            occurrenceIdentity: "reverse::transaction",
            periodID: period.id,
            periodKey: period.periodKey,
            occurrenceKey: "reverse::transaction",
            scheduledDate: Date(),
            descriptionText: "Expense",
            scheduledAmountMinorUnits: 1000,
            currencyCode: "EUR",
            kind: "expense"
        )
        context.insert(period)
        context.insert(account)
        context.insert(transaction)
        try context.save()

        try PaymentServiceV2(context: context).recordPayment(
            transactionID: transaction.id,
            accountID: account.id,
            amountMinorUnits: 400,
            operationID: "reverse-operation",
            effectID: "reverse-effect"
        )
        try MonthlyTransactionServiceV2(context: context).reversePayment(effectID: "reverse-effect")

        #expect(account.currentBalanceMinorUnits == 0)
        #expect(transaction.paidOrReceivedAmountMinorUnits == 0)
        #expect(transaction.status == "projected")
        #expect(try context.fetch(FetchDescriptor<AccountMovementV2>()).isEmpty)
        #expect(try context.fetch(FetchDescriptor<PaymentHistoryEntryV2>()).isEmpty)
        #expect(try context.fetch(FetchDescriptor<AuditLogEntryV2>()).isEmpty)
        #expect(try context.fetch(FetchDescriptor<MonthlySummaryV2>()).first?.unpaidExpensesMinorUnits == 1000)
    }
}
