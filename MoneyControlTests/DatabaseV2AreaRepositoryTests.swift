import Foundation
import SwiftData
import Testing
@testable import MoneyControl

@MainActor
struct DatabaseV2AreaRepositoryTests {
    @Test @MainActor
    func savingsScenarioRoundsEachMonthAndSkipsExcludedOrNegativeMonths() {
        let details = [800.0, 800, -50, 800, 1.03].enumerated().map { index, amount in
            SavingsPotentialMonthDetail(month: Date.monthStart(month: index + 1, year: 2026),
                                        recurringIncome: 950, recurringExpenses: 950 - amount)
        }
        let plan = SavingsReinforcement(details: details, percent: 25, excluded: [2])
        #expect(plan.months.map(\.extra) == [200, 0, 0, 200, Decimal(26) / 100])
        #expect(plan.total == Decimal(40026) / 100)
        #expect(plan.firstMonth(reaching: 400) == details[3].month)
        #expect(plan.firstMonth(reaching: 401) == nil)
        #expect(plan.firstMonth(reaching: 0) == nil)
        #expect(SavingsReinforcement(details: details, percent: 100, excluded: Set(1...12)).total == 0)
    }

    @Test
    func analyticsHistoryCountsLivePostingsOnceAcrossTiedPages() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let day = Date().monthStart
        let bank = SpendAccountV2(name: "Bank", currencyCode: "EUR", minorUnitScale: 2)
        let saving = SavingAccountV2(name: "Trip", currencyCode: "EUR")
        let card = CreditAccountV2(name: "Card", currencyCode: "EUR")
        context.insert(bank)
        context.insert(saving)
        context.insert(card)
        context.insert(AuditLogEntryV2(eventIdentity: "edit", date: day, action: "accountUpdated", title: "Not a posting", amountMinorUnits: 99999))
        for (role, units) in [("transferDebit", -100), ("transferCredit", 100), ("expense", -250), ("creditAdvance", 300)] {
            context.insert(AccountMovementV2(effectID: role, operationID: role, effectRole: role, accountID: bank.id,
                amountMinorUnits: Int64(units), currencyCode: "EUR", occurredAt: day, kind: role))
        }
        for effect in ["linked::expense", "deposit", "opening"] {
            context.insert(SavingMovementV2(effectID: effect, operationID: effect, savingAccountID: saving.id,
                amountMinorUnits: 250, currencyCode: "EUR", kind: effect == "opening" ? "openingBalance" : "deposit", occurredAt: day))
        }
        let purchase = CreditMovementV2(effectID: "advance", operationID: "advance", creditAccountID: card.id,
            amountMinorUnits: 300, currencyCode: "EUR", kind: "debtIncrease", occurredAt: day)
        context.insert(purchase)
        try context.save()
        let repo = MovementHistoryV2Repository(context: context)
        let first = try repo.page(from: day, until: day.nextMonthStart, scale: 2, limit: 2)
        let cursor = try #require(first.next)
        let second = try repo.page(from: day, until: day.nextMonthStart, scale: 2, after: cursor, limit: 2)
        #expect(first.total == 9)
        #expect(second.next == nil)
        #expect((first.lines + second.lines).map(\.id) == ["bank-expense", "bank-transferDebit", "saving-deposit", "credit-advance"])
        context.delete(purchase)
        try context.save()
        let edited = try repo.page(from: day, until: day.nextMonthStart, scale: 2)
        #expect(edited.total == 6)
        #expect(edited.lines.count == 3)
    }

    @Test
    func evolutionUsesEndOfDayActualsAndOnlyOutstandingForecasts() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let calendar = Calendar.current
        let start = Date().monthStart
        let today = try #require(calendar.date(byAdding: .day, value: 10, to: start))
        let yesterday = try #require(calendar.date(byAdding: .day, value: -1, to: today))
        let tomorrow = try #require(calendar.date(byAdding: .day, value: 1, to: today))
        let close = try #require(calendar.date(byAdding: .day, value: -1, to: start.nextMonthStart))
        let saving = SavingAccountV2(name: "Trip", currencyCode: "EUR")
        let card = CreditAccountV2(name: "Card", currencyCode: "EUR")
        let bank = SpendAccountV2(name: "Bank", currencyCode: "EUR", minorUnitScale: 2)
        saving.currentBalanceMinorUnits = 2000
        card.currentBalanceMinorUnits = 8000
        context.insert(saving)
        context.insert(card)
        context.insert(bank)
        let key = V2PeriodKey(date: start, calendar: calendar)
        let period = MonthlyPeriodV2(periodKey: key.rawValue, year: key.year, month: key.month)
        context.insert(period)
        let flexible = MonthlyTransactionV2(occurrenceIdentity: "flex", periodID: period.id, periodKey: key.rawValue,
            occurrenceKey: "flex", scheduledDate: start, descriptionText: "Trip", scheduledAmountMinorUnits: 10000,
            paidOrReceivedAmountMinorUnits: 2000, currencyCode: "EUR", kind: "expense", status: "partiallyPaid",
            linkedSavingID: saving.id, accountID: bank.id)
        flexible.wholeMonthExpense = true
        context.insert(flexible)
        context.insert(MonthlyTransactionV2(occurrenceIdentity: "loan", periodID: period.id, periodKey: key.rawValue,
            occurrenceKey: "loan", scheduledDate: tomorrow, descriptionText: "Loan", scheduledAmountMinorUnits: 4000,
            currencyCode: "EUR", kind: "expense", linkedCreditID: card.id, accountID: bank.id))
        let evening = yesterday.addingTimeInterval(18 * 3600)
        context.insert(SavingMovementV2(effectID: "linked::part", operationID: "part", savingAccountID: saving.id,
            amountMinorUnits: 2000, currencyCode: "EUR", kind: "deposit", occurredAt: evening))
        context.insert(AccountMovementV2(effectID: "part", operationID: "part", effectRole: "expense", accountID: bank.id,
            transactionID: flexible.id, amountMinorUnits: -2000, currencyCode: "EUR", occurredAt: evening, kind: "expensePaid"))
        try context.save()
        let model = AnalyticsV2ViewModel(context: context)
        model.reload()
        let cash = try model.dailyCashChanges(from: start, through: close, today: today)
        #expect(cash[start] == nil)
        #expect(cash[yesterday]?.amount == -20)
        #expect(cash[tomorrow]?.amount == -40)
        #expect(cash[close]?.amount == -80)
        let saved = try model.dailyAssetBalances(savings: true, from: start, through: close, today: today)
        let debt = try model.dailyAssetBalances(savings: false, from: start, through: close, today: today)
        #expect(saved[start] == 0)
        #expect(saved[yesterday] == 20)
        #expect(saved[today] == 20)
        #expect(saved[close] == 100)
        #expect(debt[today] == 80)
        #expect(debt[tomorrow] == 40)
    }

    @Test
    func creditTotalsExcludeOpeningDebtAndIncludeEveryPage() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let month = Date().monthStart
        let account = try AssetAccountServiceV2(context: context).createCreditAccount(name: "Card",
            initialDebtMinorUnits: 10_000, currencyCode: "EUR", details: "Lisbon", creditType: "loan",
            creditLimitMinorUnits: 40_000, status: "settled", now: month)
        let assets = AssetMovementServiceV2(context: context)
        for index in 0..<201 {
            try assets.recordCreditMovement(accountID: account.id, amountMinorUnits: 100, kind: "purchase",
                operationID: "entry-\(index)", effectID: "entry-\(index)", occurredAt: month, persist: false)
        }
        try assets.recordCreditMovement(accountID: account.id, amountMinorUnits: -300, kind: "payment",
            operationID: "pay", effectID: "pay", occurredAt: month)
        try assets.recordCreditMovement(accountID: account.id, amountMinorUnits: 500, kind: "purchase",
            operationID: "later", effectID: "later", occurredAt: month.nextMonthStart)
        let list = CreditAccountsV2ViewModel(context: context)
        list.reload(variationMonth: month)
        #expect(list.variations[account.id] == 198)
        let detail = CreditDetailV2ViewModel(context: context, accountID: account.id)
        detail.reload()
        let first = try #require(detail.presentation)
        #expect(first.movements.count == 100)
        #expect(first.monthIncreaseMinorUnits == 20_100)
        #expect(first.monthPaidMinorUnits == 300)
        #expect(first.balanceMinorUnits == 30_300)
        for _ in 0..<2 {
            let last = try #require(detail.presentation?.movements.last?.id)
            detail.loadMore(after: last)
            detail.loadMore(after: last)
        }
        let rows = try #require(detail.presentation?.movements)
        #expect(rows.count == 203)
        #expect(Set(rows.map(\.id)).count == 203)
        #expect(detail.presentation?.monthVariationMinorUnits == 19_800)
    }

    @Test
    func savingSummaryUsesAllPagesAndClosesEachMonthAtItsOwnBalance() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let month = Date().monthStart
        let previous = try #require(Calendar.current.date(byAdding: .month, value: -1, to: month))
        let opening = try #require(Calendar.current.date(byAdding: .month, value: -18, to: month))
        let account = try AssetAccountServiceV2(context: context).createSavingAccount(name: "Viagem",
            initialBalanceMinorUnits: 10_000, currencyCode: "EUR", now: opening)
        let other = try AssetAccountServiceV2(context: context).createSavingAccount(name: "Outra",
            initialBalanceMinorUnits: 20_000, currencyCode: "EUR")
        let assets = AssetMovementServiceV2(context: context)
        for index in 0..<201 {
            try assets.recordSavingMovement(accountID: account.id, amountMinorUnits: 100, kind: "deposit",
                operationID: "entry-\(index)", effectID: "entry-\(index)", occurredAt: month, persist: false)
        }
        for (id, accountID, date, units) in [("before", account.id, previous, 500),
            ("after", account.id, month.nextMonthStart, 800), ("another", other.id, month, 900),
            ("withdraw", account.id, month, -300)] {
            try assets.recordSavingMovement(accountID: accountID, amountMinorUnits: Int64(units),
                kind: units > 0 ? "deposit" : "withdrawal", operationID: id, effectID: id, occurredAt: date, persist: false)
        }
        try context.save()
        let detail = SavingDetailV2ViewModel(context: context, accountID: account.id)
        detail.reload()
        let first = try #require(detail.presentation)
        #expect(first.movements.count == 100)
        #expect(first.summary.deposits == 20_100)
        #expect(first.summary.withdrawals == 300)
        #expect(first.monthVariationMinorUnits == 19_800)
        #expect(first.summary.closingBalances.count == 12)
        #expect(first.summary.closingBalances[previous] == 10_500)
        #expect(first.summary.closingBalances[month] == 30_300)
        #expect(first.balanceMinorUnits == 31_100)
        for _ in 0..<2 {
            let last = try #require(detail.presentation?.movements.last?.id)
            detail.loadMore(after: last)
            detail.loadMore(after: last)
        }
        let rows = try #require(detail.presentation?.movements)
        #expect(rows.count == 204)
        #expect(Set(rows.map(\.id)).count == 204)
        #expect(rows.last?.id == "before")
        #expect(!rows.contains { $0.kind == "openingBalance" || $0.id == "another" })
    }

    @Test
    func historyPagesIncludeTiesPastFiveHundredAndTotalTheWholeInterval() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let start = Date().monthStart
        let end = start.nextMonthStart
        for index in 0...501 {
            context.insert(AuditLogEntryV2(eventIdentity: "event-\(index)", date: index == 501 ? end : start,
                action: "expensePaid", title: "Test", amountMinorUnits: index.isMultiple(of: 2) ? -100 : 100))
        }
        try context.save()
        let history = AuditHistoryV2Repository(context: context)
        let first = try history.rows(startDate: start, endDateExclusive: end)
        let last = try history.rows(startDate: start, endDateExclusive: end, offset: first.count)
        #expect(first.count == 500)
        #expect(last.count == 1)
        #expect(Set((first + last).map(\.id)).count == 501)
        #expect(try history.totalMagnitude(startDate: start, endDateExclusive: end, scale: 2) == 501)
    }

    @Test
    func managementTotalsIncludeAccountsAndPlansAfterTheFirstHundred() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        for index in 1...101 {
            let name = "Test \(index)"
            context.insert(SpendAccountV2(name: name, currencyCode: "EUR", minorUnitScale: 2, initialBalanceMinorUnits: 100))
            context.insert(CreditAccountV2(name: name, currencyCode: "EUR"))
            context.insert(SavingAccountV2(name: name, currencyCode: "EUR"))
            context.insert(PlanningV2(name: name))
        }
        try context.save()
        let accounts = AccountsV2ViewModel(context: context)
        let savings = SavingAccountsV2ViewModel(context: context)
        let credits = CreditAccountsV2ViewModel(context: context)
        let plans = PlanningV2ViewModel(context: context)
        accounts.reload()
        savings.reload()
        credits.reload()
        plans.reload()
        #expect(accounts.totalBalanceMinorUnits == 10_100)
        #expect(accounts.rows.count == 101)
        #expect(savings.rows.count == 101)
        #expect(credits.rows.count == 101)
        #expect(plans.rows.count == 101)
        let last = try #require(plans.rows.last)
        for index in 0...200 {
            if index <= 100 {
                context.insert(PlanningItemV2(planningID: last.id, title: "Item \(index)",
                    targetAmountMinorUnits: 100, currencyCode: "EUR"))
            }
            context.insert(PlanningMovementV2(effectID: "entry-\(index)", operationID: "op-\(index)",
                planningID: last.id, amountMinorUnits: 100, currencyCode: "EUR", occurredAt: Date().monthStart,
                kind: "planningOnly"))
        }
        try context.save()
        let detail = PlanningV2DetailViewModel(context: context, planningID: last.id)
        detail.reload()
        #expect(detail.planning?.id == last.id)
        #expect(detail.header?.itemCount == 101)
        #expect(detail.plannedAmount == 101)
        #expect(detail.header?.realAmount == 201)
        #expect(detail.items.count == 100)
        #expect(detail.movements.count == 200)
        let lastItem = try #require(detail.items.last)
        let lastMovement = try #require(detail.movements.last)
        detail.loadMoreItems(after: lastItem.id)
        detail.loadMoreMovements(after: lastMovement.effectID)
        #expect(Set(detail.items.map(\.id)).count == 101)
        #expect(Set(detail.movements.map(\.effectID)).count == 201)
    }

    @Test
    func repositoriesScopeByAreaAndApplyLimits() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let creditA = CreditAccountV2(name: "Credit A", currencyCode: "EUR")
        let creditB = CreditAccountV2(name: "Credit B", currencyCode: "EUR")
        let savingA = SavingAccountV2(name: "Saving A", currencyCode: "EUR")
        let planningA = PlanningV2(name: "Planning A")
        let planningB = PlanningV2(name: "Planning B")
        context.insert(creditA)
        context.insert(creditB)
        context.insert(savingA)
        context.insert(planningA)
        context.insert(planningB)
        context.insert(CreditMovementV2(
            effectID: "credit-a-1",
            operationID: "credit-op-a-1",
            creditAccountID: creditA.id,
            amountMinorUnits: 100,
            currencyCode: "EUR",
            kind: "payment",
            occurredAt: Date(timeIntervalSince1970: 1)
        ))
        context.insert(CreditMovementV2(
            effectID: "credit-b-1",
            operationID: "credit-op-b-1",
            creditAccountID: creditB.id,
            amountMinorUnits: 200,
            currencyCode: "EUR",
            kind: "payment",
            occurredAt: Date(timeIntervalSince1970: 2)
        ))
        context.insert(SavingMovementV2(
            effectID: "saving-a-1",
            operationID: "saving-op-a-1",
            savingAccountID: savingA.id,
            amountMinorUnits: 300,
            currencyCode: "EUR",
            kind: "deposit",
            occurredAt: Date(timeIntervalSince1970: 3)
        ))
        let item = PlanningItemV2(
            planningID: planningA.id,
            title: "Target",
            targetAmountMinorUnits: 1_000,
            currencyCode: "EUR"
        )
        context.insert(item)
        context.insert(PlanningMovementV2(
            effectID: "planning-a-1",
            operationID: "planning-op-a-1",
            planningID: planningA.id,
            planningItemID: item.id,
            amountMinorUnits: 400,
            currencyCode: "EUR",
            occurredAt: Date(timeIntervalSince1970: 4),
            kind: "contribution"
        ))
        try context.save()

        let repositories = DatabaseV2RepositoryContext(context: context)

        #expect(try repositories.creditAccounts.accounts().count == 2)
        #expect(try repositories.creditAccounts.movements(accountID: creditA.id).map(\.effectID) == ["credit-a-1"])
        #expect(try repositories.creditAccounts.movements(accountID: creditB.id).map(\.effectID) == ["credit-b-1"])
        #expect(try repositories.savingAccounts.movements(accountID: savingA.id).map(\.effectID) == ["saving-a-1"])
        #expect(try repositories.plannings.plannings(limit: 1).count == 1)
        #expect(try repositories.plannings.items(planningID: planningA.id).map(\.id) == [item.id])
        #expect(try repositories.plannings.movements(planningID: planningA.id).map(\.effectID) == ["planning-a-1"])
        #expect(try repositories.plannings.items(planningID: planningB.id).isEmpty)
    }

    @Test
    func assetViewModelsPreserveOriginalPresentationMetadata() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let credit = CreditAccountV2(
            name: "Cartão",
            currencyCode: "EUR",
            details: "Principal",
            creditType: "loan",
            creditLimitMinorUnits: 10_000,
            status: "active"
        )
        let saving = SavingAccountV2(
            name: "Férias",
            currencyCode: "EUR",
            details: "Objetivo anual",
            targetAmountMinorUnits: 50_000,
            status: "closed"
        )
        context.insert(credit)
        context.insert(saving)
        try context.save()

        let creditViewModel = CreditAccountsV2ViewModel(context: context)
        let savingViewModel = SavingAccountsV2ViewModel(context: context)
        creditViewModel.reload()
        savingViewModel.reload()

        #expect(creditViewModel.rows.first?.details == "Principal")
        #expect(creditViewModel.rows.first?.creditType == "loan")
        #expect(creditViewModel.rows.first?.limitOrTargetMinorUnits == 10_000)
        #expect(savingViewModel.rows.first?.details == "Objetivo anual")
        #expect(savingViewModel.rows.first?.status == "closed")
        #expect(savingViewModel.rows.first?.limitOrTargetMinorUnits == 50_000)
    }

    @Test
    func assetPresentationProvidesBalancesMonthTotalsAndScopedMovements() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let credit = CreditAccountV2(name: "Cartão", currencyCode: "EUR", creditLimitMinorUnits: 20_000)
        let saving = SavingAccountV2(name: "Férias", currencyCode: "EUR", targetAmountMinorUnits: 50_000)
        context.insert(credit)
        context.insert(saving)

        let now = Date()
        let oldDate = Calendar.current.date(byAdding: .month, value: -2, to: now)!
        context.insert(CreditMovementV2(
            effectID: "credit-current", operationID: "credit-current-op", creditAccountID: credit.id,
            amountMinorUnits: 2_500, currencyCode: "EUR", kind: "expense", occurredAt: now
        ))
        context.insert(CreditMovementV2(
            effectID: "credit-paid", operationID: "credit-paid-op", creditAccountID: credit.id,
            amountMinorUnits: -1_000, currencyCode: "EUR", kind: "payment", occurredAt: now
        ))
        context.insert(CreditMovementV2(
            effectID: "credit-old", operationID: "credit-old-op", creditAccountID: credit.id,
            amountMinorUnits: 7_000, currencyCode: "EUR", kind: "expense", occurredAt: oldDate
        ))
        context.insert(SavingMovementV2(
            effectID: "saving-current", operationID: "saving-current-op", savingAccountID: saving.id,
            amountMinorUnits: 3_000, currencyCode: "EUR", kind: "deposit", occurredAt: now
        ))
        try context.save()

        let repository = AssetPresentationRepositoryV2(context: context)
        let creditPresentation = try #require(try repository.credit(accountID: credit.id))
        let savingPresentation = try #require(try repository.saving(accountID: saving.id))

        #expect(creditPresentation.movements.count == 3)
        #expect(creditPresentation.monthIncreaseMinorUnits == 2_500)
        #expect(creditPresentation.monthPaidMinorUnits == 1_000)
        #expect(creditPresentation.monthVariationMinorUnits == 1_500)
        #expect(savingPresentation.monthVariationMinorUnits == 3_000)
        #expect(try repository.credit(accountID: UUID()) == nil)
    }

    @Test
    func assetDetailViewModelsFilterV2MovementsAndExposeTotals() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let credit = CreditAccountV2(name: "Cartão", currencyCode: "EUR")
        context.insert(credit)
        let calendar = Calendar(identifier: .gregorian)
        let now = Date()
        context.insert(CreditMovementV2(
            effectID: "detail-a", operationID: "detail-op-a", creditAccountID: credit.id,
            amountMinorUnits: 1_000, currencyCode: "EUR", kind: "expense", occurredAt: now
        ))
        context.insert(CreditMovementV2(
            effectID: "detail-b", operationID: "detail-op-b", creditAccountID: credit.id,
            amountMinorUnits: -400, currencyCode: "EUR", kind: "payment", occurredAt: now
        ))
        try context.save()

        let viewModel = CreditDetailV2ViewModel(context: context, accountID: credit.id, calendar: calendar)
        viewModel.reload()
        #expect(viewModel.visibleMovements.count == 2)
        #expect(viewModel.positiveTotalMinorUnits == 1_000)
        #expect(viewModel.negativeTotalMinorUnits == 400)
        viewModel.selectedKind = "payment"
        #expect(viewModel.visibleMovements.map(\.id) == ["detail-b"])
        viewModel.selectedMonth = nil
        #expect(viewModel.visibleMovements.count == 1)
    }
}
