import SwiftData
import SwiftUI

struct PlanningV2OnlyManagementView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var viewModel: PlanningV2ViewModel?
    @State private var showsEditor = false

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 14) {
                ForEach(viewModel?.rows ?? []) { row in
                    NavigationLink {
                        PlanningV2DetailView(planningID: row.id)
                    } label: {
                        PlanningV2SummaryCard(row: row)
                    }
                    .buttonStyle(.plain)
                }

                if (viewModel?.rows ?? []).isEmpty {
                    ContentUnavailableView("Sem planeamentos", systemImage: "calendar.badge.clock")
                }
            }
            .padding(16)
        }
        .background(AppPalette.appBackground)
        .navigationTitle(AppStrings.text(.planning))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Adicionar", systemImage: "plus") {
                    showsEditor = true
                }
            }
        }
        .task {
            let loaded = PlanningV2ViewModel(context: modelContext)
            loaded.reload()
            viewModel = loaded
        }
        .sheet(isPresented: $showsEditor) {
            PlanningEditorV2View()
        }
        .onChange(of: showsEditor) { _, isPresented in
            if !isPresented { viewModel?.reload() }
        }
    }
}
