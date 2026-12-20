import Foundation
import SwiftData
import Testing
@testable import MoneyControl

@MainActor
struct DatabaseV2TransferServiceTests {
    @Test
    func transferUsesSharedOperationIDAndTwoEffectsIdempotently() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let source = SpendAccountV2(
            name: "Source",
            currencyCode: "EUR",
            minorUnitScale: 2,
            initialBalanceMinorUnits: 2000
        )
        let destination = SpendAccountV2(
            name: "Destination",
            currencyCode: "EUR",
            minorUnitScale: 2,
            initialBalanceMinorUnits: 500
        )
        context.insert(source)
        context.insert(destination)
        try context.save()

        let service = TransferServiceV2(context: context)
        try service.transfer(
            amountMinorUnits: 750,
            from: source.id,
            to: destination.id,
            operationID: "transfer-1"
        )
        try service.transfer(
            amountMinorUnits: 750,
            from: source.id,
            to: destination.id,
            operationID: "transfer-1"
        )

        #expect(throws: TransferServiceV2Error.insufficientBalance) {
            try service.transfer(amountMinorUnits: 1251, from: source.id, to: destination.id, operationID: "overdraft")
        }
        #expect(!context.hasChanges)
        let movements = try context.fetch(FetchDescriptor<AccountMovementV2>())
        #expect(source.currentBalanceMinorUnits == 1250)
        #expect(destination.currentBalanceMinorUnits == 1250)
        #expect(movements.count == 2)
        #expect(Set(movements.map { $0.operationID }) == ["transfer-1"])
        #expect(Set(movements.map { $0.effectRole }) == ["transferDebit", "transferCredit"])
        let debit = movements.first { $0.effectRole == "transferDebit" }
        let credit = movements.first { $0.effectRole == "transferCredit" }
        #expect(debit?.relatedAccountID == destination.id)
        #expect(credit?.relatedAccountID == source.id)
        #expect(debit?.effectID == "transfer-1::debit")
        #expect(credit?.effectID == "transfer-1::credit")
        #expect(try context.fetchCount(FetchDescriptor<AuditLogEntryV2>()) == 1)
        let from = SpendAccountDetailV2ViewModel(context: context, accountID: source.id)
        let to = SpendAccountDetailV2ViewModel(context: context, accountID: destination.id)
        from.reload()
        to.reload()
        #expect(from.movements.first?.kind == "transferOut")
        #expect(to.movements.first?.kind == "transferIn")
        let day = Calendar.current.startOfDay(for: .now)
        let end = try #require(Calendar.current.date(byAdding: .day, value: 1, to: day))
        let page = try MovementHistoryV2Repository(context: context).page(from: day, until: end, scale: 2)
        #expect(page.lines.count == 1)
        #expect(page.lines.first?.name == "Source → Destination")
        #expect(page.total == Decimal(750) / 100)
    }

    @Test func accountSavingsRoundTripIsAtomicAndSurvivesRestore() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let bank = SpendAccountV2(name: "Bank", currencyCode: "EUR", minorUnitScale: 2, initialBalanceMinorUnits: 10000)
        context.insert(bank)
        let assets = AssetAccountServiceV2(context: context)
        let a = try assets.createSavingAccount(name: "Trip", initialBalanceMinorUnits: 0, currencyCode: "EUR")
        let b = try assets.createSavingAccount(name: "Reserve", initialBalanceMinorUnits: 0, currencyCode: "EUR")
        let bankID = bank.id, aID = a.id, bID = b.id
        let service = TransferServiceV2(context: context)
        let routes: [(TransferTargetV2, TransferTargetV2, Int64)] = [
            (.account(bankID), .saving(aID), 4000), (.saving(aID), .saving(bID), 2500),
            (.saving(bID), .account(bankID), 1000)
        ]
        for (index, route) in routes.enumerated() {
            for _ in 0..<2 {
                try service.transfer(amountMinorUnits: route.2, from: route.0, to: route.1, operationID: "move-\(index)")
            }
        }
        #expect(bank.currentBalanceMinorUnits == 7000)
        #expect(a.currentBalanceMinorUnits == 1500)
        #expect(b.currentBalanceMinorUnits == 1500)
        let summary = try SavingAccountV2Repository(context: context).summary(for: a, calendar: .current, now: .now)
        #expect(summary.deposits == 4000)
        #expect(summary.withdrawals == 2500)
        #expect(summary.variation == 1500)
        #expect(try context.fetchCount(FetchDescriptor<MonthlyTransactionV2>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<AccountMovementV2>()) == 2)
        let savingRows = try context.fetch(FetchDescriptor<SavingMovementV2>()).filter { $0.kind.hasPrefix("transfer") }
        #expect(savingRows.count == 4)
        let history = try MovementHistoryV2Repository(context: context).page(from: Date().monthStart,
            until: Date().monthStart.nextMonthStart, scale: 2)
        #expect(history.lines.count == 3)
        #expect(history.total == 75)
        #expect(try DataIntegrityServiceV2(context: context).reconcileSpendAccount(id: bankID).isConsistent)
        let movements = AssetMovementServiceV2(context: context)
        #expect(throws: AssetMovementServiceV2Error.invalidAmount) {
            try movements.deleteSavingMovement(effectID: "move-1::debit", operationID: "bad-delete")
        }
        #expect(throws: AssetMovementServiceV2Error.invalidAmount) {
            try movements.updateSavingMovement(effectID: "move-1::credit", amountMinorUnits: 100,
                                               kind: "deposit", operationID: "bad-edit")
        }
        let backup = SpendWiseV2BackupService(context: context)
        try backup.importData(backup.exportData())
        let restored = ModelContext(container)
        try TransferServiceV2(context: restored).transfer(amountMinorUnits: 4000, from: .account(bankID),
                                                          to: .saving(aID), operationID: "move-0")
        #expect(try SpendAccountV2Repository(context: restored).account(id: bankID)?.currentBalanceMinorUnits == 7000)
        #expect(try SavingAccountV2Repository(context: restored).account(id: aID)?.currentBalanceMinorUnits == 1500)
        #expect(try SavingAccountV2Repository(context: restored).account(id: bID)?.currentBalanceMinorUnits == 1500)
    }

    @Test func invalidSavingTransfersLeaveBothSidesUntouched() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let bank = SpendAccountV2(name: "Bank", currencyCode: "EUR", minorUnitScale: 2, initialBalanceMinorUnits: 1000)
        let euro = SavingAccountV2(name: "Trip", currencyCode: "EUR")
        let usd = SavingAccountV2(name: "USD", currencyCode: "USD")
        let closed = SavingAccountV2(name: "Closed", currencyCode: "EUR", status: "closed")
        context.insert(bank)
        for saving in [euro, usd, closed] { context.insert(saving) }
        try context.save()
        let service = TransferServiceV2(context: context)
        let source = TransferTargetV2.account(bank.id)
        #expect(throws: TransferServiceV2Error.currencyMismatch) {
            try service.transfer(amountMinorUnits: 10, from: source, to: .saving(usd.id), operationID: "currency")
        }
        #expect(throws: TransferServiceV2Error.accountNotFound) {
            try service.transfer(amountMinorUnits: 10, from: source, to: .saving(closed.id), operationID: "closed")
        }
        #expect(throws: TransferServiceV2Error.sameAccount) {
            try service.transfer(amountMinorUnits: 10, from: .saving(euro.id), to: .saving(euro.id), operationID: "same")
        }
        #expect(throws: TransferServiceV2Error.insufficientBalance) {
            try service.transfer(amountMinorUnits: 1, from: .saving(euro.id), to: source, operationID: "insufficient")
        }
        #expect(!context.hasChanges)
        #expect(bank.currentBalanceMinorUnits == 1000)
        #expect(euro.currentBalanceMinorUnits == 0)
    }
}

