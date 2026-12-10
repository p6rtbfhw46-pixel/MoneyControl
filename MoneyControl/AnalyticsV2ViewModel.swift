import Foundation
import Observation
import SwiftData

struct AnalyticsV2Snapshot: Equatable {
    let currentAccountMinorUnits: Int64
    let savingsMinorUnits: Int64
    let creditDebtMinorUnits: Int64
    let currencyCode: String
    let minorUnitScale: Int

    var currentAccount: Double {
        NSDecimalNumber(decimal: MoneyV2Value(
            minorUnits: currentAccountMinorUnits,
            currencyCode: currencyCode,
            minorUnitScale: minorUnitScale
        ).decimalValue).doubleValue
    }

    var savings: Double {
        NSDecimalNumber(decimal: MoneyV2Value(
            minorUnits: savingsMinorUnits,
            currencyCode: currencyCode,
            minorUnitScale: minorUnitScale
        ).decimalValue).doubleValue
    }

    var creditDebt: Double {
        NSDecimalNumber(decimal: MoneyV2Value(
            minorUnits: creditDebtMinorUnits,
            currencyCode: currencyCode,
            minorUnitScale: minorUnitScale
        ).decimalValue).doubleValue
    }

    var netWorth: Double {
        currentAccount + savings - creditDebt
    }
}

@MainActor
@Observable
final class AnalyticsV2ViewModel {
    private let repositoryContext: DatabaseV2RepositoryContext
    private(set) var snapshot: AnalyticsV2Snapshot?
    private(set) var periodClosingBalances: [Int: Int64] = [:]
    private(set) var savingHistory: [(date: Date, balanceMinorUnits: Int64)] = []
    private(set) var creditHistory: [(date: Date, balanceMinorUnits: Int64)] = []
    private(set) var lastError: Error?
    private(set) var isLoading = false

    init(context: ModelContext) {
        repositoryContext = DatabaseV2RepositoryContext(context: context)
    }

    func reload() {
        isLoading = true
        defer { isLoading = false }

        do {
            let accounts = try repositoryContext.spendAccounts.allAccounts()
            let savings = try repositoryContext.savingAccounts.allAccounts()
            let credits = try repositoryContext.creditAccounts.allAccounts()

            let currencyCode = accounts.first?.currencyCode
                ?? savings.first?.currencyCode
                ?? credits.first?.currencyCode
                ?? AppPreferences.selectedCurrencyCode
            let scale = accounts.first?.minorUnitScale ?? 2

            snapshot = AnalyticsV2Snapshot(
                currentAccountMinorUnits: accounts.reduce(0) { $0 + $1.currentBalanceMinorUnits },
                savingsMinorUnits: savings.reduce(0) { $0 + $1.currentBalanceMinorUnits },
                creditDebtMinorUnits: credits.reduce(0) { $0 + $1.currentBalanceMinorUnits },
                currencyCode: currencyCode.isEmpty ? "EUR" : currencyCode,
                minorUnitScale: scale
            )
            let summaries = try repositoryContext.summaries.allSummaries()
            periodClosingBalances = summaries.reduce(into: [:]) { result, summary in
                result[summary.periodKey] = summary.actualClosingBalanceMinorUnits
                    ?? summary.projectedClosingBalanceMinorUnits
            }
            savingHistory = try history(isCredit: false)
            creditHistory = try history(isCredit: true)
            lastError = nil
        } catch {
            snapshot = nil
            periodClosingBalances = [:]
            savingHistory = []
            creditHistory = []
            lastError = error
        }
    }

    func historicalSavingsBalance(for date: Date) -> Double? {
        historicalValue(history: savingHistory, for: date)
    }

    func historicalCreditDebt(for date: Date) -> Double? {
        historicalValue(history: creditHistory, for: date)
    }

    func netWorth(for date: Date, calendar: Calendar = .current) -> Double? {
        guard let accountBalance = closingBalance(for: date, calendar: calendar),
              let endOfMonth = calendar.dateInterval(of: .month, for: date)?.end,
              let savings = historicalSavingsBalance(for: endOfMonth),
              let creditDebt = historicalCreditDebt(for: endOfMonth)
        else {
            return nil
        }

        return accountBalance + savings - creditDebt
    }

    private func history(isCredit: Bool) throws -> [(date: Date, balanceMinorUnits: Int64)] {
        let accounts = isCredit
            ? try repositoryContext.creditAccounts.allAccounts().map { ($0.id, $0.currentBalanceMinorUnits) }
            : try repositoryContext.savingAccounts.allAccounts().map { ($0.id, $0.currentBalanceMinorUnits) }
        let movements = try accounts.reduce(into: [(Date, Int64)]()) { result, account in
            let accountMovements: [(Date, Int64)] = isCredit
                ? try repositoryContext.creditAccounts.allMovements(accountID: account.0).map { ($0.occurredAt, $0.amountMinorUnits) }
                : try repositoryContext.savingAccounts.allMovements(accountID: account.0).map { ($0.occurredAt, $0.amountMinorUnits) }
            result.append(contentsOf: accountMovements.map { ($0.0, $0.1) })
        }
        let current = accounts.reduce(0) { $0 + $1.1 }
        let movementsByDate = movements.reduce(into: [Date: Int64]()) { result, movement in
            result[movement.0, default: 0] += movement.1
        }
        let totalMovement = movementsByDate.values.reduce(0, +)
        var futureMovement = totalMovement
        var result: [(date: Date, balanceMinorUnits: Int64)] = [
            (.distantPast, current - totalMovement)
        ]

        for date in movementsByDate.keys.sorted() {
            futureMovement -= movementsByDate[date, default: 0]
            result.append((date, current - futureMovement))
        }

        return result
    }

