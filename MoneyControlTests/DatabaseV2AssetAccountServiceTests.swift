import Foundation
import SwiftData
import Testing
@testable import MoneyControl

@MainActor
struct DatabaseV2AssetAccountServiceTests {
    @Test
    func savingsCardsUseCurrentMonthWithoutOpeningBalanceAndDetachDeletedSavings() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let service = AssetAccountServiceV2(context: context)
        let month = Date().monthStart
        let saving = try service.createSavingAccount(name: "Viagem", initialBalanceMinorUnits: 10_000,
            currencyCode: "EUR", details: "Lisboa", targetAmountMinorUnits: 20_000, now: month)
        let asset = AssetMovementServiceV2(context: context)
        try asset.recordSavingMovement(accountID: saving.id, amountMinorUnits: 500, kind: "deposit",
            operationID: "previous", effectID: "previous", occurredAt: month.addingTimeInterval(-1))
        try asset.recordSavingMovement(accountID: saving.id, amountMinorUnits: 800, kind: "deposit",
            operationID: "deposit", effectID: "deposit", occurredAt: month)
        let plans = PlanningServiceV2(context: context)
        let plan = try plans.createPlanning(name: "Férias", currencyCode: "EUR", targetAmountMinorUnits: 5_000)
        try plans.recordMovement(planningID: plan.planning.id, planningItemID: plan.item.id, amountMinorUnits: 300,
            currencyCode: "EUR", kind: "saving", operationID: "trip", effectID: "trip", occurredAt: month, savingID: saving.id)
        let model = SavingAccountsV2ViewModel(context: context)
        model.reload(variationMonth: month)
        #expect(model.variations[saving.id] == 5)
        #expect(model.rows.first?.balanceMinorUnits == 11_000)
        #expect(model.rows.first?.limitOrTargetMinorUnits == 20_000)
        #expect(throws: AssetAccountServiceV2Error.accountHasBalance(11_000)) {
            try service.deleteSavingAccount(id: saving.id, operationID: "unconfirmed")
        }
        try service.deleteSavingAccount(id: saving.id, operationID: "confirmed", confirmed: true)
        let reopened = ModelContext(container)
        #expect(try reopened.fetchCount(FetchDescriptor<SavingMovementV2>()) == 0)
        #expect(try reopened.fetchCount(FetchDescriptor<SavingAccountV2>()) == 0)
        let entry = try #require(reopened.fetch(FetchDescriptor<PlanningMovementV2>()).first)
        #expect(entry.kind == "planningOnly")
        #expect(entry.savingID == nil)
        #expect(entry.savingEffectID == nil)
    }

    @Test
    func zeroDebtCreditCardCanBeEditedWithoutAnOpeningMovement() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let service = AssetAccountServiceV2(context: context)
        let card = try service.createCreditAccount(name: "Cartão", initialDebtMinorUnits: 0,
            currencyCode: "EUR", details: "Teste", creditLimitMinorUnits: 100_000)
        try service.updateCreditAccount(id: card.id, name: "Cartão", details: "Editado", creditType: "creditCard",
            creditLimitMinorUnits: 200_000, status: "active", operationID: "change")
        let reopened = ModelContext(container)
        let saved = try #require(try CreditAccountV2Repository(context: reopened).account(id: card.id))
        #expect(saved.currentBalanceMinorUnits == 0)
        #expect(saved.details == "Editado" && saved.creditLimitMinorUnits == 200_000)
        #expect(try reopened.fetchCount(FetchDescriptor<CreditMovementV2>()) == 0)
        #expect(try reopened.fetchCount(FetchDescriptor<AuditLogEntryV2>()) == 2)
    }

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
        let series = RecurringTransactionV2(stableIdentity: "bill", revisionID: "r1", startsAt: .now,
            frequency: "monthly", occurrenceDay: 5, descriptionText: "Bill", amountMinorUnits: 100,
            currencyCode: "EUR", minorUnitScale: 2, kind: "expense", status: "active")
        series.linkedCreditID = credit.id
        context.insert(series)
        let period = try MonthlyPeriodV2Repository(context: context).periodOrCreate(periodKey: 202612, year: 2026, month: 12)
        let entry = MonthlyTransactionV2(occurrenceIdentity: "bill-1", periodID: period.id, periodKey: 202612,
            occurrenceKey: "bill-1", scheduledDate: .now, descriptionText: "Bill", scheduledAmountMinorUnits: 100,
            currencyCode: "EUR", kind: "expense")
        entry.linkedCreditID = credit.id
        context.insert(entry)
        try context.save()
        try service.deleteCreditAccount(id: credit.id, operationID: "confirmed", confirmed: true)
        let reopened = ModelContext(container)
        #expect(try reopened.fetchCount(FetchDescriptor<CreditAccountV2>()) == 0)
        #expect(try reopened.fetchCount(FetchDescriptor<CreditMovementV2>()) == 0)
        let savedEntry = try #require(try reopened.fetch(FetchDescriptor<MonthlyTransactionV2>()).first)
        let savedSeries = try #require(try reopened.fetch(FetchDescriptor<RecurringTransactionV2>()).first)
        #expect(savedEntry.linkedCreditID == nil)
        #expect(savedSeries.linkedCreditID == nil)
    }
}
