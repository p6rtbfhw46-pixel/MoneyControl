import Foundation
import SwiftData
import Testing
@testable import MoneyControl

@MainActor
struct CurrentAccountV2ViewModelTests {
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
    func listPagesKeepOccurrenceIdentifiersAndEditableReceivedIncome() throws {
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
        model.loadNextPage()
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
