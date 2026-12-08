import SwiftData
import SwiftUI

struct SpendAccountV2DetailView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    let accountID: UUID
    @State private var viewModel: SpendAccountDetailV2ViewModel?
    @State private var showsBalanceAdjustment = false
    @State private var showsMetadataEditor = false
    @State private var showsDeleteConfirmation = false

    private var row: ManagementV2AccountRow? {
        viewModel?.row
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let row {
                    VStack(alignment: .leading, spacing: 8) {
                        SpendWiseIcon(
                            systemName: row.iconName,
                            color: AppPalette.primary,
                            background: AppPalette.primary.opacity(0.12),
                            size: 58
                        )
                        Text(row.name)
                            .font(.title2.bold())
                            .foregroundStyle(AppPalette.background)
                        Text(row.balance.decimalValue.formatted(.currency(code: row.currencyCode)))
                            .font(.largeTitle.bold())
                            .foregroundStyle(AppPalette.background)
                        if row.isPrimary {
                            Text("⭐ \(AppStrings.text(.primaryAccountBadge))")
                                .font(.caption.bold())
                                .foregroundStyle(AppPalette.primary)
                        }
                    }

                    HStack(spacing: 12) {
                        accountMetric(
                            title: AppStrings.text(.income),
                            value: MoneyV2Value(
                                minorUnits: viewModel?.positiveTotalMinorUnits ?? 0,
                                currencyCode: row.currencyCode,
                                minorUnitScale: row.minorUnitScale
                            ).decimalValue.formatted(.currency(code: row.currencyCode))
                        )
                        accountMetric(
                            title: AppStrings.text(.monthExpense),
                            value: MoneyV2Value(
                                minorUnits: viewModel?.negativeTotalMinorUnits ?? 0,
                                currencyCode: row.currencyCode,
                                minorUnitScale: row.minorUnitScale
                            ).decimalValue.formatted(.currency(code: row.currencyCode))
                        )
                    }

                    Button {
                        showsBalanceAdjustment = true
                    } label: {
                        Label(AppStrings.text(.adjustBalance), systemImage: "slider.horizontal.3")
                            .font(.headline)
                            .foregroundStyle(AppPalette.background)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 16))
                    }
                    .buttonStyle(.plain)

                    Button {
                        showsMetadataEditor = true
                    } label: {
                        Label(AppStrings.text(.editAccount), systemImage: "pencil")
                            .font(.headline)
                            .foregroundStyle(AppPalette.background)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 16))
                    }
                    .buttonStyle(.plain)

                    if !row.isPrimary {
                        Button(role: .destructive) {
                            showsDeleteConfirmation = true
                        } label: {
                            Label(AppStrings.text(.deleteAccount), systemImage: "trash")
                                .font(.headline)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                        }
                        .buttonStyle(.plain)
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Text(AppStrings.text(.history))
                            .font(.headline.bold())
                            .foregroundStyle(AppPalette.background)

                        if viewModel?.visibleMovements.isEmpty ?? true {
                            ContentUnavailableView(
                                AppStrings.text(.noTransactions),
                                systemImage: "clock.arrow.circlepath"
                            )
                            .frame(maxWidth: .infinity, minHeight: 150)
                        } else {
                            ForEach(viewModel?.visibleMovements ?? []) { movement in
                                AccountMovementV2Row(movement: movement, accounts: [])
                            }
                        }
                    }
                } else {
                    ContentUnavailableView(AppStrings.text(.noAccounts), systemImage: "wallet.pass")
                }
            }
            .padding()
        }
        .background(AppPalette.appBackground)
        .navigationTitle(AppStrings.text(.accounts))
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showsBalanceAdjustment) {
            if let row {
                AccountBalanceAdjustmentV2Editor(
                    accountID: row.id,
                    accountName: row.name,
                    currentBalance: row.balance,
                    currencyCode: row.currencyCode,
                    minorUnitScale: row.minorUnitScale
                )
            }
        }
        .sheet(isPresented: $showsMetadataEditor) {
            if let row {
                AccountMetadataV2Editor(
                    account: row,
                    onSaved: {
                        let model = SpendAccountDetailV2ViewModel(context: modelContext, accountID: accountID)
                        model.reload()
                        viewModel = model
                    }
                )
            }
        }
        .confirmationDialog(AppStrings.text(.deleteAccount), isPresented: $showsDeleteConfirmation) {
            Button(AppStrings.text(.delete), role: .destructive) {
                deleteAccount()
            }
            Button(AppStrings.text(.cancel), role: .cancel) {}
        }
        .task {
            let model = SpendAccountDetailV2ViewModel(context: modelContext, accountID: accountID)
            model.reload()
            viewModel = model
        }
    }

    private func deleteAccount() {
        do {
            try SpendAccountV2Service(context: modelContext).deleteAccount(
                id: accountID,
                operationID: "account-delete::\(accountID.uuidString)"
            )
            dismiss()
        } catch {
            SaveResultNoticeCenter.shared.show(.saved(error.localizedDescription))
        }
    }

    private func accountMetric(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(AppPalette.mutedText)
            Text(value)
                .font(.headline.bold())
                .foregroundStyle(AppPalette.background)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 16))
    }
}

