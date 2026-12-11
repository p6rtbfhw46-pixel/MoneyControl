import Foundation
import SwiftData

@MainActor
final class MonthlySummaryServiceV2 {
    private let context: ModelContext

    init(context: ModelContext) {
        self.context = context
    }

    func rebuildSummary(
        periodKey: Int,
        openingBalanceMinorUnits: Int64? = nil,
        updatedAt: Date = .now,
        persist: Bool = true
    ) throws {
        let transactionDescriptor = FetchDescriptor<MonthlyTransactionV2>(
            predicate: #Predicate { $0.periodKey == periodKey && !$0.isExcluded && !$0.isCancelled }
        )
        let transactions = try context.fetch(transactionDescriptor)

        guard let period = try period(periodKey: periodKey) else {
            throw MonthlySummaryServiceV2Error.periodNotFound(periodKey)
        }

        let summary = try summary(periodKey: periodKey, periodID: period.id)
        if let openingBalanceMinorUnits {
            summary.openingBalanceMinorUnits = openingBalanceMinorUnits
        }
        let attributedIncome = try context.fetch(FetchDescriptor<MonthlyTransactionV2>(
            predicate: #Predicate { $0.kind == "income" && $0.budgetPeriodKey == periodKey &&
                $0.periodKey != periodKey && !$0.isExcluded && !$0.isCancelled }
        ))
        summary.projectedIncomeMinorUnits = (transactions + attributedIncome)
            .filter { $0.kind.lowercased() == "income" && ($0.budgetPeriodKey ?? $0.periodKey) == periodKey }
            .reduce(0) { $0 + $1.scheduledAmountMinorUnits }
        summary.receivedIncomeMinorUnits = transactions
            .filter { $0.kind.lowercased() == "income" }
            .reduce(0) { $0 + min($1.paidOrReceivedAmountMinorUnits, $1.scheduledAmountMinorUnits) }
        summary.projectedExpensesMinorUnits = transactions
            .filter { $0.kind.lowercased() != "income" }
            .reduce(0) { $0 + $1.scheduledAmountMinorUnits }
        summary.paidExpensesMinorUnits = transactions
            .filter { $0.kind.lowercased() != "income" }
            .reduce(0) { $0 + min($1.paidOrReceivedAmountMinorUnits, $1.scheduledAmountMinorUnits) }
        summary.unpaidExpensesMinorUnits = max(
            0,
            summary.projectedExpensesMinorUnits - summary.paidExpensesMinorUnits
        )
        summary.needsMinorUnits = total(for: transactions, category: "needs")
        summary.wantsMinorUnits = total(for: transactions, category: "wants")
        summary.savingsAndDebtMinorUnits = total(for: transactions, category: "savings")
            + total(for: transactions, category: "savingsanddebt")
        summary.projectedClosingBalanceMinorUnits =
            summary.openingBalanceMinorUnits
            + summary.projectedIncomeMinorUnits
            - summary.projectedExpensesMinorUnits
        summary.actualClosingBalanceMinorUnits =
            summary.openingBalanceMinorUnits
            + (summary.cashMovementMinorUnits ?? (summary.receivedIncomeMinorUnits - summary.paidExpensesMinorUnits))
        summary.calculationVersion += 1
        summary.isDirty = false
        summary.lastUpdatedAt = updatedAt

        if persist {
            try context.save()
        }
    }

    private func total(
        for transactions: [MonthlyTransactionV2],
        category: String
    ) -> Int64 {
        transactions
            .filter {
                $0.kind.lowercased() != "income"
                    && $0.category?.lowercased() == category
            }
            .reduce(0) { $0 + $1.scheduledAmountMinorUnits }
    }

    private func period(periodKey: Int) throws -> MonthlyPeriodV2? {
        var descriptor = FetchDescriptor<MonthlyPeriodV2>(
            predicate: #Predicate { $0.periodKey == periodKey }
        )
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    private func summary(periodKey: Int, periodID: UUID) throws -> MonthlySummaryV2 {
        var descriptor = FetchDescriptor<MonthlySummaryV2>(
            predicate: #Predicate { $0.periodKey == periodKey }
        )
        descriptor.fetchLimit = 1

        if let existing = try context.fetch(descriptor).first {
            return existing
        }

        let newSummary = MonthlySummaryV2(periodKey: periodKey, periodID: periodID)
        var earlier = FetchDescriptor<MonthlySummaryV2>(
            predicate: #Predicate { $0.periodKey < periodKey },
            sortBy: [SortDescriptor(\.periodKey, order: .reverse)]
        )
        earlier.fetchLimit = 1
        if let closing = try context.fetch(earlier).first?.actualClosingBalanceMinorUnits {
            newSummary.openingBalanceMinorUnits = closing
        } else {
            newSummary.openingBalanceMinorUnits = try context.fetch(FetchDescriptor<SpendAccountV2>())
                .reduce(0) { $0 + $1.initialBalanceMinorUnits }
        }
        context.insert(newSummary)
        return newSummary
    }
}

enum MonthlySummaryServiceV2Error: Error, Equatable {
    case periodNotFound(Int)
}
