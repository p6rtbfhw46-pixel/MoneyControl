import SwiftData
import SwiftUI

private struct IdentifiableUUID: Identifiable {
    let value: UUID
    var id: UUID { value }

    init(_ value: UUID) {
        self.value = value
    }
}

struct CreditManagementV2OnlyView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var viewModel: CreditAccountsV2ViewModel?
    @State private var showsEditor = false
    @State private var editingID: IdentifiableUUID?

    var body: some View {
        List {
            ForEach(viewModel?.rows ?? []) { row in
                NavigationLink {
                    CreditAccountV2DetailView(accountID: row.id)
                } label: {
                    CreditV2SummaryCard(row: row)
                }

                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
                .contextMenu {
                    Button("Editar", systemImage: "pencil") {
                        editingID = IdentifiableUUID(row.id)
                    }
                }
            }
            if (viewModel?.rows ?? []).isEmpty {
                ContentUnavailableView("Sem créditos", systemImage: "creditcard")
            }
        }
        .listStyle(.plain)
        .navigationTitle(CreditStrings.text(.settingsTitle))
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Adicionar", systemImage: "plus") {
                    showsEditor = true
                }
            }
        }
        .task {
            let loaded = CreditAccountsV2ViewModel(context: modelContext)
            loaded.reload()
            viewModel = loaded
        }
        .sheet(isPresented: $showsEditor) {
            CreditEditorV2View()
        }
        .sheet(item: $editingID) { id in
            CreditEditorV2View(accountID: id.value)
        }
    }
}

struct SavingsManagementV2OnlyView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var viewModel: SavingAccountsV2ViewModel?
    @State private var showsEditor = false
    @State private var editingID: IdentifiableUUID?

    var body: some View {
        List {
            ForEach(viewModel?.rows ?? []) { row in
                NavigationLink {
                    SavingAccountV2DetailView(accountID: row.id)
                } label: {
                    SavingV2SummaryCard(row: row)
                }
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
                .contextMenu {
                    Button("Editar", systemImage: "pencil") {
                        editingID = IdentifiableUUID(row.id)
                    }
                }
            }
            if (viewModel?.rows ?? []).isEmpty {
                ContentUnavailableView("Sem poupanças", systemImage: "leaf")
            }
        }
        .listStyle(.plain)
        .navigationTitle(SavingsStrings.text(.settingsTitle))
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Adicionar", systemImage: "plus") {
                    showsEditor = true
                }
            }
        }
        .task {
            let loaded = SavingAccountsV2ViewModel(context: modelContext)
            loaded.reload()
            viewModel = loaded
        }
        .sheet(isPresented: $showsEditor) {
            SavingEditorV2View()
        }
        .sheet(item: $editingID) { id in
            SavingEditorV2View(accountID: id.value)
        }
    }
}
