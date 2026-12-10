import SwiftUI

struct CurrentAccountV2CalendarDayRequest: Identifiable {
    let id = UUID()
    let day: Int
}

struct CurrentAccountV2CalendarDayView: View {
    @Environment(\.dismiss) private var dismiss

    let day: Int
    let month: Date
    let rows: [CurrentAccountV2DisplayRow]
    let onSelect: (UUID) -> Void
    let onPay: (UUID) -> Void

    var body: some View {
        NavigationStack {
            List {
                if rows.isEmpty {
                    ContentUnavailableView(
                        "Sem movimentos",
                        systemImage: "calendar",
                        description: Text("Não existem ocorrências neste dia.")
                    )
                } else {
                    ForEach(rows) { row in
                        Button {
                            dismiss()
                            onSelect(row.id)
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: row.isIncome ? "arrow.down.circle.fill" : "arrow.up.circle.fill")
                                    .foregroundStyle(row.isIncome ? .green : .red)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(row.title)
                                        .foregroundStyle(.primary)
                                    Text(statusTitle(for: row))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Text(NSDecimalNumber(decimal: abs(row.amount)).stringValue)
                                    .foregroundStyle(row.isIncome ? .green : .primary)
                            }
                        }
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            if row.isPending {
                                Button {
                                    dismiss()
                                    onPay(row.id)
                                } label: {
                                    Label("Pagar", systemImage: "checkmark.circle")
                                }
                                .tint(AppPalette.primary)
                            }
                        }
                    }
                }
            }
            .navigationTitle(title)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Fechar") {
                        dismiss()
                    }
                }
            }
        }
    }

    private var title: String {
        let formatter = DateFormatter()
        formatter.dateStyle = .long
        formatter.timeStyle = .none
        let date = Calendar.current.date(byAdding: .day, value: day - 1, to: month.monthStart) ?? month
        return formatter.string(from: date)
    }

    private func statusTitle(for row: CurrentAccountV2DisplayRow) -> String {
        if row.isCancelled { return "Cancelado" }
        if row.isExcluded { return "Excluído" }
        if row.isPaidOrReceived { return row.isIncome ? "Recebido" : "Pago" }
        return "Pendente"
    }
}