@MainActor
struct FinancialConsistencyTests {
    @Test func deletingEmptySourcePreservesTransferHistory() throws {
        for bankDestination in [true, false] {
            let container = try SpendWiseV2PreviewContainer.makeInMemory()
            let context = ModelContext(container)
            let bank = SpendAccountV2(name: "Bank", currencyCode: "EUR", minorUnitScale: 2)
            context.insert(bank)
            let assets = AssetAccountServiceV2(context: context)
            let source = try assets.createSavingAccount(name: "Source", initialBalanceMinorUnits: 10000, currencyCode: "EUR")
            let destination = try assets.createSavingAccount(name: "Destination", initialBalanceMinorUnits: 0, currencyCode: "EUR")
            let id = source.id
            let target: TransferTargetV2 = bankDestination ? .account(bank.id) : .saving(destination.id)
            let service = TransferServiceV2(context: context)
            try service.transfer(amountMinorUnits: 10000, from: .saving(id), to: target, operationID: "audit-probe")
            let history = MovementHistoryV2Repository(context: context)
            let start = Calendar.current.startOfDay(for: Date())
            let end = try #require(Calendar.current.date(byAdding: .day, value: 1, to: start))
            let before = try history.page(from: start, until: end, scale: 2)
            try assets.deleteSavingAccount(id: id, operationID: "remove-empty")
            let after = try history.page(from: start, until: end, scale: 2)
            let balance = bankDestination ? bank.currentBalanceMinorUnits : destination.currentBalanceMinorUnits
            #expect(balance == 10000)
            #expect(before.lines.count == 1)
            #expect(before.lines.count == after.lines.count)
            #expect(after.total == 100)
            let backup = SpendWiseV2BackupService(context: context)
            try backup.importData(backup.exportData())
            let restored = MovementHistoryV2Repository(context: ModelContext(container))
            let page = try restored.page(from: start, until: end, scale: 2, currency: "EUR")
            #expect(page.lines.count == 1)
            #expect(page.total == 100)
            #expect(try restored.page(from: start, until: end, scale: 2, currency: "USD").lines.isEmpty)
        }
    }
}

