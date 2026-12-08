import SwiftData
import SwiftUI

struct PlanningEditorV2View: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @AppStorage(AppPreferences.selectedCurrencyCodeKey) private var selectedCurrencyCode = ""
    @State private var name = ""
    @State private var target = 0.0
    @State private var saveNotice: SaveResultNotice?

    var body: some View {
        NavigationStack {
            Form {
                TextField("Nome", text: $name)
                MoneyAmountPicker(title: "Objetivo", amount: $target, maximumAmount: 1_000_000)
            }
            .scrollContentBackground(.hidden).background(AppPalette.appBackground)
            .navigationTitle("Novo planeamento")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(AppStrings.text(.cancel)) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button(AppStrings.text(.save), action: save) }
            }
            .saveResultAlert($saveNotice, onDismiss: dismiss.callAsFunction)
        }
    }

    private func save() {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty, target > 0 else { return }
        let currency = selectedCurrencyCode.isEmpty ? "EUR" : selectedCurrencyCode
        let value = MoneyV2Value(legacyDouble: target, currencyCode: currency, minorUnitScale: 2)
        do {
            _ = try PlanningServiceV2(context: modelContext).createPlanning(name: trimmedName, currencyCode: currency, targetAmountMinorUnits: value.minorUnits)
            saveNotice = .saved("Planeamento guardado")
        } catch { SaveResultNoticeCenter.shared.show(.saved(error.localizedDescription)) }
    }
}
