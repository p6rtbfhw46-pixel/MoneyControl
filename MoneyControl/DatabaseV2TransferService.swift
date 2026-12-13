import Foundation
import SwiftData

@MainActor
final class TransferServiceV2 {
    private let context: ModelContext

    init(context: ModelContext) {
        self.context = context
    }

    func transfer(
        amountMinorUnits: Int64,
        from sourceAccountID: UUID,
        to destinationAccountID: UUID,
        operationID: String,
        note: String? = nil,
        occurredAt: Date = .now
    ) throws {
        guard amountMinorUnits > 0 else {
            throw TransferServiceV2Error.invalidAmount
        }
        guard sourceAccountID != destinationAccountID else {
            throw TransferServiceV2Error.sameAccount
        }

        let debitEffectID = "\(operationID)::debit"
        let creditEffectID = "\(operationID)::credit"
        let existingDebit = try movement(effectID: debitEffectID)
        let existingCredit = try movement(effectID: creditEffectID)

        if existingDebit != nil || existingCredit != nil {
            guard existingDebit != nil, existingCredit != nil else {
                throw TransferServiceV2Error.partialOperation(operationID)
            }
            return
        }

        guard
            let source = try account(id: sourceAccountID),
            let destination = try account(id: destinationAccountID)
        else {
            throw TransferServiceV2Error.accountNotFound
        }
        guard source.currencyCode == destination.currencyCode,
              source.minorUnitScale == destination.minorUnitScale
        else {
            throw TransferServiceV2Error.currencyMismatch
        }

        guard source.currentBalanceMinorUnits >= amountMinorUnits else {
            throw TransferServiceV2Error.insufficientBalance
        }
        source.currentBalanceMinorUnits -= amountMinorUnits
        destination.currentBalanceMinorUnits += amountMinorUnits
        source.balanceVersion += 1
        destination.balanceVersion += 1
        source.balanceUpdatedAt = occurredAt
        destination.balanceUpdatedAt = occurredAt

        context.insert(AccountMovementV2(
            effectID: debitEffectID,
            operationID: operationID,
            effectRole: "transferDebit",
            accountID: sourceAccountID,
            relatedAccountID: destinationAccountID,
            amountMinorUnits: -amountMinorUnits,
            currencyCode: source.currencyCode,
            occurredAt: occurredAt,
            kind: "transfer",
            note: note
        ))
        context.insert(AccountMovementV2(
            effectID: creditEffectID,
            operationID: operationID,
            effectRole: "transferCredit",
            accountID: destinationAccountID,
            relatedAccountID: sourceAccountID,
            amountMinorUnits: amountMinorUnits,
            currencyCode: destination.currencyCode,
            occurredAt: occurredAt,
            kind: "transfer",
            note: note
        ))

        do {
            try AuditLogServiceV2(context: context).append(
                eventIdentity: "transfer::\(operationID)", date: occurredAt,
                action: AuditLogAction.accountTransfer.rawValue, title: source.name,
                details: "\(source.name) → \(destination.name)", note: note,
                amountMinorUnits: amountMinorUnits, accountID: source.id,
                relatedAccountID: destination.id, operationID: operationID
            )
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }

    private func account(id: UUID) throws -> SpendAccountV2? {
        var descriptor = FetchDescriptor<SpendAccountV2>(
            predicate: #Predicate { $0.id == id }
        )
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    private func movement(effectID: String) throws -> AccountMovementV2? {
        var descriptor = FetchDescriptor<AccountMovementV2>(
            predicate: #Predicate { $0.effectID == effectID }
        )
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }
}

enum TransferServiceV2Error: Error, Equatable {
    case invalidAmount
    case insufficientBalance
    case sameAccount
    case accountNotFound
    case currencyMismatch
    case partialOperation(String)
}
