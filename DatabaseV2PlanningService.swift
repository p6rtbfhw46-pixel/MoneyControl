import Foundation
import SwiftData

@MainActor
final class PlanningServiceV2 {
    private let context: ModelContext

    init(context: ModelContext) {
        self.context = context
    }

    func createPlanning(
        name: String,
        currencyCode: String,
        targetAmountMinorUnits: Int64
    ) throws -> (planning: PlanningV2, item: PlanningItemV2) {
        let planning = PlanningV2(name: name)
        let item = PlanningItemV2(
            planningID: planning.id,
            title: name,
            targetAmountMinorUnits: targetAmountMinorUnits,
            currencyCode: currencyCode
        )
        context.insert(planning)
        context.insert(item)
        try context.save()
        return (planning, item)
    }

    func recordMovement(
        planningID: UUID,
        planningItemID: UUID?,
        amountMinorUnits: Int64,
        currencyCode: String,
        kind: String,
        operationID: String,
        effectID: String,
        occurredAt: Date = .now
    ) throws {
        guard amountMinorUnits != 0 else {
            throw PlanningServiceV2Error.invalidAmount
        }
        guard try planning(id: planningID) != nil else {
            throw PlanningServiceV2Error.planningNotFound(planningID)
        }
        if try movement(effectID: effectID) != nil {
            return
        }

        context.insert(PlanningMovementV2(
            effectID: effectID,
            operationID: operationID,
            planningID: planningID,
            planningItemID: planningItemID,
            amountMinorUnits: amountMinorUnits,
            currencyCode: currencyCode,
            occurredAt: occurredAt,
            kind: kind
        ))
        try AuditLogServiceV2(context: context).append(
            eventIdentity: "planning::\(effectID)",
            date: occurredAt,
            action: kind,
            title: "Planning movement",
            amountMinorUnits: amountMinorUnits,
            operationID: operationID
        )
        try saveOrRollback()
    }

    func closePlanning(id: UUID, updatedAt: Date = .now) throws {
        guard let planning = try planning(id: id) else {
            throw PlanningServiceV2Error.planningNotFound(id)
        }
        planning.status = "closed"
        planning.updatedAt = updatedAt
        try AuditLogServiceV2(context: context).append(
            eventIdentity: "planning::closed::\(id)",
            date: updatedAt,
            action: "planningClosed",
            title: "Planning closed",
            operationID: "planning::\(id)"
        )
        try saveOrRollback()
    }

    private func planning(id: UUID) throws -> PlanningV2? {
        var descriptor = FetchDescriptor<PlanningV2>(
            predicate: #Predicate { $0.id == id }
        )
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    private func movement(effectID: String) throws -> PlanningMovementV2? {
        var descriptor = FetchDescriptor<PlanningMovementV2>(
            predicate: #Predicate { $0.effectID == effectID }
        )
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    private func saveOrRollback() throws {
        do {
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }
}

enum PlanningServiceV2Error: Error, Equatable {
    case invalidAmount
    case planningNotFound(UUID)
}
