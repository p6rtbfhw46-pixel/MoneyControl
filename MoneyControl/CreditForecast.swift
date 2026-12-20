import Foundation
import SwiftData

// Monetary amounts stay in V2 minor units. No model objects cross actor boundaries.
nonisolated struct CreditForecast: Sendable {
    struct Loan: Sendable, Identifiable, Equatable {
        let id: UUID
        let name: String
        let debt: Int64
    }
    enum Strategy: Int, CaseIterable, Sendable { case equal, smallest, largest }
    struct Options: Equatable, Sendable {
        var selected: Set<UUID>
        var percent = 25
        var excluded: Set<Int> = []
        var strategy = Strategy.equal
    }
    struct Budget: Sendable {
        let key: Int
        var income: Int64 = 0
        var expenses: Int64 = 0 // excludes linked instalments
        var due: [UUID: Int64] = [:]
        var storedCount = 0
        var virtualCount = 0
    }
    struct Payment: Sendable {
        let id: UUID
        let opening: Int64
        let regular: Int64
        var extra: Int64 = 0
        var closing: Int64 { opening - regular - extra }
    }
    struct Month: Sendable {
        let budget: Budget
        let released: Int64
        let remainder: Int64
        let available: Int64
        let unused: Int64
        let payments: [Payment]
        let balance: Int64
    }
    struct Summary: Sendable {
        let initial: Int64
        let regular: Int64
        let extra: Int64
        let afterYear: Int64
        let duration: Int?
    }
    struct Scenario: Sendable {
        let months: [Month]
        let totals: [UUID?: Summary]
    }
    let loans: [Loan]
    let budgets: [Budget]
    struct Instalment: Sendable {
        let frequency: String
        let amount: Int64
    }
    var instalments: [UUID: [Instalment]] = [:]

    func simulate(_ options: Options, baseline: Bool = false) throws -> Scenario? {
        let selected = loans.indices.filter { options.selected.contains(loans[$0].id) }
        guard !selected.isEmpty else { return nil }
        var balances = loans.map(\.debt)
        var months: [Month] = []
        for budget in budgets.prefix(600) {
            try Task.checkCancellation()
            if !selected.contains(where: { balances[$0] > 0 }) { break }
            var released: Int64 = 0
            var remainder = budget.income - budget.expenses
            var payments = loans.indices.map { index in
                let id = loans[index].id
                let due = budget.due[id, default: 0]
                let amount = min(balances[index], due)
                released += due - amount
                remainder -= amount
                return Payment(id: id, opening: balances[index], regular: amount)
            }
            let eligible = max(0, remainder)
            var value = Decimal(eligible) * Decimal(options.percent) / 100
            var rounded = Decimal()
            NSDecimalRound(&rounded, &value, 0, .bankers)
            let available: Int64 = baseline || options.excluded.contains(budget.key % 100)
                ? 0 : NSDecimalNumber(decimal: rounded).int64Value
            var left = available
            // Equal shares are water-filled from the smallest balance up. The last
            // creditors receive the residual cents, with UUID breaking equal ties.
            var active = selected.filter { payments[$0].closing > 0 }
            if left > 0 {
                active.sort {
                    let a = payments[$0], b = payments[$1]
                    if a.closing == b.closing { return a.id.uuidString < b.id.uuidString }
                    return options.strategy == .largest ? a.closing > b.closing : a.closing < b.closing
                }
                for (offset, i) in active.enumerated() {
                    let share = options.strategy == .equal ? left / Int64(active.count - offset) : left
                    payments[i].extra = min(share, payments[i].closing)
                    left -= payments[i].extra
                }
            }
            balances = payments.map(\.closing)
            months.append(Month(budget: budget, released: released, remainder: remainder,
                                available: available, unused: left, payments: payments,
                                balance: selected.reduce(0) { $0 + balances[$1] }))
        }
        var totals: [UUID?: Summary] = [:]
        func summarize(_ indices: [Int]) -> Summary {
            let initial = indices.reduce(Int64.zero) { $0 + loans[$1].debt }
            var regular: Int64 = 0, extra: Int64 = 0, afterYear = initial
            var duration: Int? = initial == 0 ? 0 : nil
            for (offset, month) in months.enumerated() {
                for i in indices {
                    regular += month.payments[i].regular
                    extra += month.payments[i].extra
                }
                if offset < 12 { afterYear = initial - regular - extra }
                if regular + extra == initial { duration = offset + 1; break }
            }
            return Summary(initial: initial, regular: regular, extra: extra, afterYear: afterYear, duration: duration)
        }
        for i in selected { totals[loans[i].id] = summarize([i]) }
        totals[nil] = summarize(selected)
        return Scenario(months: months, totals: totals)
    }
}

