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
        #expect(viewModel.snapshot?.summary?.actualClosingBalanceMinorUnits == 187_500)
        #expect(viewModel.snapshot?.accountBalances.first?.currentBalanceMinorUnits == 187_500)
    }
}
