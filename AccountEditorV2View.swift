import SwiftData
import SwiftUI

struct AccountEditorV2View: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var initialBalance = 0.0
    @State private var isPrimary = false
    @State private var selectedIcon: SpendAccountIcon = .wallet
    @State private var selectedColor: SpendAccountColor = .blue
    @State private var validationMessage: String?
    @State private var saveNotice: SaveResultNotice?

    var body: some View {
        NavigationStack {
            Form {
                Section(AppStrings.text(.newAccount)) {
                    TextField(AppStrings.text(.name), text: $name)
                    MoneyAmountPicker(
                        title: AppStrings.text(.initialBalance),
                        amount: $initialBalance,
                        maximumAmount: 999_999_999
                    )
                    Toggle(AppStrings.text(.primaryAccount), isOn: $isPrimary)
                }

                Section(AppStrings.text(.icon)) {
                    Picker(AppStrings.text(.icon), selection: $selectedIcon) {
                        ForEach(SpendAccountIcon.allCases) { icon in
                            Label(icon.title, systemImage: icon.systemName)
                                .tag(icon)
                        }
                    }
                }

                Section(AppStrings.text(.color)) {
                    ForEach(SpendAccountColor.allCases) { color in
                        Button {
                            selectedColor = color
                        } label: {
                            HStack {
                                Circle()
                                    .fill(color.color)
                                    .frame(width: 18, height: 18)
                                Text(color.title)
                                Spacer()
                                if selectedColor == color {
                                    Image(systemName: "checkmark")
                                }
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }

                if let validationMessage {
                    Text(validationMessage)
                        .foregroundStyle(AppPalette.primary)
                }
            }
            .navigationTitle(AppStrings.text(.newAccount))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(AppStrings.text(.cancel)) {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(AppStrings.text(.save)) {
                        save()
                    }
                }
            }
            .saveResultAlert($saveNotice, onDismiss: dismiss.callAsFunction)
        }
    }

    private func save() {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else {
            validationMessage = AppStrings.text(.accountNameValidation)
            return
        }

        let currencyCode = AppPreferences.selectedCurrencyCode.isEmpty
            ? "EUR"
            : AppPreferences.selectedCurrencyCode
        let value = MoneyV2Value(
            legacyDouble: max(initialBalance, 0),
            currencyCode: currencyCode,
            minorUnitScale: 2
        )

        do {
            _ = try SpendAccountV2Service(context: modelContext).createAccount(
                name: trimmedName,
                currencyCode: currencyCode,
                minorUnitScale: 2,
                iconName: selectedIcon.systemName,
                colorName: selectedColor.rawValue,
                initialBalance: value,
                isPrimary: isPrimary
            )
            saveNotice = .saved(String(
                format: AppStrings.text(.accountCreatedMessage),
                trimmedName
            ))
        } catch {
            validationMessage = error.localizedDescription
        }
    }
}
