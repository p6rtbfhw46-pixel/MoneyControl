import Foundation
import SwiftData
import Testing
@testable import MoneyControl

@MainActor
struct DatabaseV2RecurringTransactionServiceTests {
    @Test
    func createRecurringDefinitionPersistsAndGeneratesWindow() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 6))!
        let service = RecurringTransactionServiceV2(context: context, calendar: calendar)

        let recurring = try service.create(
            startsAt: calendar.date(from: DateComponents(year: 2026, month: 12, day: 5))!,
            endsAt: nil,
            frequency: "monthly",
            occurrenceDay: 5,
            occurrenceWeekday: nil,
            description: "Renda",
            amountMinorUnits: 120_000,
            currencyCode: "EUR",
            kind: "expense",
            category: "needs",
            accountID: nil,
            budgetPeriodRule: nil
        )

        #expect(recurring.status == "active")
        #expect(try context.fetch(FetchDescriptor<RecurringTransactionV2>()).count == 1)
        #expect(try context.fetch(FetchDescriptor<MonthlyTransactionV2>()).count == 13)
    }

    @Test
    func deactivateRemovesOnlyFutureUnmodifiedProjectedOccurrences() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let service = RecurringTransactionServiceV2(context: context, calendar: calendar)

        let recurring = try service.create(
            startsAt: calendar.date(from: DateComponents(year: 2026, month: 12, day: 1))!,
            endsAt: nil,
            frequency: "monthly",
            occurrenceDay: 1,
            occurrenceWeekday: nil,
            description: "Renda",
            amountMinorUnits: 120_000,
            currencyCode: "EUR",
            kind: "expense",
            category: "needs",
            accountID: nil,
            budgetPeriodRule: nil
        )

        try service.deactivate(id: recurring.id)

        let remaining = try context.fetch(FetchDescriptor<MonthlyTransactionV2>())
        #expect(remaining.allSatisfy { $0.scheduledDate <= Date() })
        #expect(try context.fetch(FetchDescriptor<RecurringTransactionV2>()).first?.status == "inactive")
    }

    @Test
    func updateRegeneratesFutureOccurrencesWithNewDefinition() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let service = RecurringTransactionServiceV2(context: context, calendar: calendar)

        let recurring = try service.create(
            startsAt: calendar.date(from: DateComponents(year: 2026, month: 12, day: 1))!,
            endsAt: nil,
            frequency: "monthly",
            occurrenceDay: 1,
            occurrenceWeekday: nil,
            description: "Renda antiga",
            amountMinorUnits: 100_000,
            currencyCode: "EUR",
            kind: "expense",
            category: "needs",
            accountID: nil,
            budgetPeriodRule: nil
        )

        try service.update(
            id: recurring.id,
            description: "Renda atualizada",
            amountMinorUnits: 125_000,
            frequency: "monthly",
            occurrenceDay: 15,
            occurrenceWeekday: nil,
            endsAt: nil,
            kind: "expense",
            category: "needs"
        )

        let future = try context.fetch(FetchDescriptor<MonthlyTransactionV2>())
            .filter { $0.scheduledDate > Date() }
        #expect(!future.isEmpty)
        #expect(future.allSatisfy { calendar.component(.day, from: $0.scheduledDate) == 15 })
        #expect(future.allSatisfy { $0.scheduledAmountMinorUnits == 125_000 })
        #expect(future.allSatisfy { $0.descriptionText == "Renda atualizada" })
    }

    @Test
    func recurringServiceRejectsInvalidScheduleValues() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let service = RecurringTransactionServiceV2(context: context)
        let start = Date(timeIntervalSince1970: 1_700_000_000)

        #expect(throws: RecurringTransactionServiceV2Error.invalidFrequency) {
            try service.create(
                startsAt: start,
                endsAt: nil,
                frequency: "daily",
                occurrenceDay: 1,
                occurrenceWeekday: nil,
                description: "Inválida",
                amountMinorUnits: 100,
                currencyCode: "EUR",
                kind: "expense",
                category: nil,
                accountID: nil,
                budgetPeriodRule: nil
            )
        }
        #expect(throws: RecurringTransactionServiceV2Error.invalidOccurrenceWeekday) {
            try service.create(
                startsAt: start,
                endsAt: nil,
                frequency: "weekly",
                occurrenceDay: nil,
                occurrenceWeekday: 8,
                description: "Inválida",
                amountMinorUnits: 100,
                currencyCode: "EUR",
                kind: "expense",
                category: nil,
                accountID: nil,
                budgetPeriodRule: nil
            )
        }
        #expect(throws: RecurringTransactionServiceV2Error.invalidEndDate) {
            try service.create(
                startsAt: start,
                endsAt: start.addingTimeInterval(-1),
                frequency: "monthly",
                occurrenceDay: 1,
                occurrenceWeekday: nil,
                description: "Inválida",
                amountMinorUnits: 100,
                currencyCode: "EUR",
                kind: "expense",
                category: nil,
                accountID: nil,
                budgetPeriodRule: nil
            )
        }
    }
}
