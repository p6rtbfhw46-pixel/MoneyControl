import SwiftData
import SwiftUI

struct SavingV2SummaryCard: View {
    let row: ManagementV2AssetRow

    private var balance: Decimal {
        MoneyV2Value(minorUnits: row.balanceMinorUnits, currencyCode: row.currencyCode, minorUnitScale: 2).decimalValue
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "leaf.circle.fill")
                    .font(.title2)
                    .foregroundStyle(AppPalette.positive)
                    .frame(width: 46, height: 46)
                    .background(AppPalette.mintSurface, in: Circle())
                VStack(alignment: .leading, spacing: 4) {
                    Text(row.name).font(.headline.bold()).foregroundStyle(AppPalette.background)
                    Text(SavingsStrings.text(.saved)).font(.caption.weight(.semibold)).foregroundStyle(AppPalette.mutedText)
                }
                Spacer()
                Text(balance.formatted(.currency(code: row.currencyCode))).font(.title3.bold()).foregroundStyle(AppPalette.background)
            }
            if let target = row.limitOrTargetMinorUnits, target > 0 {
                let targetValue = MoneyV2Value(minorUnits: target, currencyCode: row.currencyCode, minorUnitScale: 2).decimalValue
                let ratio = min(max(NSDecimalNumber(decimal: balance).dividing(by: NSDecimalNumber(decimal: targetValue)).doubleValue, 0), 1)
                ProgressView(value: ratio).tint(AppPalette.positive)
                HStack {
                    Text("\(balance.formatted(.currency(code: row.currencyCode))) / \(targetValue.formatted(.currency(code: row.currencyCode)))")
                    Spacer()
                    Text(ratio.formatted(.percent.precision(.fractionLength(0))))
                }
                .font(.caption.weight(.semibold)).foregroundStyle(AppPalette.mutedText)
            }
        }
        .padding(16)
        .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 22))
        .shadow(color: AppPalette.background.opacity(0.08), radius: 12, y: 6)
    }
}

struct SavingAccountV2DetailView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @State private var viewModel: SavingDetailV2ViewModel?
    @State private var showsMovementEditor = false
    @State private var showsEditor = false
    @State private var movementToDelete: String?
    @State private var movementToEdit: SavingMovementV2Presentation?
    @State private var showsDeleteConfirmation = false
    let accountID: UUID

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let presentation = viewModel?.presentation {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(presentation.name).font(.largeTitle.bold()).foregroundStyle(AppPalette.background)
                        if let details = presentation.details, !details.isEmpty {
                            Text(details).font(.subheadline).foregroundStyle(AppPalette.mutedText)
                        }
                        Text(MoneyV2Value(minorUnits: presentation.balanceMinorUnits, currencyCode: presentation.currencyCode, minorUnitScale: 2).decimalValue.formatted(.currency(code: presentation.currencyCode)))
                            .font(.title.bold()).foregroundStyle(AppPalette.positive)
                    }
                    HStack(spacing: 12) {
                        metric(title: AppStrings.text(.month), value: presentation.monthVariationMinorUnits, currencyCode: presentation.currencyCode)
                        if let target = presentation.targetAmountMinorUnits {
                            metric(title: SavingsStrings.text(.targetAmount), value: target, currencyCode: presentation.currencyCode)
                        }
                    }
                    VStack(alignment: .leading, spacing: 10) {
                        Text(SavingsStrings.text(.movements)).font(.headline.bold()).foregroundStyle(AppPalette.background)
                        ForEach(presentation.movements.sorted { $0.occurredAt > $1.occurredAt }) { movement in
                            HStack(spacing: 10) {
                                Image(systemName: movement.amountMinorUnits >= 0 ? "arrow.down.circle.fill" : "arrow.up.circle.fill")
                                    .foregroundStyle(movement.amountMinorUnits >= 0 ? AppPalette.positive : AppPalette.primary)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(movement.kind).font(.subheadline.weight(.semibold))
                                    Text(movement.note ?? movement.occurredAt.formatted(date: .abbreviated, time: .omitted)).font(.caption).foregroundStyle(AppPalette.mutedText)
                                }
                                Spacer()
                                Text(MoneyV2Value(minorUnits: movement.amountMinorUnits, currencyCode: movement.currencyCode, minorUnitScale: 2).decimalValue.formatted(.currency(code: movement.currencyCode))).font(.subheadline.bold())
                            }
                            .padding(12).background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 14))
                            .contextMenu {
                                Button("Editar movimento", systemImage: "pencil") {
                                    movementToEdit = movement
                                }
                                Button(AppStrings.text(.delete), systemImage: "trash", role: .destructive) {
                                    movementToDelete = movement.id
                                }
                            }
                        }
                    }
                } else if viewModel?.isLoading != true {
                    ContentUnavailableView(SavingsStrings.text(.emptyTitle), systemImage: "leaf.circle")
                }
                Button { showsMovementEditor = true } label: {
                    Label(SavingsStrings.text(.movements), systemImage: "plus.circle.fill")
                        .font(.headline.weight(.semibold)).foregroundStyle(AppPalette.surface)
                        .frame(maxWidth: .infinity, minHeight: 52).background(AppPalette.background, in: RoundedRectangle(cornerRadius: 16))
                }
                .buttonStyle(.plain)
            }
            .padding()
        }
        .background(AppPalette.appBackground)
        .navigationTitle(viewModel?.presentation?.name ?? SavingsStrings.text(.saved))
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button(AppStrings.text(.editPrefix), systemImage: "pencil") { showsEditor = true }
                Button(AppStrings.text(.delete), systemImage: "trash", role: .destructive) { showsDeleteConfirmation = true }
            }
        }
        .task {
            let loaded = SavingDetailV2ViewModel(context: modelContext, accountID: accountID)
            loaded.reload()
            viewModel = loaded
        }
        .sheet(isPresented: $showsMovementEditor) {
            SavingMovementV2Editor(accountID: accountID, currencyCode: viewModel?.presentation?.currencyCode ?? "EUR") { viewModel?.reload() }
        }
        .sheet(isPresented: $showsEditor) {
            SavingEditorV2View(accountID: accountID)
        }
        .sheet(item: $movementToEdit) { movement in
            SavingMovementV2Editor(accountID: accountID, currencyCode: movement.currencyCode, onSaved: { viewModel?.reload() }, movement: movement)
        }
        .confirmationDialog(AppStrings.text(.delete), isPresented: deleteDialogBinding) {
            Button(AppStrings.text(.delete), role: .destructive) { deleteMovement() }
            Button(AppStrings.text(.cancel), role: .cancel) { movementToDelete = nil }
        }
        .confirmationDialog("Eliminar poupança? O saldo tem de ser zero.", isPresented: $showsDeleteConfirmation) {
            Button(AppStrings.text(.delete), role: .destructive) { deleteAccount() }
            Button(AppStrings.text(.cancel), role: .cancel) {}
        }
    }

    private func metric(title: String, value: Int64, currencyCode: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption).foregroundStyle(AppPalette.mutedText)
            Text(MoneyV2Value(minorUnits: value, currencyCode: currencyCode, minorUnitScale: 2).decimalValue.formatted(.currency(code: currencyCode)))
                .font(.headline.bold()).foregroundStyle(AppPalette.background)
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(12)
        .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 14))
    }

    private func deleteMovement() {
        guard let effectID = movementToDelete else { return }
        do {
            try AssetMovementServiceV2(context: modelContext).deleteSavingMovement(effectID: effectID, operationID: "saving-ui-delete::\(UUID().uuidString)")
            viewModel?.reload()
        } catch { SaveResultNoticeCenter.shared.show(.saved(error.localizedDescription)) }
        movementToDelete = nil
    }

    private func deleteAccount() {
        do {
            try AssetAccountServiceV2(context: modelContext).deleteSavingAccount(id: accountID, operationID: "saving-ui-delete::\(UUID().uuidString)")
            dismiss()
        } catch { SaveResultNoticeCenter.shared.show(.saved(error.localizedDescription)) }
    }

    private var deleteDialogBinding: Binding<Bool> {
        Binding(get: { movementToDelete != nil }, set: { if !$0 { movementToDelete = nil } })
    }
}