extension CreditForecast {
    @concurrent static func load(container: ModelContainer, loans: [Loan], now: Date, currency: String? = nil) async throws -> Self {
        let context = ModelContext(container)
        let calendar = Calendar.current
        let first = V2PeriodKey(date: now, calendar: calendar)
        let start = first.rawValue, end = first.addingMonths(599).rawValue
        let ids = Set(loans.map(\.id))
        var budgets = (0..<600).map { Budget(key: first.addingMonths($0).rawValue) }
        func add(_ key: Int, _ amount: Int64, _ income: Bool, _ credit: UUID?, stored: Bool) {
            guard key >= start, key <= end, amount > 0 else { return }
            let index = (key / 100 - first.year) * 12 + key % 100 - first.month
            if income { budgets[index].income += amount }
            else if let credit, ids.contains(credit) { budgets[index].due[credit, default: 0] += amount }
            else { budgets[index].expenses += amount }
            if stored { budgets[index].storedCount += 1 } else { budgets[index].virtualCount += 1 }
        }
        let previous = first.addingMonths(-1).rawValue
        let exclusions = try context.fetch(FetchDescriptor<RecurrenceExclusionV2>(
            predicate: #Predicate { $0.periodKey >= previous && $0.periodKey <= end }))
        var seen = Set(exclusions.map(\.exclusionIdentity))
        // Include shifted income and moved occurrences. Even settled rows suppress
        // their virtual counterpart, but only the outstanding amount is projected.
        let query = FetchDescriptor<MonthlyTransactionV2>(predicate: #Predicate {
            ($0.periodKey >= start && $0.periodKey <= end) ||
            (($0.budgetPeriodKey ?? 0) >= start && ($0.budgetPeriodKey ?? 0) <= end) ||
            ($0.isIndividuallyModified && $0.recurringTransactionID != nil)
        })
        try context.enumerate(query, batchSize: 256) { row in
            try Task.checkCancellation()
            if let currency, row.currencyCode != currency { return }
            if row.recurringTransactionID != nil { seen.insert(row.occurrenceIdentity) }
            guard !row.isCancelled, !row.isExcluded, row.status != "paid", row.status != "received" else { return }
            let income = row.kind == "income"
            add(income ? row.budgetPeriodKey ?? row.periodKey : row.periodKey,
                row.scheduledAmountMinorUnits - row.paidOrReceivedAmountMinorUnits,
                income, row.linkedCreditID, stored: true)
        }
        let plans = try context.fetch(FetchDescriptor<RecurringTransactionV2>(
            predicate: #Predicate { $0.status == "active" }))
        var instalments: [UUID: [Instalment]] = [:]
        for plan in plans {
            if let currency, plan.currencyCode != currency { continue }
            let rule = VirtualScheduleV2(plan, calendar: calendar)
            let shift = plan.budgetPeriodRule == "nextMonth" && plan.kind == "income" ? 1 : 0
            let identity = plan.stableIdentity
            let amount = plan.amountMinorUnits
            let credit = plan.linkedCreditID
            let income = plan.kind == "income"
            let resume = plan.resumePeriodKey ?? 0
            var listed = false
            for index in budgets.indices {
                try Task.checkCancellation()
                let source = first.addingMonths(index - shift)
                guard source.rawValue >= resume else { continue }
                for occurrence in rule.dates(in: source) {
                    if !listed, !income, let credit, ids.contains(credit) {
                        instalments[credit, default: []].append(.init(frequency: rule.frequency, amount: amount))
                        listed = true
                    }
                    let token = V2OccurrenceIdentity.occurrenceIdentity(stableIdentity: identity, occurrenceToken: occurrence.token)
                    guard !seen.contains(token) else { continue }
                    add(budgets[index].key, amount, income, credit, stored: false)
                }
            }
        }
        return Self(loans: loans, budgets: budgets, instalments: instalments)
    }
}

extension CreditForecast {
    struct Year: Identifiable, Sendable {
        let id: Int
        let months: [Month]
        let opening: Int64
        let regular: Int64
        let extra: Int64
        let paid: [UUID]
    }
    struct Comparison: Sendable {
        let options: Options
        let normal: Scenario
        let accelerated: Scenario
        let years: [Year]
    }
    @concurrent func compare(_ options: Options) async throws -> Comparison? {
        guard let normal = try simulate(options, baseline: true),
              let accelerated = try simulate(options) else { return nil }
        let groups = Dictionary(grouping: accelerated.months) { $0.budget.key / 100 }
        var years: [Year] = []
        for key in groups.keys.sorted() {
            try Task.checkCancellation()
            guard let months = groups[key], let first = months.first else { continue }
            let payments = months.flatMap(\.payments).filter { options.selected.contains($0.id) }
            let opening = first.payments.filter { options.selected.contains($0.id) }.reduce(Int64.zero) { $0 + $1.opening }
            years.append(Year(id: key, months: months, opening: opening,
                              regular: payments.reduce(0) { $0 + $1.regular },
                              extra: payments.reduce(0) { $0 + $1.extra },
                              paid: payments.filter { $0.opening > 0 && $0.closing == 0 }.map(\.id)))
        }
        return Comparison(options: options, normal: normal, accelerated: accelerated, years: years)
    }
}

// Save only user choices. Balances, projections and payments always come from V2.
struct CreditForecastPreferences {
    private static let key = "creditForecast.options.v1"
    let defaults: UserDefaults

    private struct Choices: Codable {
        let deselected: Set<UUID>
        let percent: Int
        let excluded: Set<Int>
        let strategy: Int
    }

    func restore(loans: [CreditForecast.Loan]) -> CreditForecast.Options {
        let eligible = Set(loans.filter { $0.debt > 0 }.map(\.id))
        guard let data = defaults.data(forKey: Self.key),
              let choices = try? JSONDecoder().decode(Choices.self, from: data) else {
            return .init(selected: eligible)
        }
        let options = CreditForecast.Options(
            selected: eligible.subtracting(choices.deselected),
            percent: [25, 50, 75, 100].contains(choices.percent) ? choices.percent : 25,
            excluded: choices.excluded.intersection(1...12),
            strategy: CreditForecast.Strategy(rawValue: choices.strategy) ?? .equal
        )
        if !choices.deselected.isSubset(of: eligible) { save(options, loans: loans) }
        return options
    }

    func save(_ options: CreditForecast.Options, loans: [CreditForecast.Loan]) {
        let eligible = Set(loans.filter { $0.debt > 0 }.map(\.id))
        let choices = Choices(deselected: eligible.subtracting(options.selected),
                              percent: options.percent, excluded: options.excluded,
                              strategy: options.strategy.rawValue)
        if let data = try? JSONEncoder().encode(choices) { defaults.set(data, forKey: Self.key) }
    }
}
