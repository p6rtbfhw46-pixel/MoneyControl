import Foundation
import SwiftData

@MainActor
final class RecurrenceExclusionServiceV2 {
    private let context: ModelContext

    init(context: ModelContext) {
        self.context = context
    }

    func exclude(
        occurrenceIdentity: String,
        periodKey: Int,
        recurringTransactionID: UUID? = nil,
        transactionID: UUID? = nil,
        reason: String? = nil,
        now: Date = .now
    ) throws {
        if let existing = try exclusion(identity: occurrenceIdentity) {
            existing.status = "excluded"
            existing.reason = reason
            existing.updatedAt = now
            try context.save()
            return
        }

        let exclusion = RecurrenceExclusionV2(
            exclusionIdentity: occurrenceIdentity,
            periodKey: periodKey,
            occurrenceKey: occurrenceIdentity,
            recurringTransactionID: recurringTransactionID,
            transactionID: transactionID,
            reason: reason,
            now: now
        )
        context.insert(exclusion)

        if let transactionID, let transaction = try transaction(id: transactionID) {
            transaction.isExcluded = true
            transaction.updatedAt = now
            for key in Set([transaction.periodKey, transaction.budgetPeriodKey ?? transaction.periodKey]) {
                if try MonthlyPeriodV2Repository(context: context).period(periodKey: key) != nil {
                    try MonthlySummaryServiceV2(context: context).rebuildSummary(periodKey: key, persist: false)
                }
            }
        }

        try context.save()
    }

    func cancel(
        occurrenceIdentity: String,
        periodKey: Int,
        recurringTransactionID: UUID? = nil,
        transactionID: UUID? = nil,
        reason: String? = nil,
        now: Date = .now
    ) throws {
        if let existing = try exclusion(identity: occurrenceIdentity) {
            existing.status = "cancelled"
            existing.reason = reason
            existing.updatedAt = now
            try context.save()
            return
        }

        let exclusion = RecurrenceExclusionV2(
            exclusionIdentity: occurrenceIdentity,
            periodKey: periodKey,
            occurrenceKey: occurrenceIdentity,
            recurringTransactionID: recurringTransactionID,
            transactionID: transactionID,
            reason: reason,
            status: "cancelled",
            now: now
        )
        context.insert(exclusion)

        if let transactionID, let transaction = try transaction(id: transactionID) {
            transaction.isCancelled = true
            transaction.updatedAt = now
            for key in Set([transaction.periodKey, transaction.budgetPeriodKey ?? transaction.periodKey]) {
                if try MonthlyPeriodV2Repository(context: context).period(periodKey: key) != nil {
                    try MonthlySummaryServiceV2(context: context).rebuildSummary(periodKey: key, persist: false)
                }
            }
        }

        try context.save()
    }

    private func exclusion(identity: String) throws -> RecurrenceExclusionV2? {
        var descriptor = FetchDescriptor<RecurrenceExclusionV2>(
            predicate: #Predicate { $0.exclusionIdentity == identity }
        )
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    private func transaction(id: UUID) throws -> MonthlyTransactionV2? {
        var descriptor = FetchDescriptor<MonthlyTransactionV2>(
            predicate: #Predicate { $0.id == id }
        )
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }
}
