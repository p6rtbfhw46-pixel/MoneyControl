import Foundation
@testable import MoneyControl

struct DatabaseV2PaymentMigrationDraft: Sendable {
    let identity: String
    let transactionID: UUID
    let periodKey: Int
    let occurrenceDay: Int?
    let amountMinorUnits: Int64
    let amountWasExplicit: Bool
}

struct DatabaseV2PaymentHistoryMigrationDraft: Sendable {
    let id: UUID
    let transactionID: UUID
    let periodKey: Int
    let occurrenceDay: Int?
    let amountMinorUnits: Int64
    let paidAt: Date
    let note: String?
    let accountID: UUID?
}

struct DatabaseV2ExclusionMigrationDraft: Sendable {
    let identity: String
    let transactionID: UUID
    let periodKey: Int
    let occurrenceDay: Int?
}

struct DatabaseV2SpendAccountMigrationDraft: Sendable {
    let id: UUID
    let name: String
    let iconName: String
    let colorName: String
    let initialBalanceMinorUnits: Int64
    let isPrimary: Bool
    let createdAt: Date
}

struct DatabaseV2AccountMovementMigrationDraft: Sendable {
    let id: UUID
    let effectID: String
    let operationID: String
    let effectRole: String
    let accountID: UUID
    let relatedAccountID: UUID?
    let transactionID: UUID?
    let paymentHistoryID: UUID?
    let amountMinorUnits: Int64
    let date: Date
    let kind: String
    let note: String
}

struct DatabaseV2CreditAccountMigrationDraft: Sendable {
    let id: UUID
    let name: String
    let details: String?
    let type: String
    let initialDebtMinorUnits: Int64
    let creditLimitMinorUnits: Int64?
    let createdAt: Date
    let status: String
}

struct DatabaseV2CreditMovementMigrationDraft: Sendable {
    let id: UUID
    let effectID: String
    let operationID: String
    let creditID: UUID
    let amountMinorUnits: Int64
    let date: Date
    let kind: String
    let note: String
    let expenseCategory: String?
    let expenseName: String?
    let linkedTransactionID: UUID?
    let linkedTransactionMonthStart: Date?
    let linkedTransactionOccurrenceDay: Int?
}

struct DatabaseV2SavingAccountMigrationDraft: Sendable {
    let id: UUID
    let name: String
    let details: String?
    let initialAmountMinorUnits: Int64
    let targetAmountMinorUnits: Int64?
    let createdAt: Date
    let status: String
}

struct DatabaseV2SavingMovementMigrationDraft: Sendable {
    let id: UUID
    let effectID: String
    let operationID: String
    let savingID: UUID
    let amountMinorUnits: Int64
    let date: Date
    let kind: String
    let note: String
    let linkedIncomeTransactionID: UUID?
    let linkedTransactionID: UUID?
    let linkedTransactionMonthStart: Date?
    let linkedTransactionOccurrenceDay: Int?
}

struct DatabaseV2FinancialMigrationDraftSet: Sendable {
    let payments: [DatabaseV2PaymentMigrationDraft]
    let paymentHistory: [DatabaseV2PaymentHistoryMigrationDraft]
    let exclusions: [DatabaseV2ExclusionMigrationDraft]
    let spendAccounts: [DatabaseV2SpendAccountMigrationDraft]
    let accountMovements: [DatabaseV2AccountMovementMigrationDraft]
    let creditAccounts: [DatabaseV2CreditAccountMigrationDraft]
    let creditMovements: [DatabaseV2CreditMovementMigrationDraft]
    let savingAccounts: [DatabaseV2SavingAccountMigrationDraft]
    let savingMovements: [DatabaseV2SavingMovementMigrationDraft]

