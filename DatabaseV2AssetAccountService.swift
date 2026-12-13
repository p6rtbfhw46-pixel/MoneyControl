import Foundation
import SwiftData

@MainActor
final class AssetAccountServiceV2 {
    private let context: ModelContext

    init(context: ModelContext) {
        self.context = context
    }

    func createCreditAccount(
        name: String,
        initialDebtMinorUnits: Int64,
        currencyCode: String,
        details: String? = nil,
        creditType: String = "creditCard",
        creditLimitMinorUnits: Int64? = nil,
        status: String = "active",
        now: Date = .now
    ) throws -> CreditAccountV2 {
        let account = CreditAccountV2(
            name: name,
            currencyCode: currencyCode,
            details: details,
            creditType: creditType,
            creditLimitMinorUnits: creditLimitMinorUnits,
            status: status,
            now: now
        )
        account.currentBalanceMinorUnits = initialDebtMinorUnits
        context.insert(account)

        do {
            let operationID = "credit-opening::\(account.id.uuidString)"
            let effectID = "\(operationID)::movement"
            if initialDebtMinorUnits > 0 {
                context.insert(CreditMovementV2(
                    effectID: effectID,
                    operationID: operationID,
                    creditAccountID: account.id,
                    amountMinorUnits: initialDebtMinorUnits,
                    currencyCode: currencyCode,
                    kind: "openingBalance",
                    occurredAt: now
                ))
            }
            try AuditLogServiceV2(context: context).append(
                eventIdentity: "credit::\(effectID)",
                date: now,
                action: "creditCreated",
                title: name,
                amountMinorUnits: initialDebtMinorUnits,
                balanceAfterMinorUnits: initialDebtMinorUnits,
                creditID: account.id,
                operationID: operationID
            )
            try context.save()
            return account
        } catch {
            context.rollback()
            throw error
        }
    }

    func createSavingAccount(
        name: String,
        initialBalanceMinorUnits: Int64,
        currencyCode: String,
        details: String? = nil,
        targetAmountMinorUnits: Int64? = nil,
        status: String = "active",
        now: Date = .now
    ) throws -> SavingAccountV2 {
        let account = SavingAccountV2(
            name: name,
            currencyCode: currencyCode,
            details: details,
            targetAmountMinorUnits: targetAmountMinorUnits,
            status: status,
            now: now
        )
        account.currentBalanceMinorUnits = initialBalanceMinorUnits
        context.insert(account)

        if initialBalanceMinorUnits > 0 {
            let operationID = "saving-opening::\(account.id.uuidString)"
            let effectID = "\(operationID)::movement"
            context.insert(SavingMovementV2(
                effectID: effectID,
                operationID: operationID,
                savingAccountID: account.id,
                amountMinorUnits: initialBalanceMinorUnits,
                currencyCode: currencyCode,
                kind: "openingBalance",
                occurredAt: now
            ))
            try AuditLogServiceV2(context: context).append(
                eventIdentity: "saving::\(effectID)",
                date: now,
                action: "savingCreated",
                title: name,
                amountMinorUnits: initialBalanceMinorUnits,
                balanceAfterMinorUnits: initialBalanceMinorUnits,
                savingID: account.id,
                operationID: operationID
            )
        }

        try saveOrRollback()
        return account
    }

    func updateCreditAccount(
        id: UUID,
        name: String,
        details: String?,
        creditType: String,
        creditLimitMinorUnits: Int64?,
        status: String,
        operationID: String,
        now: Date = .now
    ) throws {
        guard let account = try fetchCredit(id: id) else {
            throw AssetAccountServiceV2Error.accountNotFound
        }
        account.name = name
        account.details = details
        account.creditType = creditType
        account.creditLimitMinorUnits = creditLimitMinorUnits
        account.status = status
        account.balanceVersion += 1
        account.balanceUpdatedAt = now
        try AuditLogServiceV2(context: context).append(
            eventIdentity: "credit-update::\(operationID)",
            date: now,
            action: "creditUpdated",
            title: name,
            amountMinorUnits: nil,
            balanceAfterMinorUnits: account.currentBalanceMinorUnits,
            creditID: id,
            operationID: operationID
        )
        try saveOrRollback()
    }

