import Foundation
import SwiftData
import Testing
@testable import MoneyControl

@MainActor
struct DatabaseV2PlanningServiceTests {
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
