import Foundation
import SwiftData

struct CurrentAccountV2TransactionSnapshot: Sendable, Identifiable {
    let id: UUID
    let occurrenceIdentity: String
    let scheduledDate: Date
    let descriptionText: String
    let currencyCode: String
    let scheduledAmountMinorUnits: Int64
    let paidOrReceivedAmountMinorUnits: Int64
    let kind: String
    let status: String
    let category: String?
    let expenseName: String?
    let incomeDescription: String?
    let linkedCreditID: UUID?
    let linkedSavingID: UUID?
    let linkedCreditName: String?
    let linkedSavingName: String?
    let autoMarkPaidOnDay: Bool
    let customIconBrandName: String?
    let customIconBrandDomain: String?
    let customIconURL: String?
    let accountID: UUID?
    let recurringTransactionID: UUID?
    let budgetPeriodKey: Int?
    let recurrenceFrequency: String?
    let recurrenceOccurrenceDay: Int?
    let recurrenceEndsAt: Date?
    let isFlexible: Bool
    let hasPaymentHistory: Bool
    let isExcluded: Bool
    let isCancelled: Bool

    init(
        transaction: MonthlyTransactionV2,
        recurrence: RecurringTransactionV2? = nil,
        linkedCreditName: String? = nil,
        linkedSavingName: String? = nil,
        hasPaymentHistory: Bool = false
    ) {
        id = transaction.id
        occurrenceIdentity = transaction.occurrenceIdentity
        scheduledDate = transaction.scheduledDate
        descriptionText = transaction.descriptionText
        currencyCode = transaction.currencyCode
        scheduledAmountMinorUnits = transaction.scheduledAmountMinorUnits
        paidOrReceivedAmountMinorUnits = transaction.paidOrReceivedAmountMinorUnits
        kind = transaction.kind
        status = transaction.status
        category = transaction.category
        expenseName = transaction.expenseName
        incomeDescription = transaction.incomeDescription
        linkedCreditID = transaction.linkedCreditID
        linkedSavingID = transaction.linkedSavingID
        self.linkedCreditName = linkedCreditName
        self.linkedSavingName = linkedSavingName
        autoMarkPaidOnDay = transaction.autoMarkPaidOnDay
        customIconBrandName = transaction.customIconBrandName
        customIconBrandDomain = transaction.customIconBrandDomain
        customIconURL = transaction.customIconURL
        accountID = transaction.accountID
        recurringTransactionID = transaction.recurringTransactionID
        budgetPeriodKey = transaction.budgetPeriodKey
        recurrenceFrequency = recurrence?.frequency
        recurrenceOccurrenceDay = recurrence?.occurrenceDay
        recurrenceEndsAt = recurrence?.endsAt
        isFlexible = transaction.wholeMonthExpense ?? (transaction.kind == "expense" && recurrence != nil && recurrence?.occurrenceDay == nil && recurrence?.occurrenceWeekday == nil)
        self.hasPaymentHistory = hasPaymentHistory
        isExcluded = transaction.isExcluded
        isCancelled = transaction.isCancelled
    }
}

struct CurrentAccountV2SummarySnapshot: Sendable {
    let periodKey: Int
    let openingBalanceMinorUnits: Int64
    let projectedIncomeMinorUnits: Int64
    let receivedIncomeMinorUnits: Int64
    let projectedExpensesMinorUnits: Int64
    let paidExpensesMinorUnits: Int64
    let unpaidExpensesMinorUnits: Int64
    let projectedClosingBalanceMinorUnits: Int64
    let actualClosingBalanceMinorUnits: Int64?
    let isDirty: Bool

