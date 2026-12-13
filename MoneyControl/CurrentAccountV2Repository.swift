import Foundation
import SwiftData

struct CurrentAccountV2TransactionSnapshot: Sendable, Identifiable {
    let id: UUID
    let occurrenceIdentity: String
    let scheduledDate: Date
    let descriptionText: String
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
}

@MainActor
final class CurrentAccountV2Repository {
    private let context: ModelContext

    init(context: ModelContext) {
        self.context = context
    }

    func load(
        periodKey: Int,
        transactionLimit: Int = 200,
        transactionOffset: Int = 0,
        kind: String? = nil,
        status: String? = nil
    ) throws -> CurrentAccountV2Snapshot {
        let transactions = try fetchTransactions(
            periodKey: periodKey,
            limit: transactionLimit,
            offset: transactionOffset,
            kind: kind,
            status: status
        )
        let matchingTransactionCount = try countTransactions(
            periodKey: periodKey,
            kind: kind,
            status: status
        )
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

    func remainingCalculation(for snapshot: CurrentAccountV2Snapshot, now: Date = .now) throws -> MonthRemainingCalculation {
        let current = V2PeriodKey(date: now, calendar: .current)
        let key = current.rawValue
        let selected = snapshot.periodKey
        guard selected >= key && selected <= current.addingMonths(2).rawValue else {
            return MonthRemainingCalculation(base: 0, income: 0, unpaidExpenses: 0)
        }

        let reserved = try context.fetch(FetchDescriptor<MonthlyTransactionV2>(predicate: #Predicate {
            $0.kind == "income" && $0.periodKey <= key && ($0.budgetPeriodKey ?? 0) > key
                && $0.paidOrReceivedAmountMinorUnits > 0 && !$0.isExcluded && !$0.isCancelled
        })).reduce(Int64.zero) { $0 + $1.paidOrReceivedAmountMinorUnits }
        let pending = try context.fetch(FetchDescriptor<MonthlyTransactionV2>(predicate: #Predicate {
            $0.periodKey == key && $0.kind == "income" && ($0.budgetPeriodKey ?? key) == key
                && $0.status != "paid" && !$0.isExcluded && !$0.isCancelled
        })).reduce(Int64.zero) { $0 + max(0, $1.scheduledAmountMinorUnits - $1.paidOrReceivedAmountMinorUnits) }
        let account = snapshot.accountBalances.first
        func amount(_ units: Int64) -> Double {
            NSDecimalNumber(decimal: MoneyV2Value(minorUnits: units, currencyCode: account?.currencyCode ?? "EUR",
                                                  minorUnitScale: account?.minorUnitScale ?? 2).decimalValue).doubleValue
        }

        var base = snapshot.accountBalances.reduce(Int64.zero) { $0 + $1.currentBalanceMinorUnits } - reserved
        for offset in 0...2 {
            let period = current.addingMonths(offset).rawValue
            let summary = try fetchSummary(periodKey: period)
            let income = offset == 0 ? pending : summary?.projectedIncomeMinorUnits ?? 0
            let unpaid = summary?.unpaidExpensesMinorUnits ?? 0
            if period == selected {
                return MonthRemainingCalculation(base: amount(base), income: amount(income), unpaidExpenses: amount(unpaid))
            }
            base += income - unpaid
        }
        return MonthRemainingCalculation(base: 0, income: 0, unpaidExpenses: 0)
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
