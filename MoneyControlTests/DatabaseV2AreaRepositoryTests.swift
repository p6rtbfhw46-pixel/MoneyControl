import Foundation
import SwiftData
import Testing
@testable import MoneyControl

@MainActor
struct DatabaseV2AreaRepositoryTests {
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
