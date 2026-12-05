import Foundation
import Testing
@testable import MoneyControl

struct DatabaseV2PlanningAuditMigrationDraftTests {
    @Test
    func planningAndAuditDraftsPreserveRelationshipsAndMoney() throws {
        let date = Date(timeIntervalSince1970: 1_700_000_000)
        let planning = Planning(
            name: "Viagem",
            type: "saving",
            totalBudget: 1_250.50,
            createdAt: date
        )
        let itemType = PlanningItemType(
            name: "Hotel",
            planningId: planning.id,
            isCustom: true,
            createdAt: date
        )
        let item = PlanningItem(
            planningId: planning.id,
            itemTypeId: itemType.id,
            name: "Reserva",
            details: "Hotel",
            plannedAmount: 800.25,
            sortOrder: 1,
            createdAt: date
        )
        let movement = PlanningMovement(
            planningId: planning.id,
            itemId: item.id,
            date: date,
            title: "Pagamento reserva",
            amount: 125.05,
            note: "Parcial",
            affectModeRawValue: PlanningMovementAffectMode.planningOnly.rawValue,
            createdAt: date
        )
        let audit = AuditLogEntry(
            date: date,
            action: "payment",
            title: "Pagamento",
            details: "Auditoria",
            amount: 12.34,
            balanceAfter: 987.66
        )

        let source = SpendWiseBackup(
            transactions: [],
            payments: [],
            exclusions: [],
            auditLogEntries: [BackupAuditLogEntry(entry: audit)],
            plannings: [BackupPlanning(planning: planning)],
            planningItemTypes: [BackupPlanningItemType(itemType: itemType)],
            planningItems: [BackupPlanningItem(item: item)],
            planningMovements: [BackupPlanningMovement(movement: movement)]
        )
        let converter = DatabaseV2DevelopmentBackupConverter(
            currencyCode: "EUR",
            minorUnitScale: 2
        )

        let result = try converter.convert(source)
        let drafts = result.planningAuditDrafts

        #expect(drafts.auditEntries.count == 1)
        #expect(drafts.auditEntries[0].amountMinorUnits == 1_234)
        #expect(drafts.auditEntries[0].balanceAfterMinorUnits == 98_766)
        #expect(drafts.plannings.count == 1)
        #expect(drafts.plannings[0].id == planning.id)
        #expect(drafts.plannings[0].totalBudgetMinorUnits == 125_050)
        #expect(drafts.planningItemTypes[0].planningID == planning.id)
        #expect(drafts.planningItems[0].planningID == planning.id)
        #expect(drafts.planningItems[0].itemTypeID == itemType.id)
        #expect(drafts.planningItems[0].plannedAmountMinorUnits == 80_025)
        #expect(drafts.planningMovements[0].planningID == planning.id)
        #expect(drafts.planningMovements[0].itemID == item.id)
        #expect(drafts.planningMovements[0].amountMinorUnits == 12_505)
        #expect(drafts.planningMovements[0].operationID == "legacy-planning-operation:\(movement.id.uuidString.lowercased())")
        #expect(drafts.planningMovements[0].effectID == "legacy-planning-effect:\(movement.id.uuidString.lowercased())")
        #expect(!result.isComplete)
    }
}
