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
