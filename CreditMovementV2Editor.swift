import SwiftData
import SwiftUI

struct CreditMovementV2Editor: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    let accountID: UUID
    let currencyCode: String
    let onSaved: () -> Void
    let movementID: String?
    let initialAmountMinorUnits: Int64?
    let initialKind: String?
    let initialNote: String?
    let initialDate: Date?

    init(accountID: UUID, currencyCode: String, onSaved: @escaping () -> Void, movement: CreditMovementV2Presentation? = nil) {
        self.accountID = accountID
        self.currencyCode = currencyCode
        self.onSaved = onSaved
        self.movementID = movement?.id
        self.initialAmountMinorUnits = movement?.amountMinorUnits
        self.initialKind = movement?.kind
        self.initialNote = movement?.note
        self.initialDate = movement?.occurredAt
        _amount = State(initialValue: movement.map { abs(Double($0.amountMinorUnits)) / 100 } ?? 0)
        _kind = State(initialValue: movement?.kind ?? "debtIncrease")
        _note = State(initialValue: movement?.note ?? "")
        _date = State(initialValue: movement?.occurredAt ?? .now)
    }

    @State private var amount = 0.0
    @State private var kind = "debtIncrease"
    @State private var validationMessage: String?
    @State private var note = ""
    @State private var date = Date()

    var body: some View {
        NavigationStack {
            Form {
                Picker("Tipo", selection: $kind) {
                    Text("Aumento de dívida").tag("debtIncrease")
                    Text("Pagamento").tag("payment")
                    Text("Taxa").tag("fee")
                    Text("Ajuste").tag("adjustment")
                }
                MoneyAmountPicker(title: AppStrings.text(.value), amount: $amount, maximumAmount: 1_000_000, onConfirm: save)
                TextField(AppStrings.text(.note), text: $note)
                DatePicker("Data", selection: $date, displayedComponents: .date)
            }
            .scrollContentBackground(.hidden)
            .background(AppPalette.appBackground)
            .navigationTitle(movementID == nil ? CreditStrings.text(.addMovement) : "Editar movimento")
            .validationToast($validationMessage)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(AppStrings.text(.cancel)) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button(AppStrings.text(.save), action: save) }
            }
        }
    }

    private func save() {
        guard amount > 0 else { validationMessage = AppStrings.text(.fillValue); return }
        let value = MoneyV2Value(legacyDouble: amount, currencyCode: currencyCode, minorUnitScale: 2)
        let signedAmount = kind == "payment" ? -value.minorUnits : value.minorUnits
        let operationID = "credit-v2-ui::\(UUID().uuidString)"
        do {
            let service = AssetMovementServiceV2(context: modelContext)
            if let movementID {
                try service.updateCreditMovement(effectID: movementID, amountMinorUnits: signedAmount, kind: kind, operationID: operationID, note: note.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty, occurredAt: date)
            } else {
                try service.recordCreditMovement(accountID: accountID, amountMinorUnits: signedAmount, kind: kind, operationID: operationID, effectID: "\(operationID)::effect", note: note.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty, occurredAt: date)
            }
            onSaved()
            dismiss()
        } catch { validationMessage = error.localizedDescription }
    }
}

private extension String {
    var nilIfEmpty: String? { isEmpty ? nil : self }
}
