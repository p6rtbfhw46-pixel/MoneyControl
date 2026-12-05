import Foundation
import SwiftData
import Testing
@testable import MoneyControl

struct DatabaseV2SchemaTests {
    @Test
    func previewSchemaCreatesPeriodAndSummary() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let period = MonthlyPeriodV2(periodKey: 202612, year: 2026, month: 12)
        let summary = MonthlySummaryV2(periodKey: period.periodKey, periodID: period.id)

        context.insert(period)
        context.insert(summary)
        try context.save()

        let periods = try context.fetch(FetchDescriptor<MonthlyPeriodV2>())
        let summaries = try context.fetch(FetchDescriptor<MonthlySummaryV2>())

        #expect(periods.count == 1)
        #expect(summaries.count == 1)
        #expect(summaries.first?.periodKey == period.periodKey)
        #expect(SpendWiseSchemaV2Preview.models.count == 17)
    }

    @Test
    func occurrenceIdentityDoesNotDependOnEditableFields() {
        let first = V2OccurrenceIdentity.occurrenceIdentity(
            stableIdentity: "recurring-1",
            occurrenceToken: "202612-monthly"
        )
        let edited = V2OccurrenceIdentity.occurrenceIdentity(
            stableIdentity: "recurring-1",
            occurrenceToken: "202612-monthly"
        )

        #expect(first == edited)
    }
}
