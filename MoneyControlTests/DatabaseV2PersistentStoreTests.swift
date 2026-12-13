import Foundation
import SwiftData
import Testing
@testable import MoneyControl

struct DatabaseV2PersistentStoreTests {
    @Test
    @MainActor
    func newInstallationKeepsItsOpeningBalanceAfterFirstRestartWithoutImport() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("SpendWiseV2.sqlite")
        let month = V2PeriodKey(date: .now, calendar: .current).rawValue
        var primaryID: UUID?
        for opening: Int64 in [12_500, 0] {
            let schema = MoneyControlApp.makeV2Schema()
            let configuration = ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)
            let container = try ModelContainer(for: schema, configurations: [configuration])
            let context = ModelContext(container)
            let account = try SpendAccountV2Service(context: context).createInitialPrimaryAccountIfNeeded(
                name: "Teste", currencyCode: "EUR", minorUnitScale: 2,
                initialBalance: MoneyV2Value(minorUnits: opening, currencyCode: "EUR", minorUnitScale: 2))
            if let primaryID { #expect(account.id == primaryID) }
            primaryID = account.id
            try RecurrenceGenerationServiceV2(context: context).ensureCurrentWindow()
            #expect(try AutomaticPaymentServiceV2(context: context).settleDueTransactions() == 0)
            let page = try CurrentAccountV2Repository(context: context).load(periodKey: month, transactionLimit: 50)
            #expect(page.accountBalances.count == 1)
            #expect(page.accountBalances.first?.currentBalanceMinorUnits == 12_500)
            #expect(page.transactions.isEmpty)
            #expect(try context.fetchCount(FetchDescriptor<MonthlyPeriodV2>()) == 13)
            #expect(try context.fetchCount(FetchDescriptor<AccountMovementV2>()) == 0)
        }
    }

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