    init(
        source: SpendWiseBackup,
        calendar: Calendar,
        currencyCode: String,
        minorUnitScale: Int
    ) {
        func money(_ value: Double) -> Int64 {
            MoneyV2Value(
                legacyDouble: value,
                currencyCode: currencyCode,
                minorUnitScale: minorUnitScale
            ).minorUnits
        }

        func periodKey(_ date: Date) -> Int {
            V2PeriodKey(date: date, calendar: calendar).rawValue
        }

        payments = source.payments.map { payment in
            DatabaseV2PaymentMigrationDraft(
                identity: Self.paymentIdentity(
                    transactionID: payment.transactionID,
                    periodKey: periodKey(payment.monthStart),
                    occurrenceDay: payment.occurrenceDay
                ),
                transactionID: payment.transactionID,
                periodKey: periodKey(payment.monthStart),
                occurrenceDay: payment.occurrenceDay,
                amountMinorUnits: money(payment.amountPaid ?? 0),
                amountWasExplicit: payment.amountPaid != nil
            )
        }

        paymentHistory = source.paymentHistory.map { entry in
            DatabaseV2PaymentHistoryMigrationDraft(
                id: entry.id,
                transactionID: entry.transactionID,
                periodKey: periodKey(entry.monthStart),
                occurrenceDay: entry.occurrenceDay,
                amountMinorUnits: money(entry.amount),
                paidAt: entry.paidAt,
                note: entry.note,
                accountID: entry.accountID
            )
        }

        exclusions = source.exclusions.map { exclusion in
            DatabaseV2ExclusionMigrationDraft(
                identity: Self.exclusionIdentity(
                    transactionID: exclusion.transactionID,
                    periodKey: periodKey(exclusion.monthStart),
                    occurrenceDay: exclusion.occurrenceDay
                ),
                transactionID: exclusion.transactionID,
                periodKey: periodKey(exclusion.monthStart),
                occurrenceDay: exclusion.occurrenceDay
            )
        }

        spendAccounts = source.spendAccounts.map { account in
            DatabaseV2SpendAccountMigrationDraft(
                id: account.id,
                name: account.name,
                iconName: account.iconName,
                colorName: account.colorName,
                initialBalanceMinorUnits: money(account.initialBalance),
                isPrimary: account.isPrimary,
                createdAt: account.createdAt
            )
        }

        accountMovements = source.accountMovements.map { movement in
            let operationID = "legacy-account-operation:\(movement.id.uuidString.lowercased())"
            return DatabaseV2AccountMovementMigrationDraft(
                id: movement.id,
                effectID: "legacy-account-effect:\(movement.id.uuidString.lowercased())",
                operationID: operationID,
                effectRole: movement.relatedAccountID == nil ? "legacy" : "legacy-transfer-leg",
                accountID: movement.accountID,
                relatedAccountID: movement.relatedAccountID,
                transactionID: movement.transactionID,
                paymentHistoryID: movement.paymentHistoryID,
                amountMinorUnits: money(movement.amount),
                date: movement.date,
                kind: movement.type,
                note: movement.note
            )
        }

        creditAccounts = source.creditAccounts.map { account in
            DatabaseV2CreditAccountMigrationDraft(
                id: account.id,
                name: account.name,
                details: account.details,
                type: account.type,
                initialDebtMinorUnits: money(account.initialDebt),
                creditLimitMinorUnits: account.creditLimit.map(money),
                createdAt: account.createdAt,
                status: account.status
            )
        }

        creditMovements = source.creditMovements.map { movement in
            let operationID = "legacy-credit-operation:\(movement.id.uuidString.lowercased())"
            return DatabaseV2CreditMovementMigrationDraft(
                id: movement.id,
                effectID: "legacy-credit-effect:\(movement.id.uuidString.lowercased())",
                operationID: operationID,
                creditID: movement.creditID,
                amountMinorUnits: money(movement.amount),
                date: movement.date,
                kind: movement.type,
                note: movement.note,
                expenseCategory: movement.expenseCategory,
                expenseName: movement.expenseName,
                linkedTransactionID: movement.linkedTransactionID,
                linkedTransactionMonthStart: movement.linkedTransactionMonthStart,
                linkedTransactionOccurrenceDay: movement.linkedTransactionOccurrenceDay
            )
        }

        savingAccounts = source.savingAccounts.map { account in
            DatabaseV2SavingAccountMigrationDraft(
                id: account.id,
                name: account.name,
                details: account.details,
                initialAmountMinorUnits: money(account.initialAmount),
                targetAmountMinorUnits: account.targetAmount.map(money),
                createdAt: account.createdAt,
                status: account.status
            )
        }

        savingMovements = source.savingMovements.map { movement in
            let operationID = "legacy-saving-operation:\(movement.id.uuidString.lowercased())"
            return DatabaseV2SavingMovementMigrationDraft(
                id: movement.id,
                effectID: "legacy-saving-effect:\(movement.id.uuidString.lowercased())",
                operationID: operationID,
                savingID: movement.savingID,
                amountMinorUnits: money(movement.amount),
                date: movement.date,
                kind: movement.type,
                note: movement.note,
                linkedIncomeTransactionID: movement.linkedIncomeTransactionID,
                linkedTransactionID: movement.linkedTransactionID,
                linkedTransactionMonthStart: movement.linkedTransactionMonthStart,
                linkedTransactionOccurrenceDay: movement.linkedTransactionOccurrenceDay
            )
        }
    }

    static func paymentIdentity(
        transactionID: UUID,
        periodKey: Int,
        occurrenceDay: Int?
    ) -> String {
        let occurrence = occurrenceDay.map(String.init) ?? "period"
        return "legacy-payment:\(transactionID.uuidString.lowercased())::\(periodKey)::\(occurrence)"
    }

    static func exclusionIdentity(
        transactionID: UUID,
        periodKey: Int,
        occurrenceDay: Int?
    ) -> String {
        let occurrence = occurrenceDay.map(String.init) ?? "period"
        return "legacy-exclusion:\(transactionID.uuidString.lowercased())::\(periodKey)::\(occurrence)"
    }
}
