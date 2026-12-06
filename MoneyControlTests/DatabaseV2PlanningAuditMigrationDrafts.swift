import Foundation
@testable import MoneyControl

struct DatabaseV2AuditLogMigrationDraft: Sendable {
    let id: UUID
    let date: Date
    let action: String
    let title: String
    let details: String
    let note: String
    let amountMinorUnits: Int64
    let balanceAfterMinorUnits: Int64
    let accountID: UUID?
    let relatedAccountID: UUID?
    let transactionID: UUID?
    let paymentHistoryID: UUID?
    let creditID: UUID?
    let savingID: UUID?
}

struct DatabaseV2PlanningMigrationDraft: Sendable {
    let id: UUID
    let name: String
    let type: String
    let totalBudgetMinorUnits: Int64
    let startDate: Date?
    let endDate: Date?
    let status: String
    let createdAt: Date
}

struct DatabaseV2PlanningItemTypeMigrationDraft: Sendable {
    let id: UUID
    let name: String
    let icon: String?
    let colorIdentifier: String?
    let planningID: UUID
    let isCustom: Bool
    let createdAt: Date
}

struct DatabaseV2PlanningItemMigrationDraft: Sendable {
    let id: UUID
    let planningID: UUID
    let itemTypeID: UUID?
    let name: String
    let details: String
    let plannedAmountMinorUnits: Int64
    let icon: String?
    let colorIdentifier: String?
    let sortOrder: Double?
    let createdAt: Date
}

struct DatabaseV2PlanningMovementMigrationDraft: Sendable {
    let id: UUID
    let operationID: String
    let effectID: String
    let planningID: UUID
    let itemID: UUID
    let date: Date
    let title: String
    let amountMinorUnits: Int64
    let note: String
    let affectModeRawValue: String
    let linkedAccountID: UUID?
    let linkedSavingID: UUID?
    let linkedAccountMovementID: UUID?
    let linkedSavingMovementID: UUID?
    let createdAt: Date
}

struct DatabaseV2PlanningAuditMigrationDraftSet: Sendable {
    let auditEntries: [DatabaseV2AuditLogMigrationDraft]
    let plannings: [DatabaseV2PlanningMigrationDraft]
    let planningItemTypes: [DatabaseV2PlanningItemTypeMigrationDraft]
    let planningItems: [DatabaseV2PlanningItemMigrationDraft]
    let planningMovements: [DatabaseV2PlanningMovementMigrationDraft]

    init(
        source: SpendWiseBackup,
        currencyCode: String,
        minorUnitScale: Int
    ) {
        func money(_ value: Double) -> Int64 {
            MoneyV2Value(
                legacyDouble: value,
                currencyCode: currencyCode,
                minorUnitScale: minorUnitScale
            ).minorUnits
        }

        auditEntries = source.auditLogEntries.map { entry in
            DatabaseV2AuditLogMigrationDraft(
                id: entry.id,
                date: entry.date,
                action: entry.action,
                title: entry.title,
                details: entry.details,
                note: entry.note,
                amountMinorUnits: money(entry.amount),
                balanceAfterMinorUnits: money(entry.balanceAfter),
                accountID: entry.accountID,
                relatedAccountID: entry.relatedAccountID,
                transactionID: entry.transactionID,
                paymentHistoryID: entry.paymentHistoryID,
                creditID: entry.creditID,
                savingID: entry.savingID
            )
        }

        plannings = source.plannings.map { planning in
            DatabaseV2PlanningMigrationDraft(
                id: planning.id,
                name: planning.name,
                type: planning.type,
                totalBudgetMinorUnits: money(planning.totalBudget),
                startDate: planning.startDate,
                endDate: planning.endDate,
                status: planning.status,
                createdAt: planning.createdAt
            )
        }

        planningItemTypes = source.planningItemTypes.map { itemType in
            DatabaseV2PlanningItemTypeMigrationDraft(
                id: itemType.id,
                name: itemType.name,
                icon: itemType.icon,
                colorIdentifier: itemType.colorIdentifier,
                planningID: itemType.planningId,
                isCustom: itemType.isCustom,
                createdAt: itemType.createdAt
            )
        }

        planningItems = source.planningItems.map { item in
            DatabaseV2PlanningItemMigrationDraft(
                id: item.id,
                planningID: item.planningId,
                itemTypeID: item.itemTypeId,
                name: item.name,
                details: item.details,
                plannedAmountMinorUnits: money(item.plannedAmount),
                icon: item.icon,
                colorIdentifier: item.colorIdentifier,
                sortOrder: item.sortOrder,
                createdAt: item.createdAt
            )
        }

        planningMovements = source.planningMovements.map { movement in
            DatabaseV2PlanningMovementMigrationDraft(
                id: movement.id,
                operationID: "legacy-planning-operation:\(movement.id.uuidString.lowercased())",
                effectID: "legacy-planning-effect:\(movement.id.uuidString.lowercased())",
                planningID: movement.planningId,
                itemID: movement.itemId,
                date: movement.date,
                title: movement.title,
                amountMinorUnits: money(movement.amount),
                note: movement.note,
                affectModeRawValue: movement.affectModeRawValue,
                linkedAccountID: movement.linkedAccountID,
                linkedSavingID: movement.linkedSavingID,
                linkedAccountMovementID: movement.linkedAccountMovementID,
                linkedSavingMovementID: movement.linkedSavingMovementID,
                createdAt: movement.createdAt
            )
        }
    }
}
