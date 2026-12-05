import Foundation
import SwiftData

@MainActor
final class AuditLogServiceV2 {
    private let context: ModelContext

    init(context: ModelContext) {
        self.context = context
    }

    /// Appends an audit event to the current transaction.
    /// The caller owns the final context.save(), allowing the audit event
    /// to commit atomically with the financial effects it describes.
    @discardableResult
    func append(
        eventIdentity: String,
        date: Date,
        action: String,
        title: String,
        details: String? = nil,
        note: String? = nil,
        amountMinorUnits: Int64? = nil,
        balanceAfterMinorUnits: Int64? = nil,
        accountID: UUID? = nil,
        relatedAccountID: UUID? = nil,
        transactionID: UUID? = nil,
        paymentHistoryID: UUID? = nil,
        creditID: UUID? = nil,
        savingID: UUID? = nil,
        operationID: String? = nil
    ) throws -> AuditLogEntryV2 {
        if let existing = try existing(eventIdentity: eventIdentity) {
            return existing
        }

        let entry = AuditLogEntryV2(
            eventIdentity: eventIdentity,
            date: date,
            action: action,
            title: title,
            details: details,
            note: note,
            amountMinorUnits: amountMinorUnits,
            balanceAfterMinorUnits: balanceAfterMinorUnits,
            accountID: accountID,
            relatedAccountID: relatedAccountID,
            transactionID: transactionID,
            paymentHistoryID: paymentHistoryID,
            creditID: creditID,
            savingID: savingID,
            operationID: operationID
        )
        context.insert(entry)
        return entry
    }

    private func existing(eventIdentity: String) throws -> AuditLogEntryV2? {
        var descriptor = FetchDescriptor<AuditLogEntryV2>(
            predicate: #Predicate { $0.eventIdentity == eventIdentity }
        )
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }
}