private struct AccountBalanceAdjustmentV2Editor: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    let accountID: UUID
    let accountName: String
    let currentBalance: MoneyV2Value
    let currencyCode: String
    let minorUnitScale: Int

    @State private var newBalance = 0.0
    @State private var note = ""
    @State private var saveNotice: SaveResultNotice?

    var body: some View {
        NavigationStack {
            Form {
                Section(AppStrings.text(.adjustBalance)) {
                    Text("\(AppStrings.text(.currentBalance)): \(currentBalance.decimalValue.formatted(.currency(code: currencyCode)))")
                    MoneyAmountPicker(title: AppStrings.text(.newBalance), amount: $newBalance, maximumAmount: 999_999_999)
                    TextField(AppStrings.text(.note), text: $note)
                }
            }
            .navigationTitle(AppStrings.text(.adjustBalance))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(AppStrings.text(.cancel)) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button(AppStrings.text(.ok)) { save() } }
            }
            .onAppear { newBalance = NSDecimalNumber(decimal: currentBalance.decimalValue).doubleValue }
            .saveResultAlert($saveNotice, onDismiss: dismiss.callAsFunction)
        }
    }

    private func save() {
        let newValue = MoneyV2Value(legacyDouble: newBalance, currencyCode: currencyCode, minorUnitScale: minorUnitScale)
        let difference = newValue.minorUnits - currentBalance.minorUnits
        guard difference != 0 else { dismiss(); return }
        do {
            try SpendAccountV2Service(context: modelContext).adjustBalance(
                accountID: accountID,
                differenceMinorUnits: difference,
                operationID: "account-balance-adjustment::\(accountID.uuidString)::\(difference)::\(note)",
                note: note.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
            )
            saveNotice = .saved(String(format: AppStrings.text(.accountBalanceAdjustedMessage), accountName, newValue.decimalValue.formatted(.currency(code: currencyCode))))
        } catch {
            SaveResultNoticeCenter.shared.show(.saved(error.localizedDescription))
            dismiss()
        }
    }
}

private extension String {
    var nilIfEmpty: String? { isEmpty ? nil : self }
}

private struct AccountMetadataV2Editor: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    let account: ManagementV2AccountRow
    let onSaved: () -> Void

    @State private var name: String
    @State private var iconName: String
    @State private var colorName: String
    @State private var saveNotice: SaveResultNotice?

    init(account: ManagementV2AccountRow, onSaved: @escaping () -> Void) {
        self.account = account
        self.onSaved = onSaved
        _name = State(initialValue: account.name)
        _iconName = State(initialValue: account.iconName)
        _colorName = State(initialValue: account.colorName)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section(AppStrings.text(.editAccount)) {
                    TextField(AppStrings.text(.name), text: $name)
                    TextField("SF Symbol", text: $iconName)
                    TextField("Cor", text: $colorName)
                }
            }
            .navigationTitle(AppStrings.text(.editAccount))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(AppStrings.text(.cancel)) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button(AppStrings.text(.ok)) { save() } }
            }
            .saveResultAlert($saveNotice, onDismiss: dismiss.callAsFunction)
        }
    }

    private func save() {
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanName.isEmpty else { return }
        do {
            try SpendAccountV2Service(context: modelContext).updateAccount(
                id: account.id,
                name: cleanName,
                iconName: iconName.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty ?? account.iconName,
                colorName: colorName.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty ?? account.colorName,
                isPrimary: account.isPrimary,
                operationID: "account-update::\(account.id.uuidString)::\(cleanName)::\(iconName)::\(colorName)"
            )
            onSaved()
            saveNotice = .saved("Guardado")
        } catch {
            SaveResultNoticeCenter.shared.show(.saved(error.localizedDescription))
            dismiss()
        }
    }
}
