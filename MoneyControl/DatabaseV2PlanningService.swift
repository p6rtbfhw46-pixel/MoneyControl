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
        context.insert(planning)
        let templates = type.flatMap(PlanningType.init(rawValue:))?.suggestedItemTypes ?? []
        let items = templates.enumerated().map { index, template in
            let itemType = PlanningItemTypeV2(planningID: planning.id, name: template.name,
                icon: template.icon, colorIdentifier: template.color, isCustom: false)
            let item = PlanningItemV2(planningID: planning.id, title: template.name,
                targetAmountMinorUnits: 0, currencyCode: currencyCode)
            item.itemTypeID = itemType.id
            item.icon = template.icon
            item.colorIdentifier = template.color
            item.sortOrder = Double(index)
            item.createdAt = planning.createdAt
            context.insert(itemType)
            context.insert(item)
            return item
        }
        let item = items.first ?? PlanningItemV2(planningID: planning.id, title: name,
            targetAmountMinorUnits: targetAmountMinorUnits, currencyCode: currencyCode)
        if items.isEmpty { context.insert(item) }
        try saveOrRollback()
        return (planning, item)
    }

    func updatePlanning(_ draft: PlanningDraft, id: UUID) throws {
        guard let plan = try planning(id: id) else { throw PlanningServiceV2Error.planningNotFound(id) }
        plan.name = draft.name
        plan.type = draft.type.rawValue
        plan.totalBudgetMinorUnits = MoneyV2Value(legacyDouble: draft.totalBudget,
            currencyCode: AppPreferences.selectedCurrencyCode, minorUnitScale: 2).minorUnits
        plan.startDate = draft.startDate
        plan.endDate = draft.endDate
        plan.status = draft.status.rawValue
        plan.updatedAt = .now
        try saveOrRollback()
    }

    func deletePlanning(id: UUID) throws {
        guard let plan = try planning(id: id) else { throw PlanningServiceV2Error.planningNotFound(id) }
        do {
            let movements = try context.fetch(FetchDescriptor<PlanningMovementV2>(predicate: #Predicate { $0.planningID == id }))
            for movement in movements {
                try removeMovement(movement, operationID: "planning-delete::\(id)")
            }
            for item in try context.fetch(FetchDescriptor<PlanningItemV2>(predicate: #Predicate { $0.planningID == id })) {
                context.delete(item)
            }
            for type in try context.fetch(FetchDescriptor<PlanningItemTypeV2>(predicate: #Predicate { $0.planningID == id })) {
                context.delete(type)
            }
            context.delete(plan)
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }

    func moveItem(planningID: UUID, from source: UUID, to destination: UUID) throws {
        var items = try PlanningV2Repository(context: context).items(planningID: planningID, limit: Int.max)
        guard let start = items.firstIndex(where: { $0.id == source }),
              let end = items.firstIndex(where: { $0.id == destination }) else { throw PlanningServiceV2Error.invalidItem }
        let moved = items.remove(at: start)
        items.insert(moved, at: end)
        for (index, item) in items.enumerated() where item.sortOrder != Double(index) {
            item.sortOrder = Double(index)
        }
        try saveOrRollback()
    }

    func createItem(planningID: UUID, title: String, targetAmountMinorUnits: Int64, currencyCode: String,
                    details: String? = nil, icon: String? = nil, color: String? = nil) throws -> PlanningItemV2 {
        guard !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, targetAmountMinorUnits >= 0 else {
            throw PlanningServiceV2Error.invalidItem
        }
        guard try planning(id: planningID) != nil else { throw PlanningServiceV2Error.planningNotFound(planningID) }
        let item = PlanningItemV2(planningID: planningID, title: title, targetAmountMinorUnits: targetAmountMinorUnits, currencyCode: currencyCode)
        var last = FetchDescriptor<PlanningItemV2>(predicate: #Predicate { $0.planningID == planningID },
            sortBy: [SortDescriptor(\.sortOrder, order: .reverse)])
        last.fetchLimit = 1
        item.sortOrder = (try context.fetch(last).first?.sortOrder ?? -1) + 1
        item.createdAt = .now
        item.details = details
        item.icon = icon
        item.colorIdentifier = color
        context.insert(item)
        try saveOrRollback()
        return item
    }

    func updateItem(id: UUID, title: String, targetAmountMinorUnits: Int64, operationID: String,
                    details: String? = nil, icon: String? = nil, color: String? = nil) throws {
        guard !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, targetAmountMinorUnits >= 0 else { throw PlanningServiceV2Error.invalidItem }
        guard let item = try item(id: id) else { throw PlanningServiceV2Error.itemNotFound(id) }
        do {
            item.title = title
            item.targetAmountMinorUnits = targetAmountMinorUnits
            item.details = details ?? item.details
            item.icon = icon ?? item.icon
            item.colorIdentifier = color ?? item.colorIdentifier
            try AuditLogServiceV2(context: context).append(eventIdentity: "planning-item-update::\(operationID)", date: .now, action: "planningItemUpdated", title: title, amountMinorUnits: targetAmountMinorUnits, operationID: operationID)
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }

    func deleteItem(id: UUID, operationID: String) throws {
        guard let item = try item(id: id) else { throw PlanningServiceV2Error.itemNotFound(id) }
        let movements = try context.fetch(FetchDescriptor<PlanningMovementV2>(predicate: #Predicate { $0.planningItemID == id }))
        do {
            for movement in movements {
                try removeMovement(movement, operationID: operationID)
            }
            try AuditLogServiceV2(context: context).append(eventIdentity: "planning-item-delete::\(operationID)", date: .now, action: "planningItemDeleted", title: item.title, operationID: operationID)
            if let typeID = item.itemTypeID,
               try context.fetchCount(FetchDescriptor<PlanningItemV2>(predicate: #Predicate { $0.itemTypeID == typeID })) == 1,
               let type = try context.fetch(FetchDescriptor<PlanningItemTypeV2>(predicate: #Predicate { $0.id == typeID })).first,
               type.planningID == item.planningID {
                context.delete(type)
            }
            context.delete(item)
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }

    func recordMovement(
        planningID: UUID,
        planningItemID: UUID?,
        amountMinorUnits: Int64,
        currencyCode: String,
        kind: String,
        operationID: String,
        effectID: String,
        occurredAt: Date = .now,
        title: String? = nil, note: String? = nil,
        accountID: UUID? = nil, savingID: UUID? = nil
    ) throws {
        guard amountMinorUnits != 0 else {
            throw PlanningServiceV2Error.invalidAmount
        }
        guard let plan = try planning(id: planningID) else {
            throw PlanningServiceV2Error.planningNotFound(planningID)
        }
        if try movement(effectID: effectID) != nil {
            return
        }
        if let planningItemID, try item(id: planningItemID)?.planningID != planningID {
            throw PlanningServiceV2Error.itemNotFound(planningItemID)
        }

        let row = PlanningMovementV2(
            effectID: effectID,
            operationID: operationID,
            planningID: planningID,
            planningItemID: planningItemID,
            amountMinorUnits: amountMinorUnits,
            currencyCode: currencyCode,
            occurredAt: occurredAt,
            kind: kind
        )
        row.title = title
        row.note = note
        row.accountID = accountID
        row.savingID = savingID
        do {
            context.insert(row)
            try postEffects(row, plan: plan)
            try AuditLogServiceV2(context: context).append(
                eventIdentity: "planning::\(effectID)", date: occurredAt, action: kind,
                title: title ?? "Planning movement", amountMinorUnits: amountMinorUnits, operationID: operationID)
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }

    private func postEffects(_ row: PlanningMovementV2, plan: PlanningV2) throws {
        guard row.amountMinorUnits != .min,
              (row.kind == "account") == (row.accountID != nil),
              (row.kind == "saving") == (row.savingID != nil) else { throw PlanningServiceV2Error.invalidItem }
        guard row.accountID != nil || row.savingID != nil else { return }
        let item = try row.planningItemID.flatMap { try self.item(id: $0) }
        let title = row.title ?? item?.title ?? plan.name
        let note = row.note ?? ""
        let details = item?.details ?? ""
        let memo = [
            planningText("Planeamento: \(plan.name)", "Planning: \(plan.name)"),
            planningText("Item: \(item?.title ?? title)", "Item: \(item?.title ?? title)"),
            planningText("Movimento: \(title)", "Movement: \(title)"),
            details.isEmpty ? nil : planningText("Detalhes: \(details)", "Details: \(details)"),
            note.isEmpty ? nil : planningText("Nota: \(note)", "Note: \(note)")
        ].compactMap { $0 }.joined(separator: "\n")
        let key = "planning-posting::\(row.effectID)::\(row.operationID)"
        if let accountID = row.accountID {
            guard try SpendAccountV2Repository(context: context).account(id: accountID)?.currencyCode == row.currencyCode
            else { throw PlanningServiceV2Error.invalidItem }
            let month = V2PeriodKey(date: row.occurredAt, calendar: .current)
            let period = try MonthlyPeriodV2Repository(context: context).periodOrCreate(
                periodKey: month.rawValue, year: month.year, month: month.month)
            let expense = try MonthlyTransactionServiceV2(context: context).create(
                occurrenceIdentity: key, periodKey: month.rawValue, periodID: period.id, occurrenceKey: key,
                scheduledDate: row.occurredAt, description: note.isEmpty ? title : "\(title) · \(note)",
                amountMinorUnits: abs(row.amountMinorUnits), currencyCode: row.currencyCode, kind: "expense",
                category: ExpenseCategory.wants.rawValue, expenseName: plan.name, accountID: accountID,
                markAsPaid: true, paymentNote: memo, paymentOperationID: row.operationID, persist: false)
            let id = expense.id
            guard let debit = try context.fetch(FetchDescriptor<AccountMovementV2>(
                predicate: #Predicate { $0.transactionID == id }
            )).first, debit.operationID == row.operationID else { throw PlanningServiceV2Error.invalidItem }
            row.accountEffectID = debit.effectID
        } else if let savingID = row.savingID {
            guard try context.fetch(FetchDescriptor<SavingAccountV2>(
                predicate: #Predicate { $0.id == savingID }
            )).first?.currencyCode == row.currencyCode else { throw PlanningServiceV2Error.invalidItem }
            try AssetMovementServiceV2(context: context).recordSavingMovement(accountID: savingID,
                amountMinorUnits: -abs(row.amountMinorUnits), kind: "withdrawal", operationID: row.operationID,
                effectID: key, note: memo, occurredAt: row.occurredAt, persist: false)
            row.savingEffectID = key
        }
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

    func updateMovement(effectID: String, amountMinorUnits: Int64, kind: String, operationID: String, occurredAt: Date = .now,
                        title: String? = nil, note: String? = nil, accountID: UUID? = nil, savingID: UUID? = nil) throws {
        guard amountMinorUnits != 0 else { throw PlanningServiceV2Error.invalidAmount }
        guard let movement = try movement(effectID: effectID) else { throw PlanningServiceV2Error.movementNotFound(effectID) }
        let event = "planning-movement-update::\(operationID)"
        guard movement.operationID != operationID, try context.fetchCount(FetchDescriptor<AuditLogEntryV2>(
            predicate: #Predicate { $0.eventIdentity == event })) == 0 else { return }
        guard let plan = try planning(id: movement.planningID),
              amountMinorUnits != .min,
              (kind == "account") == ((movement.accountID ?? accountID) != nil),
              (kind == "saving") == ((movement.savingID ?? savingID) != nil),
              (movement.accountID != nil) == (movement.accountEffectID != nil),
              (movement.savingID != nil) == (movement.savingEffectID != nil),
              movement.accountID == nil || accountID == nil || accountID == movement.accountID,
              movement.savingID == nil || savingID == nil || savingID == movement.savingID else {
            throw PlanningServiceV2Error.invalidItem
        }
        do {
            try removeEffects(movement, operationID: operationID)
            movement.accountEffectID = nil
            movement.savingEffectID = nil
            movement.accountID = movement.accountID ?? accountID
            movement.savingID = movement.savingID ?? savingID
            movement.title = title ?? movement.title
            movement.note = note ?? movement.note
            movement.amountMinorUnits = amountMinorUnits
            movement.kind = kind
            movement.operationID = operationID
            movement.occurredAt = occurredAt
            try postEffects(movement, plan: plan)
            try AuditLogServiceV2(context: context).append(eventIdentity: event, date: occurredAt, action: "planningMovementUpdated", title: movement.title ?? "Planning movement", amountMinorUnits: amountMinorUnits, operationID: operationID)
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }

    func deleteMovement(effectID: String, operationID: String, occurredAt: Date = .now) throws {
        guard let movement = try movement(effectID: effectID) else { throw PlanningServiceV2Error.movementNotFound(effectID) }
        do {
            let amount = movement.amountMinorUnits
            try removeMovement(movement, operationID: operationID)
            try AuditLogServiceV2(context: context).append(eventIdentity: "planning-movement-delete::\(operationID)", date: occurredAt, action: "planningMovementDeleted", title: "Planning movement", amountMinorUnits: -amount, operationID: operationID)
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }

    // Removing a posting directly leaves the independent planning entry in place.
    func detachPosting(effectID: String, saving: Bool) throws {
        let query: FetchDescriptor<PlanningMovementV2>
        if saving {
            query = FetchDescriptor(predicate: #Predicate { $0.savingEffectID == effectID })
        } else {
            query = FetchDescriptor(predicate: #Predicate { $0.accountEffectID == effectID })
        }
        for row in try context.fetch(query) {
            if saving {
                row.savingEffectID = nil
                row.savingID = nil
            } else {
                row.accountEffectID = nil
                row.accountID = nil
            }
            if row.accountEffectID == nil && row.savingEffectID == nil {
                row.kind = PlanningMovementAffectMode.planningOnly.rawValue
            }
        }
    }

    private func removeMovement(_ movement: PlanningMovementV2, operationID: String) throws {
        try removeEffects(movement, operationID: operationID)
        context.delete(movement)
    }

    private func removeEffects(_ movement: PlanningMovementV2, operationID: String) throws {
        if let effect = movement.accountEffectID {
            guard let debit = try context.fetch(FetchDescriptor<AccountMovementV2>(
                predicate: #Predicate { $0.effectID == effect }
            )).first, debit.accountID == movement.accountID, debit.amountMinorUnits < 0,
               debit.relatedAccountID == nil, debit.currencyCode == movement.currencyCode else {
                throw PlanningServiceV2Error.movementNotFound(effect)
            }
            if let transactionID = debit.transactionID {
                let postings = FetchDescriptor<AccountMovementV2>(predicate: #Predicate { $0.transactionID == transactionID })
                guard try context.fetchCount(postings) == 1,
                      let expense = try context.fetch(FetchDescriptor<MonthlyTransactionV2>(
                        predicate: #Predicate { $0.id == transactionID }
                      )).first, expense.kind == "expense", expense.recurringTransactionID == nil,
                      expense.scheduledAmountMinorUnits == -debit.amountMinorUnits else {
                    throw PlanningServiceV2Error.invalidItem
                }
                try MonthlyTransactionServiceV2(context: context).delete(transactionID: transactionID, persist: false, fromPlanning: true)
            } else {
                guard let account = try SpendAccountV2Repository(context: context).account(id: debit.accountID) else {
                    throw PlanningServiceV2Error.movementNotFound(effect)
                }
                let adjustment = -debit.amountMinorUnits
                let date = debit.occurredAt
                account.currentBalanceMinorUnits += adjustment
                account.balanceVersion += 1
                account.balanceUpdatedAt = .now
                context.delete(debit)
                try MonthlyCashFlowServiceV2(context: context).apply(adjustment, on: date)
            }
        }
        if let effect = movement.savingEffectID {
            guard let withdrawal = try context.fetch(FetchDescriptor<SavingMovementV2>(
                predicate: #Predicate { $0.effectID == effect }
            )).first, withdrawal.savingAccountID == movement.savingID, withdrawal.amountMinorUnits < 0,
               withdrawal.currencyCode == movement.currencyCode else {
                throw PlanningServiceV2Error.movementNotFound(effect)
            }
            try AssetMovementServiceV2(context: context).deleteSavingMovement(effectID: effect,
                operationID: "\(operationID)::\(effect)", persist: false, fromPlanning: true)
        }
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
