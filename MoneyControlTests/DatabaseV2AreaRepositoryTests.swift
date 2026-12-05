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
}
