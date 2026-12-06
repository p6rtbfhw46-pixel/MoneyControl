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
        occurredAt: Date = .now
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
        try saveOrRollback()
    }

    func recordSavingMovement(
        accountID: UUID,
        amountMinorUnits: Int64,
        kind: String,
        operationID: String,
        effectID: String,
        occurredAt: Date = .now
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
        try saveOrRollback()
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
}
