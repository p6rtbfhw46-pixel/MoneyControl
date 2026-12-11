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
        targetAmountMinorUnits: Int64,
        type: String? = nil,
        startDate: Date? = nil,
        endDate: Date? = nil,
        status: String = "open"
    ) throws -> (planning: PlanningV2, item: PlanningItemV2) {
        let planning = PlanningV2(name: name, status: status)
        planning.type = type
        planning.totalBudgetMinorUnits = targetAmountMinorUnits
        planning.startDate = startDate
        planning.endDate = endDate
        let item = PlanningItemV2(
            planningID: planning.id,
            title: name,
            targetAmountMinorUnits: targetAmountMinorUnits,
            currencyCode: currencyCode
        )
        context.insert(planning)
        context.insert(item)
        try saveOrRollback()
        return (planning, item)
    }

    func createItem(planningID: UUID, title: String, targetAmountMinorUnits: Int64, currencyCode: String) throws -> PlanningItemV2 {
        guard !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, targetAmountMinorUnits > 0 else {
            throw PlanningServiceV2Error.invalidItem
        }
        guard try planning(id: planningID) != nil else { throw PlanningServiceV2Error.planningNotFound(planningID) }
        let item = PlanningItemV2(planningID: planningID, title: title, targetAmountMinorUnits: targetAmountMinorUnits, currencyCode: currencyCode)
        context.insert(item)
        try saveOrRollback()
        return item
    }

    func updateItem(id: UUID, title: String, targetAmountMinorUnits: Int64, operationID: String) throws {
        guard !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, targetAmountMinorUnits > 0 else { throw PlanningServiceV2Error.invalidItem }
        guard let item = try item(id: id) else { throw PlanningServiceV2Error.itemNotFound(id) }
        item.title = title
        item.targetAmountMinorUnits = targetAmountMinorUnits
        try AuditLogServiceV2(context: context).append(eventIdentity: "planning-item-update::\(operationID)", date: .now, action: "planningItemUpdated", title: title, amountMinorUnits: targetAmountMinorUnits, operationID: operationID)
        try saveOrRollback()
    }

    func deleteItem(id: UUID, operationID: String) throws {
        guard let item = try item(id: id) else { throw PlanningServiceV2Error.itemNotFound(id) }
        let movements = try context.fetch(FetchDescriptor<PlanningMovementV2>(predicate: #Predicate { $0.planningItemID == id }))
        for movement in movements { context.delete(movement) }
        try AuditLogServiceV2(context: context).append(eventIdentity: "planning-item-delete::\(operationID)", date: .now, action: "planningItemDeleted", title: item.title, operationID: operationID)
        context.delete(item)
        try saveOrRollback()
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

    func updateMovement(effectID: String, amountMinorUnits: Int64, kind: String, operationID: String, occurredAt: Date = .now) throws {
        guard amountMinorUnits != 0 else { throw PlanningServiceV2Error.invalidAmount }
        guard let movement = try movement(effectID: effectID) else { throw PlanningServiceV2Error.movementNotFound(effectID) }
        movement.amountMinorUnits = amountMinorUnits
        movement.kind = kind
        movement.operationID = operationID
        movement.occurredAt = occurredAt
        try AuditLogServiceV2(context: context).append(eventIdentity: "planning-movement-update::\(operationID)", date: occurredAt, action: "planningMovementUpdated", title: "Planning movement", amountMinorUnits: amountMinorUnits, operationID: operationID)
        try saveOrRollback()
    }

    func deleteMovement(effectID: String, operationID: String, occurredAt: Date = .now) throws {
        guard let movement = try movement(effectID: effectID) else { throw PlanningServiceV2Error.movementNotFound(effectID) }
        context.delete(movement)
        try AuditLogServiceV2(context: context).append(eventIdentity: "planning-movement-delete::\(operationID)", date: occurredAt, action: "planningMovementDeleted", title: "Planning movement", amountMinorUnits: -movement.amountMinorUnits, operationID: operationID)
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

    private func item(id: UUID) throws -> PlanningItemV2? {
        var descriptor = FetchDescriptor<PlanningItemV2>(predicate: #Predicate { $0.id == id })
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
    case invalidItem
    case itemNotFound(UUID)
    case movementNotFound(String)
    case planningNotFound(UUID)
}
