import Foundation
import SwiftData

struct CreditAccountV2Presentation: Identifiable, Equatable, Sendable {
    let id: UUID
    let name: String
    let currencyCode: String
    let balanceMinorUnits: Int64
    let details: String?
    let creditType: String
    let creditLimitMinorUnits: Int64?
    let status: String
    let movements: [CreditMovementV2Presentation]

    var monthIncreaseMinorUnits: Int64 {
        movements.filter { $0.amountMinorUnits > 0 && $0.isInCurrentMonth }.reduce(0) { $0 + $1.amountMinorUnits }
    }

    var monthPaidMinorUnits: Int64 {
        movements.filter { $0.amountMinorUnits < 0 && $0.isInCurrentMonth }.reduce(0) { $0 + abs($1.amountMinorUnits) }
    }

    var monthVariationMinorUnits: Int64 {
        monthIncreaseMinorUnits - monthPaidMinorUnits
    }
}

struct CreditMovementV2Presentation: Identifiable, Equatable, Sendable {
    let id: String
    let amountMinorUnits: Int64
    let currencyCode: String
    let kind: String
    let note: String?
    let occurredAt: Date
    let isInCurrentMonth: Bool
}

struct SavingAccountV2Presentation: Identifiable, Equatable, Sendable {
    let id: UUID
    let name: String
    let currencyCode: String
    let balanceMinorUnits: Int64
    let details: String?
    let targetAmountMinorUnits: Int64?
    let status: String
    let movements: [SavingMovementV2Presentation]

    var monthVariationMinorUnits: Int64 {
        movements.filter { $0.isInCurrentMonth }.reduce(0) { $0 + $1.amountMinorUnits }
    }
}

struct SavingMovementV2Presentation: Identifiable, Equatable, Sendable {
    let id: String
    let amountMinorUnits: Int64
    let currencyCode: String
    let kind: String
    let note: String?
    let occurredAt: Date
    let isInCurrentMonth: Bool
}

@MainActor
final class AssetPresentationRepositoryV2 {
    private let creditRepository: CreditAccountV2Repository
    private let savingRepository: SavingAccountV2Repository
    private let calendar: Calendar

    init(context: ModelContext, calendar: Calendar = .current) {
        creditRepository = CreditAccountV2Repository(context: context)
        savingRepository = SavingAccountV2Repository(context: context)
        self.calendar = calendar
    }

    func credit(accountID: UUID) throws -> CreditAccountV2Presentation? {
        guard let account = try creditRepository.account(id: accountID) else {
            return nil
        }
        let month = calendar.dateInterval(of: .month, for: .now)
        let movements = try creditRepository.allMovements(accountID: accountID).map {
            CreditMovementV2Presentation(
                id: $0.effectID,
                amountMinorUnits: $0.amountMinorUnits,
                currencyCode: $0.currencyCode,
                kind: $0.kind,
                note: $0.note,
                occurredAt: $0.occurredAt,
                isInCurrentMonth: month?.contains($0.occurredAt) == true
            )
        }
        return CreditAccountV2Presentation(
            id: account.id,
            name: account.name,
            currencyCode: account.currencyCode,
            balanceMinorUnits: account.currentBalanceMinorUnits,
            details: account.details,
            creditType: account.creditType,
            creditLimitMinorUnits: account.creditLimitMinorUnits,
            status: account.status,
            movements: movements
        )
    }

    func saving(accountID: UUID) throws -> SavingAccountV2Presentation? {
        guard let account = try savingRepository.account(id: accountID) else {
            return nil
        }
        let month = calendar.dateInterval(of: .month, for: .now)
        let movements = try savingRepository.allMovements(accountID: accountID).map {
            SavingMovementV2Presentation(
                id: $0.effectID,
                amountMinorUnits: $0.amountMinorUnits,
                currencyCode: $0.currencyCode,
                kind: $0.kind,
                note: $0.note,
                occurredAt: $0.occurredAt,
                isInCurrentMonth: month?.contains($0.occurredAt) == true
            )
        }
        return SavingAccountV2Presentation(
            id: account.id,
            name: account.name,
            currencyCode: account.currencyCode,
            balanceMinorUnits: account.currentBalanceMinorUnits,
            details: account.details,
            targetAmountMinorUnits: account.targetAmountMinorUnits,
            status: account.status,
            movements: movements
        )
    }
}
