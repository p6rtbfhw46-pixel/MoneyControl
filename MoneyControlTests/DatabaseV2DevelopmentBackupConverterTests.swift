import Foundation
import Testing
@testable import MoneyControl

struct DatabaseV2DevelopmentBackupConverterTests {
    @Test
    func incompleteSourceIsConvertedToDraftsButBlockedFromImport() throws {
        let converter = DatabaseV2DevelopmentBackupConverter(
            currencyCode: "EUR",
            minorUnitScale: 2
        )

        let result = try converter.convert(SpendWiseBackup.empty)

        #expect(result.transactionDrafts.isEmpty)
        #expect(result.recurringDrafts.isEmpty)
        #expect(result.legacyDomainDrafts.isEmpty)
        #expect(result.financialDrafts.payments.isEmpty)
        #expect(result.financialDrafts.paymentHistory.isEmpty)
        #expect(result.financialDrafts.spendAccounts.isEmpty)
        #expect(result.planningAuditDrafts.plannings.isEmpty)
        #expect(result.planningAuditDrafts.auditEntries.isEmpty)
        #expect(!result.isComplete)
        #expect(result.blockers.contains("No source spend account was provided"))
        #expect(result.blockers.contains("V2 backup writer/importer is not implemented"))
        #expect(result.report.entityCounts.count == 15)
        #expect(result.report.warnings.count == 2)
    }

    @Test
    func converterKeepsLegacyDomainDraftsAndStableV2DraftsSeparate() throws {
        let monthStart = Date(timeIntervalSince1970: 1_700_000_000)
        let transaction = MoneyTransaction(
            title: "Renda",
            day: 1,
            monthStart: monthStart,
            amount: 10,
            kind: "income",
            repeatsEveryMonth: true,
            recurrenceType: "monthly",
            recurrenceMonth: 1
        )
        let account = SpendAccount(
            name: "Principal",
            initialBalance: 100,
            isPrimary: true
        )
        let source = SpendWiseBackup(
            transactions: [BackupTransaction(transaction: transaction)],
            payments: [],
            exclusions: [],
            spendAccounts: [BackupSpendAccount(account: account)]
        )

        let converter = DatabaseV2DevelopmentBackupConverter(
            currencyCode: "EUR",
            minorUnitScale: 2
        )
        let result = try converter.convert(source)

        #expect(result.transactionDrafts.count == 1)
        #expect(result.recurringDrafts.count == 1)
        #expect(result.legacyDomainDrafts.count == 2)
        #expect(result.draftCountsByDomain["transactions"] == 1)
        #expect(result.draftCountsByDomain["spendAccounts"] == 1)
        #expect(result.transactionDrafts[0].scheduledAmountMinorUnits == 1000)
        #expect(result.financialDrafts.spendAccounts.count == 1)
        #expect(result.financialDrafts.spendAccounts[0].initialBalanceMinorUnits == 10_000)
        #expect(result.planningAuditDrafts.plannings.isEmpty)
        #expect(!result.isComplete)
        #expect(result.blockers.contains("Mapping for spendAccounts is not complete"))
    }
}
