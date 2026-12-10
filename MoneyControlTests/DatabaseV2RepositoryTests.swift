import Foundation
import SwiftData
import Testing
@testable import MoneyControl

@MainActor
struct DatabaseV2RepositoryTests {
    @Test
    func periodQueryAndTransactionQueryAreScopedToPeriod() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let repositories = DatabaseV2RepositoryContext(context: context)

        let period = try repositories.periods.periodOrCreate(
            periodKey: 202612,
            year: 2026,
            month: 12
        )
        let summary = try repositories.summaries.summaryOrCreate(
            periodKey: period.periodKey,
            periodID: period.id
        )

        let transaction = MonthlyTransactionV2(
            occurrenceIdentity: "recurring-1::202612",
            periodID: period.id,
            periodKey: period.periodKey,
            occurrenceKey: "recurring-1::202612",
            scheduledDate: Date(timeIntervalSince1970: 0),
            descriptionText: "Test",
            scheduledAmountMinorUnits: 1250,
            currencyCode: "EUR",
            kind: "expense"
        )
        repositories.transactions.insert(transaction)
        try repositories.save()

        let selected = try repositories.transactions.transactions(periodKey: 202612)
        let otherPeriod = try repositories.transactions.transactions(periodKey: 202701)

        #expect(selected.count == 1)
        #expect(selected.first?.occurrenceIdentity == transaction.occurrenceIdentity)
        #expect(otherPeriod.isEmpty)
        #expect(try repositories.summaries.summary(periodKey: summary.periodKey) != nil)
    }

    @Test
    func legacyDoubleConversionUsesExplicitScale() {
        let value = MoneyV2Value(
            legacyDouble: 12.345,
            currencyCode: "BHD",
            minorUnitScale: 3
        )

        #expect(value.minorUnits == 12345)
        #expect(value.decimalValue == Decimal(string: "12.345"))
    }
}
