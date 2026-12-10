import SwiftUI

struct CurrentAccountV2CalendarDetailView: View {
    @Environment(\.dismiss) private var dismiss

    let row: CurrentAccountV2DisplayRow
    let onEdit: () -> Void
    let onPay: () -> Void

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Label(row.title, systemImage: row.isIncome ? "arrow.down.circle.fill" : "arrow.up.circle.fill")
                        .font(.headline)
                    LabeledContent("Data", value: row.date.formatted(date: .long, time: .omitted))
                    LabeledContent("Valor", value: NSDecimalNumber(decimal: abs(row.amount)).stringValue)
                    LabeledContent("Estado", value: statusTitle)
                    if let category = row.category, !category.isEmpty {
                        LabeledContent("Categoria", value: category)
                    }
                }

                if row.isPending {
                    Section {
                        Button {
                            dismiss()
                            onPay()
                        } label: {
                            Label("Pagar / receber", systemImage: "checkmark.circle")
                        }
                    }
                }

                Section {
                    Button {
                        dismiss()
                        onEdit()
                    } label: {
                        Label("Editar movimento", systemImage: "pencil")
                    }
                }
            }
            .navigationTitle("Movimento")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Fechar") {
                        dismiss()
                    }
                }
            }
        }
    }

    private var statusTitle: String {
        if row.isCancelled { return "Cancelado" }
        if row.isExcluded { return "Excluído" }
        if row.isPaidOrReceived { return row.isIncome ? "Recebido" : "Pago" }
        return "Pendente"
    }
}
