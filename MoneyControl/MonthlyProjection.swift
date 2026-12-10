import Foundation
import SwiftData

/// A disposable read model. The source transaction and its payments retain
/// their original IDs. No synthetic transaction enters the ledger.
@Model
final class MonthlyProjection {
    #Index<MonthlyProjection>([\.month])
    @Attribute(.unique) var month: Date
    var income: Double
    var expenses: Double
    var unpaid: Double
    var details: Data
    var calendarKey: String

    struct Occurrence: Codable, Hashable {
        let transactionID: UUID
        let month: Date
        let day: Int
        let scheduled: Double
        let paid: Double
    }

    var summary: MonthBudgetSummary {
        MonthBudgetSummary(income: income, expenses: expenses, unpaidExpenses: unpaid)
    }

    static var currentKey: String {
        "\(Calendar.current.identifier)/\(Calendar.current.timeZone.identifier)/1"
    }

    init(month: Date, summary: MonthBudgetSummary, occurrences: [Occurrence]) throws {
        self.month = month
        income = summary.income
        expenses = summary.expenses
        unpaid = summary.unpaidExpenses
        calendarKey = Self.currentKey
        details = try JSONEncoder().encode(occurrences)
    }

    func occurrences() throws -> [Occurrence] {
        try JSONDecoder().decode([Occurrence].self, from: details)
    }
}

@MainActor
enum MonthlyStore {
    static func lookup(_ date: Date, in context: ModelContext) throws -> MonthlyProjection? {
        let start = date.monthStart
        return try context.fetch(FetchDescriptor<MonthlyProjection>(
            predicate: #Predicate { $0.month == start }
        )).first
    }

