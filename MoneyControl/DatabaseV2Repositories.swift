import Foundation
import SwiftData

@MainActor
final class MonthlyPeriodV2Repository {
    private let context: ModelContext

    init(context: ModelContext) {
        self.context = context
    }

    func period(periodKey: Int) throws -> MonthlyPeriodV2? {
        var descriptor = FetchDescriptor<MonthlyPeriodV2>(
            predicate: #Predicate { $0.periodKey == periodKey }
        )
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    func periodOrCreate(periodKey: Int, year: Int, month: Int) throws -> MonthlyPeriodV2 {
        if let existing = try period(periodKey: periodKey) {
            return existing
        }

        let newPeriod = MonthlyPeriodV2(periodKey: periodKey, year: year, month: month)
        context.insert(newPeriod)
        return newPeriod
    }
}

@MainActor
final class MonthlyTransactionV2Repository {
    private let context: ModelContext

    init(context: ModelContext) {
        self.context = context
    }

    func transactions(
        periodKey: Int,
        limit: Int = 200,
        offset: Int = 0
    ) throws -> [MonthlyTransactionV2] {
        var descriptor = FetchDescriptor<MonthlyTransactionV2>(
            predicate: #Predicate { $0.periodKey == periodKey },
            sortBy: [SortDescriptor(\.scheduledDate), SortDescriptor(\.id)]
        )
        descriptor.fetchLimit = max(1, limit)
        descriptor.fetchOffset = max(0, offset)
        return try context.fetch(descriptor)
    }

