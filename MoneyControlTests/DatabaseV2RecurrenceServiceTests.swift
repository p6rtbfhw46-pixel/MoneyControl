import Foundation
import SwiftData
import Testing
@testable import MoneyControl

@MainActor
struct DatabaseV2RecurrenceServiceTests {
    @Test
    func materializesCurrentMonthAndTwelveFollowingMonthsIdempotently() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 6))!

        context.insert(RecurringTransactionV2(
            stableIdentity: "recurring::salary",
            revisionID: "revision-1",
            startsAt: calendar.date(from: DateComponents(year: 2026, month: 12, day: 1))!,
            frequency: "monthly",
            occurrenceDay: 5,
            descriptionText: "Salário",
            amountMinorUnits: 250_000,
            currencyCode: "EUR",
            minorUnitScale: 2,
            kind: "income",
            now: now
        ))

        let service = RecurrenceGenerationServiceV2(context: context, calendar: calendar, markerScopeKey: "test")
        try service.ensureCurrentWindow(now: now)
        let firstCount = try context.fetch(FetchDescriptor<MonthlyTransactionV2>()).count
        let periodCount = try context.fetch(FetchDescriptor<MonthlyPeriodV2>()).count

        try service.ensureCurrentWindow(now: now)
        let secondCount = try context.fetch(FetchDescriptor<MonthlyTransactionV2>()).count

        #expect(firstCount == 13)
        #expect(periodCount == 13)
        #expect(secondCount == firstCount)
        #expect(try context.fetch(FetchDescriptor<RecurrenceGenerationMarkerV2>()).first?.lastCompletedPeriodKey == 202712)
    }
}
