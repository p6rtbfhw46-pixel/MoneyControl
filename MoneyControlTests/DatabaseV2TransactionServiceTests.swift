import Foundation
import SwiftData
import Testing
@testable import MoneyControl

@MainActor
struct DatabaseV2TransactionServiceTests {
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
}