    func datedUnpaidExpenses(from start: Date, before end: Date, limit: Int? = nil) throws -> [MonthlyTransactionV2] {
        let flexible = try context.fetch(FetchDescriptor<RecurringTransactionV2>(
            predicate: #Predicate { $0.kind == "expense" && $0.occurrenceDay == nil && $0.occurrenceWeekday == nil }))
        let flexibleIDs = Set(flexible.map(\.id))
        var query = FetchDescriptor<MonthlyTransactionV2>(
            predicate: #Predicate {
                $0.kind == "expense" && $0.scheduledDate >= start && $0.scheduledDate < end
                    && $0.paidOrReceivedAmountMinorUnits < $0.scheduledAmountMinorUnits
                    && !$0.isCancelled && !$0.isExcluded
            }, sortBy: [SortDescriptor(\.scheduledDate), SortDescriptor(\.occurrenceIdentity)])
        let pageSize = 128
        query.fetchLimit = pageSize
        var rows: [MonthlyTransactionV2] = []
        while true {
            let page = try context.fetch(query)
            for row in page {
                let flexible = row.wholeMonthExpense ?? (row.recurringTransactionID.map(flexibleIDs.contains) ?? false)
                guard !flexible else { continue }
                rows.append(row)
                if rows.count == limit { return rows }
            }
            if page.count < pageSize { return rows }
            query.fetchOffset = (query.fetchOffset ?? 0) + pageSize
        }
    }

    func allTransactions(periodKey: Int) throws -> [MonthlyTransactionV2] {
        let descriptor = FetchDescriptor<MonthlyTransactionV2>(
            predicate: #Predicate { $0.periodKey == periodKey },
            sortBy: [SortDescriptor(\.scheduledDate), SortDescriptor(\.id)]
        )
        return try context.fetch(descriptor)
    }

    func transaction(occurrenceIdentity: String) throws -> MonthlyTransactionV2? {
        var descriptor = FetchDescriptor<MonthlyTransactionV2>(
            predicate: #Predicate { $0.occurrenceIdentity == occurrenceIdentity }
        )
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    func insert(_ transaction: MonthlyTransactionV2) {
        context.insert(transaction)
    }
}

@MainActor
final class MonthlySummaryV2Repository {
    private let context: ModelContext

    init(context: ModelContext) {
        self.context = context
    }

    func summary(periodKey: Int) throws -> MonthlySummaryV2? {
        var descriptor = FetchDescriptor<MonthlySummaryV2>(
            predicate: #Predicate { $0.periodKey == periodKey }
        )
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    func summaries(limit: Int = 1000) throws -> [MonthlySummaryV2] {
        var descriptor = FetchDescriptor<MonthlySummaryV2>(
            sortBy: [SortDescriptor(\.periodKey)]
        )
        descriptor.fetchLimit = max(1, limit)
        return try context.fetch(descriptor)
    }

    func allSummaries() throws -> [MonthlySummaryV2] {
        let descriptor = FetchDescriptor<MonthlySummaryV2>(
            sortBy: [SortDescriptor(\.periodKey)]
        )
        return try context.fetch(descriptor)
    }

    func summaryOrCreate(periodKey: Int, periodID: UUID) throws -> MonthlySummaryV2 {
        if let existing = try summary(periodKey: periodKey) {
            return existing
        }

        let newSummary = MonthlySummaryV2(periodKey: periodKey, periodID: periodID)
        context.insert(newSummary)
        return newSummary
    }
}

@MainActor
final class SpendAccountV2Repository {
    private let context: ModelContext

    init(context: ModelContext) {
        self.context = context
    }

    func accounts(limit: Int = 100) throws -> [SpendAccountV2] {
        var descriptor = FetchDescriptor<SpendAccountV2>(
            sortBy: [SortDescriptor(\.name), SortDescriptor(\.id)]
        )
        descriptor.fetchLimit = max(1, limit)
        return try context.fetch(descriptor)
    }

    func allAccounts() throws -> [SpendAccountV2] {
        let descriptor = FetchDescriptor<SpendAccountV2>(
            sortBy: [SortDescriptor(\.name), SortDescriptor(\.id)]
        )
        return try context.fetch(descriptor)
    }

    func account(id: UUID) throws -> SpendAccountV2? {
        var descriptor = FetchDescriptor<SpendAccountV2>(
            predicate: #Predicate { $0.id == id }
        )
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    func primaryAccount() throws -> SpendAccountV2? {
        var descriptor = FetchDescriptor<SpendAccountV2>(
            predicate: #Predicate { $0.isPrimary }
        )
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    func hasAnyAccount() throws -> Bool {
        var descriptor = FetchDescriptor<SpendAccountV2>()
        descriptor.fetchLimit = 1
        return try !context.fetch(descriptor).isEmpty
    }

    func movements(accountID: UUID, limit: Int? = nil, offset: Int = 0) throws -> [AccountMovementV2] {
        var descriptor = FetchDescriptor<AccountMovementV2>(
            predicate: #Predicate { $0.accountID == accountID },
            sortBy: [SortDescriptor(\.occurredAt, order: .reverse), SortDescriptor(\.effectID)]
        )
        descriptor.fetchOffset = offset
        descriptor.fetchLimit = limit
        return try context.fetch(descriptor)
    }
}

@MainActor
final class CreditAccountV2Repository {
    private let context: ModelContext

    init(context: ModelContext) {
        self.context = context
    }

    func accounts(limit: Int = 100) throws -> [CreditAccountV2] {
        var descriptor = FetchDescriptor<CreditAccountV2>(
            sortBy: [SortDescriptor(\.name), SortDescriptor(\.id)]
        )
        descriptor.fetchLimit = max(1, limit)
        return try context.fetch(descriptor)
    }

    func allAccounts() throws -> [CreditAccountV2] {
        let descriptor = FetchDescriptor<CreditAccountV2>(
            sortBy: [SortDescriptor(\.name), SortDescriptor(\.id)]
        )
        return try context.fetch(descriptor)
    }

    func variations(in month: Date) throws -> [UUID: Decimal] {
        let start = month.monthStart
        let end = start.nextMonthStart
        var descriptor = FetchDescriptor<CreditMovementV2>(predicate: #Predicate {
            $0.occurredAt >= start && $0.occurredAt < end && $0.kind != "openingBalance"
        })
        descriptor.propertiesToFetch = [\.creditAccountID, \.amountMinorUnits, \.currencyCode]
        var totals: [UUID: Decimal] = [:]
        try context.enumerate(descriptor, batchSize: 200) { movement in
            totals[movement.creditAccountID, default: 0] += MoneyV2Value(minorUnits: movement.amountMinorUnits,
                currencyCode: movement.currencyCode, minorUnitScale: 2).decimalValue
        }
        return totals
    }

    func account(id: UUID) throws -> CreditAccountV2? {
        var descriptor = FetchDescriptor<CreditAccountV2>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    func movements(accountID: UUID, limit: Int = 200) throws -> [CreditMovementV2] {
        var descriptor = FetchDescriptor<CreditMovementV2>(
            predicate: #Predicate { $0.creditAccountID == accountID },
            sortBy: [SortDescriptor(\.occurredAt), SortDescriptor(\.effectID)]
        )
        descriptor.fetchLimit = max(1, limit)
        return try context.fetch(descriptor)
    }

    func history(accountID: UUID, offset: Int, limit: Int) throws -> [CreditMovementV2] {
        var descriptor = FetchDescriptor<CreditMovementV2>(
            predicate: #Predicate { $0.creditAccountID == accountID && $0.kind != "openingBalance" },
            sortBy: [SortDescriptor(\.occurredAt, order: .reverse), SortDescriptor(\.effectID)])
        descriptor.fetchOffset = max(0, offset)
        descriptor.fetchLimit = max(1, limit)
        return try context.fetch(descriptor)
    }

    func summary(for account: CreditAccountV2, calendar: Calendar, now: Date) throws -> CreditPeriodSummary {
        let id = account.id
        let current = calendar.dateInterval(of: .month, for: now)!.start
        let start = calendar.date(byAdding: .month, value: -11, to: current)!
        var earliest = FetchDescriptor<CreditMovementV2>(predicate: #Predicate { $0.creditAccountID == id },
            sortBy: [SortDescriptor(\.occurredAt)])
        earliest.fetchLimit = 1
        let first = try context.fetch(earliest).first?.occurredAt ?? account.balanceUpdatedAt
        let firstMonth = calendar.dateInterval(of: .month, for: first)!.start
        var recent = FetchDescriptor<CreditMovementV2>(predicate: #Predicate {
            $0.creditAccountID == id && $0.occurredAt >= start && $0.kind != "openingBalance"
        })
        recent.propertiesToFetch = [\.amountMinorUnits, \.kind, \.occurredAt]
        var changes: [Date: Int64] = [:]
        var balance = account.currentBalanceMinorUnits
        var result = CreditPeriodSummary()
        var latest = FetchDescriptor<CreditMovementV2>(predicate: #Predicate { $0.creditAccountID == id },
            sortBy: [SortDescriptor(\.occurredAt, order: .reverse)])
        latest.fetchLimit = 1
        let last = try context.fetch(latest).first?.occurredAt ?? current
        let firstYear = calendar.component(.year, from: min(first, current))
        let lastYear = calendar.component(.year, from: max(last, current))
        result.years = Array((firstYear...lastYear).reversed())
        let since = calendar.date(byAdding: .month, value: -2, to: current)!
        try context.enumerate(recent, batchSize: 200) { movement in
            let month = calendar.dateInterval(of: .month, for: movement.occurredAt)!.start
            let amount = movement.amountMinorUnits
            if month > current {
                balance -= amount
                return
            }
            changes[month, default: 0] += amount
            if month >= since && movement.kind == "payment" { result.paidLastThreeMonths += abs(amount) }
            if month == current {
                if amount > 0 && movement.kind != "adjustment" { result.increase += amount }
                if movement.kind == "payment" { result.paid += abs(amount) }
            }
        }
        result.variation = changes[current] ?? 0
        // Walk back from the persisted balance, without reading the older ledger.
        var cursor = current
        while cursor >= max(start, min(firstMonth, current)) {
            result.closingBalances[cursor] = balance
            balance -= changes[cursor] ?? 0
            cursor = calendar.date(byAdding: .month, value: -1, to: cursor)!
        }
        return result
    }

    func allMovements(accountID: UUID) throws -> [CreditMovementV2] {
        let descriptor = FetchDescriptor<CreditMovementV2>(
            predicate: #Predicate { $0.creditAccountID == accountID },
            sortBy: [SortDescriptor(\.occurredAt), SortDescriptor(\.effectID)]
        )
        return try context.fetch(descriptor)
    }
}

@MainActor
final class SavingAccountV2Repository {
    private let context: ModelContext

    init(context: ModelContext) {
        self.context = context
    }

    func accounts(limit: Int = 100) throws -> [SavingAccountV2] {
        var descriptor = FetchDescriptor<SavingAccountV2>(
            sortBy: [SortDescriptor(\.name), SortDescriptor(\.id)]
        )
        descriptor.fetchLimit = max(1, limit)
        return try context.fetch(descriptor)
    }

    func allAccounts() throws -> [SavingAccountV2] {
        let descriptor = FetchDescriptor<SavingAccountV2>(
            sortBy: [SortDescriptor(\.name), SortDescriptor(\.id)]
        )
        return try context.fetch(descriptor)
    }

    func variations(in month: Date) throws -> [UUID: Decimal] {
        let start = month.monthStart
        let end = start.nextMonthStart
        var descriptor = FetchDescriptor<SavingMovementV2>(predicate: #Predicate {
            $0.occurredAt >= start && $0.occurredAt < end && $0.kind != "openingBalance"
        })
        descriptor.propertiesToFetch = [\.savingAccountID, \.amountMinorUnits, \.currencyCode]
        var totals: [UUID: Decimal] = [:]
        try context.enumerate(descriptor, batchSize: 200) { movement in
            totals[movement.savingAccountID, default: 0] += MoneyV2Value(minorUnits: movement.amountMinorUnits,
                currencyCode: movement.currencyCode, minorUnitScale: 2).decimalValue
        }
        return totals
    }

    func account(id: UUID) throws -> SavingAccountV2? {
        var descriptor = FetchDescriptor<SavingAccountV2>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    func movements(accountID: UUID, limit: Int = 200) throws -> [SavingMovementV2] {
        var descriptor = FetchDescriptor<SavingMovementV2>(
            predicate: #Predicate { $0.savingAccountID == accountID },
            sortBy: [SortDescriptor(\.occurredAt), SortDescriptor(\.effectID)]
        )
        descriptor.fetchLimit = max(1, limit)
        return try context.fetch(descriptor)
    }

    func history(accountID: UUID, offset: Int, limit: Int) throws -> [SavingMovementV2] {
        var descriptor = FetchDescriptor<SavingMovementV2>(
            predicate: #Predicate { $0.savingAccountID == accountID && $0.kind != "openingBalance" },
            sortBy: [SortDescriptor(\.occurredAt, order: .reverse), SortDescriptor(\.effectID)])
        descriptor.fetchOffset = max(0, offset)
        descriptor.fetchLimit = max(1, limit)
        return try context.fetch(descriptor)
    }

    func summary(for account: SavingAccountV2, calendar: Calendar, now: Date) throws -> SavingPeriodSummary {
        let id = account.id
        let current = calendar.dateInterval(of: .month, for: now)!.start
        let start = calendar.date(byAdding: .month, value: -11, to: current)!
        var earliest = FetchDescriptor<SavingMovementV2>(predicate: #Predicate { $0.savingAccountID == id },
            sortBy: [SortDescriptor(\.occurredAt)])
        earliest.fetchLimit = 1
        let first = try context.fetch(earliest).first?.occurredAt ?? account.balanceUpdatedAt
        let firstMonth = calendar.dateInterval(of: .month, for: first)!.start
        var recent = FetchDescriptor<SavingMovementV2>(predicate: #Predicate {
            $0.savingAccountID == id && $0.occurredAt >= start && $0.kind != "openingBalance"
        })
        recent.propertiesToFetch = [\.amountMinorUnits, \.kind, \.occurredAt]
        var changes: [Date: Int64] = [:]
        var balance = account.currentBalanceMinorUnits
        var result = SavingPeriodSummary()
        try context.enumerate(recent, batchSize: 200) { movement in
            let month = calendar.dateInterval(of: .month, for: movement.occurredAt)!.start
            let amount = movement.amountMinorUnits
            if month > current {
                balance -= amount
                return
            }
            changes[month, default: 0] += amount
            if month == current {
                if movement.kind == "deposit" || movement.kind == "transferIn" { result.deposits += abs(amount) }
                if movement.kind == "withdrawal" || movement.kind == "transferOut" { result.withdrawals += abs(amount) }
            }
        }
        result.variation = changes[current] ?? 0
        // Walk back from the persisted balance, without reading the older ledger.
        var cursor = current
        while cursor >= max(start, min(firstMonth, current)) {
            result.closingBalances[cursor] = balance
            balance -= changes[cursor] ?? 0
            cursor = calendar.date(byAdding: .month, value: -1, to: cursor)!
        }
        return result
    }
}

@MainActor
final class PlanningV2Repository {
    private let context: ModelContext

    init(context: ModelContext) {
        self.context = context
    }

    func plannings(limit: Int? = 100) throws -> [PlanningV2] {
        var descriptor = FetchDescriptor<PlanningV2>(
            sortBy: [SortDescriptor(\.updatedAt, order: .reverse), SortDescriptor(\.id)]
        )
        descriptor.fetchLimit = limit.map { max(1, $0) }
        return try context.fetch(descriptor)
    }

    func planning(id: UUID) throws -> PlanningV2? {
        var descriptor = FetchDescriptor<PlanningV2>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    func items(planningID: UUID, limit: Int = 100, offset: Int = 0) throws -> [PlanningItemV2] {
        var descriptor = FetchDescriptor<PlanningItemV2>(
            predicate: #Predicate { $0.planningID == planningID },
            sortBy: [SortDescriptor(\.sortOrder), SortDescriptor(\.createdAt), SortDescriptor(\.id)]
        )
        descriptor.fetchLimit = max(1, limit)
        descriptor.fetchOffset = max(0, offset)
        return try context.fetch(descriptor)
    }

    func movements(planningID: UUID, limit: Int = 200, offset: Int = 0) throws -> [PlanningMovementV2] {
        var descriptor = FetchDescriptor<PlanningMovementV2>(
            predicate: #Predicate { $0.planningID == planningID },
            sortBy: [SortDescriptor(\.occurredAt), SortDescriptor(\.effectID)]
        )
        descriptor.fetchLimit = max(1, limit)
        descriptor.fetchOffset = max(0, offset)
        return try context.fetch(descriptor)
    }
}

@MainActor
final class RecurringTransactionV2Repository {
    private let context: ModelContext

    init(context: ModelContext) {
        self.context = context
    }

    func transactions(status: String? = nil, limit: Int? = nil) throws -> [RecurringTransactionV2] {
        var descriptor = FetchDescriptor<RecurringTransactionV2>(
            sortBy: [SortDescriptor(\.kind), SortDescriptor(\.descriptionText), SortDescriptor(\.id)]
        )
        if let status {
            descriptor.predicate = #Predicate { $0.status == status }
        } else {
            descriptor.predicate = #Predicate { $0.status != "deleted" }
        }
        descriptor.fetchLimit = limit.map { max(1, $0) }
        return try context.fetch(descriptor)
    }

    func transaction(id: UUID) throws -> RecurringTransactionV2? {
        var descriptor = FetchDescriptor<RecurringTransactionV2>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }
}

@MainActor
final class DatabaseV2RepositoryContext {
    private let context: ModelContext
    let periods: MonthlyPeriodV2Repository
    let transactions: MonthlyTransactionV2Repository
    let summaries: MonthlySummaryV2Repository
    let spendAccounts: SpendAccountV2Repository
    let creditAccounts: CreditAccountV2Repository
    let savingAccounts: SavingAccountV2Repository
    let plannings: PlanningV2Repository
    let recurringTransactions: RecurringTransactionV2Repository

    init(context: ModelContext) {
        self.context = context
        self.periods = MonthlyPeriodV2Repository(context: context)
        self.transactions = MonthlyTransactionV2Repository(context: context)
        self.summaries = MonthlySummaryV2Repository(context: context)
        self.spendAccounts = SpendAccountV2Repository(context: context)
        self.creditAccounts = CreditAccountV2Repository(context: context)
        self.savingAccounts = SavingAccountV2Repository(context: context)
        self.plannings = PlanningV2Repository(context: context)
        self.recurringTransactions = RecurringTransactionV2Repository(context: context)
    }

    func save() throws {
        try context.save()
    }
}
