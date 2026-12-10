import Foundation
import SwiftData

struct SpendAccountV2Reconciliation: Equatable, Sendable {
    let accountID: UUID
    let persistedBalanceMinorUnits: Int64
    let reconstructedBalanceMinorUnits: Int64

    var isConsistent: Bool {
        persistedBalanceMinorUnits == reconstructedBalanceMinorUnits
    }
}

@MainActor
final class DataIntegrityServiceV2 {
    private let context: ModelContext

    init(context: ModelContext) {
        self.context = context
    }

    func reconcileSpendAccount(id: UUID) throws -> SpendAccountV2Reconciliation {
        guard let account = try spendAccount(id: id) else {
            throw DataIntegrityServiceV2Error.accountNotFound(id)
        }

        let movements = try accountMovements(accountID: id)
        let reconstructed = account.initialBalanceMinorUnits
            + movements.reduce(0) { $0 + $1.amountMinorUnits }

        return SpendAccountV2Reconciliation(
            accountID: id,
            persistedBalanceMinorUnits: account.currentBalanceMinorUnits,
            reconstructedBalanceMinorUnits: reconstructed
        )
    }

    func rebuildSpendAccount(id: UUID, updatedAt: Date = .now) throws {
        guard let account = try spendAccount(id: id) else {
            throw DataIntegrityServiceV2Error.accountNotFound(id)
        }

        let movements = try accountMovements(accountID: id)
        account.currentBalanceMinorUnits = account.initialBalanceMinorUnits
            + movements.reduce(0) { $0 + $1.amountMinorUnits }
        account.balanceVersion += 1
        account.balanceUpdatedAt = updatedAt
        try context.save()
    }

    private func spendAccount(id: UUID) throws -> SpendAccountV2? {
        var descriptor = FetchDescriptor<SpendAccountV2>(
            predicate: #Predicate { $0.id == id }
        )
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    private func accountMovements(accountID: UUID) throws -> [AccountMovementV2] {
        let descriptor = FetchDescriptor<AccountMovementV2>(
            predicate: #Predicate { $0.accountID == accountID },
            sortBy: [SortDescriptor(\.occurredAt)]
        )
        return try context.fetch(descriptor)
    }
}

enum DataIntegrityServiceV2Error: Error, Equatable {
    case accountNotFound(UUID)
}
