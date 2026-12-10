import SwiftData
import SwiftUI

struct PlanningItemV2Editor: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    let planningID: UUID
    let currencyCode: String
    let onSaved: () -> Void
    @State private var title = ""
    @State private var target = 0.0

    var body: some View {
        NavigationStack {
            Form {
                TextField("Nome do item", text: $title)
                MoneyAmountPicker(title: "Objetivo", amount: $target, maximumAmount: 1_000_000)
            }
            .navigationTitle("Novo item")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(AppStrings.text(.cancel)) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button(AppStrings.text(.save), action: save) }
            }
        }
    }

    private func save() {
        let value = MoneyV2Value(legacyDouble: target, currencyCode: currencyCode, minorUnitScale: 2)
        do {
            _ = try PlanningServiceV2(context: modelContext).createItem(planningID: planningID, title: title, targetAmountMinorUnits: value.minorUnits, currencyCode: currencyCode)
            onSaved(); dismiss()
        } catch { SaveResultNoticeCenter.shared.show(.saved(error.localizedDescription)) }
    }
}

struct PlanningMovementV2Editor: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    let planningID: UUID
    let currencyCode: String
    let onSaved: () -> Void
    @State private var amount = 0.0
    @State private var kind = "contribution"
    @State private var date = Date()

    var body: some View {
        NavigationStack {
            Form {
                Picker("Tipo", selection: $kind) {
                    Text("Contribuição").tag("contribution")
                    Text("Levantamento").tag("withdrawal")
                }
                MoneyAmountPicker(title: AppStrings.text(.value), amount: $amount, maximumAmount: 1_000_000)
                DatePicker("Data", selection: $date, displayedComponents: .date)
            }
            .navigationTitle("Novo movimento")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(AppStrings.text(.cancel)) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button(AppStrings.text(.save), action: save) }
            }
        }
    }

    private func save() {
        let value = MoneyV2Value(legacyDouble: amount, currencyCode: currencyCode, minorUnitScale: 2)
        let operationID = "planning-v2-ui::\(UUID().uuidString)"
        do {
            try PlanningServiceV2(context: modelContext).recordMovement(planningID: planningID, planningItemID: nil, amountMinorUnits: kind == "withdrawal" ? -value.minorUnits : value.minorUnits, currencyCode: currencyCode, kind: kind, operationID: operationID, effectID: "\(operationID)::effect", occurredAt: date)
            onSaved(); dismiss()
        } catch { SaveResultNoticeCenter.shared.show(.saved(error.localizedDescription)) }
    }
}
