import SwiftData
import SwiftUI

struct MoveMoneyButton: View {
    @Environment(\.modelContext) private var context
    let fromSavings: Bool
    @State private var enabled = false
    @State private var presenting = false

    var body: some View {
        Button { presenting = true } label: {
            Label(AppStrings.text(.moveMoney), systemImage: "arrow.left.arrow.right")
                .font(.headline)
                .foregroundStyle(AppPalette.surface)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(AppPalette.background, in: RoundedRectangle(cornerRadius: 16))
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.45)
        .onAppear(perform: refresh)
        .onReceive(NotificationCenter.default.publisher(for: .accountsDidChange)) { _ in refresh() }
        .onReceive(NotificationCenter.default.publisher(for: .savingsDidChange)) { _ in refresh() }
        .sheet(isPresented: $presenting) { AccountTransferV2EditorView(fromSavings: fromSavings) }
    }

    private func refresh() {
        let banks = (try? context.fetchCount(FetchDescriptor<SpendAccountV2>())) ?? 0
        let savings = (try? context.fetchCount(FetchDescriptor<SavingAccountV2>(
            predicate: #Predicate { $0.status == "active" }))) ?? 0
        enabled = banks + savings > 1 && (!fromSavings || savings > 0)
    }
}

struct AccountTransferV2EditorView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    var fromSavings = false
    @Query(filter: #Predicate<SavingAccountV2> { $0.status == "active" }, sort: \SavingAccountV2.name)
    private var savings: [SavingAccountV2]
    @State private var banks: [ManagementV2AccountRow] = []
    @State private var from: TransferTargetV2?
    @State private var to: TransferTargetV2?
    @State private var amount = 0.0
    @State private var note = ""
    @State private var validationMessage: String?
    @State private var operationID = "account-transfer::\(UUID().uuidString)"

    private var savingRows: [ManagementV2AccountRow] {
        savings.map { saving in
            let detail = saving.details?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            return ManagementV2AccountRow(id: saving.id, name: detail.isEmpty ? saving.name : saving.name + " · " + detail,
                iconName: savingPurposeIcon(for: saving.name), colorName: "green",
                balanceMinorUnits: saving.currentBalanceMinorUnits, currencyCode: saving.currencyCode,
                minorUnitScale: 2, isPrimary: false)
        }
    }

    private func row(_ target: TransferTargetV2) -> ManagementV2AccountRow? {
        switch target {
        case .account(let id): banks.first { $0.id == id }
        case .saving(let id): savingRows.first { $0.id == id }
        }
    }

    private func accountStrip(_ title: String, current: Binding<TransferTargetV2?>,
                              other: Binding<TransferTargetV2?>, id: String) -> some View {
        let isSaving = current.wrappedValue?.savingID != nil
        let rows = isSaving ? savingRows : banks
        func select(_ target: TransferTargetV2) {
            if target == other.wrappedValue { other.wrappedValue = current.wrappedValue }
            current.wrappedValue = target
        }
        let selection = Binding<UUID?>(get: {
            current.wrappedValue?.bankID ?? current.wrappedValue?.savingID
        }, set: { value in
            if let value { select(isSaving ? .saving(value) : .account(value)) }
        })
        return VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(AppPalette.background)
            if !banks.isEmpty && !savings.isEmpty {
                Picker(title, selection: Binding(get: { isSaving }, set: { useSavings in
                    let choices = useSavings ? savingRows.map { TransferTargetV2.saving($0.id) }
                                             : banks.map { TransferTargetV2.account($0.id) }
                    if let target = choices.first(where: { $0 != other.wrappedValue }) ?? choices.first {
                        select(target)
                    }
                })) {
                    Text(AppStrings.text(.accounts)).tag(false)
                    Text(SavingsStrings.text(.settingsTitle)).tag(true)
                }.pickerStyle(.segmented).accessibilityIdentifier(id + ".type")
            }
            ScrollViewReader { reader in
                SpendAccountSelectionStrip(accounts: rows, selectedAccountID: selection)
                    .accessibilityIdentifier(id)
                    .onChange(of: current.wrappedValue, initial: true) { _, _ in
                        if let selected = selection.wrappedValue { reader.scrollTo(selected, anchor: .center) }
                    }
            }
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section(AppStrings.text(.moveMoney)) {
                    accountStrip(AppStrings.text(.fromAccount),
                                 current: $from, other: $to, id: "transfer.from")
                    Button {
                        (from, to) = (to, from)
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
                                 current: $to, other: $from, id: "transfer.to")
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
                banks = model.rows.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
                let primary = (banks.first(where: \.isPrimary) ?? banks.first).map { TransferTargetV2.account($0.id) }
                let firstSaving = savings.first.map { TransferTargetV2.saving($0.id) }
                from = fromSavings ? firstSaving ?? primary : primary ?? firstSaving
                let targets = banks.map { TransferTargetV2.account($0.id) } + savings.map { TransferTargetV2.saving($0.id) }
                to = fromSavings && primary != nil ? primary : targets.first { $0 != from }
            }
            .validationToast($validationMessage)
        }
    }

    private func save() {
        guard let from, let to, from != to, let source = row(from), let destination = row(to) else {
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
                from: from,
                to: to,
                operationID: operationID,
                note: note.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
            )
            NotificationCenter.default.post(name: .accountsDidChange, object: nil)
            if from.savingID != nil || to.savingID != nil {
                NotificationCenter.default.post(name: .savingsDidChange, object: nil)
            }
            SaveResultNoticeCenter.shared.show(.saved(String(format: AppStrings.text(.accountTransferCreatedMessage), amount.currencyText)))
            dismiss()
        } catch TransferServiceV2Error.insufficientBalance {
            validationMessage = from.savingID == nil ? AppStrings.text(.sourceAccountInsufficientBalance)
                : AppStrings.localized("A poupança de origem não tem saldo suficiente.", "The source savings balance is too low.")
        } catch {
            validationMessage = error.localizedDescription
        }
    }
}

private extension String {
    var nilIfEmpty: String? { isEmpty ? nil : self }
}