extension FinancialConsistencyTests {
    @Test func savingsTotalsMatchActiveRowsAndStayInOneCurrency() throws {
        for currency in ["EUR", "USD"] {
            let container = try SpendWiseV2PreviewContainer.makeInMemory()
            let context = ModelContext(container)
            let assets = AssetAccountServiceV2(context: context)
            _ = try assets.createSavingAccount(name: "Travel", initialBalanceMinorUnits: 10000, currencyCode: "EUR")
            _ = try assets.createSavingAccount(name: "Other", initialBalanceMinorUnits: 5000, currencyCode: currency, status: currency == "EUR" ? "closed" : "active")
            let analytics = AnalyticsV2ViewModel(context: context)
            analytics.reload()
            let snapshot = try #require(analytics.snapshot)
            #expect(snapshot.savings == (snapshot.currencyCode == "USD" ? 50 : 100))
            let groups = Dictionary(uniqueKeysWithValues: analytics.balancesByCurrency.map { ($0.currencyCode, $0.savings) })
            #expect(groups["EUR"] == 100)
            #expect(groups["USD"] == (currency == "USD" ? 50 : nil))
        }
    }
}

extension FinancialConsistencyTests {
    @Test func mixedTransferUpdatesClosingImmediately() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let bank = SpendAccountV2(name: "Bank", currencyCode: "EUR", minorUnitScale: 2, initialBalanceMinorUnits: 10000)
        context.insert(bank)
        let saving = try AssetAccountServiceV2(context: context).createSavingAccount(name: "Travel", initialBalanceMinorUnits: 0, currencyCode: "EUR")
        let key = V2PeriodKey(date: .now, calendar: .current).rawValue
        let flow = MonthlyCashFlowServiceV2(context: context)
        try flow.refresh()
        try context.save()
        try flow.refresh(changes: [key: 0])
        try context.save()
        try TransferServiceV2(context: context).transfer(amountMinorUnits: 4000, from: .account(bank.id), to: .saving(saving.id), operationID: "move")
        let repo = MonthlySummaryV2Repository(context: context)
        let before = try repo.summary(periodKey: key)?.actualClosingBalanceMinorUnits ?? -1
        try flow.refresh(rebuild: true)
        let after = try repo.summary(periodKey: key)?.actualClosingBalanceMinorUnits ?? -1
        #expect(before == 6000)
        #expect(before == after)
        let service = TransferServiceV2(context: context)
        for _ in 0..<2 {
            try service.transfer(amountMinorUnits: 1200, from: .saving(saving.id), to: .account(bank.id), operationID: "return")
        }
        let summary = try #require(try repo.summary(periodKey: key))
        #expect(summary.actualClosingBalanceMinorUnits == 7200)
        #expect(summary.projectedExpensesMinorUnits == 0)
        #expect(summary.projectedIncomeMinorUnits == 0)
    }
}

extension FinancialConsistencyTests {
    @Test func semiannualAliasesAppearInBudget() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let bank = SpendAccountV2(name: "Main", currencyCode: "EUR", minorUnitScale: 2)
        context.insert(bank)
        let now = Date.now.monthStart
        for frequency in ["semiannual", "semi-annually"] {
            context.insert(RecurringTransactionV2(stableIdentity: frequency, revisionID: "1", startsAt: now,
                frequency: frequency, occurrenceDay: 1, descriptionText: frequency,
                amountMinorUnits: 2500, currencyCode: "EUR", minorUnitScale: 2, kind: "expense", accountID: bank.id))
        }
        try context.save()
        try RecurrenceGenerationServiceV2(context: context).refreshAfterInactivity(now: now)
        let months = try BudgetSettingsView.recurringBudgetMonths(context: context)
        #expect(months[0].semiannualExpenses == 50)
        #expect(months[6].semiannualExpenses == 50)
        #expect(months.reduce(0) { $0 + $1.semiannualExpenses } == 100)
    }
}

