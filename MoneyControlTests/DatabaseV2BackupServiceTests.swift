import Foundation
import SwiftData
import Testing
@testable import MoneyControl

@MainActor
struct DatabaseV2BackupServiceTests {
    @Test
    func v2BackupRoundTripPreservesCoreRecords() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let account = SpendAccountV2(name: "Main", currencyCode: "EUR", minorUnitScale: 2, initialBalanceMinorUnits: 1_000)
        context.insert(account)
        let period = MonthlyPeriodV2(periodKey: 202612, year: 2026, month: 12)
        context.insert(period)
        context.insert(MonthlyTransactionV2(
            occurrenceIdentity: "manual::backup",
            periodID: period.id,
            periodKey: period.periodKey,
            occurrenceKey: "manual::backup",
            scheduledDate: .now,
            descriptionText: "Expense",
            scheduledAmountMinorUnits: 250,
            currencyCode: "EUR",
            kind: "expense",
            accountID: account.id
        ))
        try context.save()

        let data = try SpendWiseV2BackupService(context: context).exportData()
        try SpendWiseV2BackupService(context: context).importData(data)

        #expect(try context.fetch(FetchDescriptor<SpendAccountV2>()).count == 1)
        #expect(try context.fetch(FetchDescriptor<MonthlyPeriodV2>()).count == 1)
        #expect(try context.fetch(FetchDescriptor<MonthlyTransactionV2>()).count == 1)
        #expect(try context.fetch(FetchDescriptor<MonthlyTransactionV2>()).first?.occurrenceIdentity == "manual::backup")
    }

    @Test
    func failedV2RestoreRollsBackBeforeReplacingTheExistingStore() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let account = SpendAccountV2(name: "Existing", currencyCode: "EUR", minorUnitScale: 2, initialBalanceMinorUnits: 1_000)
        context.insert(account)
        try context.save()

        let envelope = SpendWiseV2BackupEnvelope(
            format: SpendWiseV2BackupEnvelope.formatIdentifier,
            version: SpendWiseV2BackupEnvelope.currentVersion,
            createdAt: .now,
            records: [SpendWiseV2BackupRecord(type: "unsupported", fields: [:])]
        )
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(envelope)

        do {
            try SpendWiseV2BackupService(context: context).importData(data)
            #expect(Bool(false), "O restore inválido deveria falhar")
        } catch {
            #expect(error as? SpendWiseV2BackupError == .unknownRecord("unsupported"))
        }

        let accounts = try context.fetch(FetchDescriptor<SpendAccountV2>())
        #expect(accounts.count == 1)
        #expect(accounts.first?.name == "Existing")
        #expect(accounts.first?.currentBalanceMinorUnits == 1_000)
    }
}
