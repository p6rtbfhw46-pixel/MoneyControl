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
    let accountID: UUID?
    let recurringTransactionID: UUID?
    let budgetPeriodKey: Int?
    let isExcluded: Bool
    let isCancelled: Bool

    init(transaction: MonthlyTransactionV2) {
        id = transaction.id
        occurrenceIdentity = transaction.occurrenceIdentity
        scheduledDate = transaction.scheduledDate
        descriptionText = transaction.descriptionText
        scheduledAmountMinorUnits = transaction.scheduledAmountMinorUnits
        paidOrReceivedAmountMinorUnits = transaction.paidOrReceivedAmountMinorUnits
        kind = transaction.kind
        status = transaction.status
        category = transaction.category
        accountID = transaction.accountID
        recurringTransactionID = transaction.recurringTransactionID
        budgetPeriodKey = transaction.budgetPeriodKey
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
        let accountIDs = Set(transactions.compactMap(\.accountID))
        let balances = try accountIDs.compactMap { try fetchAccount(id: $0) }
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
            transactions: transactions.map(CurrentAccountV2TransactionSnapshot.init),
            matchingTransactionCount: matchingTransactionCount,
            summary: summary.map(CurrentAccountV2SummarySnapshot.init),
            accountBalances: balances
        )
    }

    private func fetchTransactions(
        periodKey: Int,
        limit: Int,
        offset: Int,
        kind: String?,
        status: String?
    ) throws -> [MonthlyTransactionV2] {
        let predicate: Predicate<MonthlyTransactionV2>
        switch (kind, status) {
        case let (.some(kind), .some(status)):
            predicate = #Predicate {
                $0.periodKey == periodKey && $0.kind == kind && $0.status == status
            }
        case let (.some(kind), nil):
            predicate = #Predicate { $0.periodKey == periodKey && $0.kind == kind }
        case let (nil, .some(status)):
            predicate = #Predicate { $0.periodKey == periodKey && $0.status == status }
        case (nil, nil):
            predicate = #Predicate { $0.periodKey == periodKey }
        }

        var descriptor = FetchDescriptor<MonthlyTransactionV2>(
            predicate: predicate,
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
            return #Predicate {
                $0.periodKey == periodKey && $0.kind == kind && $0.status == status
            }
        case let (.some(kind), nil):
            return #Predicate { $0.periodKey == periodKey && $0.kind == kind }
        case let (nil, .some(status)):
            return #Predicate { $0.periodKey == periodKey && $0.status == status }
        case (nil, nil):
            return #Predicate { $0.periodKey == periodKey }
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
