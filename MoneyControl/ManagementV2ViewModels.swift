import Foundation
import Observation
import SwiftData

struct ManagementBalances {
    private(set) var totals: [String: Decimal] = [:]

    init(_ values: [MoneyV2Value], negative: Bool = false) {
        for value in values {
            totals[value.currencyCode, default: 0] += negative ? -value.decimalValue : value.decimalValue
        }
    }

    var text: String {
        if totals.count <= 1 {
            return NSDecimalNumber(decimal: totals.values.first ?? 0).doubleValue.currencyText
        }
        return totals.keys.sorted().map { code in
            totals[code, default: 0].formatted(.currency(code: code))
        }.joined(separator: " · ")
    }
}

struct ManagementV2AccountRow: Identifiable, Equatable {
    let id: UUID
    let name: String
    let iconName: String
    let colorName: String
    let balanceMinorUnits: Int64
    let currencyCode: String
    let minorUnitScale: Int
    let isPrimary: Bool
    var brand = AccountBrand()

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
    var totalBudget: Double = 0
    var startDate: Date?
    var endDate: Date?
    var createdAt: Date = .distantPast
    var itemCount = 0
    var realAmount: Double = 0
    var planningType: PlanningType { type }
    var planningStatus: PlanningStatus {
        PlanningStatus(rawValue: status) ?? (status == "closed" ? .completed : .active)
    }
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
            rows = try repository.allAccounts().map {
                ManagementV2AccountRow(
                    id: $0.id,
                    name: $0.name,
                    iconName: $0.iconName,
                    colorName: $0.colorName,
                    balanceMinorUnits: $0.currentBalanceMinorUnits,
                    currencyCode: $0.currencyCode,
                    minorUnitScale: $0.minorUnitScale,
                    isPrimary: $0.isPrimary,
                    brand: $0.brand
                )
            }
            lastError = nil
        } catch {
            rows = []
            lastError = error
        }
    }

    var balances: ManagementBalances { ManagementBalances(rows.map(\.balance)) }

    var totalBalanceMinorUnits: Int64 {
        guard let first = rows.first else { return 0 }
        return MoneyV2Value(decimalValue: balances.totals[first.currencyCode, default: 0],
                            currencyCode: first.currencyCode, minorUnitScale: first.minorUnitScale).minorUnits
    }
}

@MainActor
@Observable
final class CreditAccountsV2ViewModel {
    private let repository: CreditAccountV2Repository
    private(set) var variations: [UUID: Decimal] = [:]
    private(set) var rows: [ManagementV2AssetRow] = []
    private(set) var lastError: Error?
    private(set) var isLoading = false

    init(context: ModelContext) {
        repository = CreditAccountV2Repository(context: context)
    }

    func reload(variationMonth: Date? = nil) {
        isLoading = true
        defer { isLoading = false }

        do {
            variations = try variationMonth.map { try repository.variations(in: $0) } ?? [:]
            rows = try repository.allAccounts().map {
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
    private(set) var variations: [UUID: Decimal] = [:]
    private(set) var rows: [ManagementV2AssetRow] = []
    private(set) var lastError: Error?
    private(set) var isLoading = false

    init(context: ModelContext) {
        repository = SavingAccountV2Repository(context: context)
    }

    func reload(variationMonth: Date? = nil) {
        isLoading = true
        defer { isLoading = false }

        do {
            variations = try variationMonth.map { try repository.variations(in: $0) } ?? [:]
            rows = try repository.allAccounts().map {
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
    private let context: ModelContext
    private(set) var rows: [ManagementV2PlanningRow] = []
    private(set) var lastError: Error?
    private(set) var isLoading = false

    init(context: ModelContext) {
        self.context = context
        repository = PlanningV2Repository(context: context)
    }

    func reload(includeTotals: Bool = false) {
        isLoading = true
        defer { isLoading = false }

        do {
            var counts: [UUID: Int] = [:]
            var amounts: [UUID: Decimal] = [:]
            let currency = AppPreferences.selectedCurrencyCode
            if includeTotals {
                var items = FetchDescriptor<PlanningItemV2>()
                items.propertiesToFetch = [\.planningID]
                try context.enumerate(items, batchSize: 200) { counts[$0.planningID, default: 0] += 1 }
                var movements = FetchDescriptor<PlanningMovementV2>()
                movements.propertiesToFetch = [\.planningID, \.amountMinorUnits]
                try context.enumerate(movements, batchSize: 200) { movement in
                    let value = MoneyV2Value(minorUnits: movement.amountMinorUnits, currencyCode: currency, minorUnitScale: 2)
                    amounts[movement.planningID, default: 0] += abs(value.decimalValue)
                }
            }
            rows = try repository.plannings(limit: nil).map { plan in
                let budget = MoneyV2Value(minorUnits: plan.totalBudgetMinorUnits ?? 0, currencyCode: currency, minorUnitScale: 2)
                return ManagementV2PlanningRow(type: PlanningType(rawValue: plan.type ?? "") ?? .other,
                    id: plan.id, name: plan.name, status: plan.status,
                    totalBudget: NSDecimalNumber(decimal: budget.decimalValue).doubleValue,
                    startDate: plan.startDate, endDate: plan.endDate, createdAt: plan.createdAt,
                    itemCount: counts[plan.id] ?? 0, realAmount: NSDecimalNumber(decimal: amounts[plan.id] ?? 0).doubleValue)
            }
            lastError = nil
        } catch {
            rows = []
            lastError = error
        }
    }
}
