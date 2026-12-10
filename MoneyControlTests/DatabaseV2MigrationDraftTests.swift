import Foundation
import Testing
@testable import MoneyControl

struct DatabaseV2MigrationDraftTests {
    @Test
    func migrationPreservesStableIdentityAndConvertsLegacyMoney() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!

        let snapshot = LegacyTransactionSnapshot(
            id: UUID(uuidString: "AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEEEEEE")!,
            title: "Renda",
            monthStart: calendar.date(from: DateComponents(year: 2028, month: 2, day: 1))!,
            day: 31,
            amount: 12.345,
            kind: "income",
            repeatsEveryMonth: true,
            recurrenceType: "annual",
            recurrenceMonth: 2,
            recurrenceEndMonthStart: nil,
            recurrenceDisabledFromMonthStart: nil,
            accountID: nil,
            expenseCategory: nil,
            budgetMonthStart: calendar.date(from: DateComponents(year: 2028, month: 3, day: 1))
        )

        let service = DatabaseV2MigrationService(
            calendar: calendar,
            currencyCode: "BHD",
            minorUnitScale: 3
        )

        let transaction = service.transactionDraft(from: snapshot, occurrenceToken: "202802")
        let recurring = service.recurringDraft(from: snapshot)

        #expect(transaction.occurrenceIdentity == "legacy:aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee::202802")
        #expect(transaction.periodKey == 202802)
        #expect(transaction.scheduledAmountMinorUnits == 12345)
        #expect(transaction.budgetPeriodKey == 202803)
        #expect(recurring?.stableIdentity == "legacy:aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee")
        #expect(recurring?.revisionID == "legacy:aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee::revision:1")
        #expect(recurring?.frequency == "annual")
        #expect(recurring?.recurrenceMonth == 2)
    }

    @Test
    func migrationClampsInvalidCalendarDaysWithoutChangingIdentity() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!

        let id = UUID(uuidString: "11111111-2222-3333-4444-555555555555")!
        let snapshot = LegacyTransactionSnapshot(
            id: id,
            title: "Despesa",
            monthStart: calendar.date(from: DateComponents(year: 2028, month: 2, day: 1))!,
            day: 31,
            amount: 10,
            kind: "expense",
            repeatsEveryMonth: false,
            recurrenceType: nil,
            recurrenceMonth: 1,
            recurrenceEndMonthStart: nil,
            recurrenceDisabledFromMonthStart: nil,
            accountID: nil,
            expenseCategory: "Casa",
            budgetMonthStart: nil
        )

        let service = DatabaseV2MigrationService(
            calendar: calendar,
            currencyCode: "EUR",
            minorUnitScale: 2
        )
        let draft = service.transactionDraft(from: snapshot, occurrenceToken: "one-off")
        let day = calendar.component(.day, from: draft.scheduledDate)

        #expect(day == 29)
        #expect(draft.occurrenceIdentity == "legacy:11111111-2222-3333-4444-555555555555::one-off")
        #expect(service.recurringDraft(from: snapshot) == nil)
    }
}
