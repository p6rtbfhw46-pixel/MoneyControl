import Foundation
import SwiftData

/// Derived values only. Ledger entries remain the source of truth.
/// Call in the same context before saving a financial mutation.
/// Reads must not rely on these fields until all mutation paths are integrated.
@MainActor
enum PersistedBalanceMaintenance {
    static func reconcileSpendAccount(_ id: UUID, in context: ModelContext) throws {
        let accounts = try context.fetch(FetchDescriptor<SpendAccount>(
            predicate: #Predicate { $0.id == id }
        ))
        guard !accounts.isEmpty else { return }
        let movements = try context.fetch(FetchDescriptor<AccountMovement>(
            predicate: #Predicate { $0.accountID == id }
        ))
        for account in accounts {
            let balance = account.balance(with: movements)
            if account.persistedBalance != balance { account.persistedBalance = balance }
        }
    }

    static func reconcileCreditAccount(_ id: UUID, in context: ModelContext) throws {
        let accounts = try context.fetch(FetchDescriptor<CreditAccount>(
            predicate: #Predicate { $0.id == id }
        ))
        guard !accounts.isEmpty else { return }
        let movements = try context.fetch(FetchDescriptor<CreditMovement>(
            predicate: #Predicate { $0.creditID == id }
        ))
        for account in accounts {
            let balance = account.balance(with: movements)
            if account.persistedBalance != balance { account.persistedBalance = balance }
        }
    }

    static func reconcileSavingAccount(_ id: UUID, in context: ModelContext) throws {
        let accounts = try context.fetch(FetchDescriptor<SavingAccount>(
            predicate: #Predicate { $0.id == id }
        ))
        guard !accounts.isEmpty else { return }
        let movements = try context.fetch(FetchDescriptor<SavingMovement>(
            predicate: #Predicate { $0.savingID == id }
        ))
        for account in accounts {
            let balance = account.balance(with: movements)
            if account.persistedBalance != balance { account.persistedBalance = balance }
        }
    }

    /// Capture affected accounts before changes, then union with affected
    /// accounts after changes. Moving an entry between accounts must update both.
    struct Affected {
        var spend = Set<UUID>()
        var credit = Set<UUID>()
        var saving = Set<UUID>()

        mutating func include(_ other: Affected) {
            spend.formUnion(other.spend)
            credit.formUnion(other.credit)
            saving.formUnion(other.saving)
        }
    }

    static func affected(in context: ModelContext) -> Affected {
        var result = Affected()
        let changes = context.insertedModelsArray + context.changedModelsArray + context.deletedModelsArray
        for model in changes {
            switch model {
            case let account as SpendAccount: result.spend.insert(account.id)
            case let account as CreditAccount: result.credit.insert(account.id)
            case let account as SavingAccount: result.saving.insert(account.id)
            case let movement as AccountMovement:
                result.spend.insert(movement.accountID)
                if let related = movement.relatedAccountID { result.spend.insert(related) }
            case let movement as CreditMovement: result.credit.insert(movement.creditID)
            case let movement as SavingMovement: result.saving.insert(movement.savingID)
            default: break
            }
        }
        return result
    }

    static func reconcile(_ affected: Affected, in context: ModelContext) throws {
        for id in affected.spend { try reconcileSpendAccount(id, in: context) }
        for id in affected.credit { try reconcileCreditAccount(id, in: context) }
        for id in affected.saving { try reconcileSavingAccount(id, in: context) }
    }

    /// Rebuild after import, initial setup or explicit repair. Ordinary writes
    /// should use the targeted functions, including both sides of transfers.
    static func reconcileAll(in context: ModelContext) throws {
        let spendIDs = try context.fetch(FetchDescriptor<SpendAccount>()).map(\.id)
        let creditIDs = try context.fetch(FetchDescriptor<CreditAccount>()).map(\.id)
        let savingIDs = try context.fetch(FetchDescriptor<SavingAccount>()).map(\.id)
        for id in spendIDs { try reconcileSpendAccount(id, in: context) }
        for id in creditIDs { try reconcileCreditAccount(id, in: context) }
        for id in savingIDs { try reconcileSavingAccount(id, in: context) }
    }
}
