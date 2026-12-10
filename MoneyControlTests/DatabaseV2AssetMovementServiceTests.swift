import Foundation
import SwiftData
import Testing
@testable import MoneyControl

@MainActor
struct DatabaseV2AssetMovementServiceTests {
    @Test
    func creditAndSavingBalancesUseReconciliableHistories() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let credit = CreditAccountV2(name: "Credit", currencyCode: "EUR")
        let saving = SavingAccountV2(name: "Saving", currencyCode: "EUR")
        context.insert(credit)
        context.insert(saving)
        try context.save()

        let service = AssetMovementServiceV2(context: context)
        try service.recordCreditMovement(
            accountID: credit.id,
            amountMinorUnits: 500,
            kind: "payment",
            operationID: "credit-operation",
            effectID: "credit-effect"
        )
        try service.recordSavingMovement(
            accountID: saving.id,
            amountMinorUnits: 800,
            kind: "deposit",
            operationID: "saving-operation",
            effectID: "saving-effect"
        )
        try service.recordSavingMovement(
            accountID: saving.id,
            amountMinorUnits: 800,
            kind: "deposit",
            operationID: "saving-operation",
            effectID: "saving-effect"
        )

        let creditMovements = try context.fetch(FetchDescriptor<CreditMovementV2>())
        let savingMovements = try context.fetch(FetchDescriptor<SavingMovementV2>())
        let auditEntries = try context.fetch(FetchDescriptor<AuditLogEntryV2>())
        #expect(credit.currentBalanceMinorUnits == 500)
        #expect(saving.currentBalanceMinorUnits == 800)
        #expect(creditMovements.count == 1)
        #expect(savingMovements.count == 1)
        #expect(auditEntries.count == 2)
        #expect(Set(auditEntries.map(\.eventIdentity)) == ["credit::credit-effect", "saving::saving-effect"])
    }

    @Test
    func movementEditsAndDeletesAdjustPersistedBalancesAtomically() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let credit = CreditAccountV2(name: "Credit", currencyCode: "EUR")
        let saving = SavingAccountV2(name: "Saving", currencyCode: "EUR")
        context.insert(credit)
        context.insert(saving)
        try context.save()

        let service = AssetMovementServiceV2(context: context)
        try service.recordCreditMovement(accountID: credit.id, amountMinorUnits: 500, kind: "expense", operationID: "c-create", effectID: "c-effect")
        try service.recordSavingMovement(accountID: saving.id, amountMinorUnits: 800, kind: "deposit", operationID: "s-create", effectID: "s-effect")

        try service.updateCreditMovement(effectID: "c-effect", amountMinorUnits: 900, kind: "expense", operationID: "c-update")
        try service.updateSavingMovement(effectID: "s-effect", amountMinorUnits: 1_200, kind: "deposit", operationID: "s-update")
        #expect(credit.currentBalanceMinorUnits == 900)
        #expect(saving.currentBalanceMinorUnits == 1_200)

        try service.deleteCreditMovement(effectID: "c-effect", operationID: "c-delete")
        try service.deleteSavingMovement(effectID: "s-effect", operationID: "s-delete")
        #expect(credit.currentBalanceMinorUnits == 0)
        #expect(saving.currentBalanceMinorUnits == 0)
        #expect(try context.fetch(FetchDescriptor<CreditMovementV2>()).isEmpty)
        #expect(try context.fetch(FetchDescriptor<SavingMovementV2>()).isEmpty)
    }
}
