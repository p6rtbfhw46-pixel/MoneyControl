import SwiftData
import SwiftUI

private func planningAmount(_ units: Int64, currency: String, scale: Int = 2) -> Double {
    let money = MoneyV2Value(minorUnits: units, currencyCode: currency, minorUnitScale: scale)
    return NSDecimalNumber(decimal: money.decimalValue).doubleValue
}

struct PlanningItemDisplay: Identifiable {
    let id: UUID
    let planningId: UUID
    let currencyCode: String
    let name: String
    let details: String
    let plannedAmount: Double
    let iconName: String
    let colorIdentifier: String?
    let realAmount: Double
    let otherItemsBudget: Double
    let plan: ManagementV2PlanningRow
    var tint: Color { PlanningPalette.color(for: colorIdentifier) }

    init(_ item: PlanningItemV2, plan: ManagementV2PlanningRow, planned: Double, actual: Decimal) {
        id = item.id
        planningId = item.planningID
        currencyCode = item.currencyCode
        name = item.title
        details = item.details ?? ""
        plannedAmount = planningAmount(item.targetAmountMinorUnits, currency: item.currencyCode)
        iconName = item.icon ?? "tag.fill"
        colorIdentifier = item.colorIdentifier
        realAmount = NSDecimalNumber(decimal: actual).doubleValue
        otherItemsBudget = max(0, planned - plannedAmount)
        self.plan = plan
    }
}

struct PlanningMovementDisplay: Identifiable {
    let id: String
    let amount: Double
    let date: Date
    let title: String
    let note: String
    let affectMode: PlanningMovementAffectMode
    let linkedAccountID: UUID?
    let linkedSavingID: UUID?

    init(_ movement: PlanningMovementV2) {
        id = movement.effectID
        amount = planningAmount(movement.amountMinorUnits, currency: movement.currencyCode)
        date = movement.occurredAt
        title = movement.title ?? movement.kind
        note = movement.note ?? ""
        affectMode = PlanningMovementAffectMode(rawValue: movement.kind) ?? .planningOnly
        linkedAccountID = movement.accountID
        linkedSavingID = movement.savingID
    }
}

struct PlanningSourceDisplay: Identifiable {
    let id: UUID
    var brand: AccountBrand?
    let displayName: String
    let iconName: String
    let tint: Color
    let balance: Double

    init(_ account: SpendAccountV2) {
        id = account.id
        brand = account.brand
        displayName = account.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Conta" : account.name
        iconName = account.iconName
        tint = SpendAccountColor(rawValue: account.colorName)?.color ?? AppPalette.mediumBlue
        balance = planningAmount(account.currentBalanceMinorUnits, currency: account.currencyCode, scale: account.minorUnitScale)
    }

    init(_ saving: SavingAccountV2) {
        id = saving.id
        let details = saving.details?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        displayName = details.isEmpty ? saving.name : "\(saving.name) - \(details)"
        iconName = savingPurposeIcon(for: saving.name)
        tint = AppPalette.savings
        balance = planningAmount(saving.currentBalanceMinorUnits, currency: saving.currencyCode)
    }
}

@MainActor
extension PlanningServiceV2 {
    func saveMovement(_ draft: PlanningMovementDraft, operationID: String) throws {
        let currency = draft.item.currencyCode
        let amount = MoneyV2Value(legacyDouble: draft.amount, currencyCode: currency, minorUnitScale: 2)
        if let movement = draft.movement {
            try updateMovement(effectID: movement.id, amountMinorUnits: amount.minorUnits,
                kind: draft.affectMode.rawValue, operationID: operationID, occurredAt: draft.date,
                title: draft.title, note: draft.note, accountID: draft.accountID, savingID: draft.savingID)
        } else {
            try recordMovement(planningID: draft.item.planningId, planningItemID: draft.item.id,
                amountMinorUnits: amount.minorUnits, currencyCode: currency, kind: draft.affectMode.rawValue,
                operationID: operationID, effectID: "\(operationID)::effect", occurredAt: draft.date,
                title: draft.title, note: draft.note, accountID: draft.accountID, savingID: draft.savingID)
        }
    }
}
