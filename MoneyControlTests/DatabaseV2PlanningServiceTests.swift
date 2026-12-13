import Foundation
import SwiftData
import Testing
@testable import MoneyControl

@MainActor
struct DatabaseV2PlanningServiceTests {
    @Test
    func directReversalsLeaveIndependentPlanningRowsAndPreserveItemOrder() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let service = PlanningServiceV2(context: context)
        let account = SpendAccountV2(name: "Conta", currencyCode: "EUR", minorUnitScale: 2,
            initialBalanceMinorUnits: 10_000, currentBalanceMinorUnits: 10_000)
        let saving = SavingAccountV2(name: "Reserva", currencyCode: "EUR")
        context.insert(account)
        context.insert(saving)
        let plan = try service.createPlanning(name: "Férias", currencyCode: "EUR", targetAmountMinorUnits: 10_000,
            type: PlanningType.travel.rawValue)
        let id = plan.planning.id
        let item = try service.createItem(planningID: id, title: "Passeio", targetAmountMinorUnits: 0,
            currencyCode: "EUR", details: "Lisboa", icon: "car.fill", color: "red")
        try service.moveItem(planningID: id, from: item.id, to: plan.item.id)
        let detail = PlanningV2DetailViewModel(context: context, planningID: id)
        detail.reload()
        let first = try #require(detail.displayItems.first)
        #expect(first.id == item.id)
        #expect(first.details == "Lisboa")
        #expect(first.iconName == "car.fill")
        for mode in [PlanningMovementAffectMode.account, .saving] {
            let draft = PlanningMovementDraft(item: first, planning: detail.header, movement: nil, title: "Museu",
                amount: 10, date: .now, note: "", affectMode: mode,
                accountID: mode == .account ? account.id : nil, savingID: mode == .saving ? saving.id : nil)
            try service.saveMovement(draft, operationID: draft.id.uuidString)
        }
        let debit = try #require(context.fetch(FetchDescriptor<AccountMovementV2>()).first)
        let withdrawal = try #require(context.fetch(FetchDescriptor<SavingMovementV2>()).first)
        try MonthlyTransactionServiceV2(context: context).reversePayment(effectID: debit.effectID)
        try AssetMovementServiceV2(context: context).deleteSavingMovement(effectID: withdrawal.effectID, operationID: "undo")
        let rows = try context.fetch(FetchDescriptor<PlanningMovementV2>())
        #expect(rows.count == 2)
        #expect(rows.allSatisfy { $0.kind == "planningOnly" && $0.accountEffectID == nil && $0.savingEffectID == nil })
        try service.deletePlanning(id: id)
        #expect(account.currentBalanceMinorUnits == 10_000)
        #expect(saving.currentBalanceMinorUnits == 0)
        #expect(try context.fetch(FetchDescriptor<MonthlyTransactionV2>()).first?.paidOrReceivedAmountMinorUnits == 0)
    }

    @Test
    func linkedMovementsFollowEditsAcrossMonthsAndRollback() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let service = PlanningServiceV2(context: context)
        let account = SpendAccountV2(name: "Conta", currencyCode: "EUR", minorUnitScale: 2,
            initialBalanceMinorUnits: 10_000, currentBalanceMinorUnits: 10_000)
        let saving = SavingAccountV2(name: "Reserva", currencyCode: "EUR")
        context.insert(account)
        context.insert(saving)
        let plan = try service.createPlanning(name: "Viagem", currencyCode: "EUR", targetAmountMinorUnits: 20_000)
        let date = try #require(Calendar.current.date(from: DateComponents(year: 2026, month: 1, day: 10)))
        let next = try #require(Calendar.current.date(byAdding: .month, value: 1, to: date))
        for _ in 0..<2 {
            try service.recordMovement(planningID: plan.planning.id, planningItemID: plan.item.id,
                amountMinorUnits: 3_000, currencyCode: "EUR", kind: "account", operationID: "book",
                effectID: "hotel", occurredAt: date, title: "Hotel", note: "Lisboa", accountID: account.id)
        }
        #expect(account.currentBalanceMinorUnits == 7_000)
        #expect(throws: PlanningServiceV2Error.invalidItem) {
            try service.updateMovement(effectID: "hotel", amountMinorUnits: 500, kind: "planningOnly", operationID: "invalid")
        }
        #expect(!context.hasChanges)
        #expect(account.currentBalanceMinorUnits == 7_000)
        for _ in 0..<2 {
            try service.updateMovement(effectID: "hotel", amountMinorUnits: 1_500, kind: "account",
                operationID: "move", occurredAt: next)
        }
        #expect(account.currentBalanceMinorUnits == 8_500)
        let expense = try #require(context.fetch(FetchDescriptor<MonthlyTransactionV2>()).first)
        #expect(expense.periodKey == 202602)
        #expect(expense.descriptionText == "Hotel · Lisboa")
        #expect(expense.paidOrReceivedAmountMinorUnits == 1_500)
        let months = try context.fetch(FetchDescriptor<MonthlySummaryV2>())
        #expect(months.first { $0.periodKey == 202601 }?.paidExpensesMinorUnits == 0)
        #expect(months.first { $0.periodKey == 202602 }?.paidExpensesMinorUnits == 1_500)
        #expect(months.first { $0.periodKey == 202602 }?.cashMovementMinorUnits == -1_500)
        #expect(try context.fetchCount(FetchDescriptor<MonthlyTransactionV2>()) == 1)
        #expect(try context.fetchCount(FetchDescriptor<AccountMovementV2>()) == 1)
        try service.recordMovement(planningID: plan.planning.id, planningItemID: plan.item.id,
            amountMinorUnits: 300, currencyCode: "EUR", kind: "planningOnly", operationID: "meal", effectID: "meal")
        try service.updateMovement(effectID: "meal", amountMinorUnits: 500, kind: "saving",
            operationID: "withdraw", savingID: saving.id)
        try service.updateMovement(effectID: "meal", amountMinorUnits: 700, kind: "saving", operationID: "correct")
        #expect(saving.currentBalanceMinorUnits == -700)
        #expect(try context.fetchCount(FetchDescriptor<SavingMovementV2>()) == 1)
        try service.deleteItem(id: plan.item.id, operationID: "delete")
        let reopened = ModelContext(container)
        #expect(try reopened.fetch(FetchDescriptor<SpendAccountV2>()).first?.currentBalanceMinorUnits == 10_000)
        #expect(try reopened.fetch(FetchDescriptor<SavingAccountV2>()).first?.currentBalanceMinorUnits == 0)
        #expect(try reopened.fetchCount(FetchDescriptor<MonthlyTransactionV2>()) == 0)
        #expect(try reopened.fetch(FetchDescriptor<MonthlySummaryV2>()).allSatisfy {
            $0.paidExpensesMinorUnits == 0 && ($0.cashMovementMinorUnits ?? 0) == 0
        })
        #expect(try reopened.fetchCount(FetchDescriptor<SavingMovementV2>()) == 0)
    }

    @Test
    func typedPlanUsesOriginalSuggestedItemsAndDeletesItsOwnRecords() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let service = PlanningServiceV2(context: context)
        let plan = try service.createPlanning(name: "Viagem", currencyCode: "EUR", targetAmountMinorUnits: 20_000,
            type: PlanningType.travel.rawValue, status: "active")
        let other = try service.createPlanning(name: "Outro", currencyCode: "EUR", targetAmountMinorUnits: 5_000)
        let templates = PlanningType.travel.suggestedItemTypes
        let items = try PlanningV2Repository(context: context).items(planningID: plan.planning.id)
        #expect(Set(items.map(\.title)) == Set(templates.map(\.name)))
        #expect(items.allSatisfy { $0.targetAmountMinorUnits == 0 && $0.itemTypeID != nil })
        #expect(throws: PlanningServiceV2Error.itemNotFound(other.item.id)) {
            try service.recordMovement(planningID: plan.planning.id, planningItemID: other.item.id,
                amountMinorUnits: 100, currencyCode: "EUR", kind: "planningOnly", operationID: "invalid", effectID: "invalid")
        }
        try service.recordMovement(planningID: plan.planning.id, planningItemID: plan.item.id,
            amountMinorUnits: -2_000, currencyCode: "EUR", kind: "planningOnly", operationID: "trip", effectID: "trip")
        let model = PlanningV2ViewModel(context: context)
        model.reload(includeTotals: true)
        let row = try #require(model.rows.first { $0.id == plan.planning.id })
        #expect(row.itemCount == templates.count)
        #expect(row.totalBudget == 200)
        #expect(row.realAmount == 20)
        try service.deletePlanning(id: row.id)
        let reopened = ModelContext(container)
        #expect(try reopened.fetch(FetchDescriptor<PlanningV2>()).map(\.id) == [other.planning.id])
        #expect(try reopened.fetch(FetchDescriptor<PlanningItemV2>()).map(\.id) == [other.item.id])
        #expect(try reopened.fetchCount(FetchDescriptor<PlanningItemTypeV2>()) == 0)
        #expect(try reopened.fetchCount(FetchDescriptor<PlanningMovementV2>()) == 0)
    }

    @Test
    func brokenPlanningLinkRollsBackTheWholeDeletion() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let plan = PlanningV2(name: "Viagem")
        let account = SpendAccountV2(name: "Conta", currencyCode: "EUR", minorUnitScale: 2,
                                     initialBalanceMinorUnits: 10_000, currentBalanceMinorUnits: 8_000)
        let debit = AccountMovementV2(effectID: "debit", operationID: "travel", effectRole: "expense",
            accountID: account.id, amountMinorUnits: -2_000, currencyCode: "EUR", occurredAt: .now, kind: "expensePaid")
        let movement = PlanningMovementV2(effectID: "trip", operationID: "travel", planningID: plan.id,
            amountMinorUnits: 2_000, currencyCode: "EUR", occurredAt: .now, kind: "account")
        movement.accountID = account.id
        movement.accountEffectID = debit.effectID
        movement.savingEffectID = "missing"
        context.insert(plan)
        context.insert(account)
        context.insert(debit)
        context.insert(movement)
        try context.save()
        #expect(throws: PlanningServiceV2Error.movementNotFound("missing")) {
            try PlanningServiceV2(context: context).deletePlanning(id: plan.id)
        }
        #expect(!context.hasChanges)
        let reopened = ModelContext(container)
        #expect(try reopened.fetch(FetchDescriptor<SpendAccountV2>()).first?.currentBalanceMinorUnits == 8_000)
        #expect(try reopened.fetchCount(FetchDescriptor<AccountMovementV2>()) == 1)
        #expect(try reopened.fetchCount(FetchDescriptor<PlanningV2>()) == 1)
        #expect(try reopened.fetchCount(FetchDescriptor<PlanningMovementV2>()) == 1)
    }

    @Test
    func restoredPlanningReversesLinkedCashAndSavingsWhenDeleting() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let plan = PlanningV2(name: "Viagem")
        let item = PlanningItemV2(planningID: plan.id, title: "Hotel", targetAmountMinorUnits: 8_000, currencyCode: "EUR")
        let account = SpendAccountV2(name: "Conta", currencyCode: "EUR", minorUnitScale: 2, initialBalanceMinorUnits: 10_000)
        let savings = SavingAccountV2(name: "Férias", currencyCode: "EUR")
        savings.currentBalanceMinorUnits = 5_000
        let period = MonthlyPeriodV2(periodKey: 202601, year: 2026, month: 1)
        let date = try #require(V2PeriodKey(rawValue: period.periodKey).startDate)
        context.insert(plan)
        context.insert(item)
        context.insert(account)
        context.insert(savings)
        context.insert(period)
        try context.save()
        let itemID = item.id
        _ = try MonthlyTransactionServiceV2(context: context).create(occurrenceIdentity: "hotel",
            periodKey: period.periodKey, periodID: period.id, occurrenceKey: "hotel", scheduledDate: date,
            description: "Hotel", amountMinorUnits: 3_000, currencyCode: "EUR", kind: "expense",
            accountID: account.id, markAsPaid: true)
        let debit = try #require(context.fetch(FetchDescriptor<AccountMovementV2>()).first)
        let cash = PlanningMovementV2(effectID: "cash", operationID: "cash", planningID: plan.id,
            planningItemID: itemID, amountMinorUnits: 3_000, currencyCode: "EUR", occurredAt: date, kind: "account")
        cash.accountID = account.id
        cash.accountEffectID = debit.effectID
        context.insert(cash)
        try AssetMovementServiceV2(context: context).recordSavingMovement(accountID: savings.id,
            amountMinorUnits: -2_000, kind: "withdrawal", operationID: "withdraw", effectID: "withdraw", occurredAt: date)
        let withdrawal = PlanningMovementV2(effectID: "saving", operationID: "saving", planningID: plan.id,
            planningItemID: itemID, amountMinorUnits: 2_000, currencyCode: "EUR", occurredAt: date, kind: "saving")
        withdrawal.savingID = savings.id
        withdrawal.savingEffectID = "withdraw"
        context.insert(withdrawal)
        try context.save()
        let backup = SpendWiseV2BackupService(context: context)
        try backup.importData(backup.exportData())
        let service = PlanningServiceV2(context: context)
        try service.deleteMovement(effectID: "cash", operationID: "undo-cash")
        try service.deleteItem(id: itemID, operationID: "undo-item")
        let reopened = ModelContext(container)
        #expect(try reopened.fetch(FetchDescriptor<SpendAccountV2>()).first?.currentBalanceMinorUnits == 10_000)
        #expect(try reopened.fetch(FetchDescriptor<SavingAccountV2>()).first?.currentBalanceMinorUnits == 5_000)
        #expect(try reopened.fetch(FetchDescriptor<MonthlySummaryV2>()).first?.paidExpensesMinorUnits == 0)
        #expect(try reopened.fetchCount(FetchDescriptor<MonthlyTransactionV2>()) == 0)
        #expect(try reopened.fetchCount(FetchDescriptor<PaymentHistoryEntryV2>()) == 0)
        #expect(try reopened.fetchCount(FetchDescriptor<PlanningMovementV2>()) == 0)
        #expect(try reopened.fetchCount(FetchDescriptor<SavingMovementV2>()) == 0)
        #expect(try reopened.fetchCount(FetchDescriptor<AccountMovementV2>()) == 0)
    }

    @Test
    func planningItemCreationPersistsMinorUnitsAndRejectsEmptyItems() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let service = PlanningServiceV2(context: context)
        let created = try service.createPlanning(name: "Viagem", currencyCode: "EUR", targetAmountMinorUnits: 10_000)
        let item = try service.createItem(planningID: created.planning.id, title: "Hotel", targetAmountMinorUnits: 2_500, currencyCode: "EUR")
        #expect(item.targetAmountMinorUnits == 2_500)
        #expect(try context.fetch(FetchDescriptor<PlanningItemV2>()).contains { $0.title == "Hotel" })
        #expect(throws: PlanningServiceV2Error.invalidItem) {
            try service.createItem(planningID: created.planning.id, title: "", targetAmountMinorUnits: 1, currencyCode: "EUR")
        }
    }
    @Test
    func planningMovementIsIdempotentAndPlanningCanClose() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let service = PlanningServiceV2(context: context)

        let created = try service.createPlanning(
            name: "Emergency fund",
            currencyCode: "EUR",
            targetAmountMinorUnits: 5000
        )
        try service.recordMovement(
            planningID: created.planning.id,
            planningItemID: created.item.id,
            amountMinorUnits: 750,
            currencyCode: "EUR",
            kind: "contribution",
            operationID: "planning-operation",
            effectID: "planning-effect"
        )
        try service.recordMovement(
            planningID: created.planning.id,
            planningItemID: created.item.id,
            amountMinorUnits: 750,
            currencyCode: "EUR",
            kind: "contribution",
            operationID: "planning-operation",
            effectID: "planning-effect"
        )
        try service.closePlanning(id: created.planning.id)

        let movements = try context.fetch(FetchDescriptor<PlanningMovementV2>())
        let auditEntries = try context.fetch(FetchDescriptor<AuditLogEntryV2>())
        #expect(movements.count == 1)
        #expect(created.planning.status == "closed")
        #expect(movements.first?.amountMinorUnits == 750)
        #expect(auditEntries.count == 2)
        #expect(Set(auditEntries.map(\.eventIdentity)) == [
            "planning::planning-effect",
            "planning::closed::\(created.planning.id)"
        ])
    }

    @Test
    func planningItemsAndMovementsCanBeEditedAndDeletedAtomically() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let service = PlanningServiceV2(context: context)

        let created = try service.createPlanning(name: "Viagem", currencyCode: "EUR", targetAmountMinorUnits: 10_000)
        let item = try service.createItem(
            planningID: created.planning.id,
            title: "Hotel",
            targetAmountMinorUnits: 2_500,
            currencyCode: "EUR"
        )
        try service.updateItem(
            id: item.id,
            title: "Hotel atualizado",
            targetAmountMinorUnits: 3_000,
            operationID: "planning-item-update"
        )
        try service.recordMovement(
            planningID: created.planning.id,
            planningItemID: item.id,
            amountMinorUnits: 1_000,
            currencyCode: "EUR",
            kind: "contribution",
            operationID: "planning-movement-create",
            effectID: "planning-movement"
        )
        try service.updateMovement(
            effectID: "planning-movement",
            amountMinorUnits: 1_500,
            kind: "contribution",
            operationID: "planning-movement-update"
        )

        let updatedItem = try #require(try context.fetch(FetchDescriptor<PlanningItemV2>()).first { $0.id == item.id })
        #expect(updatedItem.title == "Hotel atualizado")
        #expect(updatedItem.targetAmountMinorUnits == 3_000)
        #expect(try context.fetch(FetchDescriptor<PlanningMovementV2>()).first?.amountMinorUnits == 1_500)

        try service.deleteMovement(effectID: "planning-movement", operationID: "planning-movement-delete")
        try service.deleteItem(id: item.id, operationID: "planning-item-delete")

        #expect(try context.fetch(FetchDescriptor<PlanningMovementV2>()).isEmpty)
        #expect(!(try context.fetch(FetchDescriptor<PlanningItemV2>())).contains { $0.id == item.id })
        let auditEntries = try context.fetch(FetchDescriptor<AuditLogEntryV2>())
        #expect(auditEntries.contains { $0.eventIdentity == "planning-item-delete::planning-item-delete" })
        #expect(auditEntries.contains { $0.eventIdentity == "planning-movement-delete::planning-movement-delete" })
    }
}