    init(summary: MonthlySummaryV2) {
        periodKey = summary.periodKey
        openingBalanceMinorUnits = summary.openingBalanceMinorUnits
        projectedIncomeMinorUnits = summary.projectedIncomeMinorUnits
        receivedIncomeMinorUnits = summary.receivedIncomeMinorUnits
        projectedExpensesMinorUnits = summary.projectedExpensesMinorUnits
        paidExpensesMinorUnits = summary.paidExpensesMinorUnits
        unpaidExpensesMinorUnits = summary.unpaidExpensesMinorUnits
        projectedClosingBalanceMinorUnits = summary.projectedClosingBalanceMinorUnits
        actualClosingBalanceMinorUnits = summary.actualClosingBalanceMinorUnits
        isDirty = summary.isDirty
    }
}

struct CurrentAccountV2BalanceSnapshot: Sendable, Identifiable {
    let id: UUID
    let name: String
    let currencyCode: String
    let minorUnitScale: Int
    let currentBalanceMinorUnits: Int64
}

struct CurrentAccountV2Snapshot: Sendable {
    let periodKey: Int
    let transactions: [CurrentAccountV2TransactionSnapshot]
    let matchingTransactionCount: Int
    let summary: CurrentAccountV2SummarySnapshot?
    let accountBalances: [CurrentAccountV2BalanceSnapshot]

    // Forecasts use the primary account currency when bank balances cannot be combined.
    var currencyScope: String? {
        guard let code = accountBalances.first?.currencyCode,
              accountBalances.contains(where: { $0.currencyCode != code }) else { return nil }
        return code
    }
}

struct CurrentAccountV2Filter: Hashable {
    var payment: CurrentAccountPaymentFilter = .all
    var income: CurrentAccountIncomeFilter = .all
    var categories: Set<ExpenseCategory> = []
    var expenseType = ""
    var search = ""

    func matches(isIncome: Bool, paid: Bool, category: String?, name: String?, title: String, description: String?) -> Bool {
        if isIncome {
            guard categories.isEmpty, expenseType.isEmpty else { return false }
            if income != .all && (income == .received) != paid { return false }
        } else {
            if payment != .all && (payment == .paid) != paid { return false }
            if !categories.isEmpty && !categories.contains(where: { $0.rawValue == category }) { return false }
            if !expenseType.isEmpty && (name ?? title) != expenseType { return false }
        }
        let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
        return query.isEmpty || [title, name ?? "", description ?? ""].contains { $0.localizedStandardContains(query) }
    }
}

@MainActor
final class CurrentAccountV2Repository {
    private let context: ModelContext

    init(context: ModelContext) {
        self.context = context
    }

    struct ListIndex {
        let ids: [UUID]
        let expenseTypes: [ExpenseTypePoint]
    }

    enum Section: Int {
        case today, overdue, flexible, regular

        static func resolve(day: Int, today: Int?, flexible: Bool, income: Bool, paid: Bool) -> Self {
            if flexible { return paid ? .regular : .flexible }
            guard let today else { return .regular }
            if day == today { return .today }
            if day < today && !income && !paid { return .overdue }
            return .regular
        }
    }

    private struct ListKey {
        let id: UUID
        var section: Section
        let distance: Int
        let rank: Int
        let day: Int
        let income: Bool
        let amount: Int64
        let name: String
        let text: String

        func precedes(_ other: Self, order: CurrentAccountSortOrder) -> Bool {
            if section != other.section { return section.rawValue < other.section.rawValue }
            switch order {
            case .paymentStatusNewestFirst, .currentPaymentStatusOrder:
                if rank != other.rank { return rank < other.rank }
                if day != other.day {
                    if order == .currentPaymentStatusOrder && rank == 1 { return day < other.day }
                    return distance == other.distance ? day < other.day : distance < other.distance
                }
                if income != other.income { return !income }
            case .dateNewestFirst, .dateOldestFirst:
                if distance != other.distance {
                    return order == .dateNewestFirst ? distance < other.distance : distance > other.distance
                }
                if day != other.day { return day < other.day }
            case .amountHighestFirst, .amountLowestFirst:
                if amount != other.amount { return order == .amountHighestFirst ? amount > other.amount : amount < other.amount }
                if day != other.day { return day > other.day }
            case .nameAscending:
                let comparison = text.localizedCaseInsensitiveCompare(other.text)
                if comparison != .orderedSame { return comparison == .orderedAscending }
                if day != other.day { return day > other.day }
            }
            let comparison = name.localizedCaseInsensitiveCompare(other.name)
            if comparison != .orderedSame { return comparison == .orderedAscending }
            return id.uuidString < other.id.uuidString
        }
    }

