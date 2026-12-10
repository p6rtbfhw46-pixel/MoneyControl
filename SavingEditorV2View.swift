import SwiftData
import SwiftUI

struct SavingEditorV2View: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @AppStorage(AppPreferences.selectedCurrencyCodeKey) private var selectedCurrencyCode = ""
    @State private var name = ""
    @State private var details = ""
    @State private var balance = 0.0
    @State private var target = 0.0
    @State private var hasTarget = false
    @State private var saveNotice: SaveResultNotice?
    let accountID: UUID?

    init(accountID: UUID? = nil) { self.accountID = accountID }

    private var isEditing: Bool { accountID != nil }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Nome", text: $name)
                    TextField(SavingsStrings.text(.savingDescription), text: $details)
                }.listRowBackground(AppPalette.surface)
                Section {
                    MoneyAmountPicker(title: SavingsStrings.text(.currentSaved), amount: $balance, maximumAmount: 1_000_000)
                    Toggle(SavingsStrings.text(.targetAmount), isOn: $hasTarget).tint(AppPalette.primary)
                    if hasTarget {
                        MoneyAmountPicker(title: SavingsStrings.text(.targetAmount), amount: $target, maximumAmount: 1_000_000)
                    }
                }.listRowBackground(AppPalette.surface)
            }
            .scrollContentBackground(.hidden).background(AppPalette.appBackground)
            .navigationTitle(isEditing ? SavingsStrings.text(.editSaving) : SavingsStrings.text(.newSaving))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(AppStrings.text(.cancel)) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button(AppStrings.text(.save), action: save) }
            }
            .saveResultAlert($saveNotice, onDismiss: dismiss.callAsFunction)
            .task { loadExisting() }
        }
    }

    private func loadExisting() {
        guard let accountID, name.isEmpty else { return }
        do {
            let descriptor = FetchDescriptor<SavingAccountV2>(predicate: #Predicate { $0.id == accountID })
            guard let account = try modelContext.fetch(descriptor).first else { return }
            name = account.name
            details = account.details ?? ""
            balance = Double(account.currentBalanceMinorUnits) / 100
            target = account.targetAmountMinorUnits.map { Double($0) / 100 } ?? 0
            hasTarget = account.targetAmountMinorUnits != nil
        } catch { SaveResultNoticeCenter.shared.show(.saved(error.localizedDescription)) }
    }

    private func save() {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else { return }
        let currency = selectedCurrencyCode.isEmpty ? "EUR" : selectedCurrencyCode
        let value = MoneyV2Value(legacyDouble: balance, currencyCode: currency, minorUnitScale: 2).minorUnits
        let targetValue = hasTarget ? MoneyV2Value(legacyDouble: target, currencyCode: currency, minorUnitScale: 2).minorUnits : nil
        do {
            let service = AssetAccountServiceV2(context: modelContext)
            if let accountID {
                try service.updateSavingAccount(id: accountID, name: trimmedName, details: details.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty, targetAmountMinorUnits: targetValue, status: "active", operationID: "saving-ui-update::\(UUID().uuidString)")
            } else {
                _ = try service.createSavingAccount(name: trimmedName, initialBalanceMinorUnits: value, currencyCode: currency, details: details.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty, targetAmountMinorUnits: targetValue)
            }
            saveNotice = .saved("Poupança guardada")
        } catch { SaveResultNoticeCenter.shared.show(.saved(error.localizedDescription)) }
    }
}

private extension String {
    var nilIfEmpty: String? { isEmpty ? nil : self }
}
