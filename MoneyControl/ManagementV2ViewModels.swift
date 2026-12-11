import Foundation
import Observation
import SwiftData

struct ManagementV2AccountRow: Identifiable, Equatable {
    let id: UUID
    let name: String
    let iconName: String
    let colorName: String
    let balanceMinorUnits: Int64
    let currencyCode: String
    let minorUnitScale: Int
    let isPrimary: Bool

    var balance: MoneyV2Value {
        MoneyV2Value(minorUnits: balanceMinorUnits, currencyCode: currencyCode, minorUnitScale: minorUnitScale)
    }
}

struct ManagementV2AssetRow: Identifiable, Equatable {
    let id: UUID
    let name: String
    let balanceMinorUnits: Int64
    let currencyCode: String
    let details: String?
    let status: String
    let creditType: String?
    let limitOrTargetMinorUnits: Int64?

    var balance: MoneyV2Value {
        MoneyV2Value(minorUnits: balanceMinorUnits, currencyCode: currencyCode, minorUnitScale: 2)
    }
}

struct ManagementV2PlanningRow: Identifiable, Equatable {
    var type: PlanningType = .other
    let id: UUID
    let name: String
    let status: String
}

@MainActor
@Observable
final class AccountsV2ViewModel {
    private let repository: SpendAccountV2Repository
    private(set) var rows: [ManagementV2AccountRow] = []
    private(set) var lastError: Error?
    private(set) var isLoading = false

    init(context: ModelContext) {
        repository = SpendAccountV2Repository(context: context)
    }

    func reload() {
        isLoading = true
        defer { isLoading = false }

        do {
            rows = try repository.accounts().map {
                ManagementV2AccountRow(
                    id: $0.id,
                    name: $0.name,
                    iconName: $0.iconName,
                    colorName: $0.colorName,
                    balanceMinorUnits: $0.currentBalanceMinorUnits,
                    currencyCode: $0.currencyCode,
                    minorUnitScale: $0.minorUnitScale,
                    isPrimary: $0.isPrimary
                )
            }
            lastError = nil
        } catch {
            rows = []
            lastError = error
        }
    }

    var totalBalanceMinorUnits: Int64 {
        rows.reduce(0) { $0 + $1.balanceMinorUnits }
    }
}

@MainActor
@Observable
final class CreditAccountsV2ViewModel {
    private let repository: CreditAccountV2Repository
    private(set) var rows: [ManagementV2AssetRow] = []
    private(set) var lastError: Error?
    private(set) var isLoading = false

    init(context: ModelContext) {
        repository = CreditAccountV2Repository(context: context)
    }

    func reload() {
        isLoading = true
        defer { isLoading = false }

        do {
            rows = try repository.accounts().map {
                ManagementV2AssetRow(
                    id: $0.id,
                    name: $0.name,
                    balanceMinorUnits: $0.currentBalanceMinorUnits,
                    currencyCode: $0.currencyCode,
                    details: $0.details,
                    status: $0.status,
                    creditType: $0.creditType,
                    limitOrTargetMinorUnits: $0.creditLimitMinorUnits
                )
            }
            lastError = nil
        } catch {
            rows = []
            lastError = error
        }
    }
}

@MainActor
@Observable
final class SavingAccountsV2ViewModel {
    private let repository: SavingAccountV2Repository
    private(set) var rows: [ManagementV2AssetRow] = []
    private(set) var lastError: Error?
    private(set) var isLoading = false

    init(context: ModelContext) {
        repository = SavingAccountV2Repository(context: context)
    }

    func reload() {
        isLoading = true
        defer { isLoading = false }

        do {
            rows = try repository.accounts().map {
                ManagementV2AssetRow(
                    id: $0.id,
                    name: $0.name,
                    balanceMinorUnits: $0.currentBalanceMinorUnits,
                    currencyCode: $0.currencyCode,
                    details: $0.details,
                    status: $0.status,
                    creditType: nil,
                    limitOrTargetMinorUnits: $0.targetAmountMinorUnits
                )
            }
            lastError = nil
        } catch {
            rows = []
            lastError = error
        }
    }
}

@MainActor
@Observable
final class PlanningV2ViewModel {
    private let repository: PlanningV2Repository
    private(set) var rows: [ManagementV2PlanningRow] = []
    private(set) var lastError: Error?
    private(set) var isLoading = false

    init(context: ModelContext) {
        repository = PlanningV2Repository(context: context)
    }

    func reload() {
        isLoading = true
        defer { isLoading = false }

        do {
            rows = try repository.plannings().map {
                ManagementV2PlanningRow(type: PlanningType(rawValue: $0.type ?? "") ?? .other, id: $0.id, name: $0.name, status: $0.status)
            }
            lastError = nil
        } catch {
            rows = []
            lastError = error
        }
    }
}
