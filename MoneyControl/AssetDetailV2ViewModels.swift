import Foundation
import Observation
import SwiftData

struct AccountMovementV2Presentation: Identifiable, Equatable, Sendable {
    let id: String
    let amountMinorUnits: Int64
    let currencyCode: String
    let kind: String
    let occurredAt: Date
    let relatedAccountID: UUID?
    let note: String?
}

@MainActor
@Observable
final class SpendAccountDetailV2ViewModel {
    private let repository: SpendAccountV2Repository
    let accountID: UUID
    private(set) var accountNames: [UUID: String] = [:]
    private(set) var row: ManagementV2AccountRow?
    private(set) var movements: [AccountMovementV2Presentation] = []
    private(set) var lastError: Error?
    private(set) var isLoading = false
    var selectedYear: Int
    var selectedMonth: Int?

    init(context: ModelContext, accountID: UUID, calendar: Calendar = .current) {
        repository = SpendAccountV2Repository(context: context)
        self.accountID = accountID
        selectedYear = calendar.component(.year, from: .now)
        selectedMonth = calendar.component(.month, from: .now)
    }

    func reload() {
        isLoading = true
        defer { isLoading = false }
        do {
            guard let account = try repository.account(id: accountID) else {
                row = nil
                movements = []
                return
            }
            accountNames = Dictionary(uniqueKeysWithValues: try repository.allAccounts().map { ($0.id, $0.name) })
            row = ManagementV2AccountRow(
                id: account.id,
                name: account.name,
                iconName: account.iconName,
                colorName: account.colorName,
                balanceMinorUnits: account.currentBalanceMinorUnits,
                currencyCode: account.currencyCode,
                minorUnitScale: account.minorUnitScale,
                isPrimary: account.isPrimary,
                brand: account.brand
            )
            movements = []
            try loadPage()
            lastError = nil
        } catch {
            row = nil
            movements = []
            lastError = error
        }
    }

    private var hasMore = false

    func loadMoreIfNeeded(after id: String) {
        guard hasMore && movements.last?.id == id else { return }
        do { try loadPage() } catch { lastError = error }
    }

    private func loadPage() throws {
        let page = try repository.movements(accountID: accountID, limit: 101, offset: movements.count)
        hasMore = page.count > 100
        movements += page.prefix(100).map {
            AccountMovementV2Presentation(
                id: $0.effectID,
                amountMinorUnits: $0.amountMinorUnits,
                currencyCode: $0.currencyCode,
                kind: $0.kind == "transfer"
                    ? ($0.amountMinorUnits < 0 ? AccountMovementKind.transferOut.rawValue : AccountMovementKind.transferIn.rawValue)
                    : $0.kind,
                occurredAt: $0.occurredAt,
                relatedAccountID: $0.relatedAccountID,
                note: $0.note
            )
        }
    }

    var visibleMovements: [AccountMovementV2Presentation] {
        movements.filter {
            let components = Calendar.current.dateComponents([.year, .month], from: $0.occurredAt)
            guard components.year == selectedYear else { return false }
            return selectedMonth == nil || components.month == selectedMonth
        }
    }

    var positiveTotalMinorUnits: Int64 {
        visibleMovements.filter { $0.amountMinorUnits > 0 }.reduce(0) { $0 + $1.amountMinorUnits }
    }

    var negativeTotalMinorUnits: Int64 {
        visibleMovements.filter { $0.amountMinorUnits < 0 }.reduce(0) { $0 + abs($1.amountMinorUnits) }
    }
}

@MainActor
@Observable
final class CreditDetailV2ViewModel {
    private let repository: AssetPresentationRepositoryV2
    let accountID: UUID
    private(set) var presentation: CreditAccountV2Presentation?
    private(set) var lastError: Error?
    private(set) var isLoading = false
    var selectedYear: Int
    var selectedMonth: Int?
    var selectedKind: String?

    init(context: ModelContext, accountID: UUID, calendar: Calendar = .current) {
        repository = AssetPresentationRepositoryV2(context: context, calendar: calendar)
        self.accountID = accountID
        selectedYear = calendar.component(.year, from: .now)
        selectedMonth = calendar.component(.month, from: .now)
    }

