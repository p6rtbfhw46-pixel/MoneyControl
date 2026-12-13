import Foundation
import SwiftData
import Testing
@testable import MoneyControl

struct DatabaseV2PersistentStoreTests {
    @Test
    @MainActor
    func paymentAndClosureCommitOnceOrRollBackTogether() throws {
        enum SaveFailure: Error { case injected }
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        // SwiftData closes the reopened stores asynchronously. Leave this unique test
        // directory to the simulator's temporary-file cleanup, never unlink live WAL files.
        let url = directory.appendingPathComponent("closure.sqlite")
        let schema = MoneyControlApp.makeV2Schema()
        func open() throws -> ModelContainer {
            let config = ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)
            return try ModelContainer(for: schema, configurations: [config])
        }
        let date = Date()
        let key = V2PeriodKey(date: date, calendar: .current)
        do {
            let context = ModelContext(try open())
            let bank = SpendAccountV2(name: "Main", currencyCode: "EUR", minorUnitScale: 2, initialBalanceMinorUnits: 20000)
            let saving = SavingAccountV2(name: "Trip", currencyCode: "EUR")
            let month = MonthlyPeriodV2(periodKey: key.rawValue, year: key.year, month: key.month)
            context.insert(bank)
            context.insert(saving)
            context.insert(month)
            try context.save()
            let row = try MonthlyTransactionServiceV2(context: context).create(occurrenceIdentity: "trip",
                periodKey: key.rawValue, periodID: month.id, occurrenceKey: "trip", scheduledDate: date,
                description: "Trip", amountMinorUnits: 10000, currencyCode: "EUR", kind: "expense",
                linkedSavingID: saving.id, accountID: bank.id)
            try PaymentServiceV2(context: context).recordPayment(transactionID: row.id, accountID: bank.id,
                amountMinorUnits: 2000, operationID: "first", effectID: "first")
            let failing = PaymentServiceV2(context: context, saveChanges: {
                #expect(row.scheduledAmountMinorUnits == 3500)
                #expect(saving.currentBalanceMinorUnits == 3500)
                throw SaveFailure.injected
            })
            #expect(throws: SaveFailure.self) {
                try failing.recordPayment(transactionID: row.id, accountID: bank.id, amountMinorUnits: 1500,
                    operationID: "last", effectID: "last", closeBudget: true)
            }
            #expect(!context.hasChanges)
        }
        for closed in [false, true] {
            let context = ModelContext(try open())
            let row = try #require(context.fetch(FetchDescriptor<MonthlyTransactionV2>()).first)
            let bank = try #require(context.fetch(FetchDescriptor<SpendAccountV2>()).first)
            let saving = try #require(context.fetch(FetchDescriptor<SavingAccountV2>()).first)
            let summary = try #require(context.fetch(FetchDescriptor<MonthlySummaryV2>()).first)
            let paid: Int64 = closed ? 3500 : 2000
            #expect(bank.currentBalanceMinorUnits == 20000 - paid)
            #expect(saving.currentBalanceMinorUnits == paid)
            #expect(row.paidOrReceivedAmountMinorUnits == paid)
            #expect(row.scheduledAmountMinorUnits == (closed ? 3500 : 10000))
            #expect(row.status == (closed ? "paid" : "partiallyPaid"))
            #expect(summary.paidExpensesMinorUnits == paid)
            #expect(summary.unpaidExpensesMinorUnits == (closed ? 0 : 8000))
            #expect(try context.fetchCount(FetchDescriptor<AccountMovementV2>()) == (closed ? 2 : 1))
            #expect(try context.fetchCount(FetchDescriptor<PaymentHistoryEntryV2>()) == (closed ? 2 : 1))
            #expect(try context.fetchCount(FetchDescriptor<SavingMovementV2>()) == (closed ? 2 : 1))
            let events = try context.fetch(FetchDescriptor<AuditLogEntryV2>()).filter { $0.action == "budgetClosedWithConsumedValue" }
            #expect(events.count == (closed ? 1 : 0))
            if !closed {
                var saves = 0
                let service = PaymentServiceV2(context: context, saveChanges: { saves += 1; try context.save() })
                for _ in 0..<2 {
                    try service.recordPayment(transactionID: row.id, accountID: bank.id, amountMinorUnits: 1500,
                        operationID: "last", effectID: "last", closeBudget: true)
                }
                #expect(saves == 1)
            }
        }
    }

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
