import Foundation
import SwiftData
import Testing
@testable import MoneyControl

@MainActor
struct DatabaseV2RecurrenceServiceTests {
    @Test
    func reopeningMaterializesOnlyMissingOccurrencesAndSettlesOnce() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let calendar = Calendar.current
        let now = try #require(calendar.date(from: DateComponents(year: 2026, month: 8, day: 16)))
        let start = now.monthStart
        let account = SpendAccountV2(name: "Main", currencyCode: "EUR", minorUnitScale: 2)
        context.insert(account)
        for index in 0..<205 {
            context.insert(RecurringTransactionV2(stableIdentity: "bill-\(index)", revisionID: "1",
                startsAt: start, endsAt: now, frequency: "monthly", occurrenceDay: 4, descriptionText: "Bill \(index)",
                amountMinorUnits: 100, currencyCode: "EUR", minorUnitScale: 2, kind: "expense", accountID: account.id))
        }
        try context.save()
        let generator = RecurrenceGenerationServiceV2(context: context)
        #expect(try generator.refreshAfterInactivity(now: now))
        #expect(try context.fetchCount(FetchDescriptor<MonthlyTransactionV2>()) == 205)
        #expect(try !generator.refreshAfterInactivity(now: now))
        let moved = try #require(context.fetch(FetchDescriptor<MonthlyTransactionV2>()).first)
        try MonthlyTransactionServiceV2(context: context).update(transactionID: moved.id,
            description: "Moved", amountMinorUnits: 100, kind: "expense", category: nil,
            scheduledDate: start.nextMonthStart, accountID: account.id)
        context.insert(RecurringTransactionV2(stableIdentity: "salary", revisionID: "1", startsAt: start,
            endsAt: now, frequency: "monthly", occurrenceDay: 1, descriptionText: "Salary",
            amountMinorUnits: 100000, currencyCode: "EUR", minorUnitScale: 2, kind: "income", accountID: account.id))
        try context.save()
        #expect(try generator.refreshAfterInactivity(now: now))
        #expect(try !generator.refreshAfterInactivity(now: now))
        let reopened = ModelContext(container)
        #expect(try reopened.fetchCount(FetchDescriptor<MonthlyTransactionV2>()) == 206)
        #expect(try reopened.fetchCount(FetchDescriptor<AccountMovementV2>()) == 1)
        #expect(try reopened.fetch(FetchDescriptor<SpendAccountV2>()).first?.currentBalanceMinorUnits == 100000)
        let september = try MonthlyTransactionV2Repository(context: reopened).allTransactions(periodKey: 202609)
        #expect(september.count == 1)
        #expect(september.first?.id == moved.id)
    }

    @Test
    func failedAutomaticPostingRollsBackGenerationAndItsMarker() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let now = Date()
        let account = SpendAccountV2(name: "Main", currencyCode: "EUR", minorUnitScale: 2)
        context.insert(account)
        context.insert(RecurringTransactionV2(stableIdentity: "broken", revisionID: "1", startsAt: now.monthStart,
            frequency: "monthly", occurrenceDay: 1, descriptionText: "Bad link", amountMinorUnits: 100,
            currencyCode: "EUR", minorUnitScale: 2, kind: "expense", linkedSavingID: UUID(),
            autoMarkPaidOnDay: true, accountID: account.id, isAutomatic: true))
        try context.save()
        #expect(throws: AssetMovementServiceV2Error.self) {
            _ = try RecurrenceGenerationServiceV2(context: context).refreshAfterInactivity(now: now)
        }
        #expect(!context.hasChanges)
        let reopened = ModelContext(container)
        #expect(try reopened.fetchCount(FetchDescriptor<MonthlyTransactionV2>()) == 0)
        #expect(try reopened.fetchCount(FetchDescriptor<MonthlySummaryV2>()) == 0)
        #expect(try reopened.fetchCount(FetchDescriptor<RecurrenceGenerationMarkerV2>()) == 0)
        #expect(try reopened.fetchCount(FetchDescriptor<AccountMovementV2>()) == 0)
        #expect(try reopened.fetch(FetchDescriptor<SpendAccountV2>()).first?.currentBalanceMinorUnits == 0)
    }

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
