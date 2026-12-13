import Foundation
import SwiftData

struct CreditPeriodSummary: Equatable, Sendable {
    var increase: Int64 = 0
    var paid: Int64 = 0
    var variation: Int64 = 0
    var paidLastThreeMonths: Int64 = 0
    var closingBalances: [Date: Int64] = [:]
    var years: [Int] = []
}

struct CreditAccountV2Presentation: Identifiable, Equatable, Sendable {
    let id: UUID
    let name: String
    let currencyCode: String
    let balanceMinorUnits: Int64
    let details: String?
    let creditType: String
    let creditLimitMinorUnits: Int64?
    let status: String
    var movements: [CreditMovementV2Presentation]
    let summary: CreditPeriodSummary
    var monthIncreaseMinorUnits: Int64 { summary.increase }
    var monthPaidMinorUnits: Int64 { summary.paid }
    var monthVariationMinorUnits: Int64 { summary.variation }

    func amount(_ units: Int64) -> Double {
        NSDecimalNumber(decimal: MoneyV2Value(minorUnits: units, currencyCode: currencyCode, minorUnitScale: 2).decimalValue).doubleValue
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
    var expenseCategory: String?
    var expenseName: String?
}

struct SavingPeriodSummary: Equatable, Sendable {
    var deposits: Int64 = 0
    var withdrawals: Int64 = 0
    var variation: Int64 = 0
    var closingBalances: [Date: Int64] = [:]
}

struct SavingAccountV2Presentation: Identifiable, Equatable, Sendable {
    let id: UUID
    let name: String
    let currencyCode: String
    let balanceMinorUnits: Int64
    let details: String?
    let targetAmountMinorUnits: Int64?
    let status: String
    let summary: SavingPeriodSummary
    var movements: [SavingMovementV2Presentation]
    var monthVariationMinorUnits: Int64 { summary.variation }

    func amount(_ units: Int64) -> Double {
        NSDecimalNumber(decimal: MoneyV2Value(minorUnits: units, currencyCode: currencyCode, minorUnitScale: 2).decimalValue).doubleValue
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
        let now = Date()
        let summary = try creditRepository.summary(for: account, calendar: calendar, now: now)
        return CreditAccountV2Presentation(
            id: account.id, name: account.name, currencyCode: account.currencyCode,
            balanceMinorUnits: account.currentBalanceMinorUnits, details: account.details,
            creditType: account.creditType, creditLimitMinorUnits: account.creditLimitMinorUnits,
            status: account.status, movements: try creditHistory(accountID: accountID, offset: 0, now: now),
            summary: summary)
    }

    func creditHistory(accountID: UUID, offset: Int, now: Date = .now) throws -> [CreditMovementV2Presentation] {
        try creditRepository.history(accountID: accountID, offset: offset, limit: 100).map {
            CreditMovementV2Presentation(
                id: $0.effectID,
                amountMinorUnits: $0.amountMinorUnits,
                currencyCode: $0.currencyCode,
                kind: $0.kind,
                note: $0.note,
                occurredAt: $0.occurredAt,
                isInCurrentMonth: calendar.isDate($0.occurredAt, equalTo: now, toGranularity: .month),
                expenseCategory: $0.expenseCategory, expenseName: $0.expenseName
            )
        }
    }

    func saving(accountID: UUID) throws -> SavingAccountV2Presentation? {
        guard let account = try savingRepository.account(id: accountID) else {
            return nil
        }
        let now = Date()
        return SavingAccountV2Presentation(
            id: account.id, name: account.name, currencyCode: account.currencyCode,
            balanceMinorUnits: account.currentBalanceMinorUnits, details: account.details,
            targetAmountMinorUnits: account.targetAmountMinorUnits, status: account.status,
            summary: try savingRepository.summary(for: account, calendar: calendar, now: now),
            movements: try savingHistory(accountID: accountID, offset: 0, now: now))
    }

    func savingHistory(accountID: UUID, offset: Int, now: Date = .now) throws -> [SavingMovementV2Presentation] {
        try savingRepository.history(accountID: accountID, offset: offset, limit: 100).map {
            SavingMovementV2Presentation(
                id: $0.effectID,
                amountMinorUnits: $0.amountMinorUnits,
                currencyCode: $0.currencyCode,
                kind: $0.kind,
                note: $0.note,
                occurredAt: $0.occurredAt,
                isInCurrentMonth: calendar.isDate($0.occurredAt, equalTo: now, toGranularity: .month)
            )
        }
    }
}
