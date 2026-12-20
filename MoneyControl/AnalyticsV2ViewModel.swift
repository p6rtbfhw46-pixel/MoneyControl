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
    private(set) var transactionYears: [Int] = []
    @ObservationIgnored private var typeCache: (periods: [Int], points: [ExpenseTypePoint])?
    private var creditSpending: [Int: [ExpenseType: Int64]] = [:]
    private var coveredRepayments: [UUID: Int64] = [:]
    private var creditNames: [UUID: String] = [:]
    private var advanceEffects: Set<String> = []
    private var categoryTotals: [Int: [ExpenseCategory: Int64]] = [:]
    private let repositoryContext: DatabaseV2RepositoryContext
    private(set) var snapshot: AnalyticsV2Snapshot?
    private(set) var balancesByCurrency: [AnalyticsV2Snapshot] = []
    var currencyScope: String? { balancesByCurrency.count > 1 ? snapshot?.currencyCode : nil }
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

    // Seek directly to the first valid movement after each year, skipping empty periods.
    private func recordedYears() throws -> [Int] {
        var years: [Int] = []
        var lowerBound = 101
        while true {
            let minimum = lowerBound
            var query = FetchDescriptor<MonthlyTransactionV2>(
                predicate: #Predicate { $0.periodKey >= minimum && !$0.isExcluded && !$0.isCancelled },
                sortBy: [SortDescriptor(\.periodKey)])
            query.fetchLimit = 1
            query.propertiesToFetch = [\.periodKey]
            guard let key = try context.fetch(query).first?.periodKey else { break }
            let year = key / 100
            years.append(year)
            lowerBound = (year + 1) * 100 + 1
        }
        return years
    }

    func reload() {
        typeCache = nil
        isLoading = true
        defer {
            isLoading = false
            revision += 1
        }

        do {
            let banks = try repositoryContext.spendAccounts.allAccounts()
            let activeSavings = try repositoryContext.savingAccounts.allAccounts().filter { $0.status == "active" }
            let allCredits = try repositoryContext.creditAccounts.allAccounts()
            let codes = Set(banks.map(\.currencyCode) + activeSavings.map(\.currencyCode) + allCredits.map(\.currencyCode))
            let preferred = AppPreferences.selectedCurrencyCode
            let currencyCode = codes.contains(preferred) ? preferred :
                (banks.first(where: \.isPrimary)?.currencyCode ?? codes.sorted().first ?? preferred)
            let savings = activeSavings.filter { $0.currencyCode == currencyCode }
            let credits = allCredits.filter { $0.currencyCode == currencyCode }
            // Never combine nominal values across currencies. Most stores have one group.
            balancesByCurrency = (codes.isEmpty ? [currencyCode] : codes.sorted()).map { code in
                let accounts = banks.filter { $0.currencyCode == code }
                let scale = accounts.first?.minorUnitScale ?? 2
                func units(_ amount: Int64, _ fromScale: Int = 2) -> Int64 {
                    if scale == fromScale { return amount }
                    let money = MoneyV2Value(minorUnits: amount, currencyCode: code, minorUnitScale: fromScale)
                    return MoneyV2Value(decimalValue: money.decimalValue, currencyCode: code, minorUnitScale: scale).minorUnits
                }
                return AnalyticsV2Snapshot(
                    currentAccountMinorUnits: accounts.reduce(0) { $0 + units($1.currentBalanceMinorUnits, $1.minorUnitScale) },
                    savingsMinorUnits: activeSavings.filter { $0.currencyCode == code }.reduce(0) { $0 + units($1.currentBalanceMinorUnits) },
                    creditDebtMinorUnits: allCredits.filter { $0.currencyCode == code }.reduce(0) { $0 + units($1.currentBalanceMinorUnits) },
                    currencyCode: code, minorUnitScale: scale)
            }
            snapshot = balancesByCurrency.first { $0.currencyCode == currencyCode }
            transactionYears = try recordedYears()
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
            if let currencyScope {
                // Stored monthly summaries have no currency dimension.
                try scopeMonthlyTotals(to: currencyScope, banks: banks)
            }
            let savingIDs = Set(savings.map(\.id))
            creditNames = Dictionary(uniqueKeysWithValues: credits.map { ($0.id, $0.name) })
            let calendar = Calendar.current
            var savedByDay: [Date: Int64] = [:]
            var deposits = FetchDescriptor<SavingMovementV2>()
            deposits.propertiesToFetch = [\.savingAccountID, \.occurredAt, \.amountMinorUnits]
            try context.enumerate(deposits, batchSize: 200) { movement in
                guard savingIDs.contains(movement.savingAccountID) else { return }
                savedByDay[calendar.startOfDay(for: movement.occurredAt), default: 0] += movement.amountMinorUnits
            }
            savingHistory = history(current: savings.reduce(0) { $0 + $1.currentBalanceMinorUnits }, movementsByDate: savedByDay)
            let debtByDay = try indexCreditSpending(calendar: calendar)
            creditHistory = history(current: credits.reduce(0) { $0 + $1.currentBalanceMinorUnits }, movementsByDate: debtByDay)
            transactionYears = Set(transactionYears).union(creditSpending.keys.map { $0 / 100 }).sorted()
            lastError = nil
        } catch {
            snapshot = nil
            balancesByCurrency = []
            transactionYears = []
            creditSpending = [:]
            coveredRepayments = [:]
            creditNames = [:]
            advanceEffects = []
            categoryTotals = [:]
            periodClosingBalances = [:]
            savingHistory = []
            creditHistory = []
            lastError = error
        }
    }

    private func scopeMonthlyTotals(to code: String, banks: [SpendAccountV2]) throws {
        var running = banks.filter { $0.currencyCode == code }.reduce(Int64.zero) { $0 + $1.initialBalanceMinorUnits }
        var changes: [Int: Int64] = [:]
        var query = FetchDescriptor<AccountMovementV2>(predicate: #Predicate { $0.currencyCode == code })
        query.propertiesToFetch = [\.occurredAt, \.amountMinorUnits]
        try context.enumerate(query, batchSize: 200) { row in
            changes[V2PeriodKey(date: row.occurredAt, calendar: .current).rawValue, default: 0] += row.amountMinorUnits
        }
        for key in Set(periodClosingBalances.keys).union(changes.keys).sorted() {
            running += changes[key, default: 0]
            periodClosingBalances[key] = running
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
        for account in accounts where currencyScope == nil || account.currencyCode == currencyScope {
            let id = account.id
            let cutoff = min(tomorrow, endExclusive)
            let movements = try context.fetch(FetchDescriptor<AccountMovementV2>(
                predicate: #Predicate { $0.accountID == id && $0.occurredAt >= start && $0.occurredAt < cutoff },
                sortBy: [SortDescriptor(\.occurredAt), SortDescriptor(\.effectID)]))
            for offset in stride(from: 0, to: movements.count, by: 200) {
                let batch = movements.dropFirst(offset).prefix(200)
                let ids = batch.compactMap(\.transactionID)
                var names: [UUID: String] = [:]
                if !ids.isEmpty {
                    var query = FetchDescriptor<MonthlyTransactionV2>(predicate: #Predicate { ids.contains($0.id) })
                    query.propertiesToFetch = [\.id, \.expenseName, \.descriptionText]
                    for row in try context.fetch(query) { names[row.id] = row.expenseName ?? row.descriptionText }
                }
                for movement in batch {
                    let value = MoneyV2Value(minorUnits: movement.amountMinorUnits, currencyCode: movement.currencyCode,
                                             minorUnitScale: account.minorUnitScale).decimalValue
                    let title = movement.transactionID.flatMap { names[$0] } ?? movement.note
                    changes[calendar.startOfDay(for: movement.occurredAt), default: DailyCashChange()].record(value, title: title)
                }
            }
        }
        for (day, row) in try forecastRows(today: today, endExclusive: endExclusive, calendar: calendar) where day >= start {
            let units = row.scheduledAmountMinorUnits - row.paidOrReceivedAmountMinorUnits
            let scale = row.accountID.flatMap { scaleByAccount[$0] } ?? snapshot?.minorUnitScale ?? 2
            let value = MoneyV2Value(minorUnits: units, currencyCode: row.currencyCode, minorUnitScale: scale).decimalValue
            changes[day, default: DailyCashChange()].record(row.kind == "income" ? value : -value,
                                                           title: row.expenseName ?? row.descriptionText)
        }
        return changes
    }

    private func forecastRows(today: Date, endExclusive: Date, calendar: Calendar) throws -> [(Date, MonthlyTransactionV2)] {
        guard let start = calendar.dateInterval(of: .month, for: today)?.start,
              let tomorrow = calendar.dateInterval(of: .day, for: today)?.end else { return [] }
        let rows = try context.fetch(FetchDescriptor<MonthlyTransactionV2>(predicate: #Predicate {
            $0.scheduledDate >= start && $0.scheduledDate < endExclusive && !$0.isCancelled && !$0.isExcluded
                && $0.scheduledAmountMinorUnits > $0.paidOrReceivedAmountMinorUnits
        }, sortBy: [SortDescriptor(\.scheduledDate), SortDescriptor(\.id)]))
        return rows.compactMap { row -> (Date, MonthlyTransactionV2)? in
            if let currencyScope, row.currencyCode != currencyScope { return nil }
            var day = calendar.startOfDay(for: row.scheduledDate)
            if day < tomorrow || row.wholeMonthExpense == true {
                guard let next = calendar.dateInterval(of: .month, for: day)?.end,
                      let close = calendar.date(byAdding: .day, value: -1, to: next) else { return nil }
                day = max(close, tomorrow)
            }
            return day < endExclusive ? (day, row) : nil
        }.sorted { $0.0 < $1.0 }
    }

    func dailyAssetBalances(savings: Bool, from start: Date, through end: Date, today: Date,
                            calendar: Calendar = .current) throws -> [Date: Double] {
        guard let snapshot, let endExclusive = calendar.dateInterval(of: .day, for: end)?.end else { return [:] }
        let history = savings ? savingHistory : creditHistory
        let today = calendar.startOfDay(for: today)
        var debts = Dictionary(uniqueKeysWithValues: try repositoryContext.creditAccounts.allAccounts().map { ($0.id, $0.currentBalanceMinorUnits) })
        let savingIDs = Set(try repositoryContext.savingAccounts.allAccounts().filter { $0.status == "active" && $0.currencyCode == snapshot.currencyCode }.map(\.id))
        var changes: [Date: Int64] = [:]
        for (day, row) in try forecastRows(today: today, endExclusive: endExclusive, calendar: calendar) where row.kind == "expense" {
            let units = row.scheduledAmountMinorUnits - row.paidOrReceivedAmountMinorUnits
            if savings, let id = row.linkedSavingID, savingIDs.contains(id) {
                changes[day, default: 0] += units
            } else if !savings, let id = row.linkedCreditID, let debt = debts[id] {
                let payment = min(max(debt, 0), units)
                debts[id] = debt - payment
                changes[day, default: 0] -= payment
            }
        }
        var result: [Date: Double] = [:]
        var balance = savings ? snapshot.savingsMinorUnits : snapshot.creditDebtMinorUnits
        var day = min(calendar.startOfDay(for: start), today)
        var index = 0
        while day < endExclusive, let next = calendar.date(byAdding: .day, value: 1, to: day) {
            if day < today {
                while index + 1 < history.count && history[index + 1].date < next { index += 1 }
                if !history.isEmpty { result[day] = amount(history[index].balanceMinorUnits) }
            } else {
                balance += changes[day] ?? 0
                result[day] = amount(balance)
            }
            day = next
        }
        return result
    }

    func netWorth(for date: Date, calendar: Calendar = .current) -> Double? {
        guard let accountBalance = closingBalance(for: date, calendar: calendar),
              let endOfMonth = calendar.dateInterval(of: .month, for: date)?.end,
              let savings = historicalValue(history: savingHistory, before: endOfMonth),
              let creditDebt = historicalValue(history: creditHistory, before: endOfMonth)
        else {
            return nil
        }

        return accountBalance + savings - creditDebt
    }

    private func history(current: Int64, movementsByDate: [Date: Int64]) -> [(date: Date, balanceMinorUnits: Int64)] {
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

    private func historicalValue(history: [(date: Date, balanceMinorUnits: Int64)], before date: Date) -> Double? {
        guard let snapshot else { return nil }
        guard let point = history.last(where: { $0.date < date }) else { return nil }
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
            if let code = currencyScope {
                let query = FetchDescriptor<MonthlyTransactionV2>(predicate: #Predicate {
                    $0.periodKey == key && $0.currencyCode == code && $0.kind == "expense" && !$0.isCancelled && !$0.isExcluded
                })
                for row in (try? context.fetch(query)) ?? [] {
                    totals[expenseCategory(row.category), default: 0] += row.scheduledAmountMinorUnits
                }
                continue
            }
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

    private struct ExpenseType: Hashable {
        let category: ExpenseCategory
        let title: String
    }

    private func purchaseType(_ movement: CreditMovementV2) -> ExpenseType? {
        guard creditNames[movement.creditAccountID] != nil,
              movement.amountMinorUnits > 0,
              ["debtIncrease", "purchase", "expense"].contains(movement.kind),
              let category = ExpenseCategory(rawValue: movement.expenseCategory ?? ""),
              let name = movement.expenseName, !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !CreditExpenseUsage.isAdvance(name), !advanceEffects.contains("cash-advance::" + movement.effectID)
        else { return nil }
        return ExpenseType(category: category, title: CreditExpenseUsage.title(name, category: category))
    }

    // A purchase is paid to the merchant on its purchase date. Settling that same
    // debt later is a cash movement, not another purchase in "Where you spent".
    private func indexCreditSpending(calendar: Calendar) throws -> [Date: Int64] {
        creditSpending = [:]
        coveredRepayments = [:]
        advanceEffects = []
        var byDay: [Date: Int64] = [:]
        var outstanding: [UUID: Int64] = [:]
        var batch: [CreditMovementV2] = []
        var query = FetchDescriptor<CreditMovementV2>(sortBy: [SortDescriptor(\.occurredAt), SortDescriptor(\.effectID)])
        query.propertiesToFetch = [\.creditAccountID, \.occurredAt, \.effectID, \.amountMinorUnits, \.kind, \.expenseName, \.expenseCategory]
        try context.enumerate(query, batchSize: 200) { movement in
            guard creditNames[movement.creditAccountID] != nil else { return }
            byDay[calendar.startOfDay(for: movement.occurredAt), default: 0] += movement.amountMinorUnits
            batch.append(movement)
            if batch.count == 200 {
                try indexCreditBatch(batch, outstanding: &outstanding)
                batch.removeAll(keepingCapacity: true)
            }
        }
        if !batch.isEmpty { try indexCreditBatch(batch, outstanding: &outstanding) }
        return byDay
    }

    private func indexCreditBatch(_ movements: [CreditMovementV2], outstanding: inout [UUID: Int64]) throws {
        let candidates = movements.compactMap { purchaseType($0) == nil ? nil : "cash-advance::" + $0.effectID }
        if !candidates.isEmpty {
            var advances = FetchDescriptor<AccountMovementV2>(predicate: #Predicate {
                candidates.contains($0.effectID) && $0.effectRole == "creditAdvance"
            })
            advances.propertiesToFetch = [\.effectID]
            advanceEffects.formUnion(try context.fetch(advances).map(\.effectID))
        }
        var coveredByEffect: [String: Int64] = [:]
        for movement in movements {
            let id = movement.creditAccountID
            if let type = purchaseType(movement) {
                let key = V2PeriodKey(date: movement.occurredAt, calendar: .current).rawValue
                creditSpending[key, default: [:]][type, default: 0] += movement.amountMinorUnits
                outstanding[id, default: 0] += movement.amountMinorUnits
            } else if movement.kind == "payment", movement.amountMinorUnits < 0,
                      let balance = outstanding[id], balance > 0 {
                let covered = min(balance, -movement.amountMinorUnits)
                outstanding[id] = balance - covered
                if movement.effectID.hasPrefix("linked::") {
                    coveredByEffect[String(movement.effectID.dropFirst("linked::".count))] = covered
                }
            }
        }
        let effects = Array(coveredByEffect.keys)
        for offset in stride(from: 0, to: effects.count, by: 200) {
            let ids = Array(effects.dropFirst(offset).prefix(200))
            var query = FetchDescriptor<PaymentHistoryEntryV2>(predicate: #Predicate { ids.contains($0.effectID) })
            query.propertiesToFetch = [\.effectID, \.transactionID]
            for entry in try context.fetch(query) {
                coveredRepayments[entry.transactionID, default: 0] += coveredByEffect[entry.effectID] ?? 0
            }
        }
    }

    private func spendingAmounts(_ row: MonthlyTransactionV2) -> (scheduled: Int64, paid: Int64) {
        let scheduled = row.scheduledAmountMinorUnits
        let paid = min(max(row.paidOrReceivedAmountMinorUnits, 0), scheduled)
        let covered = min(paid, coveredRepayments[row.id] ?? 0)
        return (scheduled - covered, paid - covered)
    }

    private func expenseType(for row: MonthlyTransactionV2) -> ExpenseType {
        let category = expenseCategory(row.category)
        return ExpenseType(category: category, title: AppStrings.expenseTypeTitle(row.expenseName, category: category))
    }

    private func amount(_ units: Int64) -> Double {
        let money = MoneyV2Value(minorUnits: units, currencyCode: snapshot?.currencyCode ?? "EUR",
                                 minorUnitScale: snapshot?.minorUnitScale ?? 2)
        return NSDecimalNumber(decimal: money.decimalValue).doubleValue
    }

    func expenseTypePoints(in months: [Date], calendar: Calendar = .current) -> [ExpenseTypePoint] {
        let periods = months.map { V2PeriodKey(date: $0, calendar: calendar).rawValue }
        if let typeCache, typeCache.periods == periods { return typeCache.points }
        var totals: [ExpenseType: (scheduled: Int64, paid: Int64)] = [:]
        for key in periods {
            var query = FetchDescriptor<MonthlyTransactionV2>(predicate: #Predicate {
                $0.periodKey == key && $0.kind == "expense" && !$0.isExcluded && !$0.isCancelled
            })
            query.propertiesToFetch = [\.id, \.expenseName, \.category, \.scheduledAmountMinorUnits, \.paidOrReceivedAmountMinorUnits]
            for (type, purchase) in creditSpending[key] ?? [:] {
                totals[type, default: (0, 0)].scheduled += purchase
                totals[type, default: (0, 0)].paid += purchase
            }
            do {
                try context.enumerate(query, batchSize: 200) { row in
                    if let code = self.currencyScope, row.currencyCode != code { return }
                    let type = self.expenseType(for: row)
                    let (scheduled, paid) = self.spendingAmounts(row)
                    guard scheduled > 0 else { return }
                    totals[type, default: (0, 0)].scheduled += scheduled
                    totals[type, default: (0, 0)].paid += paid
                }
            } catch { return [] }
        }
        let points = totals.map { type, value in
            ExpenseTypePoint(title: type.title, category: type.category, amount: amount(value.scheduled),
                             paidAmount: amount(value.paid), unpaidAmount: amount(value.scheduled - value.paid))
        }.sorted {
            if $0.amount != $1.amount { return $0.amount > $1.amount }
            return $0.id.localizedCaseInsensitiveCompare($1.id) == .orderedAscending
        }
        typeCache = (periods, points)
        return points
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
            let type = ExpenseType(category: category, title: title)
            let key = year * 100 + monthNumber
            if creditSpending[key]?[type] != nil, let interval = calendar.dateInterval(of: .month, for: month) {
                let start = interval.start
                let end = interval.end
                let query = FetchDescriptor<CreditMovementV2>(predicate: #Predicate {
                    $0.occurredAt >= start && $0.occurredAt < end && $0.amountMinorUnits > 0
                })
                for movement in (try? context.fetch(query)) ?? [] where creditNames[movement.creditAccountID] != nil && purchaseType(movement) == type {
                    let credit = creditNames[movement.creditAccountID] ?? CreditStrings.text(.credit)
                    let note = movement.note?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                    let value = amount(movement.amountMinorUnits)
                    lines.append(AnalyticsExpenseDetailLine(id: "credit-" + movement.effectID,
                        name: note.isEmpty ? credit : "\(note) · \(credit)", date: movement.occurredAt,
                        amount: value, paidAmount: value, unpaidAmount: 0,
                        icon: ExpenseTypeIcon.name(for: title), tint: category.color))
                }
            }
            guard let transactions = try? repositoryContext.transactions.allTransactions(periodKey: key) else { continue }
            for transaction in transactions where transaction.kind.lowercased() != "income" && !transaction.isExcluded && !transaction.isCancelled {
                if let currencyScope, transaction.currencyCode != currencyScope { continue }
                guard expenseType(for: transaction) == type else { continue }
                let (scheduled, paid) = spendingAmounts(transaction)
                lines.append(AnalyticsExpenseDetailLine(
                    id: transaction.occurrenceIdentity,
                    name: transaction.descriptionText.isEmpty ? title : transaction.descriptionText,
                    date: transaction.scheduledDate,
                    amount: amount(scheduled),
                    paidAmount: amount(paid),
                    unpaidAmount: amount(scheduled - paid),
                    icon: ExpenseTypeIcon.name(for: title),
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
