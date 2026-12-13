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
    func reminderQueryKeepsPartialExpensesAndReadsBeyondTheFirstPage() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let repository = MonthlyTransactionV2Repository(context: context)
        let start = Date().monthStart
        let periodID = UUID()
        for index in 0..<150 {
            let row = MonthlyTransactionV2(occurrenceIdentity: "notice-\(index)", periodID: periodID, periodKey: 202612,
                occurrenceKey: "notice-\(index)", scheduledDate: start.addingTimeInterval(Double(index)),
                descriptionText: "Despesa", scheduledAmountMinorUnits: 100, currencyCode: "EUR", kind: "expense")
            switch index {
            case 0: row.isExcluded = true
            case 1: row.isCancelled = true
            case 2: row.paidOrReceivedAmountMinorUnits = 100
            case 3: row.kind = "income"
            case 4: row.paidOrReceivedAmountMinorUnits = 50
            case 5: row.wholeMonthExpense = true
            default: break
            }
            repository.insert(row)
        }
        try context.save()
        let end = start.addingTimeInterval(149)
        let rows = try repository.datedUnpaidExpenses(from: start, before: end)
        #expect(rows.count == 144)
        #expect(rows.first?.occurrenceKey == "notice-4")
        #expect(rows.last?.occurrenceKey == "notice-148")
        let reminders = try repository.datedUnpaidExpenses(from: start, before: end, limit: 60)
        #expect(reminders.map(\.id) == Array(rows.prefix(60)).map(\.id))
    }

    @Test
    func reminderUsesLocalNineAndCatchesUpOnTheEveOfPayment() throws {
        let calendar = Calendar.current
        let date = try #require(calendar.date(from: DateComponents(year: 2027, month: 3, day: 10)))
        let row = MonthlyTransactionV2(occurrenceIdentity: "bill", periodID: UUID(), periodKey: 202703,
            occurrenceKey: "bill", scheduledDate: date, descriptionText: "Contract",
            scheduledAmountMinorUnits: 1200, currencyCode: "EUR", kind: "expense", expenseName: "Phone")
        let eve = try #require(calendar.date(byAdding: .day, value: -1, to: date))
        let nine = try #require(calendar.date(bySettingHour: 9, minute: 0, second: 0, of: eve))
        let early = try #require(ExpensePaymentReminder(transaction: row, now: eve, calendar: calendar))
        #expect(early.fireDate == nine)
        #expect(early.body == String(format: AppStrings.text(.expenseDueTomorrowBodyWithType), "Contract", 10, "Phone"))
        let noon = try #require(calendar.date(bySettingHour: 12, minute: 0, second: 0, of: eve))
        let late = try #require(ExpensePaymentReminder(transaction: row, now: noon, calendar: calendar))
        #expect(late.fireDate == noon.addingTimeInterval(60))
        #expect(ExpensePaymentReminder(transaction: row, now: date, calendar: calendar) == nil)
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
