import Foundation
import SwiftData

/// Derived values only. Ledger entries remain the source of truth.
/// Call in the same context before saving a financial mutation.
/// Live reads fall back to the ledger while there are unsaved changes.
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

/// Both explicit saves and SwiftData autosaves go through the same hook.
/// A separate, read-only view of the committed store supplies the old owners.
@MainActor
final class LedgerMaintenance: NSObject {
    private weak var context: ModelContext?

    init(context: ModelContext) {
        self.context = context
        super.init()
        NotificationCenter.default.addObserver(self, selector: #selector(prepareSave),
                                               name: ModelContext.willSave, object: context)
    }

    @objc private func prepareSave(_ notification: Notification) {
        guard let context, !Self.prepared.contains(ObjectIdentifier(context)) else { return }
        do {
            try Self.prepare(context)
        } catch {
            // Autosave has no throwing delegate. Discard its pending financial
            // unit if maintenance fails, so a partial ledger cannot commit.
            context.rollback()
            Self.readsEnabled = false
            print("Ledger maintenance: \(error)")
        }
    }

    static var readsEnabled = true
    private static var prepared = Set<ObjectIdentifier>()

    /// Commit principal rows, history and projections as one financial unit.
    /// Flush unrelated pending edits before opening this operation.
    static func transaction(in context: ModelContext, _ change: () throws -> Void) throws {
        if context.hasChanges { try save(context) }
        do {
            try change()
            if context.hasChanges { try save(context) }
        } catch {
            context.rollback()
            throw error
        }
    }

    private static func save(_ context: ModelContext) throws {
        try prepare(context)
        let id = ObjectIdentifier(context)
        prepared.insert(id)
        defer { prepared.remove(id) }
        try context.save()
    }

    static func prepare(_ context: ModelContext) throws {
        var affected = PersistedBalanceMaintenance.affected(in: context)
        let updated = context.changedModelsArray + context.deletedModelsArray
        var changes = context.insertedModelsArray + updated
        let committed = ModelContext(context.container)
        let inserted = Set(context.insertedModelsArray.map(\.persistentModelID))
        for model in updated where !inserted.contains(model.persistentModelID) {
            switch model {
            case is AccountMovement, is CreditMovement, is SavingMovement,
                 is MoneyTransaction, is ExpensePayment, is RecurrenceExclusion:
                let old = committed.model(for: model.persistentModelID)
                switch old {
                case let entry as AccountMovement: affected.spend.insert(entry.accountID)
                case let entry as CreditMovement: affected.credit.insert(entry.creditID)
                case let entry as SavingMovement: affected.saving.insert(entry.savingID)
                default: changes.append(old)
                }
            default: break
            }
        }
        try MonthlyStore.invalidate(changes, in: context)
        try PersistedBalanceMaintenance.reconcile(affected, in: context)
    }
}

/// Only for complete, present-day balances. Historical slices and editor
/// previews must always evaluate the supplied subset directly.
@MainActor
protocol LedgerAccount: PersistentModel {
    associatedtype Entry
    var persistedBalance: Double? { get }
    func balance(with movements: [Entry]) -> Double
}

extension SpendAccount: LedgerAccount { typealias Entry = AccountMovement }
extension SavingAccount: LedgerAccount { typealias Entry = SavingMovement }
extension CreditAccount: LedgerAccount { typealias Entry = CreditMovement }

extension LedgerAccount {
    func currentBalance(with entries: @autoclosure () -> [Entry]) -> Double {
        if LedgerMaintenance.readsEnabled, modelContext?.hasChanges == false, let persistedBalance {
            return persistedBalance
        }
        return balance(with: entries())
    }
}