    func reload() {
        isLoading = true
        defer { isLoading = false }
        do {
            presentation = try repository.credit(accountID: accountID)
            lastError = nil
        } catch {
            presentation = nil
            lastError = error
        }
    }

    var availableYears: [Int] {
        let years = presentation?.movements.map { Calendar.current.component(.year, from: $0.occurredAt) } ?? []
        return Array(Set(years + [selectedYear])).sorted(by: >)
    }

    func loadMore(after id: String) {
        guard let rows = presentation?.movements, rows.last?.id == id,
              rows.count.isMultiple(of: 100), !isLoading else { return }
        do {
            let page = try repository.creditHistory(accountID: accountID, offset: rows.count)
            presentation?.movements.append(contentsOf: page)
        } catch { lastError = error }
    }

    var visibleMovements: [CreditMovementV2Presentation] {
        guard let movements = presentation?.movements else { return [] }
        return movements.filter { movement in
            let components = Calendar.current.dateComponents([.year, .month], from: movement.occurredAt)
            guard components.year == selectedYear else { return false }
            if let selectedMonth, components.month != selectedMonth { return false }
            if let selectedKind, movement.kind != selectedKind { return false }
            return true
        }
        .sorted { $0.occurredAt > $1.occurredAt }
    }

    var availableKinds: [String] {
        Array(Set((presentation?.movements ?? []).map(\.kind))).sorted()
    }

    var positiveTotalMinorUnits: Int64 {
        visibleMovements.filter { $0.amountMinorUnits > 0 }.reduce(0) { $0 + $1.amountMinorUnits }
    }

    var negativeTotalMinorUnits: Int64 {
        visibleMovements.filter { $0.amountMinorUnits < 0 }.reduce(0) { $0 + abs($1.amountMinorUnits) }
    }
}

@MainActor
@Observable
final class SavingDetailV2ViewModel {
    private let repository: AssetPresentationRepositoryV2
    let accountID: UUID
    private(set) var presentation: SavingAccountV2Presentation?
    private(set) var lastError: Error?
    private(set) var isLoading = false
    var selectedYear: Int
    var selectedMonth: Int?
    var selectedKind: String?

    init(context: ModelContext, accountID: UUID, calendar: Calendar = .current) {
        repository = AssetPresentationRepositoryV2(context: context, calendar: calendar)
        self.accountID = accountID
        selectedYear = calendar.component(.year, from: .now)
        selectedMonth = calendar.component(.month, from: .now)
    }

    func reload() {
        isLoading = true
        defer { isLoading = false }
        do {
            presentation = try repository.saving(accountID: accountID)
            lastError = nil
        } catch {
            presentation = nil
            lastError = error
        }
    }

    func loadMore(after id: String) {
        guard let rows = presentation?.movements, rows.last?.id == id,
              rows.count.isMultiple(of: 100), !isLoading else { return }
        do {
            let page = try repository.savingHistory(accountID: accountID, offset: rows.count)
            presentation?.movements.append(contentsOf: page)
        } catch { lastError = error }
    }

    var availableYears: [Int] {
        let years = presentation?.movements.map { Calendar.current.component(.year, from: $0.occurredAt) } ?? []
        return Array(Set(years + [selectedYear])).sorted(by: >)
    }

    var visibleMovements: [SavingMovementV2Presentation] {
        guard let movements = presentation?.movements else { return [] }
        return movements.filter { movement in
            let components = Calendar.current.dateComponents([.year, .month], from: movement.occurredAt)
            guard components.year == selectedYear else { return false }
            if let selectedMonth, components.month != selectedMonth { return false }
            if let selectedKind, movement.kind != selectedKind { return false }
            return true
        }
        .sorted { $0.occurredAt > $1.occurredAt }
    }

    var availableKinds: [String] {
        Array(Set((presentation?.movements ?? []).map(\.kind))).sorted()
    }

    var positiveTotalMinorUnits: Int64 {
        visibleMovements.filter { $0.amountMinorUnits > 0 }.reduce(0) { $0 + $1.amountMinorUnits }
    }

    var negativeTotalMinorUnits: Int64 {
        visibleMovements.filter { $0.amountMinorUnits < 0 }.reduce(0) { $0 + abs($1.amountMinorUnits) }
    }
}
