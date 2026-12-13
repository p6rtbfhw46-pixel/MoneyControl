import SwiftData
import SwiftUI

extension Notification.Name {
    static let accountsDidChange = Notification.Name("SpendWiseAccountsDidChange")
}

struct AccountEditorV2View: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    var account: ManagementV2AccountRow? = nil
    @State private var name = ""
    @State private var initialBalance = 0.0
    @State private var selectedIcon: SpendAccountIcon = .wallet
    @State private var brand = AccountBrand()
    @State private var validationMessage: String?
    @State private var loaded = false

    var body: some View {
        NavigationStack {
            Form {
                Section(AppStrings.text(.account)) {
                    TextField(AppStrings.text(.accountNamePlaceholder), text: $name)
                        .foregroundStyle(AppPalette.background)
                        .tint(AppPalette.primary)
                        .onSubmit(save)
                    if account == nil {
                        MoneyAmountPicker(title: AppStrings.text(.initialBalance), amount: $initialBalance, maximumAmount: 999_999_999, onConfirm: save)
                    }
                }
                .listRowBackground(AppPalette.surface)

                Section(AppStrings.text(.icon)) {
                    Picker(AppStrings.text(.icon), selection: $selectedIcon) {
                        ForEach(SpendAccountIcon.allCases) { icon in
                            Label(icon.title, systemImage: icon.systemName).tag(icon)
                        }
                    }
                    .tint(AppPalette.background)
                }
                .listRowBackground(AppPalette.surface)

                BrandIconPickerSection(selectedBrandName: $brand.name, selectedBrandDomain: $brand.domain,
                    selectedBrandIconURL: $brand.url, suggestedSearchText: "")
                .listRowBackground(AppPalette.surface)

            }
            .scrollContentBackground(.hidden)
            .foregroundStyle(AppPalette.background)
            .tint(AppPalette.background)
            .background(AppPalette.appBackground)
            .navigationTitle(account == nil ? AppStrings.text(.newAccount) : AppStrings.text(.editAccountTitle))
            .toolbarBackground(AppPalette.appBackground, for: .navigationBar)
            .toolbarColorScheme(.light, for: .navigationBar)
            .validationToast($validationMessage)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(AppStrings.text(.cancel)) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(AppStrings.text(.save)) { save() }
                }
            }
            .onAppear {
                guard !loaded, let account else { return }
                loaded = true
                name = account.name
                brand = account.brand
                selectedIcon = SpendAccountIcon.allCases.first {
                    $0.systemName == account.iconName || $0.rawValue == account.iconName
                } ?? .wallet
            }
        }
    }

    private func save() {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else {
            validationMessage = AppStrings.text(.accountNameValidation)
            return
        }
        let service = SpendAccountV2Service(context: modelContext)
        do {
            if let account {
                try service.updateAccount(id: account.id, name: trimmedName, iconName: selectedIcon.systemName,
                    colorName: account.colorName, isPrimary: account.isPrimary, operationID: UUID().uuidString, brand: brand)
            } else {
                let code = AppPreferences.selectedCurrencyCode.isEmpty ? "EUR" : AppPreferences.selectedCurrencyCode
                let value = MoneyV2Value(legacyDouble: initialBalance, currencyCode: code, minorUnitScale: 2)
                _ = try service.createAccount(name: trimmedName, currencyCode: code, minorUnitScale: 2,
                    iconName: selectedIcon.systemName, colorName: SpendAccountColor.blue.rawValue,
                    initialBalance: value, isPrimary: false, brand: brand)
            }
            NotificationCenter.default.post(name: .accountsDidChange, object: nil)
            SaveResultNoticeCenter.shared.show(.saved(String(
                format: AppStrings.text(account == nil ? .accountCreatedMessage : .accountUpdatedMessage), trimmedName)))
            dismiss()
        } catch { validationMessage = error.localizedDescription }
    }
}
