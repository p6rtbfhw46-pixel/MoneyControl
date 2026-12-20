import Foundation
import SwiftData
import Testing
@testable import MoneyControl

@MainActor
struct CurrentAccountV2ViewModelTests {
    @Test func paymentAndIncomeStatusesAreIndependentBeforePaging() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let now = Date()
        let key = V2PeriodKey(date: now, calendar: .current)
        let period = MonthlyPeriodV2(periodKey: key.rawValue, year: key.year, month: key.month)
        context.insert(period)
        for (kind, status) in [("expense","paid"), ("expense","partiallyPaid"), ("income","received"), ("income","projected")] {
            context.insert(MonthlyTransactionV2(occurrenceIdentity: status, periodID: period.id,
                periodKey: key.rawValue, occurrenceKey: status, scheduledDate: now, descriptionText: status,
                scheduledAmountMinorUnits: 1000, paidOrReceivedAmountMinorUnits: status == "partiallyPaid" ? 300 : 0,
                currencyCode: "EUR", kind: kind, status: status))
        }
        try context.save()
        let repo = CurrentAccountV2Repository(context: context)
        for payment in CurrentAccountPaymentFilter.allCases {
            for income in CurrentAccountIncomeFilter.allCases {
                let filter = CurrentAccountV2Filter(payment: payment, income: income)
                let index = try repo.listIndex(periodKey: key.rawValue, kind: nil, status: nil,
                                               order: .nameAscending, filter: filter)
                let expected = (payment == .all ? 2 : 1) + (income == .all ? 2 : 1)
                #expect(index.ids.count == expected)
                #expect(try repo.unpaidExpenses(periodKey: key.rawValue, filter: filter) == (payment == .paid ? 0 : 700))
            }
        }
    }

    @Test
    func allSevenOrdersApplyBeforePagingAndKeepStableTies() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let period = MonthlyPeriodV2(periodKey: 204203, year: 2042, month: 3)
        context.insert(period)
        func add(_ id: String, _ day: Int, _ amount: Int64, _ text: String, _ name: String, _ status: String,
                 income: Bool = false, hour: Int = 0) throws {
            let date = try #require(Calendar.current.date(from: DateComponents(year: 2042, month: 3, day: day, hour: hour)))
            context.insert(MonthlyTransactionV2(occurrenceIdentity: id, periodID: period.id, periodKey: period.periodKey,
                occurrenceKey: id, scheduledDate: date, descriptionText: text, scheduledAmountMinorUnits: amount,
                paidOrReceivedAmountMinorUnits: status == "paid" ? amount : (status == "partiallyPaid" ? 20 : 0),
                currencyCode: "EUR", kind: income ? "income" : "expense", status: status,
                expenseName: income ? nil : name, incomeDescription: income ? name : nil))
        }
        try add("a", 5, 400, "Zebra", "Casa", "projected")
        try add("b", 20, 100, " Alfa ", "Agua", "partiallyPaid", hour: 18)
        try add("c", 18, 500, "Hotel", "Gas", "paid")
        try add("d", 2, 100, "Lima", "Renda", "paid")
        try add("e", 23, 600, "X", "Beta", "paid", income: true)
        try add("f", 20, 100, "B", "Vitor", "projected", income: true)
        try context.save()
        let expected: [CurrentAccountSortOrder: String] = [
            .paymentStatusNewestFirst: "abfdce", .currentPaymentStatusOrder: "abfdce",
            .dateNewestFirst: "dacbfe", .dateOldestFirst: "ebfcad",
            .amountHighestFirst: "ecabfd", .amountLowestFirst: "bfdace", .nameAscending: "becdfa"
        ]
        let model = CurrentAccountV2ViewModel(context: context)
        for order in CurrentAccountSortOrder.allCases {
            let sequence = try #require(expected[order])
            model.reload(periodKey: period.periodKey, transactionLimit: 2, order: order)
            for count in [2, 4, 6] {
                let rows = try #require(model.snapshot?.transactions)
                #expect(rows.map(\.occurrenceIdentity).joined() == String(sequence.prefix(count)), "Order \(order)")
                model.loadNextPage()
            }
        }
        model.reload(periodKey: period.periodKey, transactionLimit: 1, order: .nameAscending,
                     filter: CurrentAccountV2Filter(search: "Zebra"))
        #expect(model.presentation?.matchingRowCount == 1)
        #expect(model.snapshot?.transactions.first?.occurrenceIdentity == "a")
        #expect(model.expenseTypes.count == 4)
    }
    @Test
    func dayElevenOrdersFutureBillsByProximityWithoutMovingPinnedGroups() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let period = MonthlyPeriodV2(periodKey: 204203, year: 2042, month: 3)
        context.insert(period)
        let month = Date.monthStart(month: 3, year: 2042)
        for day in [30, 13, 11, 9, 4, 7, 2] {
            let paid = day == 2 || day == 7
            let row = MonthlyTransactionV2(occurrenceIdentity: String(day), periodID: period.id,
                periodKey: period.periodKey, occurrenceKey: String(day), scheduledDate: month.date(day: day),
                descriptionText: String(day), scheduledAmountMinorUnits: Int64(day * 100),
                paidOrReceivedAmountMinorUnits: paid ? Int64(day * 100) : 0, currencyCode: "EUR",
                kind: "expense", status: paid ? "paid" : "projected")
            context.insert(row)
        }
        try context.save()
        let repository = CurrentAccountV2Repository(context: context)
        for order in CurrentAccountSortOrder.allCases {
            let index = try repository.listIndex(periodKey: period.periodKey, kind: nil, status: nil,
                order: order, filter: .init(), now: month.date(day: 11))
            let result = try repository.load(periodKey: period.periodKey, listIndex: index)
            let days = result.transactions.compactMap { Int($0.occurrenceIdentity) }
            #expect(days.first == 11)
            #expect(Set(days.dropFirst().prefix(2)) == [4, 9])
            switch order {
            case .currentPaymentStatusOrder: #expect(days == [11, 9, 4, 13, 30, 2, 7])
            case .paymentStatusNewestFirst: #expect(days == [11, 9, 4, 13, 30, 7, 2])
            case .dateNewestFirst: #expect(days == [11, 9, 4, 13, 7, 2, 30])
            case .dateOldestFirst: #expect(days == [11, 4, 9, 30, 2, 7, 13])
            default: break
            }
        }
    }

    @Test
    func orderedPagesKeepTodayOverdueAndFlexibleFirst() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let period = MonthlyPeriodV2(periodKey: 204203, year: 2042, month: 3)
        context.insert(period)
        let calendar = Calendar.current
        for index in 0..<205 {
            let day = index == 0 ? 2 : (index == 1 ? 10 : 24)
            let date = try #require(calendar.date(from: DateComponents(year: 2042, month: 3, day: day)))
            let row = MonthlyTransactionV2(occurrenceIdentity: "entry-\(index)", periodID: period.id,
                periodKey: period.periodKey, occurrenceKey: "entry-\(index)", scheduledDate: date,
                descriptionText: "Same", scheduledAmountMinorUnits: Int64(index + 1), currencyCode: "EUR", kind: "expense")
            row.wholeMonthExpense = index == 2
            context.insert(row)
        }
        try context.save()
        let repository = CurrentAccountV2Repository(context: context)
        let index = try repository.listIndex(periodKey: period.periodKey, kind: nil, status: nil,
            order: .amountHighestFirst, filter: CurrentAccountV2Filter(), now: Date.monthStart(month: 3, year: 2042).date(day: 10))
        let first = try repository.load(periodKey: period.periodKey, transactionLimit: 200, listIndex: index)
        let last = try repository.load(periodKey: period.periodKey, transactionLimit: 200, transactionOffset: 200, listIndex: index)
        #expect(first.transactions.count == 200)
        #expect(last.transactions.count == 5)
        let combined = first.transactions + last.transactions
        #expect(combined.map(\.scheduledAmountMinorUnits) == [2, 1, 3] + (4...205).reversed().map { Int64($0) })
        #expect(Set(combined.map(\.id)).count == 205)
        let repeatIndex = try repository.listIndex(periodKey: period.periodKey, kind: nil, status: nil,
            order: .nameAscending, filter: CurrentAccountV2Filter())
        let repeated = try repository.listIndex(periodKey: period.periodKey, kind: nil, status: nil,
            order: .nameAscending, filter: CurrentAccountV2Filter())
        #expect(repeatIndex.ids == repeated.ids)
    }

    @Test
    func filteredCardsIncludeUnloadedPagesAndPreservePartialAmounts() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let now = Date()
        let key = V2PeriodKey(date: now, calendar: .current)
        let period = MonthlyPeriodV2(periodKey: key.rawValue, year: key.year, month: key.month)
        context.insert(period)
        for index in 0...2 {
            context.insert(MonthlyTransactionV2(occurrenceIdentity: "bill-\(index)", periodID: period.id,
                periodKey: key.rawValue, occurrenceKey: "bill-\(index)", scheduledDate: now.addingTimeInterval(Double(index)),
                descriptionText: index == 0 ? "Renda" : "Água", scheduledAmountMinorUnits: 1000,
                paidOrReceivedAmountMinorUnits: index == 1 ? 300 : 0, currencyCode: "EUR", kind: "expense", category: "needs"))
        }
        try MonthlySummaryServiceV2(context: context).rebuildSummary(periodKey: key.rawValue)
        let model = CurrentAccountV2ViewModel(context: context)
        let filter = CurrentAccountV2Filter(categories: [.needs], search: "agua")
        model.reload(periodKey: key.rawValue, transactionLimit: 1, summaryFilter: filter)
        #expect(model.presentation?.rows.count == 1)
        #expect(model.filteredUnpaidExpenses == 17)
        #expect(model.remainingCalculation?.unpaidExpenses == 17)
        model.reload(periodKey: key.rawValue, transactionLimit: 1)
        #expect(model.filteredUnpaidExpenses == nil)
        #expect(model.remainingCalculation?.unpaidExpenses == 27)
    }

    @Test
    func spendingCardKeepsRealZeroOnlyWithinForecastWindow() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let repository = CurrentAccountV2Repository(context: ModelContext(container))
        let now = try #require(Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 14)))
        for key in [202611, 202612, 202701, 202702, 202703, 202912] {
            let calculation = try repository.remainingCalculation(for: repository.load(periodKey: key), now: now)
            if (202612...202702).contains(key) {
                #expect(calculation?.result == 0)
            } else {
                #expect(calculation == nil)
            }
        }
    }

    @Test
    func spendingCardSeparatesReceivedIncomeReservedForNextMonth() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let now = try #require(Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 10)))
        let period = MonthlyPeriodV2(periodKey: 202612, year: 2026, month: 12)
        let next = MonthlyPeriodV2(periodKey: 202701, year: 2027, month: 1)
        context.insert(period)
        context.insert(next)
        let account = SpendAccountV2(name: "Conta", currencyCode: "EUR", minorUnitScale: 2, currentBalanceMinorUnits: 20000)
        context.insert(account)
        let reserved = MonthlyTransactionV2(occurrenceIdentity: "reserved", periodID: period.id, periodKey: period.periodKey,
            occurrenceKey: "reserved", scheduledDate: now, descriptionText: "Vencimento", scheduledAmountMinorUnits: 10000,
            paidOrReceivedAmountMinorUnits: 10000, currencyCode: "EUR", kind: "income", status: "paid")
        reserved.budgetPeriodKey = next.periodKey
        context.insert(reserved)
        context.insert(MonthlyTransactionV2(occurrenceIdentity: "pending", periodID: period.id, periodKey: period.periodKey,
            occurrenceKey: "pending", scheduledDate: now.addingTimeInterval(86400), descriptionText: "Receita",
            scheduledAmountMinorUnits: 3000, currencyCode: "EUR", kind: "income"))
        let summary = MonthlySummaryV2(periodKey: period.periodKey, periodID: period.id)
        summary.unpaidExpensesMinorUnits = 2000
        let upcoming = MonthlySummaryV2(periodKey: next.periodKey, periodID: next.id)
        upcoming.projectedIncomeMinorUnits = 10000
        upcoming.unpaidExpensesMinorUnits = 5000
        context.insert(summary)
        context.insert(upcoming)
        try context.save()
        let repository = CurrentAccountV2Repository(context: context)
        let december = try repository.remainingCalculation(for: repository.load(periodKey: period.periodKey, transactionLimit: 1), now: now)
        let january = try repository.remainingCalculation(for: repository.load(periodKey: next.periodKey), now: now)
        #expect(december == MonthRemainingCalculation(base: 100, income: 30, unpaidExpenses: 20))
        #expect(january == MonthRemainingCalculation(base: 110, income: 100, unpaidExpenses: 50))
    }

    @Test
    func reloadUsesSelectedPeriodAndPersistedSummary() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let period = MonthlyPeriodV2(periodKey: 202612, year: 2026, month: 12)
        let summary = MonthlySummaryV2(periodKey: period.periodKey, periodID: period.id)
        summary.actualClosingBalanceMinorUnits = 187_500
        summary.projectedClosingBalanceMinorUnits = 187_500

        let account = SpendAccountV2(
            name: "Main",
            currencyCode: "EUR",
            minorUnitScale: 2,
            currentBalanceMinorUnits: 187_500
        )
        let transaction = MonthlyTransactionV2(
            occurrenceIdentity: "v2-view-model::202612",
            periodID: period.id,
            periodKey: period.periodKey,
            occurrenceKey: "v2-view-model::202612",
            scheduledDate: Date(),
            descriptionText: "Expense",
            scheduledAmountMinorUnits: 12_500,
            currencyCode: "EUR",
            kind: "expense",
            accountID: account.id
        )

        context.insert(period)
        context.insert(summary)
        context.insert(account)
        context.insert(transaction)
        try context.save()

        let viewModel = CurrentAccountV2ViewModel(context: context)
        viewModel.reload(periodKey: period.periodKey)

        #expect(viewModel.lastError == nil)
        #expect(viewModel.snapshot?.periodKey == period.periodKey)
        #expect(viewModel.snapshot?.transactions.count == 1)
        #expect(viewModel.snapshot?.matchingTransactionCount == 1)
        #expect(viewModel.snapshot?.summary?.actualClosingBalanceMinorUnits == 187_500)
        #expect(viewModel.snapshot?.accountBalances.first?.currentBalanceMinorUnits == 187_500)
        #expect(viewModel.presentation?.rows.count == 1)
        #expect(viewModel.presentation?.summary?.projectedClosingBalance == Decimal(string: "1875"))

        let editorRequest = try viewModel.editorRequest(transactionID: transaction.id)
        #expect(editorRequest.transactionID == transaction.id)
        #expect(editorRequest.title == "Expense")
        let paymentRequest = try viewModel.paymentRequest(
            transactionID: transaction.id,
            accountID: account.id,
            amountMinorUnits: 500
        )
        #expect(paymentRequest.remainingAmountMinorUnits == 12_500)
        #expect(paymentRequest.initialAmountMinorUnits == 500)
        #expect(paymentRequest.currencyCode == "EUR")
    }

    @Test
    func listPagesKeepOccurrenceIdentifiersAndEditableReceivedIncome() async throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let period = MonthlyPeriodV2(periodKey: 202612, year: 2026, month: 12)
        context.insert(period)
        let series = RecurringTransactionV2(stableIdentity: "salary", revisionID: "one", startsAt: .now,
            frequency: "monthly", occurrenceDay: 10, descriptionText: "Vencimento", amountMinorUnits: 10000,
            currencyCode: "EUR", minorUnitScale: 2, kind: "income")
        context.insert(series)
        for index in 0..<5 {
            context.insert(MonthlyTransactionV2(occurrenceIdentity: "item-\(index)", periodID: period.id,
                periodKey: period.periodKey, recurringTransactionID: index == 4 ? series.id : nil,
                occurrenceKey: "item-\(index)", scheduledDate: Date(timeIntervalSince1970: Double(index)),
                descriptionText: "Receita", scheduledAmountMinorUnits: 10000, paidOrReceivedAmountMinorUnits: 10000,
                currencyCode: "EUR", kind: "income", status: "paid"))
        }
        try context.save()
        let model = CurrentAccountV2ViewModel(context: context)
        model.reload(periodKey: period.periodKey, transactionLimit: 2, kind: "income", status: "paid")
        #expect(model.presentation?.rows.count == 2)
        model.loadNextPage()
        #expect(model.presentation?.rows.count == 4)
        await model.loadCalendarMonth(period.periodKey)
        model.loadNextPage()
        let rows = try #require(model.presentation?.rows)
        #expect(Set(rows.map(\.id)).count == 5)
        let last = try #require(model.snapshot?.transactions.last)
        let request = try model.editorRequest(transactionID: last.id)
        #expect(request.transactionID == last.id)
        #expect(request.recurringTransactionID == series.id)
        #expect(request.paidAmountMinorUnits == 10000)
    }

    @Test
    func repositoryAppliesKindAndStatusBeforePagination() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let period = MonthlyPeriodV2(periodKey: 202612, year: 2026, month: 12)
        context.insert(period)
        context.insert(MonthlyTransactionV2(
            occurrenceIdentity: "expense",
            periodID: period.id,
            periodKey: period.periodKey,
            occurrenceKey: "expense",
            scheduledDate: Date(timeIntervalSince1970: 1),
            descriptionText: "Expense",
            scheduledAmountMinorUnits: 100,
            currencyCode: "EUR",
            kind: "expense",
            status: "projected"
        ))
        context.insert(MonthlyTransactionV2(
            occurrenceIdentity: "income",
            periodID: period.id,
            periodKey: period.periodKey,
            occurrenceKey: "income",
            scheduledDate: Date(timeIntervalSince1970: 2),
            descriptionText: "Income",
            scheduledAmountMinorUnits: 200,
            currencyCode: "EUR",
            kind: "income",
            status: "received"
        ))
        context.insert(MonthlyTransactionV2(
            occurrenceIdentity: "income-2",
            periodID: period.id,
            periodKey: period.periodKey,
            occurrenceKey: "income-2",
            scheduledDate: Date(timeIntervalSince1970: 3),
            descriptionText: "Income 2",
            scheduledAmountMinorUnits: 300,
            currencyCode: "EUR",
            kind: "income",
            status: "received"
        ))
        try context.save()

        let snapshot = try CurrentAccountV2Repository(context: context).load(
            periodKey: period.periodKey,
            transactionLimit: 1,
            transactionOffset: 1,
            kind: "income",
            status: "received"
        )

        #expect(snapshot.transactions.count == 1)
        #expect(snapshot.matchingTransactionCount == 2)
        #expect(snapshot.transactions.first?.descriptionText == "Income 2")
        #expect(snapshot.transactions.first?.kind == "income")
        #expect(snapshot.transactions.first?.status == "received")
    }
}
