import SwiftData
import SwiftUI

extension ManagementV2AccountRow {
    var tint: Color { (SpendAccountColor(rawValue: colorName) ?? .blue).color }
}

struct SpendAccountV2DetailView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    let accountID: UUID
    @State private var viewModel: SpendAccountDetailV2ViewModel?
    @State private var showsBalanceAdjustment = false
    @State private var showsMetadataEditor = false
    @State private var deleteAlertMessage: String?

    private var row: ManagementV2AccountRow? { viewModel?.row }

    var body: some View {
        ScrollView {
            if let account = row {
                LazyVStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 8) {
                        SpendWiseIcon(systemName: account.iconName, color: account.tint, background: account.tint.opacity(0.12), size: 58)
                        Text(account.name)
                            .font(.title2.bold())
                            .foregroundStyle(AppPalette.background)
                        Text(NSDecimalNumber(decimal: account.balance.decimalValue).doubleValue.currencyText)
                            .font(.largeTitle.bold())
                            .foregroundStyle(AppPalette.background)
                        if account.isPrimary {
                            Text("⭐ \(AppStrings.text(.primaryAccountBadge))")
                                .font(.caption.bold())
                                .foregroundStyle(AppPalette.primary)
                        }
                    }
                    .padding(18)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 22))

                    VStack(spacing: 10) {
                        accountActionButton(
                            title: AppStrings.text(.editAccount),
                            systemImage: "pencil",
                            tint: AppPalette.mediumBlue
                        ) {
                            showsMetadataEditor = true
                        }
                        accountActionButton(
                            title: AppStrings.text(.adjustBalance),
                            systemImage: "slider.horizontal.3",
                            tint: AppPalette.mediumBlue
                        ) {
                            showsBalanceAdjustment = true
                        }
                        if !account.isPrimary {
                            accountActionButton(
                                title: AppStrings.text(.setPrimaryAccount),
                                systemImage: "star.fill",
                                tint: AppPalette.savings
                            ) {
                                setPrimary(account)
                            }
                        }
                        accountActionButton(
                            title: AppStrings.text(.deleteAccount),
                            systemImage: "trash.fill",
                            tint: AppPalette.primary
                        ) {
                            deleteAccount(account)
                        }
                    }

                    LazyVStack(alignment: .leading, spacing: 10) {
                        Text(AppStrings.text(.accountHistory))
                            .font(.headline.bold())
                            .foregroundStyle(AppPalette.background)

                        if viewModel?.movements.isEmpty ?? true {
                            ContentUnavailableView(AppStrings.text(.noAccountMovements), systemImage: "clock.arrow.circlepath")
                                .foregroundStyle(AppPalette.background)
                                .frame(maxWidth: .infinity, minHeight: 150)
                        } else {
                            ForEach(viewModel?.movements ?? []) { movement in
                                AccountMovementV2Row(movement: movement, accountNames: viewModel?.accountNames ?? [:])
                                    .onAppear { viewModel?.loadMoreIfNeeded(after: movement.id) }
                            }
                        }
                    }
                }
                .padding()
            }
        }
        .background(AppPalette.appBackground)
        .navigationTitle(row?.name ?? AppStrings.text(.accounts))
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showsBalanceAdjustment, onDismiss: reload) {
            if let row {
                AccountBalanceAdjustmentV2Editor(accountID: row.id, accountName: row.name,
                    currentBalance: row.balance, currencyCode: row.currencyCode, minorUnitScale: row.minorUnitScale)
            }
        }
        .sheet(isPresented: $showsMetadataEditor) {
            if let row { AccountMetadataV2Editor(account: row, onSaved: reload) }
        }
        .alert(AppStrings.text(.deleteAccountBlockedTitle), isPresented: Binding(
            get: { deleteAlertMessage != nil }, set: { if !$0 { deleteAlertMessage = nil } }
        )) {
            Button(AppStrings.text(.ok), role: .cancel) {}
        } message: { Text(deleteAlertMessage ?? "") }
        .task { reload() }
    }

    private func reload() {
        let model = SpendAccountDetailV2ViewModel(context: modelContext, accountID: accountID)
        model.reload()
        viewModel = model
    }

    private func setPrimary(_ row: ManagementV2AccountRow) {
        do {
            try SpendAccountV2Service(context: modelContext).updateAccount(id: row.id, name: row.name,
                iconName: row.iconName, colorName: row.colorName, isPrimary: true, operationID: UUID().uuidString)
            reload()
        } catch { SaveResultNoticeCenter.shared.show(.saved(error.localizedDescription)) }
    }

    private func deleteAccount(_ row: ManagementV2AccountRow) {
        do {
            try SpendAccountV2Service(context: modelContext).deleteAccount(id: accountID, operationID: UUID().uuidString)
            dismiss()
        } catch SpendAccountV2ServiceError.primaryAccountCannotBeDeleted {
            deleteAlertMessage = AppStrings.text(.deletePrimaryAccountMessage)
        } catch SpendAccountV2ServiceError.recurringIncome {
            deleteAlertMessage = AppStrings.text(.deleteAccountWithRecurringIncomeMessage)
        } catch SpendAccountV2ServiceError.accountHasBalance {
            let balance = NSDecimalNumber(decimal: row.balance.decimalValue).doubleValue
            deleteAlertMessage = String(format: AppStrings.text(.deleteAccountWithBalanceMessage), balance.currencyText)
        } catch {
            deleteAlertMessage = error.localizedDescription
        }
    }

    private func accountActionButton(title: String, systemImage: String, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: systemImage)
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(tint)
                    .frame(width: 42, height: 42)
                    .background(tint.opacity(0.12), in: Circle())

                Text(title)
                    .font(.headline)
                    .foregroundStyle(AppPalette.background)

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppPalette.mutedText)
            }
            .padding(14)
            .frame(maxWidth: .infinity)
            .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 18))
            .shadow(color: AppPalette.background.opacity(0.06), radius: 9, y: 4)
        }
        .buttonStyle(.plain)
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