    static func materialize(_ date: Date, in context: ModelContext) throws -> MonthlyProjection {
        let start = date.monthStart
        let end = start.nextMonthStart
        let previous = Calendar.current.date(byAdding: .month, value: -1, to: start) ?? start
        let existing = try lookup(start, in: context)
        if let existing, existing.calendarKey == MonthlyProjection.currentKey { return existing }

        let income = TransactionKind.income.rawValue
        let custom = BudgetAllocation.custom.rawValue
        let candidates = try context.fetch(FetchDescriptor<MoneyTransaction>(predicate: #Predicate {
            $0.monthStart < end && ($0.monthStart >= start || $0.repeatsEveryMonth ||
            $0.recurrenceType != nil || ($0.kind == income &&
            ($0.monthStart >= previous || $0.budgetAllocationType == custom)))
        }))
        let payments = try context.fetch(FetchDescriptor<ExpensePayment>(predicate: #Predicate {
            $0.monthStart >= start && $0.monthStart < end
        }))
        // A custom allocation may collect many earlier income occurrences.
        let lower = candidates.filter {
            $0.kind == income && $0.budgetAllocation == .custom && $0.budgetMonthStart?.monthStart == start
        }.map(\.monthStart.monthStart).min().map { min($0, previous) } ?? previous
        let exclusions = try context.fetch(FetchDescriptor<RecurrenceExclusion>(predicate: #Predicate {
            $0.monthStart >= lower && $0.monthStart < end
        }))
        let service = MoneyCalculationService(transactions: candidates, payments: payments, exclusions: exclusions)
        var rows: [MonthlyProjection.Occurrence] = []
        for transaction in service.visibleTransactions(in: start) where transaction.isRecurring {
            for day in transaction.occurrenceDays(in: start, exclusions: exclusions) {
                rows.append(.init(transactionID: transaction.id, month: start, day: day,
                    scheduled: transaction.scheduledAmount(in: start, occurrenceDay: day),
                    paid: service.paidAmount(for: transaction, in: start, occurrenceDay: day)))
            }
        }
        let result = try MonthlyProjection(month: start, summary: service.monthSummary(in: start), occurrences: rows)
        if let existing {
            existing.income = result.income
            existing.expenses = result.expenses
            existing.unpaid = result.unpaid
            existing.details = result.details
            existing.calendarKey = result.calendarKey
            return existing
        }
        context.insert(result)
        return result
    }

    static func invalidate(_ changes: [any PersistentModel], in context: ModelContext) throws {
        var months = Set<Date>()
        var definitions: [MoneyTransaction] = []
        for model in changes {
            switch model {
            case let transaction as MoneyTransaction:
                definitions.append(transaction)
            case let payment as ExpensePayment:
                months.insert(payment.monthStart.monthStart)
            case let exclusion as RecurrenceExclusion:
                let month = exclusion.monthStart.monthStart
                months.insert(month)
                let id = exclusion.transactionID
                let linked = try context.fetch(FetchDescriptor<MoneyTransaction>(predicate: #Predicate { $0.id == id }))
                for item in linked { months.insert(item.budgetMonth(forReceivedMonth: month)) }
            default: break
            }
        }
        guard !definitions.isEmpty || !months.isEmpty else { return }
        if definitions.isEmpty {
            for month in months {
                if let row = try lookup(month, in: context) { context.delete(row) }
            }
            return
        }
        let projections = try context.fetch(FetchDescriptor<MonthlyProjection>())
        for projection in projections {
            let month = projection.month
            let affected = definitions.contains { item in
                if item.occurs(in: month, exclusions: []) { return true }
                guard item.kind == TransactionKind.income.rawValue else { return false }
                switch item.budgetAllocation {
                case .currentMonth: return false
                case .custom: return item.budgetMonthStart?.monthStart == month
                case .nextMonth:
                    guard let prior = Calendar.current.date(byAdding: .month, value: -1, to: month) else { return false }
                    return item.occurs(in: prior, exclusions: [])
                }
            }
            if affected || months.contains(month) { context.delete(projection) }
        }
    }
}

extension MonthlyStore {
    struct DuePayment {
        let transaction: MoneyTransaction
        let month: Date
        let occurrenceDay: Int?
        let amount: Double
        let paidAt: Date
    }

    /// Take a complete snapshot before writing. A failed read must never be
    /// interpreted as an unpaid installment. The original writer remains
    /// responsible for history, account movements and linked ledgers.
    static func duePayments(through now: Date, in context: ModelContext) throws -> [DuePayment] {
        let kind = TransactionKind.expense.rawValue
        let end = now.nextMonthStart
        let definitions = try context.fetch(FetchDescriptor<MoneyTransaction>(predicate: #Predicate {
            $0.kind == kind && $0.monthStart < end && $0.autoMarkPaidOnDay &&
                ($0.repeatsEveryMonth || $0.recurrenceType != nil)
        }))
        guard let first = definitions.map(\.monthStart.monthStart).min() else { return [] }
        var result: [DuePayment] = []
        for month in MoneyCalculationService.months(from: first, through: now.monthStart) {
            let lastDay = month == now.monthStart ? Calendar.current.component(.day, from: now) : month.daysInMonth
            let next = month.nextMonthStart
            let payments = try context.fetch(FetchDescriptor<ExpensePayment>(predicate: #Predicate {
                $0.monthStart >= month && $0.monthStart < next
            }))
            let exclusions = try context.fetch(FetchDescriptor<RecurrenceExclusion>(predicate: #Predicate {
                $0.monthStart >= month && $0.monthStart < next
            }))
            let service = MoneyCalculationService(transactions: definitions, payments: payments, exclusions: exclusions)
            for item in service.visibleTransactions(in: month) where item.isRecurring && !item.isWholeMonthExpense {
                let weekly = item.recurrence == .weekly
                let days = weekly ? item.occurrenceDays(in: month, exclusions: exclusions) : [item.effectiveDay(in: month)]
                for day in days where day <= lastDay {
                    let occurrence = weekly ? day : nil
                    let scheduled = item.scheduledAmount(in: month, occurrenceDay: occurrence)
                    let paid = service.paidAmount(for: item, in: month, occurrenceDay: occurrence)
                    guard scheduled > paid else { continue }
                    result.append(DuePayment(transaction: item, month: month, occurrenceDay: occurrence,
                                             amount: scheduled - paid, paidAt: month.date(day: day)))
                }
            }
        }
        return result
    }
}

@Model
final class ProjectionWindowState {
    @Attribute(.unique) var key: String
    var lastMonth: Date

    init(month: Date) {
        key = "monthly"
        lastMonth = month
    }
}

extension MonthlyStore {
    /// Guarantee this month and the following twelve. A returning user also
    /// gets every intervening month. Advance the anchor in the same commit.
    static func ensureWindow(at date: Date, in context: ModelContext) throws {
        let now = date.monthStart
        let state = try context.fetch(FetchDescriptor<ProjectionWindowState>()).first
        let start = min(now, state?.lastMonth ?? now)
        guard let end = Calendar.current.date(byAdding: .month, value: 12, to: now) else { return }
        let existing = try context.fetch(FetchDescriptor<MonthlyProjection>(predicate: #Predicate {
            $0.month >= start && $0.month <= end
        }))
        let ready = Set(existing.filter { $0.calendarKey == MonthlyProjection.currentKey }.map(\.month))
        for month in MoneyCalculationService.months(from: start, through: end) where !ready.contains(month) {
            _ = try materialize(month, in: context)
        }
        if let state {
            if state.lastMonth != now { state.lastMonth = now }
        } else {
            context.insert(ProjectionWindowState(month: now))
        }
        if context.hasChanges { try context.save() }
    }
}
