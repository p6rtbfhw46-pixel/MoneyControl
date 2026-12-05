import Foundation
@testable import MoneyControl

enum DatabaseV2LegacyDomainDraft: Sendable {
    case transaction(BackupTransaction)
    case payment(BackupPayment)
    case paymentHistory(BackupPaymentHistoryEntry)
    case exclusion(BackupExclusion)
    case creditAccount(BackupCreditAccount)
    case creditMovement(BackupCreditMovement)
    case savingAccount(BackupSavingAccount)
    case savingMovement(BackupSavingMovement)
    case spendAccount(BackupSpendAccount)
    case accountMovement(BackupAccountMovement)
    case auditLogEntry(BackupAuditLogEntry)
    case planning(BackupPlanning)
    case planningItemType(BackupPlanningItemType)
    case planningItem(BackupPlanningItem)
    case planningMovement(BackupPlanningMovement)

    var domainName: String {
        switch self {
        case .transaction:
            return "transactions"
        case .payment:
            return "payments"
        case .paymentHistory:
            return "paymentHistory"
        case .exclusion:
            return "exclusions"
        case .creditAccount:
            return "creditAccounts"
        case .creditMovement:
            return "creditMovements"
        case .savingAccount:
            return "savingAccounts"
        case .savingMovement:
            return "savingMovements"
        case .spendAccount:
            return "spendAccounts"
        case .accountMovement:
            return "accountMovements"
        case .auditLogEntry:
            return "auditLogEntries"
        case .planning:
            return "plannings"
        case .planningItemType:
            return "planningItemTypes"
        case .planningItem:
            return "planningItems"
        case .planningMovement:
            return "planningMovements"
        }
    }
}

struct DatabaseV2DevelopmentConversionResult: Sendable {
    let legacyDomainDrafts: [DatabaseV2LegacyDomainDraft]
    let transactionDrafts: [MonthlyTransactionMigrationDraft]
    let recurringDrafts: [RecurringTransactionMigrationDraft]
    let financialDrafts: DatabaseV2FinancialMigrationDraftSet
    let planningAuditDrafts: DatabaseV2PlanningAuditMigrationDraftSet
    let report: DatabaseV2BackupMigrationReport
    let blockers: [String]

    var isComplete: Bool {
        blockers.isEmpty
    }

    var draftCountsByDomain: [String: Int] {
        Dictionary(grouping: legacyDomainDrafts, by: \.domainName)
            .mapValues(\.count)
    }
}

struct DatabaseV2DevelopmentBackupConverter {
    let calendar: Calendar
    let currencyCode: String
    let minorUnitScale: Int

    init(
        calendar: Calendar = .autoupdatingCurrent,
        currencyCode: String,
        minorUnitScale: Int
    ) {
        self.calendar = calendar
        self.currencyCode = currencyCode
        self.minorUnitScale = minorUnitScale
    }

