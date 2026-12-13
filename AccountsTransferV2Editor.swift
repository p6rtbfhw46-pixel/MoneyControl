import SwiftData
import SwiftUI

struct AccountTransferV2EditorView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @State private var viewModel: AccountsV2ViewModel?
    @State private var fromAccountID: UUID?
    @State private var toAccountID: UUID?
    @State private var amount = 0.0
    @State private var note = ""
    @State private var validationMessage: String?
    @State private var operationID = "account-transfer::\(UUID().uuidString)"

    private var rows: [ManagementV2AccountRow] { viewModel?.rows ?? [] }
    private var source: ManagementV2AccountRow? {
        rows.first { $0.id == fromAccountID }
    }
    private var destination: ManagementV2AccountRow? {
        rows.first { $0.id == toAccountID && $0.id != source?.id }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section(AppStrings.text(.moveMoney)) {
                    Picker(AppStrings.text(.fromAccount), selection: $fromAccountID) {
                        ForEach(rows) { row in Text(row.name).tag(Optional(row.id)) }
                    }
                    Picker(AppStrings.text(.toAccount), selection: $toAccountID) {
                        ForEach(rows) { row in Text(row.name).tag(Optional(row.id)) }
                    }
                    MoneyAmountPicker(title: AppStrings.text(.value), amount: $amount, maximumAmount: 999_999_999, onConfirm: save)
                    TextField(AppStrings.text(.note), text: $note)
                }
            }
            .navigationTitle(AppStrings.text(.moveMoney))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(AppStrings.text(.cancel)) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(AppStrings.text(.save), action: save)
                }
            }
            .task {
                let model = AccountsV2ViewModel(context: modelContext)
                model.reload()
                viewModel = model
                fromAccountID = model.rows.first(where: \.isPrimary)?.id ?? model.rows.first?.id
                toAccountID = model.rows.first { $0.id != fromAccountID }?.id
            }
            .validationToast($validationMessage)
        }
    }

    private func save() {
        guard let source, let destination else {
            validationMessage = AppStrings.text(.selectDistinctAccounts)
            return
        }
        guard source.currencyCode == destination.currencyCode,
              source.minorUnitScale == destination.minorUnitScale
        else {
            validationMessage = AppStrings.text(.transferCurrencyMismatch)
            return
        }
        let value = MoneyV2Value(legacyDouble: amount, currencyCode: source.currencyCode, minorUnitScale: source.minorUnitScale)
        guard value.minorUnits > 0 else {
            validationMessage = AppStrings.text(.enterValidAmount)
            return
        }
        do {
            try TransferServiceV2(context: modelContext).transfer(
                amountMinorUnits: value.minorUnits,
                from: source.id,
                to: destination.id,
                operationID: operationID,
                note: note.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
            )
            SaveResultNoticeCenter.shared.show(.saved(String(format: AppStrings.text(.accountTransferCreatedMessage), amount.currencyText)))
            dismiss()
        } catch {
            validationMessage = error.localizedDescription
        }
    }
}

private extension String {
    var nilIfEmpty: String { isEmpty ? "" : self }
}
