import SwiftUI
import SwiftData

#if DEBUG
struct V2DevelopmentRootView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var viewModel: CurrentAccountV2ViewModel?
    @State private var selectedPeriodKey = V2DevelopmentRootView.currentPeriodKey

    var body: some View {
        NavigationStack {
            Group {
                if let snapshot = viewModel?.snapshot {
                    currentAccount(snapshot)
                } else if viewModel?.isLoading == true {
                    ProgressView("A carregar a conta corrente V2…")
                } else {
                    ContentUnavailableView(
                        "Sem dados V2",
                        systemImage: "externaldrive",
                        description: Text("Crie dados no store V2 isolado ou importe um backup V2.")
                    )
                }
            }
            .navigationTitle("SpendWise V2")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Atualizar") {
                        reload()
                    }
                }
            }
        }
        .task {
            reload()
        }
    }

    private func currentAccount(_ snapshot: CurrentAccountV2Snapshot) -> some View {
        List {
            Section("Período \(snapshot.periodKey)") {
                if let summary = snapshot.summary {
                    LabeledContent("Saldo projetado", value: summary.projectedClosingBalanceMinorUnits.formatted())
                    LabeledContent("Saldo real", value: summary.actualClosingBalanceMinorUnits?.formatted() ?? "—")
                    LabeledContent("Por pagar", value: summary.unpaidExpensesMinorUnits.formatted())
                }
            }

            Section("Contas") {
                ForEach(snapshot.accountBalances) { account in
                    LabeledContent(account.name, value: account.currentBalanceMinorUnits.formatted())
                }
            }

            Section("Movimentos (\(snapshot.transactions.count))") {
                ForEach(snapshot.transactions) { transaction in
                    VStack(alignment: .leading) {
                        Text(transaction.descriptionText)
                        Text(transaction.scheduledAmountMinorUnits.formatted())
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    private func reload() {
        let viewModel = CurrentAccountV2ViewModel(context: modelContext)
        viewModel.reload(periodKey: selectedPeriodKey)
        self.viewModel = viewModel
    }

    private static var currentPeriodKey: Int {
        let components = Calendar.current.dateComponents([.year, .month], from: .now)
        return (components.year ?? 0) * 100 + (components.month ?? 0)
    }
}
#endif
