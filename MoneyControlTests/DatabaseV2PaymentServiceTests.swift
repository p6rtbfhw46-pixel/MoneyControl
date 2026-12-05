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
        #expect(transaction.paidOrReceivedAmountMinorUnits == 1000)
        #expect(transaction.status == "paid")
        #expect(account.currentBalanceMinorUnits == -1000)
        #expect(movements.count == 2)
        #expect(movements.map(\.operationID).sorted() == ["operation-1", "operation-2"])
    }
}
