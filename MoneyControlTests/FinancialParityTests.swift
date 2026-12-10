import Foundation
import SwiftData
import Testing
@testable import MoneyControl

@MainActor
struct FinancialParityTests {
    /// This file also runs unchanged against the source exported from main.
    @Test func monthlyAndAnnualFinancialFingerprint() throws {
        let start = Date.monthStart(month: 1, year: 2026)
        var transactions: [MoneyTransaction] = []
        var payments: [ExpensePayment] = []
        var exclusions: [RecurrenceExclusion] = []
        for i in 0..<90 {
            let month = Calendar.current.date(byAdding: .month, value: i % 12, to: start)!
            let income = i.isMultiple(of: 5)
            let frequency: RecurrenceType? = [nil, .weekly, .monthly, .annual][i % 4]
            let item = MoneyTransaction(title: "Item \(i)", day: i % 31 + 1, monthStart: month,
                amount: Double(i + 10), kind: income ? "income" : "expense",
                expenseCategory: income ? nil : ExpenseCategory.needs.rawValue, recurrenceType: frequency?.rawValue,
                budgetAllocationType: income ? BudgetAllocation.nextMonth.rawValue : nil)
            transactions.append(item)
            if !income {
                payments.append(ExpensePayment(transactionID: item.id, monthStart: month, amountPaid: 3))
                payments.append(ExpensePayment(transactionID: item.id, monthStart: month, amountPaid: 2))
            }
            if i.isMultiple(of: 11) {
                exclusions.append(RecurrenceExclusion(transactionID: item.id, monthStart: month.nextMonthStart))
            }
        }
        let service = MoneyCalculationService(transactions: transactions, payments: payments, exclusions: exclusions)
        for month in MoneyCalculationService.monthsInYear(2026) {
            let summary = service.monthSummary(in: month)
            let balance = service.accountSummary(until: month.date(day: 15))
            let figures = [summary.income, summary.expenses, summary.unpaidExpenses, balance.availableBalance,
                balance.reservedForFutureBudgetsTotal, service.paidExpenseTotal(in: month),
                service.cumulativeBudgetRemaining(through: month)]
            #expect(figures.allSatisfy(\.isFinite))
            print("FINANCIAL-PARITY \(month.monthNumber) \(figures)")
        }
    }
}
