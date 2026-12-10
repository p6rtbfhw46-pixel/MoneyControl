import SwiftData
import SwiftUI

struct CreditEditorV2View: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @AppStorage(AppPreferences.selectedCurrencyCodeKey) private var selectedCurrencyCode = ""

    @State private var name = ""
    @State private var details = ""
    @State private var type: CreditType = .creditCard
    @State private var initialDebt = 0.0
    @State private var creditLimit = 0.0
    @State private var hasLimit = false
    @State private var validationMessage: String?
    @State private var saveNotice: SaveResultNotice?
    let accountID: UUID?

    init(accountID: UUID? = nil) {
        self.accountID = accountID
    }

    private var isEditing: Bool { accountID != nil }

    var body: some View {
        NavigationStack {
            Form {
                if let validationMessage {
                    ValidationBanner(message: validationMessage)
                        .listRowBackground(AppPalette.appBackground)
                }

                Section {
                    Picker(CreditStrings.text(.creditType), selection: $type) {
                        ForEach(CreditType.allCases) { value in
                            Label(value.title, systemImage: value.iconName).tag(value)
                        }
                    }
                    if type == .other {
                        TextField(CreditStrings.text(.creditName), text: $name)
                    }
                    TextField(CreditStrings.text(.creditDescription), text: $details)
                }
                .listRowBackground(AppPalette.surface)

                Section {
                    MoneyAmountPicker(title: CreditStrings.text(.currentDebt), amount: $initialDebt, maximumAmount: 1_000_000)
                    Toggle(CreditStrings.text(.creditLimit), isOn: $hasLimit)
                        .tint(AppPalette.primary)
                    if isEditing {
                        Toggle(CreditStrings.text(.active), isOn: .init(
                            get: { statusIsActive },
                            set: { statusIsActive = $0 }
                        )).tint(AppPalette.primary)
                    }
                    if hasLimit {
                        MoneyAmountPicker(title: CreditStrings.text(.creditLimit), amount: $creditLimit, maximumAmount: 1_000_000)
                    }
                }
                .listRowBackground(AppPalette.surface)
            }
            .scrollContentBackground(.hidden)
            .background(AppPalette.appBackground)
            .navigationTitle(isEditing ? CreditStrings.text(.editCredit) : CreditStrings.text(.newCredit))
            .toolbarBackground(AppPalette.appBackground, for: .navigationBar)
            .toolbarColorScheme(.light, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(AppStrings.text(.cancel)) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(AppStrings.text(.save), action: save)
                }
            }
            .saveResultAlert($saveNotice, onDismiss: dismiss.callAsFunction)
            .task { loadExisting() }
        }
    }

    @State private var statusIsActive = true

    private func loadExisting() {
        guard let accountID, name.isEmpty else { return }
        do {
            let descriptor = FetchDescriptor<CreditAccountV2>(predicate: #Predicate { $0.id == accountID })
            guard let account = try modelContext.fetch(descriptor).first else { return }
            name = account.name
            details = account.details ?? ""
            type = CreditType(rawValue: account.creditType) ?? .other
            creditLimit = account.creditLimitMinorUnits.map { Double($0) / 100 } ?? 0
            hasLimit = account.creditLimitMinorUnits != nil
            statusIsActive = account.status == "active"
        } catch { validationMessage = error.localizedDescription }
    }

    private func save() {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolvedName = trimmedName.isEmpty ? type.title : trimmedName
        guard initialDebt >= 0 else {
            validationMessage = CreditStrings.text(.currentDebt)
            return
        }
        if hasLimit && creditLimit <= 0 {
            validationMessage = CreditStrings.text(.creditLimit)
            return
        }

        let currency = selectedCurrencyCode.isEmpty ? "EUR" : selectedCurrencyCode
        let debt = MoneyV2Value(legacyDouble: initialDebt, currencyCode: currency, minorUnitScale: 2).minorUnits
        let limit = hasLimit ? MoneyV2Value(legacyDouble: creditLimit, currencyCode: currency, minorUnitScale: 2).minorUnits : nil
        do {
            let service = AssetAccountServiceV2(context: modelContext)
            if let accountID {
                try service.updateCreditAccount(id: accountID, name: resolvedName, details: details.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty, creditType: type.rawValue, creditLimitMinorUnits: limit, status: statusIsActive ? "active" : "settled", operationID: "credit-ui-update::\(UUID().uuidString)")
            } else {
                _ = try service.createCreditAccount(name: resolvedName, initialDebtMinorUnits: debt, currencyCode: currency, details: details.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty, creditType: type.rawValue, creditLimitMinorUnits: limit)
            }
            saveNotice = .saved("Crédito guardado")
        } catch {
            SaveResultNoticeCenter.shared.show(.saved(error.localizedDescription))
        }
    }
}

private extension String {
    var nilIfEmpty: String? { isEmpty ? nil : self }
}
