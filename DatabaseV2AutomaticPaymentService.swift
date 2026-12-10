import Foundation
import SwiftData

@MainActor
final class AutomaticPaymentServiceV2 {
    private let context: ModelContext

    init(context: ModelContext) {
        self.context = context
    }

    @discardableResult
    func settleDueTransactions(now: Date = .now) throws -> Int {
        let descriptor = FetchDescriptor<MonthlyTransactionV2>(
            predicate: #Predicate {
                $0.isAutomatic
                    && $0.scheduledDate <= now
                    && $0.status != "paid"
                    && !$0.isExcluded
                    && !$0.isCancelled
            },
            sortBy: [SortDescriptor(\.scheduledDate), SortDescriptor(\.occurrenceIdentity)]
        )
        let due = try context.fetch(descriptor)
        var settled = 0

        for transaction in due {
            guard let accountID = transaction.accountID else { continue }
            let remaining = transaction.scheduledAmountMinorUnits - transaction.paidOrReceivedAmountMinorUnits
            guard remaining > 0 else { continue }

            let operationID = "automatic::\(transaction.occurrenceIdentity)"
            let effectID = "automatic-effect::\(transaction.occurrenceIdentity)"
            try PaymentServiceV2(context: context).recordPayment(
                transactionID: transaction.id,
                accountID: accountID,
                amountMinorUnits: remaining,
                operationID: operationID,
                effectID: effectID,
                occurredAt: min(now, transaction.scheduledDate)
            )
            settled += 1
        }

        return settled
    }
}