    func convert(_ source: SpendWiseBackup) throws -> DatabaseV2DevelopmentConversionResult {
        let snapshots = source.transactions.map { transaction in
            LegacyTransactionSnapshot(
                id: transaction.id,
                title: transaction.title,
                monthStart: transaction.monthStart,
                day: transaction.day,
                amount: transaction.amount,
                kind: transaction.kind,
                repeatsEveryMonth: transaction.repeatsEveryMonth,
                recurrenceType: transaction.recurrenceType,
                recurrenceMonth: transaction.recurrenceMonth,
                recurrenceEndMonthStart: transaction.recurrenceEndMonthStart,
                recurrenceDisabledFromMonthStart: transaction.recurrenceDisabledFromMonthStart,
                accountID: transaction.accountID,
                expenseCategory: transaction.expenseCategory,
                budgetMonthStart: transaction.budgetMonthStart
            )
        }

        let migration = DatabaseV2MigrationService(
            calendar: calendar,
            currencyCode: currencyCode,
            minorUnitScale: minorUnitScale
        )
        let transactionDrafts = snapshots.map {
            migration.transactionDraft(from: $0)
        }
        let recurringDrafts = snapshots.compactMap {
            migration.recurringDraft(from: $0)
        }
        let financialDrafts = DatabaseV2FinancialMigrationDraftSet(
            source: source,
            calendar: calendar,
            currencyCode: currencyCode,
            minorUnitScale: minorUnitScale
        )
        let planningAuditDrafts = DatabaseV2PlanningAuditMigrationDraftSet(
            source: source,
            currencyCode: currencyCode,
            minorUnitScale: minorUnitScale
        )

        var blockers: [String] = []
        let nonEmptyDomains: [(String, Int)] = [
            ("payments", source.payments.count),
            ("paymentHistory", source.paymentHistory.count),
            ("exclusions", source.exclusions.count),
            ("creditAccounts", source.creditAccounts.count),
            ("creditMovements", source.creditMovements.count),
            ("savingAccounts", source.savingAccounts.count),
            ("savingMovements", source.savingMovements.count),
            ("spendAccounts", source.spendAccounts.count),
            ("accountMovements", source.accountMovements.count),
            ("auditLogEntries", source.auditLogEntries.count),
            ("plannings", source.plannings.count),
            ("planningItemTypes", source.planningItemTypes.count),
            ("planningItems", source.planningItems.count),
            ("planningMovements", source.planningMovements.count)
        ]

        for (domain, count) in nonEmptyDomains where count > 0 {
            blockers.append("Mapping for \(domain) is not complete")
        }

        if source.transactions.isEmpty {
            blockers.append("No source transactions were provided")
        }

        if source.spendAccounts.isEmpty {
            blockers.append("No source spend account was provided")
        }

        blockers.append("V2 backup writer/importer is not implemented")
        blockers.append("AppStorage/UserDefaults/Keychain inventory is not part of the JSON source")

        let sourceIdentifierCount = source.transactions.count
            + source.paymentHistory.count
            + source.creditAccounts.count
            + source.creditMovements.count
            + source.savingAccounts.count
            + source.savingMovements.count
            + source.spendAccounts.count
            + source.accountMovements.count
            + source.auditLogEntries.count
            + source.plannings.count
            + source.planningItemTypes.count
            + source.planningItems.count
            + source.planningMovements.count

        let report = try DatabaseV2BackupMigrationReport(
            source: source,
            preservedIdentifierCount: sourceIdentifierCount,
            materializedOccurrenceCount: transactionDrafts.count,
            warnings: [
                "Conversion result contains drafts only and must not be imported.",
                "The source JSON does not prove preservation of preferences outside SwiftData."
            ]
        )

        return DatabaseV2DevelopmentConversionResult(
            legacyDomainDrafts: legacyDomainDrafts(from: source),
            transactionDrafts: transactionDrafts,
            recurringDrafts: recurringDrafts,
            financialDrafts: financialDrafts,
            planningAuditDrafts: planningAuditDrafts,
            report: report,
            blockers: blockers.sorted()
        )
    }

    private func legacyDomainDrafts(from source: SpendWiseBackup) -> [DatabaseV2LegacyDomainDraft] {
        source.transactions.map(DatabaseV2LegacyDomainDraft.transaction)
            + source.payments.map(DatabaseV2LegacyDomainDraft.payment)
            + source.paymentHistory.map(DatabaseV2LegacyDomainDraft.paymentHistory)
            + source.exclusions.map(DatabaseV2LegacyDomainDraft.exclusion)
            + source.creditAccounts.map(DatabaseV2LegacyDomainDraft.creditAccount)
            + source.creditMovements.map(DatabaseV2LegacyDomainDraft.creditMovement)
            + source.savingAccounts.map(DatabaseV2LegacyDomainDraft.savingAccount)
            + source.savingMovements.map(DatabaseV2LegacyDomainDraft.savingMovement)
            + source.spendAccounts.map(DatabaseV2LegacyDomainDraft.spendAccount)
            + source.accountMovements.map(DatabaseV2LegacyDomainDraft.accountMovement)
            + source.auditLogEntries.map(DatabaseV2LegacyDomainDraft.auditLogEntry)
            + source.plannings.map(DatabaseV2LegacyDomainDraft.planning)
            + source.planningItemTypes.map(DatabaseV2LegacyDomainDraft.planningItemType)
            + source.planningItems.map(DatabaseV2LegacyDomainDraft.planningItem)
            + source.planningMovements.map(DatabaseV2LegacyDomainDraft.planningMovement)
    }
}
