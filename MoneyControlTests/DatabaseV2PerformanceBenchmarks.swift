import Darwin
import Foundation
import SwiftData
import Testing
@testable import MoneyControl

/// Run with TEST_RUNNER_SPENDWISE_LOAD=1. Each size owns a disposable SQLite directory.
@MainActor
@Suite(.serialized, .enabled(if: ProcessInfo.processInfo.environment["SPENDWISE_LOAD"] == "1"))
struct DatabaseV2PerformanceBenchmarks {
    @Test(.enabled(if: ProcessInfo.processInfo.environment["SPENDWISE_UI_FIXTURES"] != "1"), arguments: [1_000, 10_000, 50_000, 100_000, 500_000])
    func profile(transactionCount: Int) throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("fixture.sqlite")
        try seed(url: url, count: transactionCount)
        var samples = [String: [Double]]()
        func time<T>(_ name: String, _ operation: () throws -> T) rethrows -> T {
            let start = DispatchTime.now().uptimeNanoseconds
            let result = try operation()
            samples[name, default: []].append(Double(DispatchTime.now().uptimeNanoseconds - start) / 1e6)
            return result
        }
        var before = rusage()
        getrusage(RUSAGE_SELF, &before)
        for repetition in 0..<7 {
            try autoreleasepool {
                let container = try time("reopen") { try SpendWiseV2PreviewContainer.makePersistent(at: url) }
                let context = ModelContext(container)
                let repository = CurrentAccountV2Repository(context: context)
                let month = try time("firstMonth") { try repository.load(periodKey: 202608, transactionLimit: 50) }
                #expect(month.matchingTransactionCount == 100)
                _ = try time("warmMonth") { try repository.load(periodKey: 202608, transactionLimit: 50) }
                _ = try time("navigate") { try repository.load(periodKey: 202607, transactionLimit: 50) }
                _ = try time("page") { try repository.load(periodKey: 202608, transactionLimit: 50, transactionOffset: 50) }
                _ = try time("balances") { try context.fetch(FetchDescriptor<SpendAccountV2>()).map(\.currentBalanceMinorUnits) }
                let analytics = AnalyticsV2ViewModel(context: context)
                time("analytics") { analytics.reload() }
                #expect(analytics.lastError == nil)
                let account = try #require(month.accountBalances.first)
                let selectedPeriod = try MonthlyPeriodV2Repository(context: context).period(periodKey: 202608)
                let period = try #require(selectedPeriod)
                let date = try #require(V2PeriodKey(rawValue: 202608).startDate)
                let reportMonth = Calendar.current.date(from: DateComponents(year: 2026, month: 8))!
                let history = try time("movementHistory") {
                    try MovementHistoryV2Repository(context: context).page(from: reportMonth, until: reportMonth.nextMonthStart, scale: 2)
                }
                #expect(history.lines.count == 27)
                let groups = time("expenseGroups") { analytics.expenseTypePoints(in: [reportMonth]) }
                #expect(!groups.isEmpty)
                let service = MonthlyTransactionServiceV2(context: context)
                let id = "bench-write-\(repetition)"
                let row = try time("create") {
                    try service.create(occurrenceIdentity: id, periodKey: 202608, periodID: period.id,
                        occurrenceKey: id, scheduledDate: date, description: "Despesa", amountMinorUnits: 200,
                        currencyCode: "EUR", kind: "expense", accountID: account.id)
                }
                try time("edit") {
                    try service.update(transactionID: row.id, description: "Despesa", amountMinorUnits: 300,
                        kind: "expense", category: "needs", scheduledDate: date, accountID: account.id)
                }
                try time("payment") {
                    try PaymentServiceV2(context: context).recordPayment(transactionID: row.id, accountID: account.id,
                        amountMinorUnits: 100, operationID: id, effectID: id)
                }
                try time("reverse") { try service.reversePayment(effectID: id) }
                try time("delete") { try service.delete(transactionID: row.id) }
                _ = try time("window") { try RecurrenceGenerationServiceV2(context: context).ensureCurrentWindow() }
                let plans = PlanningV2ViewModel(context: context)
                time("planningList") { plans.reload(includeTotals: true) }
                let plan = try #require(plans.rows.first)
                let detail = PlanningV2DetailViewModel(context: context, planningID: plan.id)
                time("planningDetail") { detail.reload() }
                #expect(detail.header?.realAmount == 90)
                #expect(detail.displayItems.first?.realAmount == 90)
                let credits = CreditAccountsV2ViewModel(context: context)
                let savings = SavingAccountsV2ViewModel(context: context)
                time("creditList") { credits.reload(variationMonth: date) }
                time("savingList") { savings.reload(variationMonth: date) }
                let card = try #require(credits.rows.first)
                let saving = try #require(savings.rows.first)
                #expect(credits.variations[card.id] == 3)
                #expect(savings.variations[saving.id] == 5)
                let creditDetail = CreditDetailV2ViewModel(context: context, accountID: card.id)
                let savingDetail = SavingDetailV2ViewModel(context: context, accountID: saving.id)
                time("creditDetail") { creditDetail.reload() }
                time("savingDetail") { savingDetail.reload() }
                #expect(creditDetail.presentation?.balanceMinorUnits == 21_600)
                #expect(savingDetail.presentation?.balanceMinorUnits == 36_000)
                #expect(creditDetail.presentation?.movements.count == 72)
                #expect(savingDetail.presentation?.movements.count == 72)
                let ordered = try time("orderedIndex") {
                    try repository.listIndex(periodKey: 202608, kind: nil, status: nil,
                        order: .currentPaymentStatusOrder, filter: CurrentAccountV2Filter())
                }
                let orderedPage = try time("orderedPage") {
                    try repository.load(periodKey: 202608, transactionLimit: 50, listIndex: ordered)
                }
                #expect(orderedPage.transactions.map(\.id) == Array(ordered.ids.prefix(50)))
            }
        }
        var after = rusage()
        getrusage(RUSAGE_SELF, &after)
        func seconds(_ t: timeval) -> Double { Double(t.tv_sec) + Double(t.tv_usec) / 1e6 }
        let cpu = seconds(after.ru_utime) + seconds(after.ru_stime) - seconds(before.ru_utime) - seconds(before.ru_stime)
        let bytes = try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: [.fileSizeKey])
            .reduce(0) { try $0 + ($1.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0) }
        for (name, values) in samples.sorted(by: { $0.key < $1.key }) {
            let sorted = values.sorted()
            func percentile(_ fraction: Double) -> Double {
                let position = Double(sorted.count - 1) * fraction
                let low = Int(position)
                return sorted[low] + (sorted[Int(ceil(position))] - sorted[low]) * (position - Double(low))
            }
            print("SWV2 \(transactionCount) \(name) \(percentile(0.5)) \(percentile(0.95))")
        }
        print("SWV2_RESOURCE \(transactionCount) \(bytes) \(after.ru_maxrss) \(cpu)")
    }

    @Test(.enabled(if: ProcessInfo.processInfo.environment["SPENDWISE_UI_FIXTURES"] == "1"))
    func prepareLaunchFixtures() throws {
        for count in [1_000, 10_000, 50_000, 100_000, 500_000] {
            let directory = URL.cachesDirectory.appendingPathComponent("SpendWiseUITest-\(count)")
            if FileManager.default.fileExists(atPath: directory.appendingPathComponent("ready").path) { continue }
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try seed(url: directory.appendingPathComponent("fixture.sqlite"), count: count,
                     month: V2PeriodKey(date: .now, calendar: .current).rawValue)
            try Data().write(to: directory.appendingPathComponent("ready"))
        }
    }

    private func seed(url: URL, count: Int, month: Int = 202608) throws {
        let container = try SpendWiseV2PreviewContainer.makePersistent(at: url)
        let setup = ModelContext(container)
        let accounts = (0..<4).map { SpendAccountV2(name: "Conta \($0)", currencyCode: "EUR", minorUnitScale: 2) }
        accounts.forEach(setup.insert)
        let keys = (0..<72).map { V2PeriodKey(rawValue: month).addingMonths(-$0) }
        var periods = [UUID]()
        for key in keys {
            let period = MonthlyPeriodV2(periodKey: key.rawValue, year: key.year, month: key.month)
            setup.insert(period)
            periods.append(period.id)
        }
        let credit = CreditAccountV2(name: "Crédito", currencyCode: "EUR")
        let saving = SavingAccountV2(name: "Poupança", currencyCode: "EUR")
        let plan = PlanningV2(name: "Viagem")
        setup.insert(credit)
        setup.insert(saving)
        setup.insert(plan)
        let item = PlanningItemV2(planningID: plan.id, title: "Viagem", targetAmountMinorUnits: 10000, currencyCode: "EUR")
        setup.insert(item)
        setup.insert(RecurringTransactionV2(stableIdentity: "insurance", revisionID: "1", startsAt: .now,
            frequency: "monthly", occurrenceDay: 15, descriptionText: "Seguro", amountMinorUnits: 500,
            currencyCode: "EUR", minorUnitScale: 2, kind: "expense", accountID: accounts[0].id))
        try setup.save()
        let dates = try keys.map { try #require($0.startDate) }
        for start in stride(from: 0, to: count, by: 1000) {
            try autoreleasepool {
                let context = ModelContext(container)
                context.autosaveEnabled = false
                for index in start..<min(start + 1000, count) {
                    let slot = index < 100 ? 0 : index < 200 ? 1 : 2 + index % 70
                    let account = accounts[index % accounts.count]
                    let amount = Int64(100 + index % 8000)
                    let paid = index % 4 == 0
                    let income = index % 8 == 0
                    let id = "fixture-\(index)"
                    let date = dates[slot].addingTimeInterval(Double(index % 27) * 86400)
                    let row = MonthlyTransactionV2(occurrenceIdentity: id, periodID: periods[slot], periodKey: keys[slot].rawValue,
                        occurrenceKey: id, scheduledDate: date, descriptionText: income ? "Receita" : "Despesa",
                        scheduledAmountMinorUnits: amount, paidOrReceivedAmountMinorUnits: paid ? amount : 0,
                        currencyCode: "EUR", kind: income ? "income" : "expense", status: paid ? "paid" : "projected",
                        category: "needs", accountID: account.id)
                    context.insert(row)
                    if paid {
                        let signed = income ? amount : -amount
                        account.currentBalanceMinorUnits += signed
                        context.insert(AccountMovementV2(effectID: id, operationID: id, effectRole: row.kind,
                            accountID: account.id, transactionID: row.id, amountMinorUnits: signed,
                            currencyCode: "EUR", occurredAt: date, kind: row.kind))
                        context.insert(PaymentHistoryEntryV2(transactionID: row.id, periodKey: row.periodKey,
                            amountMinorUnits: amount, currencyCode: "EUR", paidAt: date, accountID: account.id,
                            operationID: id, effectID: id))
                    }
                }
                try context.save()
            }
        }
        let assets = AssetMovementServiceV2(context: setup)
        let plans = PlanningServiceV2(context: setup)
        for (index, date) in dates.enumerated() {
            let id = String(index)
            try assets.recordCreditMovement(accountID: credit.id, amountMinorUnits: 300, kind: "charge",
                operationID: "credit-" + id, effectID: "credit-" + id, occurredAt: date, persist: false)
            try assets.recordSavingMovement(accountID: saving.id, amountMinorUnits: 500, kind: "deposit",
                operationID: "saving-" + id, effectID: "saving-" + id, occurredAt: date, persist: false)
            try plans.recordMovement(planningID: plan.id, planningItemID: item.id, amountMinorUnits: 125,
                currencyCode: "EUR", kind: "expense", operationID: "plan-" + id, effectID: "plan-" + id, occurredAt: date)
        }
        try MonthlyCashFlowServiceV2(context: setup).refresh(rebuild: true)
        for key in keys {
            try MonthlySummaryServiceV2(context: setup).rebuildSummary(periodKey: key.rawValue, persist: false)
        }
        try setup.save()
    }
}
