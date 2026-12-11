import Foundation
import SwiftData

@MainActor
final class AssetMovementServiceV2 {
    private let context: ModelContext

    init(context: ModelContext) {
        self.context = context
    }

    func recordCreditMovement(
        accountID: UUID,
        amountMinorUnits: Int64,
        kind: String,
        operationID: String,
        effectID: String,
        note: String? = nil,
        occurredAt: Date = .now, persist: Bool = true
    ) throws {
        guard amountMinorUnits != 0 else {
            throw AssetMovementServiceV2Error.invalidAmount
        }
        if try creditMovement(effectID: effectID) != nil {
            return
        }
        guard let account = try creditAccount(id: accountID) else {
            throw AssetMovementServiceV2Error.creditAccountNotFound(accountID)
        }

        account.currentBalanceMinorUnits += amountMinorUnits
        account.balanceVersion += 1
        account.balanceUpdatedAt = occurredAt
        context.insert(CreditMovementV2(
            effectID: effectID,
            operationID: operationID,
            creditAccountID: accountID,
            amountMinorUnits: amountMinorUnits,
            currencyCode: account.currencyCode,
            kind: kind,
            note: note,
            occurredAt: occurredAt
        ))
        try AuditLogServiceV2(context: context).append(
            eventIdentity: "credit::\(effectID)",
            date: occurredAt,
            action: kind,
            title: "Credit movement",
            amountMinorUnits: amountMinorUnits,
            balanceAfterMinorUnits: account.currentBalanceMinorUnits,
            creditID: accountID,
            operationID: operationID
        )
        if persist { try saveOrRollback() }
    }

    func recordSavingMovement(
        accountID: UUID,
        amountMinorUnits: Int64,
        kind: String,
        operationID: String,
        effectID: String,
        note: String? = nil,
        occurredAt: Date = .now, persist: Bool = true
    ) throws {
        guard amountMinorUnits != 0 else {
            throw AssetMovementServiceV2Error.invalidAmount
        }
        if try savingMovement(effectID: effectID) != nil {
            return
        }
        guard let account = try savingAccount(id: accountID) else {
            throw AssetMovementServiceV2Error.savingAccountNotFound(accountID)
        }

        account.currentBalanceMinorUnits += amountMinorUnits
        account.balanceVersion += 1
        account.balanceUpdatedAt = occurredAt
        context.insert(SavingMovementV2(
            effectID: effectID,
            operationID: operationID,
            savingAccountID: accountID,
            amountMinorUnits: amountMinorUnits,
            currencyCode: account.currencyCode,
            kind: kind,
            note: note,
            occurredAt: occurredAt
        ))
        try AuditLogServiceV2(context: context).append(
            eventIdentity: "saving::\(effectID)",
            date: occurredAt,
            action: kind,
            title: "Saving movement",
            amountMinorUnits: amountMinorUnits,
            balanceAfterMinorUnits: account.currentBalanceMinorUnits,
            savingID: accountID,
            operationID: operationID
        )
        if persist { try saveOrRollback() }
    }

    func updateCreditMovement(
        effectID: String,
        amountMinorUnits: Int64,
        kind: String,
        operationID: String,
        note: String? = nil,
        occurredAt: Date = .now
    ) throws {
        guard amountMinorUnits != 0 else { throw AssetMovementServiceV2Error.invalidAmount }
        guard let movement = try creditMovement(effectID: effectID),
              let account = try creditAccount(id: movement.creditAccountID) else {
            throw AssetMovementServiceV2Error.creditMovementNotFound(effectID)
        }
        if movement.operationID == operationID { return }

        account.currentBalanceMinorUnits += amountMinorUnits - movement.amountMinorUnits
        account.balanceVersion += 1
        account.balanceUpdatedAt = occurredAt
        movement.amountMinorUnits = amountMinorUnits
        movement.kind = kind
        movement.note = note
        movement.operationID = operationID
        movement.occurredAt = occurredAt
        try AuditLogServiceV2(context: context).append(
            eventIdentity: "credit-update::\(operationID)",
            date: occurredAt,
            action: "creditMovementUpdated",
            title: "Credit movement updated",
            amountMinorUnits: amountMinorUnits,
            balanceAfterMinorUnits: account.currentBalanceMinorUnits,
            creditID: account.id,
            operationID: operationID
        )
        try saveOrRollback()
    }

