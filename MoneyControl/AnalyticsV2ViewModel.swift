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
    private let context: ModelContext
    private var categoryTotals: [Int: [ExpenseCategory: Int64]] = [:]
    private let repositoryContext: DatabaseV2RepositoryContext
    private(set) var snapshot: AnalyticsV2Snapshot?
    private(set) var periodClosingBalances: [Int: Int64] = [:]
    private(set) var savingHistory: [(date: Date, balanceMinorUnits: Int64)] = []
    private(set) var creditHistory: [(date: Date, balanceMinorUnits: Int64)] = []
    private(set) var lastError: Error?
    private(set) var isLoading = false
    private(set) var revision = 0

    init(context: ModelContext) {
        self.context = context
        repositoryContext = DatabaseV2RepositoryContext(context: context)
    }

    func reload() {
        isLoading = true
        defer {
            isLoading = false
            revision += 1
        }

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
            categoryTotals = Dictionary(uniqueKeysWithValues: summaries.map { summary in
                (summary.periodKey, [.wants: summary.wantsMinorUnits,
                                     .savingsAndDebt: summary.savingsAndDebtMinorUnits,
                                     .needs: summary.projectedExpensesMinorUnits - summary.wantsMinorUnits - summary.savingsAndDebtMinorUnits])
            })
            let savingIDs = Set(savings.map(\.id))
            let creditIDs = Set(credits.map(\.id))
            let savingMovements = try context.fetch(FetchDescriptor<SavingMovementV2>())
            let creditMovements = try context.fetch(FetchDescriptor<CreditMovementV2>())
            savingHistory = history(current: savings.reduce(0) { $0 + $1.currentBalanceMinorUnits },
                                    movements: savingMovements.filter { savingIDs.contains($0.savingAccountID) }.map { ($0.occurredAt, $0.amountMinorUnits) })
            creditHistory = history(current: credits.reduce(0) { $0 + $1.currentBalanceMinorUnits },
                                    movements: creditMovements.filter { creditIDs.contains($0.creditAccountID) }.map { ($0.occurredAt, $0.amountMinorUnits) })
            lastError = nil
        } catch {
            snapshot = nil
            categoryTotals = [:]
            periodClosingBalances = [:]
            savingHistory = []
            creditHistory = []
            lastError = error
        }
    }

    struct DailyCashChange {
        var amount: Decimal = 0
        var markerAmount: Decimal = 0
        var markerTitle: String?
        var markerIsIncome = false

        mutating func record(_ change: Decimal, title: String?) {
            amount += change
            considerMarker(change, title: title)
        }

        mutating func considerMarker(_ change: Decimal, title: String?) {
            let magnitude = abs(change)
            if let title, !title.isEmpty, magnitude >= 100, magnitude > markerAmount {
                markerAmount = magnitude
                markerTitle = title
                markerIsIncome = change > 0
            }
        }
    }

    func dailyCashChanges(from start: Date, through end: Date, today: Date,
                          calendar: Calendar = .current) throws -> [Date: DailyCashChange] {
        let start = calendar.startOfDay(for: start)
        guard let tomorrow = calendar.dateInterval(of: .day, for: today)?.end,
              let endExclusive = calendar.dateInterval(of: .day, for: end)?.end else { return [:] }
        var changes: [Date: DailyCashChange] = [:]
        let accounts = try repositoryContext.spendAccounts.allAccounts()
        let scaleByAccount = Dictionary(uniqueKeysWithValues: accounts.map { ($0.id, $0.minorUnitScale) })
        for account in accounts {
            let id = account.id
            let cutoff = min(tomorrow, endExclusive)
            let movements = try context.fetch(FetchDescriptor<AccountMovementV2>(
                predicate: #Predicate { $0.accountID == id && $0.occurredAt >= start && $0.occurredAt < cutoff },
                sortBy: [SortDescriptor(\.occurredAt), SortDescriptor(\.effectID)]))
            for movement in movements {
                let value = MoneyV2Value(minorUnits: movement.amountMinorUnits, currencyCode: movement.currencyCode,
                                         minorUnitScale: account.minorUnitScale).decimalValue
                changes[calendar.startOfDay(for: movement.occurredAt), default: DailyCashChange()]
                    .record(value, title: movement.transactionID == nil ? nil : movement.note)
            }
        }
        let rows = try context.fetch(FetchDescriptor<MonthlyTransactionV2>(
            predicate: #Predicate { $0.scheduledDate >= start && $0.scheduledDate < endExclusive && !$0.isCancelled && !$0.isExcluded },
            sortBy: [SortDescriptor(\.scheduledDate), SortDescriptor(\.id)]))
        for row in rows {
            let day = calendar.startOfDay(for: row.scheduledDate)
            let isFuture = day >= tomorrow
            let units = isFuture ? row.scheduledAmountMinorUnits - row.paidOrReceivedAmountMinorUnits : row.paidOrReceivedAmountMinorUnits
            guard units > 0 else { continue }
            let scale = row.accountID.flatMap { scaleByAccount[$0] } ?? snapshot?.minorUnitScale ?? 2
            let value = MoneyV2Value(minorUnits: units, currencyCode: row.currencyCode, minorUnitScale: scale).decimalValue
            let signed = row.kind == "income" ? value : -value
            if isFuture {
                changes[day, default: DailyCashChange()].record(signed, title: row.expenseName ?? row.descriptionText)
            } else {
                // Historical balances follow posting dates. The original calendar markers follow scheduled dates.
                changes[day, default: DailyCashChange()].considerMarker(signed, title: row.expenseName ?? row.descriptionText)
            }
        }
        return changes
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

    private func history(current: Int64, movements: [(Date, Int64)]) -> [(date: Date, balanceMinorUnits: Int64)] {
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
            let key = V2PeriodKey(date: month, calendar: calendar).rawValue
            for (category, amount) in categoryTotals[key] ?? [:] {
                totals[category, default: 0] += amount
            }
        }

        return ExpenseCategory.allCases.map { category in
            let amount = MoneyV2Value(minorUnits: totals[category, default: 0], currencyCode: snapshot?.currencyCode ?? "EUR", minorUnitScale: snapshot?.minorUnitScale ?? 2)
            return CategoryExpensePoint(category: category, amount: NSDecimalNumber(decimal: amount.decimalValue).doubleValue)
        }
    }

    private func expenseCategory(_ stored: String?) -> ExpenseCategory {
        switch stored?.lowercased() {
        case "wants": .wants
        case "savings", "savingsanddebt": .savingsAndDebt
        default: .needs
        }
    }

    func expenseTypePoints(in months: [Date], calendar: Calendar = .current) -> [ExpenseTypePoint] {
        var totals: [String: (category: ExpenseCategory, minorUnits: Int64)] = [:]
        for month in months {
            let components = calendar.dateComponents([.year, .month], from: month)
            guard let year = components.year, let monthNumber = components.month else { continue }
            guard let transactions = try? repositoryContext.transactions.allTransactions(periodKey: year * 100 + monthNumber) else { continue }
            for transaction in transactions where transaction.kind.lowercased() != "income" && !transaction.isExcluded && !transaction.isCancelled {
                let category: ExpenseCategory = expenseCategory(transaction.category)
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
                let transactionCategory: ExpenseCategory = expenseCategory(transaction.category)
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
