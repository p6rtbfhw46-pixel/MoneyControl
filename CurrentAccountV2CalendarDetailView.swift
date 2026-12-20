import SwiftUI

struct CurrentAccountV2CalendarDetailView: View {
    let row: CurrentAccountV2DisplayRow
    let periodKey: Int
    let onEdit: (UUID) -> Void
    let onPay: (UUID) -> Void
    let onDelete: (UUID) -> Void

    var body: some View {
        CalendarTransactionCard(row: row, periodKey: periodKey, expanded: .constant(row.id),
                                onEdit: onEdit, onPay: onPay, onDelete: onDelete)
            .padding(14)
            .frame(idealWidth: 420)
            .background(AppPalette.appBackground)
    }
}

struct CalendarTransactionCard: View {
    @Environment(\.dismiss) private var dismiss
    let row: CurrentAccountV2DisplayRow
    let periodKey: Int
    @Binding var expanded: UUID?
    let onEdit: (UUID) -> Void
    let onPay: (UUID) -> Void
    let onDelete: (UUID) -> Void
    @State private var pendingDelete: UUID?

    var body: some View {
        CurrentAccountV2Card(row: row, periodKey: periodKey, expandedRowID: $expanded,
                             pendingDeleteRowID: $pendingDelete,
                             onEdit: { dismiss(); onEdit($0) },
                             onPay: { dismiss(); onPay($0) })
            .alert(AppStrings.text(.deleteConfirmation), isPresented: Binding(
                get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }
            )) {
                Button(AppStrings.text(.cancel), role: .cancel) {}
                Button(AppStrings.text(.delete), role: .destructive) {
                    dismiss()
                    onDelete(row.id)
                }
            } message: {
                Text(row.title)
            }
    }
}
