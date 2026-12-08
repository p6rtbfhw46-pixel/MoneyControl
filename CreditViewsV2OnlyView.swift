import SwiftData
import SwiftUI

struct CreditV2SummaryCard: View {
    let row: ManagementV2AssetRow
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "creditcard.fill").font(.title2).foregroundStyle(AppPalette.background).frame(width: 46, height: 46).background(AppPalette.mintSurface, in: Circle())
                VStack(alignment: .leading, spacing: 4) {
                    Text(row.name).font(.headline.bold()).foregroundStyle(AppPalette.background)
                    Text(row.details ?? CreditStrings.text(.creditCard)).font(.caption.weight(.semibold)).foregroundStyle(AppPalette.mutedText)
                }
                Spacer()
                Text(MoneyV2Value(minorUnits: row.balanceMinorUnits, currencyCode: row.currencyCode, minorUnitScale: 2).decimalValue.formatted(.currency(code: row.currencyCode))).font(.title3.bold()).foregroundStyle(AppPalette.background)
            }
            if let limit = row.limitOrTargetMinorUnits, limit > 0 {
                let balance = Double(row.balanceMinorUnits) / 100
                let target = Double(limit) / 100
                ProgressView(value: min(max(balance / target, 0), 1)).tint(AppPalette.primary)
            }
        }
        .padding(16).background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 22)).shadow(color: AppPalette.background.opacity(0.08), radius: 12, y: 6)
    }
}

struct CreditAccountV2DetailView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @State private var viewModel: CreditDetailV2ViewModel?
    @State private var showsEditor = false
    @State private var showsMovementEditor = false
    @State private var movementToDelete: String?
    @State private var movementToEdit: CreditMovementV2Presentation?
    @State private var showsDeleteConfirmation = false
    let accountID: UUID

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let presentation = viewModel?.presentation {
                    Text(presentation.name).font(.largeTitle.bold()).foregroundStyle(AppPalette.background)
                    Text(MoneyV2Value(minorUnits: presentation.balanceMinorUnits, currencyCode: presentation.currencyCode, minorUnitScale: 2).decimalValue.formatted(.currency(code: presentation.currencyCode))).font(.title.bold()).foregroundStyle(AppPalette.primary)
                    HStack(spacing: 12) {
                        metric(title: AppStrings.text(.month), value: presentation.monthVariationMinorUnits, code: presentation.currencyCode)
                        metric(title: "Pago", value: presentation.monthPaidMinorUnits, code: presentation.currencyCode)
                    }
                    VStack(alignment: .leading, spacing: 10) {
                        Text(CreditStrings.text(.movements)).font(.headline.bold()).foregroundStyle(AppPalette.background)
                        ForEach(presentation.movements.sorted { $0.occurredAt > $1.occurredAt }) { movement in
                            HStack {
                                movementIcon(for: movement)
                                Text(movement.note ?? movement.kind).font(.subheadline.weight(.semibold))
                                Spacer()
                                movementAmountText(for: movement)
                            }
                            .padding(12).background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 14))
                            .contextMenu {
                                Button("Editar movimento", systemImage: "pencil") {
                                    movementToEdit = movement
                                }
                                Button("Eliminar movimento", systemImage: "trash", role: .destructive) {
                                    movementToDelete = movement.id
                                }
                            }
                        }
                        Button { showsMovementEditor = true } label: {
                            Label(CreditStrings.text(.addMovement), systemImage: "plus.circle.fill")
                                .font(.headline.weight(.semibold)).foregroundStyle(AppPalette.surface)
                                .frame(maxWidth: .infinity, minHeight: 48)
                                .background(AppPalette.background, in: RoundedRectangle(cornerRadius: 16))
                        }
                        .buttonStyle(.plain)
                    }
                } else if viewModel?.isLoading != true {
                    ContentUnavailableView(CreditStrings.text(.emptyTitle), systemImage: "creditcard")
                }
            }
            .padding()
        }
        .background(AppPalette.appBackground)
        .navigationTitle(viewModel?.presentation?.name ?? CreditStrings.text(.creditCard))
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button(AppStrings.text(.editPrefix), systemImage: "pencil") { showsEditor = true }
                Button(AppStrings.text(.delete), systemImage: "trash", role: .destructive) { showsDeleteConfirmation = true }
            }
        }
        .task {
            let loaded = CreditDetailV2ViewModel(context: modelContext, accountID: accountID)
            loaded.reload()
            viewModel = loaded
        }
        .sheet(isPresented: $showsEditor) {
            CreditEditorV2View(accountID: accountID)
        }
        .sheet(isPresented: $showsMovementEditor) {
            CreditMovementV2Editor(accountID: accountID, currencyCode: viewModel?.presentation?.currencyCode ?? "EUR") { viewModel?.reload() }
        }
        .sheet(item: $movementToEdit) { movement in
            CreditMovementV2Editor(accountID: accountID, currencyCode: movement.currencyCode, onSaved: { viewModel?.reload() }, movement: movement)
        }
        .confirmationDialog("Eliminar movimento", isPresented: deleteDialogBinding) {
            Button(AppStrings.text(.delete), role: .destructive) { deleteMovement() }
            Button(AppStrings.text(.cancel), role: .cancel) { movementToDelete = nil }
        }
        .confirmationDialog("Eliminar crédito? O saldo tem de ser zero.", isPresented: $showsDeleteConfirmation) {
            Button(AppStrings.text(.delete), role: .destructive) { deleteAccount() }
            Button(AppStrings.text(.cancel), role: .cancel) {}
        }
    }

    private func metric(title: String, value: Int64, code: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption).foregroundStyle(AppPalette.mutedText)
            Text(MoneyV2Value(minorUnits: value, currencyCode: code, minorUnitScale: 2).decimalValue.formatted(.currency(code: code))).font(.headline.bold()).foregroundStyle(AppPalette.background)
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(12).background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 14))
    }

    private func movementIcon(for movement: CreditMovementV2Presentation) -> some View {
        let isIncrease = movement.amountMinorUnits >= 0
        return Image(systemName: isIncrease ? "arrow.up.circle.fill" : "arrow.down.circle.fill")
            .foregroundStyle(isIncrease ? AppPalette.primary : AppPalette.positive)
    }

    private func movementAmountText(for movement: CreditMovementV2Presentation) -> some View {
        let value = MoneyV2Value(minorUnits: movement.amountMinorUnits, currencyCode: movement.currencyCode, minorUnitScale: 2).decimalValue
        let text = value.formatted(.currency(code: movement.currencyCode))
        return Text(text).font(.subheadline.bold())
    }

    private func deleteMovement() {
        guard let effectID = movementToDelete else { return }
        do {
            try AssetMovementServiceV2(context: modelContext).deleteCreditMovement(effectID: effectID, operationID: "credit-ui-delete::\(UUID().uuidString)")
            viewModel?.reload()
        } catch { SaveResultNoticeCenter.shared.show(.saved(error.localizedDescription)) }
        movementToDelete = nil
    }

    private func deleteAccount() {
        do {
            try AssetAccountServiceV2(context: modelContext).deleteCreditAccount(id: accountID, operationID: "credit-ui-delete::\(UUID().uuidString)")
            dismiss()
        } catch { SaveResultNoticeCenter.shared.show(.saved(error.localizedDescription)) }
    }

    private var deleteDialogBinding: Binding<Bool> {
        Binding(get: { movementToDelete != nil }, set: { if !$0 { movementToDelete = nil } })
    }
}