extension FinancialConsistencyTests {
    @Test func mixedBankTotalsStaySeparateAndDoNotChangeBalances() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let euro = SpendAccountV2(name: "Main", currencyCode: "EUR", minorUnitScale: 2, initialBalanceMinorUnits: 12000, isPrimary: true)
        let usd = SpendAccountV2(name: "USD", currencyCode: "USD", minorUnitScale: 2, initialBalanceMinorUnits: 5000)
        context.insert(euro)
        context.insert(usd)
        try context.save()
        let viewModel = AccountsV2ViewModel(context: context)
        viewModel.reload()
        #expect(viewModel.balances.totals == ["EUR": 120, "USD": 50])
        let analytics = AnalyticsV2ViewModel(context: context)
        analytics.reload()
        let amounts = Dictionary(uniqueKeysWithValues: analytics.balancesByCurrency.map { ($0.currencyCode, $0.netWorth) })
        #expect(amounts == ["EUR": 120, "USD": 50])
        let period = MonthlyPeriodV2(periodKey: 202612, year: 2026, month: 12)
        context.insert(period)
        let date = Date.monthStart(month: 12, year: 2026)
        for bank in [euro, usd] {
            let code = bank.currencyCode
            context.insert(MonthlyTransactionV2(occurrenceIdentity: code, periodID: period.id, periodKey: 202612,
                occurrenceKey: code, scheduledDate: date, descriptionText: code, scheduledAmountMinorUnits: 2000,
                currencyCode: code, kind: "expense", accountID: bank.id))
        }
        try context.save()
        let repository = CurrentAccountV2Repository(context: context)
        let state = try repository.load(periodKey: 202612)
        let remaining = try #require(try repository.remainingCalculation(for: state, now: date))
        #expect(remaining.currencyCode == "EUR")
        #expect(remaining.base == 120)
        #expect(remaining.unpaidExpenses == 20)
        #expect(remaining.result == 100)
        let next = try repository.remainingCalculation(for: repository.load(periodKey: 202701), now: date)
        #expect(next?.result == 100)
        #expect(!context.hasChanges)
    }

    @Test func subscriptionCostUsesOneCalendarYearWithoutRoundingEachItem() {
        let start = Date.monthStart(month: 1, year: 2026)
        func plan(_ frequency: String, _ amount: Int64) -> RecurringTransactionV2 {
            RecurringTransactionV2(stableIdentity: frequency, revisionID: "1", startsAt: start,
                frequency: frequency, occurrenceWeekday: 5, descriptionText: frequency,
                amountMinorUnits: amount, currencyCode: "EUR", minorUnitScale: 2, kind: "expense", accountID: nil)
        }
        // 2026 starts on Thursday and includes 53 Thursdays.
        let cost = SubscriptionCost([plan("weekly", 100), plan("monthly", 1000),
                                     plan("quarterly", 200), plan("semi-annually", 300), plan("yearly", 500)], year: 2026)
        #expect(cost.annual == 192)
        #expect(cost.monthly == 16)
        #expect(SubscriptionCost([], year: 2026).annual == 0)
    }

    @Test func mixedTransferRepairsPreviousCashFlowMarkerOnce() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let bank = SpendAccountV2(name: "Main", currencyCode: "EUR", minorUnitScale: 2,
                                  initialBalanceMinorUnits: 10000, currentBalanceMinorUnits: 6000)
        context.insert(bank)
        let date = Date.now
        context.insert(RecurrenceGenerationMarkerV2(scopeKey: "monthly-cash-flow"))
        context.insert(AccountMovementV2(effectID: "old::debit", operationID: "old", effectRole: "transferDebit",
            accountID: bank.id, amountMinorUnits: -4000, currencyCode: "EUR", occurredAt: date, kind: "transfer"))
        try context.save()
        for _ in 0..<2 {
            try MonthlyCashFlowServiceV2(context: context).refresh()
            try context.save()
            let key = V2PeriodKey(date: date, calendar: .current).rawValue
            let snapshot = try MonthlySummaryV2Repository(context: context).summary(periodKey: key)
            #expect(snapshot?.actualClosingBalanceMinorUnits == 6000)
        }
    }
}
