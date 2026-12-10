import Foundation
import SwiftData
import Testing
@testable import MoneyControl

struct DatabaseV2PersistentStoreTests {
    @Test
    @MainActor
    func persistentV2StoreSurvivesContainerReopenAndScopesCurrentAccountRead() throws {
        let storeURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("SpendWise-V2-\(UUID().uuidString)")
            .appendingPathExtension("sqlite")
        defer {
            try? FileManager.default.removeItem(at: storeURL)
            try? FileManager.default.removeItem(at: URL(fileURLWithPath: storeURL.path + "-wal"))
            try? FileManager.default.removeItem(at: URL(fileURLWithPath: storeURL.path + "-shm"))
        }

        let periodKey = 202612
        let accountID = UUID()
        let occurrenceID = "test-occurrence-202612"

        do {
            let container = try SpendWiseV2PreviewContainer.makePersistent(at: storeURL)
            let context = ModelContext(container)
            let period = MonthlyPeriodV2(periodKey: periodKey, year: 2026, month: 12)
            let summary = MonthlySummaryV2(periodKey: periodKey, periodID: period.id)
            summary.projectedIncomeMinorUnits = 250_000
            let account = SpendAccountV2(
                name: "V2 Test",
                currencyCode: "EUR",
                minorUnitScale: 2,
                initialBalanceMinorUnits: 100_000
            )
            account.id = accountID
            let transaction = MonthlyTransactionV2(
                occurrenceIdentity: occurrenceID,
                periodID: period.id,
                periodKey: periodKey,
                occurrenceKey: occurrenceID,
                scheduledDate: Date(timeIntervalSince1970: 1_700_000_000),
                descriptionText: "Teste V2",
                scheduledAmountMinorUnits: 12_500,
                currencyCode: "EUR",
                kind: "expense",
                accountID: accountID
            )

            context.insert(period)
            context.insert(summary)
            context.insert(account)
            context.insert(transaction)
            try context.save()
        }

        do {
            let container = try SpendWiseV2PreviewContainer.makePersistent(at: storeURL)
            let context = ModelContext(container)
            let snapshot = try CurrentAccountV2Repository(context: context).load(
                periodKey: periodKey,
                transactionLimit: 1
            )

            #expect(snapshot.periodKey == periodKey)
            #expect(snapshot.transactions.count == 1)
            #expect(snapshot.transactions[0].occurrenceIdentity == occurrenceID)
            #expect(snapshot.summary?.projectedIncomeMinorUnits == 250_000)
            #expect(snapshot.accountBalances.count == 1)
            #expect(snapshot.accountBalances[0].currentBalanceMinorUnits == 100_000)
        }
    }
}
