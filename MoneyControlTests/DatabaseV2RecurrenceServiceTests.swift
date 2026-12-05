import Foundation
import SwiftData
import Testing
@testable import MoneyControl

@MainActor
struct DatabaseV2RecurrenceServiceTests {
    @Test
    func monthlyRecurrenceMaterializesCurrentMonthAndTwelveFutureMonthsIdempotently() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .gmt
        let startDate = calendar.date(from: DateComponents(year: 2026, month: 12, day: 1)) ?? Date()

        let recurrence = RecurringTransactionV2(
            stableIdentity: "recurring-1",
            revisionID: "revision-1",
            startsAt: startDate,
            frequency: "monthly",
            occurrenceDay: 31,
            descriptionText: "Monthly expense",
            amountMinorUnits: 1000,
            currencyCode: "EUR",
            minorUnitScale: 2,
            kind: "expense"
        )
        context.insert(recurrence)
        try context.save()

        let service = RecurrenceGenerationServiceV2(context: context, calendar: calendar)
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 5)) ?? Date()
        try service.ensureCurrentWindow(now: now)

        let firstRun = try context.fetch(FetchDescriptor<MonthlyTransactionV2>())
        let firstPeriods = try context.fetch(FetchDescriptor<MonthlyPeriodV2>())
        #expect(firstRun.count == 13)
        #expect(firstPeriods.count == 13)
        #expect(firstRun.allSatisfy { $0.paidOrReceivedAmountMinorUnits == 0 })

        try service.ensureCurrentWindow(now: now)

        let secondRun = try context.fetch(FetchDescriptor<MonthlyTransactionV2>())
        #expect(secondRun.count == firstRun.count)
        #expect(Set(secondRun.map(\.occurrenceIdentity)).count == secondRun.count)
    }
}
