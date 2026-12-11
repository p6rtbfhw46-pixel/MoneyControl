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
        #expect(try context.fetch(FetchDescriptor<RecurrenceGenerationMarkerV2>(predicate: #Predicate { $0.scopeKey == "test" })).first?.lastCompletedPeriodKey == 202712)
    }

    @Test(arguments: [3, 12, 18, 24])
    func recoversEveryMissingPeriodAfterInactivity(_ inactiveMonths: Int) throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 6))!
        let current = V2PeriodKey(date: now, calendar: calendar)
        let lastCompleted = current.addingMonths(-inactiveMonths)

        context.insert(RecurrenceGenerationMarkerV2(
            scopeKey: "inactive-\(inactiveMonths)",
            lastCompletedPeriodKey: lastCompleted.rawValue,
            now: now
        ))
        context.insert(RecurringTransactionV2(
            stableIdentity: "recurring::inactive-\(inactiveMonths)",
            revisionID: "revision-1",
            startsAt: calendar.date(from: DateComponents(year: 2020, month: 1, day: 1))!,
            frequency: "monthly",
            occurrenceDay: 1,
            descriptionText: "Recuperação",
            amountMinorUnits: 10_000,
            currencyCode: "EUR",
            minorUnitScale: 2,
            kind: "expense",
            now: now
        ))

        let service = RecurrenceGenerationServiceV2(
            context: context,
            calendar: calendar,
            markerScopeKey: "inactive-\(inactiveMonths)"
        )
        try service.ensureCurrentWindow(now: now)

        let transactions = try context.fetch(FetchDescriptor<MonthlyTransactionV2>())
        let expectedFirst = lastCompleted.addingMonths(1).rawValue
        let expectedLast = current.addingMonths(12).rawValue
        let recovered = Set(transactions.map(\.periodKey))
        let expectedPeriods = Set(sequence(first: expectedFirst, next: { value in
            let next = V2PeriodKey(rawValue: value).addingMonths(1).rawValue
            return next <= expectedLast ? next : nil
        }))

        #expect(expectedPeriods.isSubset(of: recovered))
        let scope = "inactive-\(inactiveMonths)"
        let marker = FetchDescriptor<RecurrenceGenerationMarkerV2>(predicate: #Predicate { $0.scopeKey == scope })
        #expect(try context.fetch(marker).first?.lastCompletedPeriodKey == expectedLast)
        let countAfterFirstRun = transactions.count
        try service.ensureCurrentWindow(now: now)
        #expect(try context.fetch(FetchDescriptor<MonthlyTransactionV2>()).count == countAfterFirstRun)
    }

    @Test
    func rescansCurrentWindowWhenMarkerIsAlreadyAheadForNewRecurrence() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 6))!
        let upperBound = V2PeriodKey(date: now, calendar: calendar).addingMonths(12)
        context.insert(RecurrenceGenerationMarkerV2(
            scopeKey: "ahead",
            lastCompletedPeriodKey: upperBound.rawValue,
            now: now
        ))
        context.insert(RecurringTransactionV2(
            stableIdentity: "recurring::ahead",
            revisionID: "revision-1",
            startsAt: now,
            frequency: "monthly",
            occurrenceDay: 6,
            descriptionText: "Nova recorrência",
            amountMinorUnits: 5_000,
            currencyCode: "EUR",
            minorUnitScale: 2,
            kind: "expense",
            now: now
        ))

        let service = RecurrenceGenerationServiceV2(context: context, calendar: calendar, markerScopeKey: "ahead")
        try service.ensureCurrentWindow(now: now)
        #expect(try context.fetch(FetchDescriptor<MonthlyTransactionV2>()).count == 13)
    }
}