private struct SavingMovementV2Editor: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    let accountID: UUID
    let currencyCode: String
    let onSaved: () -> Void
    let movementID: String?
    @State private var amount = 0.0
    @State private var kind = "deposit"
    @State private var note = ""
    @State private var date = Date()

    init(accountID: UUID, currencyCode: String, onSaved: @escaping () -> Void, movement: SavingMovementV2Presentation? = nil) {
        self.accountID = accountID
        self.currencyCode = currencyCode
        self.onSaved = onSaved
        self.movementID = movement?.id
        _amount = State(initialValue: movement.map { abs(Double($0.amountMinorUnits)) / 100 } ?? 0)
        _kind = State(initialValue: movement?.amountMinorUnits ?? 0 < 0 ? "withdrawal" : "deposit")
        _note = State(initialValue: movement?.note ?? "")
        _date = State(initialValue: movement?.occurredAt ?? .now)
    }

    var body: some View {
        NavigationStack {
            Form {
                Picker("Tipo", selection: $kind) {
                    Text("Depósito").tag("deposit")
                    Text("Levantamento").tag("withdrawal")
                }
                MoneyAmountPicker(title: AppStrings.text(.value), amount: $amount, maximumAmount: 1_000_000, onConfirm: save)
                TextField(AppStrings.text(.note), text: $note)
                DatePicker("Data", selection: $date, displayedComponents: .date)
            }
            .navigationTitle(movementID == nil ? SavingsStrings.text(.addMovement) : "Editar movimento")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(AppStrings.text(.cancel)) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button(AppStrings.text(.save)) { save() } }
            }
        }
    }

    private func save() {
        guard amount > 0 else { return }
        let value = MoneyV2Value(legacyDouble: amount, currencyCode: currencyCode, minorUnitScale: 2)
        do {
            let operationID = "saving-v2-ui::\(UUID().uuidString)"
            let signedAmount = kind == "withdrawal" ? -value.minorUnits : value.minorUnits
            let service = AssetMovementServiceV2(context: modelContext)
            if let movementID {
                try service.updateSavingMovement(effectID: movementID, amountMinorUnits: signedAmount, kind: kind, operationID: operationID, note: note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : note, occurredAt: date)
            } else {
                try service.recordSavingMovement(accountID: accountID, amountMinorUnits: signedAmount, kind: kind, operationID: operationID, effectID: "\(operationID)::effect", note: note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : note, occurredAt: date)
            }
            onSaved()
            dismiss()
        } catch { SaveResultNoticeCenter.shared.show(.saved(error.localizedDescription)) }
    }
}