    private func historicalValue(history: [(date: Date, balanceMinorUnits: Int64)], for date: Date) -> Double? {
        guard let snapshot else { return nil }
        guard let point = history.last(where: { $0.date <= date }) else { return nil }
        return NSDecimalNumber(decimal: MoneyV2Value(minorUnits: point.balanceMinorUnits, currencyCode: snapshot.currencyCode, minorUnitScale: snapshot.minorUnitScale).decimalValue).doubleValue
    }

    func closingBalance(for date: Date, calendar: Calendar = .current) -> Double? {
        guard let snapshot,
              let month = calendar.dateComponents([.year, .month], from: date).month,
              let year = calendar.dateComponents([.year, .month], from: date).year,
              let minorUnits = periodClosingBalances[year * 100 + month]
        else {
            return nil
        }

        return NSDecimalNumber(decimal: MoneyV2Value(
            minorUnits: minorUnits,
            currencyCode: snapshot.currencyCode,
            minorUnitScale: snapshot.minorUnitScale
        ).decimalValue).doubleValue
    }

    func categoryExpenses(in months: [Date], calendar: Calendar = .current) -> [CategoryExpensePoint] {
        var totals: [ExpenseCategory: Int64] = [:]
        for month in months {
            let components = calendar.dateComponents([.year, .month], from: month)
            guard let year = components.year, let monthNumber = components.month else { continue }
            guard let transactions = try? repositoryContext.transactions.allTransactions(periodKey: year * 100 + monthNumber) else { continue }
            for transaction in transactions where transaction.kind.lowercased() != "income" && !transaction.isExcluded && !transaction.isCancelled {
                let category: ExpenseCategory
                switch transaction.category?.lowercased() {
                case ExpenseCategory.wants.rawValue: category = .wants
                case ExpenseCategory.savingsAndDebt.rawValue, "savings": category = .savingsAndDebt
                default: category = .needs
                }
                totals[category, default: 0] += transaction.scheduledAmountMinorUnits
            }
        }

        return ExpenseCategory.allCases.map { category in
            let amount = MoneyV2Value(minorUnits: totals[category, default: 0], currencyCode: snapshot?.currencyCode ?? "EUR", minorUnitScale: snapshot?.minorUnitScale ?? 2)
            return CategoryExpensePoint(category: category, amount: NSDecimalNumber(decimal: amount.decimalValue).doubleValue)
        }
    }

    func expenseTypePoints(in months: [Date], calendar: Calendar = .current) -> [ExpenseTypePoint] {
        var totals: [String: (category: ExpenseCategory, minorUnits: Int64)] = [:]
        for month in months {
            let components = calendar.dateComponents([.year, .month], from: month)
            guard let year = components.year, let monthNumber = components.month else { continue }
            guard let transactions = try? repositoryContext.transactions.allTransactions(periodKey: year * 100 + monthNumber) else { continue }
            for transaction in transactions where transaction.kind.lowercased() != "income" && !transaction.isExcluded && !transaction.isCancelled {
                let category: ExpenseCategory = transaction.category?.lowercased() == ExpenseCategory.wants.rawValue ? .wants : transaction.category?.lowercased() == "savings" ? .savingsAndDebt : .needs
                let title = transaction.descriptionText.isEmpty ? AppStrings.text(.expense) : transaction.descriptionText
                let key = "\(category.rawValue)-\(title)"
                let current = totals[key] ?? (category, 0)
                totals[key] = (current.category, current.minorUnits + transaction.scheduledAmountMinorUnits)
            }
        }
        return totals.map { key, value in
            let money = MoneyV2Value(minorUnits: value.minorUnits, currencyCode: snapshot?.currencyCode ?? "EUR", minorUnitScale: snapshot?.minorUnitScale ?? 2)
            let title = key.split(separator: "-", maxSplits: 1).last.map(String.init) ?? AppStrings.text(.expense)
            return ExpenseTypePoint(title: title, category: value.category, amount: NSDecimalNumber(decimal: money.decimalValue).doubleValue)
        }.sorted { $0.amount > $1.amount }
    }

    func expenseDetailLines(
        title: String,
        category: ExpenseCategory,
        months: [Date],
        calendar: Calendar = .current
    ) -> [AnalyticsExpenseDetailLine] {
        var lines: [AnalyticsExpenseDetailLine] = []
        for month in months {
            let components = calendar.dateComponents([.year, .month], from: month)
            guard let year = components.year, let monthNumber = components.month else { continue }
            guard let transactions = try? repositoryContext.transactions.allTransactions(periodKey: year * 100 + monthNumber) else { continue }
            for transaction in transactions where transaction.kind.lowercased() != "income" && !transaction.isExcluded && !transaction.isCancelled {
                let transactionCategory: ExpenseCategory = transaction.category?.lowercased() == ExpenseCategory.wants.rawValue ? .wants : transaction.category?.lowercased() == "savings" ? .savingsAndDebt : .needs
                guard transaction.descriptionText == title, transactionCategory == category else { continue }
                let money = MoneyV2Value(minorUnits: transaction.scheduledAmountMinorUnits, currencyCode: transaction.currencyCode, minorUnitScale: snapshot?.minorUnitScale ?? 2)
                lines.append(AnalyticsExpenseDetailLine(
                    id: transaction.occurrenceIdentity,
                    name: transaction.descriptionText,
                    date: transaction.scheduledDate,
                    amount: NSDecimalNumber(decimal: money.decimalValue).doubleValue,
                    icon: ExpenseTypeIcon.name(for: transaction.descriptionText),
                    tint: category.color
                ))
            }
        }
        return lines.filter { $0.amount > 0 }.sorted {
            if $0.date != $1.date { return $0.date < $1.date }
            return $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }
    }
}
