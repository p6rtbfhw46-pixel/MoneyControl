import SwiftUI
import SwiftData
import Combine

@MainActor
private final class AuditHistoryV2ViewModel: ObservableObject {
    @Published private(set) var rows: [AuditHistoryV2Row] = []
    @Published private(set) var errorMessage: String?

    private let repository: AuditHistoryV2Repository
    private let calendar = Calendar.current
    private(set) var selectedDate: Date

    init(context: ModelContext, date: Date = Date()) {
        repository = AuditHistoryV2Repository(context: context)
        selectedDate = date
    }

    func setDate(_ date: Date) {
        selectedDate = date
        reload()
    }

    func reload() {
        let start = calendar.startOfDay(for: selectedDate)
        guard let end = calendar.date(byAdding: .day, value: 1, to: start) else { return }
        do {
            rows = try repository.rows(startDate: start, endDateExclusive: end)
            errorMessage = nil
        } catch {
            rows = []
            errorMessage = error.localizedDescription
        }
    }
}

struct AuditHistoryV2View: View {
    @Environment(\.modelContext) private var modelContext
    @State private var viewModel: AuditHistoryV2ViewModel?

    var body: some View {
        Group {
            if let viewModel {
                auditList(viewModel)
            } else {
                ProgressView()
            }
        }
        .navigationTitle("Auditoria")
        .task {
            let loaded = AuditHistoryV2ViewModel(context: modelContext)
            loaded.reload()
            viewModel = loaded
        }
    }

    @ViewBuilder
    private func auditList(_ viewModel: AuditHistoryV2ViewModel) -> some View {
        List {
            Section {
                DatePicker(
                    "Dia",
                    selection: Binding(
                        get: { viewModel.selectedDate },
                        set: { viewModel.setDate($0) }
                    ),
                    displayedComponents: .date
                )
            }

            if let errorMessage = viewModel.errorMessage {
                Section {
                    Text(errorMessage)
                        .foregroundStyle(.red)
                }
            } else if viewModel.rows.isEmpty {
                ContentUnavailableView(
                    "Sem registos",
                    systemImage: "checkmark.shield",
                    description: Text("Não existem operações auditadas neste dia.")
                )
            } else {
                Section("Operações V2") {
                    ForEach(viewModel.rows) { row in
                        VStack(alignment: .leading, spacing: 5) {
                            HStack(alignment: .firstTextBaseline) {
                                Text(row.title.isEmpty ? row.action : row.title)
                                    .font(.headline)
                                Spacer()
                                Text(row.date, format: .dateTime.hour().minute())
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Text(row.action)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            if !row.details.isEmpty {
                                Text(row.details)
                                    .font(.subheadline)
                            }
                            if row.amountMinorUnits != 0 {
                                Text(formattedAmount(row.amountMinorUnits))
                                    .font(.subheadline.monospacedDigit())
                            }
                            if let balance = row.balanceAfterMinorUnits {
                                Text("Saldo após: " + formattedAmount(balance))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding(.vertical, 3)
                    }
                }
            }
        }
        .refreshable {
            viewModel.reload()
        }
    }

    private func formattedAmount(_ minorUnits: Int64) -> String {
        let value = MoneyV2Value(
            minorUnits: minorUnits,
            currencyCode: "EUR",
            minorUnitScale: 2
        ).decimalValue
        return value.formatted(.currency(code: "EUR"))
    }
}
