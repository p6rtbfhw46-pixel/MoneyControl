import SwiftUI

/// A conta corrente V2 usa o mesmo enquadramento de cabeçalho da interface
/// original, mas recebe somente DTOs do read model V2.
struct CurrentAccountV2ListView: View {
    let presentation: CurrentAccountV2DisplayState
    let usesSidebarNavigation: Bool
    let onEdit: (UUID) -> Void
    let onPay: (UUID) -> Void
    let onDelete: (UUID) -> Void
    let onExclude: (UUID) -> Void
    let paymentFilter: CurrentAccountPaymentFilter
    let incomeFilter: CurrentAccountIncomeFilter
    let filteredCategories: Set<ExpenseCategory>
    let freeTextFilter: String
    let sortOrder: CurrentAccountSortOrder

    private var visibleRows: [CurrentAccountV2DisplayRow] {
        presentation.rows
            .filter { row in
                if row.isIncome {
                    switch incomeFilter {
                    case .all: break
                    case .received where !row.isPaidOrReceived: return false
                    case .pending where row.isPaidOrReceived: return false
                    default: break
                    }
                } else {
                    switch paymentFilter {
                    case .all: break
                    case .paid where !row.isPaidOrReceived: return false
                    case .unpaid where row.isPaidOrReceived: return false
                    default: break
                    }
                }

                if !filteredCategories.isEmpty {
                    guard let category = row.category,
                          filteredCategories.contains(where: { $0.rawValue == category }) else {
                        return false
                    }
                }

                let query = freeTextFilter.trimmingCharacters(in: .whitespacesAndNewlines)
                return query.isEmpty || row.title.localizedCaseInsensitiveContains(query)
            }
            .sorted { first, second in
                switch sortOrder {
                case .dateNewestFirst:
                    return first.date > second.date
                case .dateOldestFirst:
                    return first.date < second.date
                case .amountHighestFirst:
                    return abs(NSDecimalNumber(decimal: first.amount).doubleValue) > abs(NSDecimalNumber(decimal: second.amount).doubleValue)
                case .amountLowestFirst:
                    return abs(NSDecimalNumber(decimal: first.amount).doubleValue) < abs(NSDecimalNumber(decimal: second.amount).doubleValue)
                case .nameAscending:
                    return first.title.localizedCaseInsensitiveCompare(second.title) == .orderedAscending
                case .paymentStatusNewestFirst, .currentPaymentStatusOrder:
                    if first.isPending != second.isPending { return first.isPending }
                    return first.date > second.date
                }
            }
    }

    var body: some View {
        List {
            ForEach(visibleRows) { row in
                rowView(row)
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        if row.isPending {
                            Button {
                                onPay(row.id)
                            } label: {
                                Label("Pagar", systemImage: "checkmark.circle")
                            }
                            .tint(AppPalette.primary)
                        }

                        Button(role: .destructive) {
                            onDelete(row.id)
                        } label: {
                            Label(AppStrings.text(.delete), systemImage: "trash")
                        }
                    }
                    .swipeActions(edge: .leading, allowsFullSwipe: false) {
                        Button {
                            onEdit(row.id)
                        } label: {
                            Label("Editar", systemImage: "pencil")
                        }
                        .tint(.blue)

                        if !row.isPaidOrReceived && !row.isCancelled {
                            Button {
                                onExclude(row.id)
                            } label: {
                                Label("Excluir ocorrência", systemImage: "calendar.badge.minus")
                            }
                            .tint(.orange)
                        }
                    }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(AppPalette.appBackground)
        .overlay {
            if visibleRows.isEmpty {
                ContentUnavailableView(
                    AppStrings.text(.noTransactions),
                    systemImage: "tray",
                    description: Text("Não existem movimentos neste período.")
                )
            }
        }
    }

    private func rowView(_ row: CurrentAccountV2DisplayRow) -> some View {
        HStack(spacing: 12) {
            Image(systemName: row.isIncome ? "arrow.down.circle.fill" : "arrow.up.circle.fill")
                .foregroundStyle(row.isIncome ? .green : .red)
                .font(.title3)

            VStack(alignment: .leading, spacing: 3) {
                Text(row.title)
                    .font(.body)
                    .lineLimit(1)
                HStack(spacing: 6) {
                    Text(row.date.formatted(date: .abbreviated, time: .omitted))
                    if let category = row.category, !category.isEmpty {
                        Text("·")
                        Text(category)
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 3) {
                Text(Self.amount(row.displayAmount))
                    .font(.body.weight(.semibold))
                    .foregroundStyle(row.isIncome ? .green : .primary)
                Text(statusTitle(for: row))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 5)
        .opacity(row.isExcluded || row.isCancelled ? 0.55 : 1)
        .contentShape(Rectangle())
        .onTapGesture {
            onEdit(row.id)
        }
    }

    private func statusTitle(for row: CurrentAccountV2DisplayRow) -> String {
        if row.isCancelled { return "Cancelado" }
        if row.isExcluded { return "Excluído" }
        if row.isPaidOrReceived { return row.isIncome ? "Recebido" : "Pago" }
        return "Pendente"
    }

    private static func amount(_ value: Decimal) -> String {
        NSDecimalNumber(decimal: value).stringValue
    }
}
