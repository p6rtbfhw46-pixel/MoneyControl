import Observation
import SwiftData
import SwiftUI

struct PlanningV2SummaryCard: View {
    let row: ManagementV2PlanningRow
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: row.status == "closed" ? "checkmark.circle.fill" : "calendar.badge.clock")
                .font(.title2).foregroundStyle(row.status == "closed" ? AppPalette.positive : AppPalette.primary)
                .frame(width: 46, height: 46).background(AppPalette.mintSurface, in: Circle())
            VStack(alignment: .leading, spacing: 4) {
                Text(row.name).font(.headline.bold()).foregroundStyle(AppPalette.background)
                Text(row.status).font(.caption.weight(.semibold)).foregroundStyle(AppPalette.mutedText)
            }
            Spacer()
            Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(AppPalette.mutedText)
        }
        .padding(16).background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 22))
        .shadow(color: AppPalette.background.opacity(0.08), radius: 12, y: 6)
    }
}

struct PlanningV2DetailView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    let planningID: UUID
    @State private var viewModel: PlanningV2DetailViewModel?
    @State private var showsItemEditor = false
    @State private var showsMovementEditor = false
    @State private var itemToDelete: UUID?
    @State private var movementToDelete: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let viewModel {
                    Text(viewModel.planning?.name ?? "Planeamento").font(.largeTitle.bold()).foregroundStyle(AppPalette.background)
                    Text(viewModel.planning?.status ?? "").font(.subheadline.weight(.semibold)).foregroundStyle(AppPalette.mutedText)
                    if !viewModel.items.isEmpty {
                        Text("Itens").font(.headline.bold()).foregroundStyle(AppPalette.background)
                        ForEach(viewModel.items, id: \.id) { item in
                            HStack { Text(item.title).font(.subheadline.weight(.semibold)); Spacer(); Text(MoneyV2Value(minorUnits: item.targetAmountMinorUnits, currencyCode: item.currencyCode, minorUnitScale: 2).decimalValue.formatted(.currency(code: item.currencyCode))).font(.subheadline.bold()) }
                            .padding(12).background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 14))
                            .contextMenu {
                                Button("Eliminar item", systemImage: "trash", role: .destructive) { itemToDelete = item.id }
                            }
                        }
                    }
                    Button { showsItemEditor = true } label: {
                        Label("Adicionar item", systemImage: "plus.circle.fill")
                            .font(.headline.weight(.semibold)).foregroundStyle(AppPalette.surface)
                            .frame(maxWidth: .infinity, minHeight: 48)
                            .background(AppPalette.background, in: RoundedRectangle(cornerRadius: 16))
                    }.buttonStyle(.plain)
                    if !viewModel.movements.isEmpty {
                        Text("Movimentos").font(.headline.bold()).foregroundStyle(AppPalette.background)
                        ForEach(viewModel.movements, id: \.effectID) { movement in
                            HStack { Text(movement.kind).font(.subheadline.weight(.semibold)); Spacer(); Text(MoneyV2Value(minorUnits: movement.amountMinorUnits, currencyCode: movement.currencyCode, minorUnitScale: 2).decimalValue.formatted(.currency(code: movement.currencyCode))).font(.subheadline.bold()) }
                            .padding(12).background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 14))
                            .contextMenu {
                                Button("Eliminar movimento", systemImage: "trash", role: .destructive) { movementToDelete = movement.effectID }
                            }
                        }
                    }
                    Button { showsMovementEditor = true } label: {
                        Label("Adicionar movimento", systemImage: "plus.circle.fill")
                            .font(.headline.weight(.semibold)).foregroundStyle(AppPalette.surface)
                            .frame(maxWidth: .infinity, minHeight: 48)
                            .background(AppPalette.background, in: RoundedRectangle(cornerRadius: 16))
                    }.buttonStyle(.plain)
                } else { ProgressView() }
            }.padding()
        }
        .background(AppPalette.appBackground)
        .navigationTitle("Planeamento")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Fechar planeamento", systemImage: "checkmark.circle") { closePlanning() }
            }
        }
        .task {
            let loaded = PlanningV2DetailViewModel(context: modelContext, planningID: planningID)
            loaded.reload()
            viewModel = loaded
        }
        .sheet(isPresented: $showsItemEditor) {
            PlanningItemV2Editor(planningID: planningID, currencyCode: "EUR") { viewModel?.reload() }
        }
        .sheet(isPresented: $showsMovementEditor) {
            PlanningMovementV2Editor(planningID: planningID, currencyCode: "EUR") { viewModel?.reload() }
        }
        .confirmationDialog("Eliminar item?", isPresented: itemDeleteBinding) {
            Button(AppStrings.text(.delete), role: .destructive) { deleteItem() }
            Button(AppStrings.text(.cancel), role: .cancel) {}
        }
        .confirmationDialog("Eliminar movimento?", isPresented: movementDeleteBinding) {
            Button(AppStrings.text(.delete), role: .destructive) { deleteMovement() }
            Button(AppStrings.text(.cancel), role: .cancel) {}
        }
    }

    private func closePlanning() {
        do {
            try PlanningServiceV2(context: modelContext).closePlanning(id: planningID)
            dismiss()
        } catch { SaveResultNoticeCenter.shared.show(.saved(error.localizedDescription)) }
    }

    private var itemDeleteBinding: Binding<Bool> {
        Binding(get: { itemToDelete != nil }, set: { if !$0 { itemToDelete = nil } })
    }

    private var movementDeleteBinding: Binding<Bool> {
        Binding(get: { movementToDelete != nil }, set: { if !$0 { movementToDelete = nil } })
    }

    private func deleteItem() {
        guard let itemToDelete else { return }
        do {
            try PlanningServiceV2(context: modelContext).deleteItem(id: itemToDelete, operationID: "planning-item-ui-delete::\(UUID().uuidString)")
            viewModel?.reload()
        } catch { SaveResultNoticeCenter.shared.show(.saved(error.localizedDescription)) }
        self.itemToDelete = nil
    }

    private func deleteMovement() {
        guard let movementToDelete else { return }
        do {
            try PlanningServiceV2(context: modelContext).deleteMovement(effectID: movementToDelete, operationID: "planning-movement-ui-delete::\(UUID().uuidString)")
            viewModel?.reload()
        } catch { SaveResultNoticeCenter.shared.show(.saved(error.localizedDescription)) }
        self.movementToDelete = nil
    }
}

@MainActor
@Observable
final class PlanningV2DetailViewModel {
    private let repository: PlanningV2Repository
    let planningID: UUID
    private(set) var planning: PlanningV2?
    private(set) var items: [PlanningItemV2] = []
    private(set) var movements: [PlanningMovementV2] = []

    init(context: ModelContext, planningID: UUID) { repository = PlanningV2Repository(context: context); self.planningID = planningID }

    func reload() {
        do {
            planning = try repository.plannings().first { $0.id == planningID }
            items = try repository.items(planningID: planningID)
            movements = try repository.movements(planningID: planningID)
        } catch { planning = nil; items = []; movements = [] }
    }
}