    func deleteCreditMovement(effectID: String, operationID: String, occurredAt: Date = .now, persist: Bool = true) throws {
        guard let movement = try creditMovement(effectID: effectID),
              let account = try creditAccount(id: movement.creditAccountID) else {
            throw AssetMovementServiceV2Error.creditMovementNotFound(effectID)
        }
        account.currentBalanceMinorUnits -= movement.amountMinorUnits
        account.balanceVersion += 1
        account.balanceUpdatedAt = occurredAt
        context.delete(movement)
        try AuditLogServiceV2(context: context).append(
            eventIdentity: "credit-delete::\(operationID)",
            date: occurredAt,
            action: "creditMovementDeleted",
            title: "Credit movement deleted",
            amountMinorUnits: -movement.amountMinorUnits,
            balanceAfterMinorUnits: account.currentBalanceMinorUnits,
            creditID: account.id,
            operationID: operationID
        )
        if persist { try saveOrRollback() }
    }

    func updateSavingMovement(
        effectID: String,
        amountMinorUnits: Int64,
        kind: String,
        operationID: String,
        note: String? = nil,
        occurredAt: Date = .now
    ) throws {
        guard amountMinorUnits != 0 else { throw AssetMovementServiceV2Error.invalidAmount }
        guard let movement = try savingMovement(effectID: effectID),
              let account = try savingAccount(id: movement.savingAccountID) else {
            throw AssetMovementServiceV2Error.savingMovementNotFound(effectID)
        }
        if movement.operationID == operationID { return }

        account.currentBalanceMinorUnits += amountMinorUnits - movement.amountMinorUnits
        account.balanceVersion += 1
        account.balanceUpdatedAt = occurredAt
        movement.amountMinorUnits = amountMinorUnits
        movement.kind = kind
        movement.note = note
        movement.operationID = operationID
        movement.occurredAt = occurredAt
        try AuditLogServiceV2(context: context).append(
            eventIdentity: "saving-update::\(operationID)",
            date: occurredAt,
            action: "savingMovementUpdated",
            title: "Saving movement updated",
            amountMinorUnits: amountMinorUnits,
            balanceAfterMinorUnits: account.currentBalanceMinorUnits,
            savingID: account.id,
            operationID: operationID
        )
        try saveOrRollback()
    }

    func deleteSavingMovement(effectID: String, operationID: String, occurredAt: Date = .now, persist: Bool = true) throws {
        guard let movement = try savingMovement(effectID: effectID),
              let account = try savingAccount(id: movement.savingAccountID) else {
            throw AssetMovementServiceV2Error.savingMovementNotFound(effectID)
        }
        account.currentBalanceMinorUnits -= movement.amountMinorUnits
        account.balanceVersion += 1
        account.balanceUpdatedAt = occurredAt
        context.delete(movement)
        try AuditLogServiceV2(context: context).append(
            eventIdentity: "saving-delete::\(operationID)",
            date: occurredAt,
            action: "savingMovementDeleted",
            title: "Saving movement deleted",
            amountMinorUnits: -movement.amountMinorUnits,
            balanceAfterMinorUnits: account.currentBalanceMinorUnits,
            savingID: account.id,
            operationID: operationID
        )
        if persist { try saveOrRollback() }
    }

    private func creditAccount(id: UUID) throws -> CreditAccountV2? {
        var descriptor = FetchDescriptor<CreditAccountV2>(
            predicate: #Predicate { $0.id == id }
        )
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    private func savingAccount(id: UUID) throws -> SavingAccountV2? {
        var descriptor = FetchDescriptor<SavingAccountV2>(
            predicate: #Predicate { $0.id == id }
        )
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    func reverseLinkedEffects(paymentEffectID: String) throws {
        let linkedID = "linked::" + paymentEffectID
        let operation = "reverse::" + paymentEffectID
        if try creditMovement(effectID: linkedID) != nil {
            try deleteCreditMovement(effectID: linkedID, operationID: operation, persist: false)
        }
        if try savingMovement(effectID: linkedID) != nil {
            try deleteSavingMovement(effectID: linkedID, operationID: operation, persist: false)
        }
    }

    private func creditMovement(effectID: String) throws -> CreditMovementV2? {
        var descriptor = FetchDescriptor<CreditMovementV2>(
            predicate: #Predicate { $0.effectID == effectID }
        )
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    private func savingMovement(effectID: String) throws -> SavingMovementV2? {
        var descriptor = FetchDescriptor<SavingMovementV2>(
            predicate: #Predicate { $0.effectID == effectID }
        )
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    private func saveOrRollback() throws {
        do {
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }
}

enum AssetMovementServiceV2Error: Error, Equatable {
    case invalidAmount
    case creditAccountNotFound(UUID)
    case savingAccountNotFound(UUID)
    case creditMovementNotFound(String)
    case savingMovementNotFound(String)
}
