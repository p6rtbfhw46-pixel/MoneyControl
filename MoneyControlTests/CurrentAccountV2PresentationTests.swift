import Foundation
import SwiftData
import Testing
@testable import MoneyControl

struct CurrentAccountV2PresentationTests {
    @Test
    func presentationConvertsMinorUnitsAndKeepsTotalCount() {
        let transaction = MonthlyTransactionV2(
            occurrenceIdentity: "presentation",
            periodID: UUID(),
            periodKey: 202612,
            occurrenceKey: "presentation",
            scheduledDate: Date(timeIntervalSince1970: 1),
            descriptionText: "Renda",
            scheduledAmountMinorUnits: 1_050,
            paidOrReceivedAmountMinorUnits: 500,
            currencyCode: "EUR",
            kind: "income",
            status: "received"
        )
        let snapshot = CurrentAccountV2Snapshot(
            periodKey: 202612,
            transactions: [CurrentAccountV2TransactionSnapshot(transaction: transaction)],
            matchingTransactionCount: 7,
            summary: nil,
            accountBalances: []
        )

        let presentation = CurrentAccountV2DisplayState(snapshot: snapshot, minorUnitScale: 2)

        #expect(presentation.rows.count == 1)
        #expect(presentation.rows[0].amount == Decimal(string: "10.5"))
        #expect(presentation.rows[0].paidAmount == Decimal(string: "5"))
        #expect(presentation.matchingRowCount == 7)
        #expect(presentation.rows[0].isIncome)
        #expect(presentation.rows[0].isPaidOrReceived)
        #expect(!presentation.rows[0].isPending)
        #expect(presentation.rows[0].displayAmount == Decimal(string: "10.5"))
    }

    @Test
    func presentationMarksPendingExpensesAndUsesSignedDisplayAmount() {
        let transaction = MonthlyTransactionV2(
            occurrenceIdentity: "pending-expense",
            periodID: UUID(),
            periodKey: 202612,
            occurrenceKey: "pending-expense",
            scheduledDate: Date(timeIntervalSince1970: 2),
            descriptionText: "Casa",
            scheduledAmountMinorUnits: 2_500,
            paidOrReceivedAmountMinorUnits: 0,
            currencyCode: "EUR",
            kind: "expense",
            status: "projected"
        )
        let snapshot = CurrentAccountV2Snapshot(
            periodKey: 202612,
            transactions: [CurrentAccountV2TransactionSnapshot(transaction: transaction)],
            matchingTransactionCount: 1,
            summary: nil,
            accountBalances: []
        )

        let row = CurrentAccountV2DisplayState(snapshot: snapshot, minorUnitScale: 2).rows[0]

        #expect(!row.isIncome)
        #expect(!row.isPaidOrReceived)
        #expect(row.isPending)
        #expect(row.displayAmount == Decimal(string: "-25"))
    }

    @Test
    func calendarPresentationUsesMaterializedOccurrenceDateAndStableOrdering() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let date = calendar.date(from: DateComponents(year: 2026, month: 12, day: 14))!

        let income = CurrentAccountV2DisplayRow(
            id: UUID(uuidString: "AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEEEEEE")!,
            date: date,
            title: "Salário",
            amount: 100,
            paidAmount: 100,
            kind: "income",
            status: "received",
            category: nil,
            isExcluded: false,
            isCancelled: false
        )
        let expense = CurrentAccountV2DisplayRow(
            id: UUID(uuidString: "11111111-2222-3333-4444-555555555555")!,
            date: date,
            title: "Casa",
            amount: 25,
            paidAmount: 0,
            kind: "expense",
            status: "projected",
            category: "Casa",
            isExcluded: false,
            isCancelled: false
        )

        let rows = CurrentAccountV2CalendarData.rowsByDay(rows: [expense, income], calendar: calendar)

        #expect(rows[14]?.map(\.title) == ["Salário", "Casa"])
        #expect(rows[14]?.first?.day == 14)
        #expect(rows[14]?.last?.displayAmount == Decimal(string: "-25"))
    }
}