    func updateSavingAccount(
        id: UUID,
        name: String,
        details: String?,
        targetAmountMinorUnits: Int64?,
        status: String,
        operationID: String,
        now: Date = .now
    ) throws {
        guard let account = try fetchSaving(id: id) else {
            throw AssetAccountServiceV2Error.accountNotFound
        }
        account.name = name
        account.details = details
        account.targetAmountMinorUnits = targetAmountMinorUnits
        account.status = status
        account.balanceVersion += 1
        account.balanceUpdatedAt = now
        try AuditLogServiceV2(context: context).append(
            eventIdentity: "saving-update::\(operationID)",
            date: now,
            action: "savingUpdated",
            title: name,
            amountMinorUnits: nil,
            balanceAfterMinorUnits: account.currentBalanceMinorUnits,
            savingID: id,
            operationID: operationID
        )
        try saveOrRollback()
    }

    func deleteCreditAccount(id: UUID, operationID: String, now: Date = .now, confirmed: Bool = false) throws {
        guard let account = try fetchCredit(id: id) else { throw AssetAccountServiceV2Error.accountNotFound }
        guard confirmed || account.currentBalanceMinorUnits == 0 else {
            throw AssetAccountServiceV2Error.accountHasBalance(account.currentBalanceMinorUnits)
        }
        do {
            for entry in try context.fetch(FetchDescriptor<MonthlyTransactionV2>(predicate: #Predicate { $0.linkedCreditID == id })) {
                entry.linkedCreditID = nil
            }
            for series in try context.fetch(FetchDescriptor<RecurringTransactionV2>(predicate: #Predicate { $0.linkedCreditID == id })) {
                series.linkedCreditID = nil
            }
            for movement in try context.fetch(FetchDescriptor<CreditMovementV2>(predicate: #Predicate { $0.creditAccountID == id })) {
                context.delete(movement)
            }
            try AuditLogServiceV2(context: context).append(eventIdentity: "credit-delete-account::\(operationID)",
                date: now, action: "creditDeleted", title: account.name, amountMinorUnits: account.currentBalanceMinorUnits,
                balanceAfterMinorUnits: 0, creditID: id, operationID: operationID)
            context.delete(account)
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }

    func deleteSavingAccount(id: UUID, operationID: String, now: Date = .now, confirmed: Bool = false) throws {
        guard let account = try fetchSaving(id: id) else { throw AssetAccountServiceV2Error.accountNotFound }
        guard confirmed || account.currentBalanceMinorUnits == 0 else {
            throw AssetAccountServiceV2Error.accountHasBalance(account.currentBalanceMinorUnits)
        }
        do {
            for entry in try context.fetch(FetchDescriptor<PlanningMovementV2>(predicate: #Predicate { $0.savingID == id })) {
                entry.savingID = nil
                entry.savingEffectID = nil
                entry.kind = "planningOnly"
            }
            for entry in try context.fetch(FetchDescriptor<MonthlyTransactionV2>(predicate: #Predicate { $0.linkedSavingID == id })) {
                entry.linkedSavingID = nil
            }
            for series in try context.fetch(FetchDescriptor<RecurringTransactionV2>(predicate: #Predicate { $0.linkedSavingID == id })) {
                series.linkedSavingID = nil
            }
            for movement in try context.fetch(FetchDescriptor<SavingMovementV2>(predicate: #Predicate { $0.savingAccountID == id })) {
                context.delete(movement)
            }
            try AuditLogServiceV2(context: context).append(eventIdentity: "saving-delete-account::\(operationID)",
                date: now, action: "savingDeleted", title: account.name, amountMinorUnits: account.currentBalanceMinorUnits,
                balanceAfterMinorUnits: 0, savingID: id, operationID: operationID)
            context.delete(account)
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }

    private func fetchCredit(id: UUID) throws -> CreditAccountV2? {
        var descriptor = FetchDescriptor<CreditAccountV2>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    private func fetchSaving(id: UUID) throws -> SavingAccountV2? {
        var descriptor = FetchDescriptor<SavingAccountV2>(predicate: #Predicate { $0.id == id })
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

enum AssetAccountServiceV2Error: Error, Equatable {
    case accountNotFound
    case accountHasBalance(Int64)
}