    // Only the month's sort keys are scanned. Full rows and related records are fetched per page.
    func listIndex(periodKey: Int, kind: String?, status: String?, order: CurrentAccountSortOrder,
                   filter: CurrentAccountV2Filter, now: Date = .now) throws -> ListIndex {
        var query = FetchDescriptor<MonthlyTransactionV2>(
            predicate: transactionPredicate(periodKey: periodKey, kind: kind, status: status))
        query.propertiesToFetch = [\.id, \.scheduledDate, \.kind, \.status, \.wholeMonthExpense, \.category,
            \.expenseName, \.descriptionText, \.incomeDescription, \.scheduledAmountMinorUnits, \.recurringTransactionID]
        let calendar = Calendar.current
        let current = V2PeriodKey(date: now, calendar: calendar).rawValue
        let today = periodKey == current ? calendar.component(.day, from: now) : nil
        // In other months the nearest edge gives the same order as distance to today.
        let referenceDay = today ?? (periodKey < current ? 32 : 0)
        var keys: [ListKey] = []
        var types: [String: ExpenseTypePoint] = [:]
        var unresolved: [UUID: [Int]] = [:]
        try context.enumerate(query, batchSize: 200) { row in
            let income = row.kind == "income"
            let paid = row.status == "paid" || row.status == "received"
            let name = income ? row.descriptionText : row.expenseName ?? row.descriptionText
            if !income && !name.isEmpty {
                let category = ExpenseCategory(rawValue: row.category ?? "") ?? .needs
                types["\(category.rawValue)-\(name)"] = ExpenseTypePoint(title: name, category: category, amount: 0)
            }
            guard filter.matches(isIncome: income, paid: paid, category: row.category, name: row.expenseName,
                                 title: row.descriptionText, description: row.incomeDescription) else { return }
            let day = calendar.component(.day, from: row.scheduledDate)
            let flexible = row.wholeMonthExpense == true
            if !income, row.wholeMonthExpense == nil, let series = row.recurringTransactionID {
                unresolved[series, default: []].append(keys.count)
            }
            let text = (income ? row.incomeDescription ?? "" : row.descriptionText)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            let section = Section.resolve(day: day, today: today, flexible: flexible, income: income, paid: paid)
            keys.append(ListKey(id: row.id, section: section, distance: abs(day - referenceDay), rank: paid ? 1 : 0,
                day: day, income: income, amount: row.scheduledAmountMinorUnits,
                name: name, text: text.isEmpty ? name : text))
        }
        // Older V2 backups can omit the flexible flag. Resolve only referenced definitions.
        let series = Array(unresolved.keys)
        for start in stride(from: 0, to: series.count, by: 200) {
            let ids = Array(series.dropFirst(start).prefix(200))
            var definitions = FetchDescriptor<RecurringTransactionV2>(predicate: #Predicate {
                ids.contains($0.id) && $0.occurrenceDay == nil && $0.occurrenceWeekday == nil
            })
            definitions.propertiesToFetch = [\.id]
            for definition in try context.fetch(definitions) {
                for index in unresolved[definition.id] ?? [] {
                    keys[index].section = keys[index].rank == 0 ? .flexible : .regular
                }
            }
        }
        keys.sort { $0.precedes($1, order: order) }
        return ListIndex(ids: keys.map(\.id), expenseTypes: types.values.sorted {
            $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending
        })
    }

    func load(
        periodKey: Int,
        transactionLimit: Int = 200,
        transactionOffset: Int = 0,
        kind: String? = nil,
        status: String? = nil,
        listIndex: ListIndex? = nil
    ) throws -> CurrentAccountV2Snapshot {
        let transactions: [MonthlyTransactionV2]
        let matchingTransactionCount: Int
        if let listIndex {
            let ids = Array(listIndex.ids.dropFirst(max(0, transactionOffset)).prefix(max(1, transactionLimit)))
            matchingTransactionCount = listIndex.ids.count
            let rows = ids.isEmpty ? [] : try context.fetch(FetchDescriptor<MonthlyTransactionV2>(
                predicate: #Predicate { $0.periodKey == periodKey && ids.contains($0.id) && !$0.isCancelled && !$0.isExcluded }
            ))
            let byID = Dictionary(uniqueKeysWithValues: rows.map { ($0.id, $0) })
            transactions = ids.compactMap { byID[$0] }
        } else {
            transactions = try fetchTransactions(periodKey: periodKey, limit: transactionLimit,
                offset: transactionOffset, kind: kind, status: status)
            matchingTransactionCount = try countTransactions(periodKey: periodKey, kind: kind, status: status)
        }
        let summary = try fetchSummary(periodKey: periodKey)
        let recurrences = try allRecurringTransactions(ids: Array(Set(transactions.compactMap(\.recurringTransactionID))))
        let creditNames = try allCreditNames(ids: Array(Set(transactions.compactMap(\.linkedCreditID))))
        let savingNames = try allSavingNames(ids: Array(Set(transactions.compactMap(\.linkedSavingID))))
        let historyTransactionIDs = try paymentHistoryTransactionIDs(for: transactions)
        // Include accounts without a transaction in the selected month so a
        // newly created account still appears in the current-account cards.
        let balances = try allAccounts()
            .map {
                CurrentAccountV2BalanceSnapshot(
                    id: $0.id,
                    name: $0.name,
                    currencyCode: $0.currencyCode,
                    minorUnitScale: $0.minorUnitScale,
                    currentBalanceMinorUnits: $0.currentBalanceMinorUnits
                )
            }

        return CurrentAccountV2Snapshot(
            periodKey: periodKey,
            transactions: transactions.map { transaction in
                CurrentAccountV2TransactionSnapshot(
                    transaction: transaction,
                    recurrence: transaction.recurringTransactionID.flatMap { recurrences[$0] },
                    linkedCreditName: transaction.linkedCreditID.flatMap { creditNames[$0] },
                    linkedSavingName: transaction.linkedSavingID.flatMap { savingNames[$0] },
                    hasPaymentHistory: historyTransactionIDs.contains(transaction.id)
                )
            },
            matchingTransactionCount: matchingTransactionCount,
            summary: summary.map(CurrentAccountV2SummarySnapshot.init),
            accountBalances: balances
        )
    }

    func remainingCalculation(for snapshot: CurrentAccountV2Snapshot, now: Date = .now, filter: CurrentAccountV2Filter? = nil, filteredUnpaid: Int64? = nil) throws -> MonthRemainingCalculation? {
        let current = V2PeriodKey(date: now, calendar: .current)
        let key = current.rawValue
        let selected = snapshot.periodKey
        guard selected >= key && selected <= current.addingMonths(2).rawValue else {
            return nil
        }

        let scope = snapshot.currencyScope
        let reserved = try context.fetch(FetchDescriptor<MonthlyTransactionV2>(predicate: #Predicate {
            $0.kind == "income" && $0.periodKey <= key && ($0.budgetPeriodKey ?? 0) > key
                && $0.paidOrReceivedAmountMinorUnits > 0 && !$0.isExcluded && !$0.isCancelled
        })).filter { scope == nil || $0.currencyCode == scope }.reduce(Int64.zero) { $0 + $1.paidOrReceivedAmountMinorUnits }
        let pending = try context.fetch(FetchDescriptor<MonthlyTransactionV2>(predicate: #Predicate {
            $0.periodKey == key && $0.kind == "income" && ($0.budgetPeriodKey ?? key) == key
                && $0.status != "paid" && !$0.isExcluded && !$0.isCancelled
        })).filter { row in
            if let scope, row.currencyCode != scope { return false }
            return filter?.matches(isIncome: true, paid: false, category: nil, name: nil,
                            title: row.descriptionText, description: row.incomeDescription) ?? true
        }.reduce(Int64.zero) { $0 + max(0, $1.scheduledAmountMinorUnits - $1.paidOrReceivedAmountMinorUnits) }
        let account = snapshot.accountBalances.first
        func amount(_ units: Int64) -> Double {
            NSDecimalNumber(decimal: MoneyV2Value(minorUnits: units, currencyCode: account?.currencyCode ?? "EUR",
                                                  minorUnitScale: account?.minorUnitScale ?? 2).decimalValue).doubleValue
        }

        var base = snapshot.accountBalances.filter { scope == nil || $0.currencyCode == scope }.reduce(Int64.zero) { $0 + $1.currentBalanceMinorUnits } - reserved
        for offset in 0...2 {
            let period = current.addingMonths(offset).rawValue
            let income: Int64
            let unpaid: Int64
            if let scope {
                if offset == 0 {
                    income = pending
                } else {
                    let query = FetchDescriptor<MonthlyTransactionV2>(predicate: #Predicate {
                        $0.currencyCode == scope && $0.kind == "income" && ($0.budgetPeriodKey ?? $0.periodKey) == period
                            && !$0.isCancelled && !$0.isExcluded
                    })
                    income = try context.fetch(query).reduce(0) { $0 + $1.scheduledAmountMinorUnits }
                }
                if period == selected, let filteredUnpaid {
                    unpaid = filteredUnpaid
                } else {
                    let expenseFilter = period == selected ? (filter ?? .init()) : .init()
                    unpaid = try unpaidExpenses(periodKey: period, filter: expenseFilter, currency: scope)
                }
            } else {
                let summary = try fetchSummary(periodKey: period)
                income = offset == 0 ? pending : summary?.projectedIncomeMinorUnits ?? 0
                unpaid = (period == selected ? filteredUnpaid : nil) ?? summary?.unpaidExpensesMinorUnits ?? 0
            }
            if period == selected {
                return MonthRemainingCalculation(base: amount(base), income: amount(income), unpaidExpenses: amount(unpaid), currencyCode: scope)
            }
            base += income - unpaid
        }
        return nil
    }

    func unpaidExpenses(periodKey: Int, filter: CurrentAccountV2Filter, currency: String? = nil) throws -> Int64 {
        var descriptor = FetchDescriptor<MonthlyTransactionV2>(
            predicate: transactionPredicate(periodKey: periodKey, kind: "expense", status: "unpaid"))
        descriptor.propertiesToFetch = [\.descriptionText, \.expenseName, \.category, \.scheduledAmountMinorUnits, \.paidOrReceivedAmountMinorUnits]
        if currency != nil { descriptor.propertiesToFetch.append(\.currencyCode) }
        var total: Int64 = 0
        try context.enumerate(descriptor, batchSize: 200) { row in
            if let currency, row.currencyCode != currency { return }
            if filter.matches(isIncome: false, paid: false, category: row.category, name: row.expenseName,
                              title: row.descriptionText, description: nil) {
                total += max(0, row.scheduledAmountMinorUnits - row.paidOrReceivedAmountMinorUnits)
            }
        }
        return total
    }

    private func allAccounts() throws -> [SpendAccountV2] {
        let accounts = try context.fetch(FetchDescriptor<SpendAccountV2>(
            sortBy: [SortDescriptor(\.name), SortDescriptor(\.id)]
        ))
        return accounts.filter(\.isPrimary) + accounts.filter { !$0.isPrimary }
    }

    private func allRecurringTransactions(ids: [UUID]) throws -> [UUID: RecurringTransactionV2] {
        guard !ids.isEmpty else { return [:] }
        return Dictionary(uniqueKeysWithValues: try context.fetch(FetchDescriptor<RecurringTransactionV2>(predicate: #Predicate { ids.contains($0.id) })).map { ($0.id, $0) })
    }

    private func allCreditNames(ids: [UUID]) throws -> [UUID: String] {
        guard !ids.isEmpty else { return [:] }
        return Dictionary(uniqueKeysWithValues: try context.fetch(FetchDescriptor<CreditAccountV2>(predicate: #Predicate { ids.contains($0.id) })).map { ($0.id, $0.name) })
    }

    private func allSavingNames(ids: [UUID]) throws -> [UUID: String] {
        guard !ids.isEmpty else { return [:] }
        return Dictionary(uniqueKeysWithValues: try context.fetch(FetchDescriptor<SavingAccountV2>(predicate: #Predicate { ids.contains($0.id) })).map { ($0.id, $0.name) })
    }

    private func paymentHistoryTransactionIDs(for transactions: [MonthlyTransactionV2]) throws -> Set<UUID> {
        let ids = transactions.map(\.id)
        guard !ids.isEmpty else { return [] }
        return Set(try context.fetch(FetchDescriptor<PaymentHistoryEntryV2>(
            predicate: #Predicate { ids.contains($0.transactionID) }
        )).map(\.transactionID))
    }

    private func fetchTransactions(
        periodKey: Int,
        limit: Int,
        offset: Int,
        kind: String?,
        status: String?
    ) throws -> [MonthlyTransactionV2] {
        var descriptor = FetchDescriptor<MonthlyTransactionV2>(
            predicate: transactionPredicate(periodKey: periodKey, kind: kind, status: status),
            sortBy: [SortDescriptor(\.scheduledDate), SortDescriptor(\.id)]
        )
        descriptor.fetchLimit = max(1, limit)
        descriptor.fetchOffset = max(0, offset)
        return try context.fetch(descriptor)
    }

    private func countTransactions(
        periodKey: Int,
        kind: String?,
        status: String?
    ) throws -> Int {
        try context.fetchCount(FetchDescriptor<MonthlyTransactionV2>(
            predicate: transactionPredicate(periodKey: periodKey, kind: kind, status: status)
        ))
    }

    private func transactionPredicate(
        periodKey: Int,
        kind: String?,
        status: String?
    ) -> Predicate<MonthlyTransactionV2> {
        switch (kind, status) {
        case let (.some(kind), .some(status)):
            if status == "unpaid" {
                return #Predicate {
                    !$0.isCancelled && !$0.isExcluded && $0.periodKey == periodKey && $0.kind == kind && $0.status != "paid"
                }
            }
            return #Predicate {
                !$0.isCancelled && !$0.isExcluded && $0.periodKey == periodKey && $0.kind == kind && $0.status == status
            }
        case let (.some(kind), nil):
            return #Predicate { !$0.isCancelled && !$0.isExcluded && $0.periodKey == periodKey && $0.kind == kind }
        case let (nil, .some(status)):
            if status == "unpaid" {
                return #Predicate { !$0.isCancelled && !$0.isExcluded && $0.periodKey == periodKey && $0.status != "paid" }
            }
            return #Predicate { !$0.isCancelled && !$0.isExcluded && $0.periodKey == periodKey && $0.status == status }
        case (nil, nil):
            return #Predicate { !$0.isCancelled && !$0.isExcluded && $0.periodKey == periodKey }
        }
    }

    private func fetchSummary(periodKey: Int) throws -> MonthlySummaryV2? {
        var descriptor = FetchDescriptor<MonthlySummaryV2>(
            predicate: #Predicate { $0.periodKey == periodKey }
        )
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    private func fetchAccount(id: UUID) throws -> SpendAccountV2? {
        var descriptor = FetchDescriptor<SpendAccountV2>(
            predicate: #Predicate { $0.id == id }
        )
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }
}
