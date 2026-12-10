import Foundation
import SwiftData

@MainActor
final class AutomaticPaymentServiceV2 {
    private let context: ModelContext

    init(context: ModelContext) {
        self.context = context
    }

    @discardableResult
    func settleDueTransactions(now: Date = .now, persist: Bool = true) throws -> Int {
        let tomorrow = Calendar.current.startOfDay(for: Calendar.current.date(byAdding: .day, value: 1, to: now)!)
        let descriptor = FetchDescriptor<MonthlyTransactionV2>(
            predicate: #Predicate {
                ($0.isAutomatic || $0.kind == "income")
                    && $0.scheduledDate < tomorrow
                    && $0.status != "paid"
                    && !$0.isExcluded
                    && !$0.isCancelled
            },
            sortBy: [SortDescriptor(\.scheduledDate), SortDescriptor(\.occurrenceIdentity)]
        )
        let due = try context.fetch(descriptor)
        var settled = 0

        do {
            var changedPeriods = Set<Int>()
            for transaction in due where try settle(transaction, now: now) {
                changedPeriods.insert(transaction.periodKey)
                settled += 1
            }
            for key in changedPeriods {
                try MonthlySummaryServiceV2(context: context).rebuildSummary(periodKey: key, persist: false)
            }
            if persist && settled > 0 { try context.save() }
        } catch {
            context.rollback()
            throw error
        }
        return settled
    }

    @discardableResult
    func settle(_ transaction: MonthlyTransactionV2, now: Date = .now, persist: Bool = false) throws -> Bool {
        guard !transaction.isExcluded, !transaction.isCancelled,
              Calendar.current.compare(transaction.scheduledDate, to: now, toGranularity: .day) != .orderedDescending,
              transaction.kind == "income" || transaction.isAutomatic else { return false }
        if transaction.accountID == nil, transaction.kind == "income" {
            let currency = transaction.currencyCode
            let accounts = try context.fetch(FetchDescriptor<SpendAccountV2>(predicate: #Predicate { $0.currencyCode == currency }, sortBy: [SortDescriptor(\.id)]))
            transaction.accountID = (accounts.first(where: { $0.isPrimary }) ?? accounts.first)?.id
        }
        guard let accountID = transaction.accountID else { return false }
        let remaining = transaction.scheduledAmountMinorUnits - transaction.paidOrReceivedAmountMinorUnits
        guard remaining > 0 else { return false }

        let operationID = "automatic::\(transaction.occurrenceIdentity)"
        let effectID = "automatic-effect::\(transaction.occurrenceIdentity)"
        try PaymentServiceV2(context: context).recordPayment(
            transactionID: transaction.id,
            accountID: accountID,
            amountMinorUnits: remaining,
            operationID: operationID,
            effectID: effectID,
            occurredAt: min(now, transaction.scheduledDate),
            persist: persist
        )
        return true
    }
}
