import Foundation
import SwiftData
import Testing
@testable import MoneyControl

@MainActor
struct DatabaseV2AssetAccountServiceTests {
    @Test
    func openingBalancesArePersistedWithMovementsAndAudit() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let service = AssetAccountServiceV2(context: context)

        let credit = try service.createCreditAccount(
            name: "Cartão",
            initialDebtMinorUnits: 1_250,
            currencyCode: "EUR",
            now: Date(timeIntervalSince1970: 100)
        )
        let saving = try service.createSavingAccount(
            name: "Reserva",
            initialBalanceMinorUnits: 2_500,
            currencyCode: "EUR",
            now: Date(timeIntervalSince1970: 100)
        )

        #expect(credit.currentBalanceMinorUnits == 1_250)
        #expect(saving.currentBalanceMinorUnits == 2_500)
        #expect(try context.fetch(FetchDescriptor<CreditMovementV2>()).count == 1)
        #expect(try context.fetch(FetchDescriptor<SavingMovementV2>()).count == 1)
        let creditMovement = try context.fetch(FetchDescriptor<CreditMovementV2>()).first
        let savingMovement = try context.fetch(FetchDescriptor<SavingMovementV2>()).first
        #expect(creditMovement?.operationID == "credit-opening::\(credit.id.uuidString)")
        #expect(creditMovement?.effectID == "credit-opening::\(credit.id.uuidString)::movement")
        #expect(savingMovement?.operationID == "saving-opening::\(saving.id.uuidString)")
        #expect(savingMovement?.effectID == "saving-opening::\(saving.id.uuidString)::movement")
        #expect(try context.fetch(FetchDescriptor<AuditLogEntryV2>()).count == 2)
    }

    @Test
    func metadataUpdatesArePersistedAtomicallyAndAuditedIdempotently() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let service = AssetAccountServiceV2(context: context)
        let credit = try service.createCreditAccount(
            name: "Cartão",
            initialDebtMinorUnits: 1_000,
            currencyCode: "EUR"
        )
        let saving = try service.createSavingAccount(
            name: "Reserva",
            initialBalanceMinorUnits: 2_000,
            currencyCode: "EUR"
        )

        try service.updateCreditAccount(
            id: credit.id,
            name: "Empréstimo",
            details: "Renovado",
            creditType: "loan",
            creditLimitMinorUnits: 50_000,
            status: "active",
            operationID: "credit-update-1"
        )
        try service.updateCreditAccount(
            id: credit.id,
            name: "Empréstimo",
            details: "Renovado",
            creditType: "loan",
            creditLimitMinorUnits: 50_000,
            status: "active",
            operationID: "credit-update-1"
        )
        try service.updateSavingAccount(
            id: saving.id,
            name: "Reserva férias",
            details: "Objetivo",
            targetAmountMinorUnits: 10_000,
            status: "closed",
            operationID: "saving-update-1"
        )

        #expect(credit.name == "Empréstimo")
        #expect(credit.details == "Renovado")
        #expect(credit.creditType == "loan")
        #expect(credit.creditLimitMinorUnits == 50_000)
        #expect(saving.name == "Reserva férias")
        #expect(saving.targetAmountMinorUnits == 10_000)
        #expect(saving.status == "closed")
        let audit = try context.fetch(FetchDescriptor<AuditLogEntryV2>())
        #expect(audit.filter { $0.eventIdentity == "credit-update::credit-update-1" }.count == 1)
        #expect(audit.filter { $0.eventIdentity == "saving-update::saving-update-1" }.count == 1)
    }

    @Test
    func deletingZeroBalanceAssetsRemovesAccountAndMovements() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let service = AssetAccountServiceV2(context: context)
        let credit = try service.createCreditAccount(name: "Cartão", initialDebtMinorUnits: 1_000, currencyCode: "EUR")
        let saving = try service.createSavingAccount(name: "Reserva", initialBalanceMinorUnits: 1_000, currencyCode: "EUR")
        try AssetMovementServiceV2(context: context).deleteCreditMovement(effectID: "credit-opening::\(credit.id.uuidString)::movement", operationID: "credit-zero")
        try AssetMovementServiceV2(context: context).deleteSavingMovement(effectID: "saving-opening::\(saving.id.uuidString)::movement", operationID: "saving-zero")
        try service.deleteCreditAccount(id: credit.id, operationID: "credit-delete")
        try service.deleteSavingAccount(id: saving.id, operationID: "saving-delete")
        #expect(try context.fetch(FetchDescriptor<CreditAccountV2>()).isEmpty)
        #expect(try context.fetch(FetchDescriptor<SavingAccountV2>()).isEmpty)
    }

    @Test
    func deletingNonZeroAssetIsRejectedWithoutRemovingIt() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let service = AssetAccountServiceV2(context: context)
        let credit = try service.createCreditAccount(name: "Cartão", initialDebtMinorUnits: 100, currencyCode: "EUR")
        #expect(throws: AssetAccountServiceV2Error.accountHasBalance(100)) {
            try service.deleteCreditAccount(id: credit.id, operationID: "blocked")
        }
        #expect(try context.fetch(FetchDescriptor<CreditAccountV2>()).count == 1)
    }
}
