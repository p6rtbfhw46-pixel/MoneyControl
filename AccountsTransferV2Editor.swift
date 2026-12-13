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

    private var rows: [ManagementV2AccountRow] {
        (viewModel?.rows ?? []).sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    private func selection(_ current: Binding<UUID?>, other: Binding<UUID?>) -> Binding<UUID?> {
        Binding(get: { current.wrappedValue }, set: { id in
            if id == other.wrappedValue { other.wrappedValue = current.wrappedValue }
            current.wrappedValue = id
        })
    }

    private func accountStrip(_ title: String, selection: Binding<UUID?>, id: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AppPalette.background)
            ScrollViewReader { reader in
                SpendAccountSelectionStrip(accounts: rows, selectedAccountID: selection)
                    .accessibilityIdentifier(id)
                    .onChange(of: selection.wrappedValue, initial: true) { _, selected in
                        if let selected { reader.scrollTo(selected, anchor: .center) }
                    }
            }
        }
    }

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
                    accountStrip(AppStrings.text(.fromAccount),
                                 selection: selection($fromAccountID, other: $toAccountID), id: "transfer.from")
                    Button {
                        (fromAccountID, toAccountID) = (toAccountID, fromAccountID)
                    } label: {
                        Image(systemName: "arrow.up.arrow.down")
                            .font(.headline.weight(.semibold))
                            .foregroundStyle(AppPalette.primary)
                            .frame(maxWidth: .infinity, minHeight: 38)
                            .background(AppPalette.paleOrange.opacity(0.7), in: RoundedRectangle(cornerRadius: 12))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(AppStrings.text(.swapAccounts))
                    accountStrip(AppStrings.text(.toAccount),
                                 selection: selection($toAccountID, other: $fromAccountID), id: "transfer.to")
                    MoneyAmountPicker(title: AppStrings.text(.value), amount: $amount, maximumAmount: 999_999_999, onConfirm: save)
                        .id("amount.entry")
                    TextField(AppStrings.text(.note), text: $note)
                }
            }
            .keepAmountActionsVisible()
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
                fromAccountID = rows.first(where: \.isPrimary)?.id ?? rows.first?.id
                toAccountID = rows.first { $0.id != fromAccountID }?.id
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
            NotificationCenter.default.post(name: .accountsDidChange, object: nil)
            SaveResultNoticeCenter.shared.show(.saved(String(format: AppStrings.text(.accountTransferCreatedMessage), amount.currencyText)))
            dismiss()
        } catch TransferServiceV2Error.insufficientBalance {
            validationMessage = AppStrings.text(.sourceAccountInsufficientBalance)
        } catch {
            validationMessage = error.localizedDescription
        }
    }
}

private extension String {
    var nilIfEmpty: String? { isEmpty ? nil : self }
}
