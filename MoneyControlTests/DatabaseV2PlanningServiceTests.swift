import Foundation
import SwiftData
import Testing
@testable import MoneyControl

@MainActor
struct DatabaseV2PlanningServiceTests {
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
}
