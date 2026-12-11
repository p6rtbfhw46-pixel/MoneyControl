import Observation
import SwiftData
import SwiftUI

@MainActor
@Observable
final class RecurringTransactionsV2ViewModel {
    private let repository: RecurringTransactionV2Repository
    private let context: ModelContext
    private(set) var rows: [RecurringTransactionV2] = []
    private(set) var errorMessage: String?

    init(context: ModelContext) {
        self.context = context
        self.repository = RecurringTransactionV2Repository(context: context)
    }

    func reload(includeInactive: Bool = false) {
        do {
            rows = try repository.transactions(status: includeInactive ? nil : "active")
            errorMessage = nil
        } catch {
            rows = []
            errorMessage = error.localizedDescription
        }
    }

    func deactivate(_ id: UUID) {
        do {
            try RecurringTransactionServiceV2(context: context).deactivate(id: id)
            reload()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

struct RecurringTransactionsV2View: View {
    @Environment(\.modelContext) private var modelContext
    @State private var viewModel: RecurringTransactionsV2ViewModel?
    @State private var includesInactive = false
    @State private var editorRequest: V2TransactionEditorRequest?
    @State private var recurringToDeactivate: UUID?

    var body: some View {
        List {
            if let errorMessage = viewModel?.errorMessage {
                Text(errorMessage).foregroundStyle(.red)
            }

            ForEach(viewModel?.rows ?? [], id: \.id) { row in
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(row.descriptionText).font(.headline)
                        Spacer()
                        Text(MoneyV2Value(
                            minorUnits: row.amountMinorUnits,
                            currencyCode: row.currencyCode,
                            minorUnitScale: row.minorUnitScale
                        ).decimalValue.formatted(.currency(code: row.currencyCode)))
                        .font(.subheadline.weight(.semibold))
                    }
                    Text(scheduleText(for: row))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .contentShape(Rectangle())
                .contextMenu {
                    Button("Editar", systemImage: "pencil") {
                        editorRequest = request(for: row)
                    }
                    if row.status == "active" {
                        Button("Desativar", systemImage: "pause.circle", role: .destructive) {
                            recurringToDeactivate = row.id
                        }
                    }
                }
            }

            if (viewModel?.rows ?? []).isEmpty {
                ContentUnavailableView("Sem recorrências", systemImage: "arrow.triangle.2.circlepath")
            }
        }
        .navigationTitle("Recorrências")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Adicionar", systemImage: "plus") {
                    editorRequest = newRequest()
                }
            }
            ToolbarItem(placement: .secondaryAction) {
                Toggle("Mostrar desativadas", isOn: $includesInactive)
            }
        }
        .task {
            let loaded = RecurringTransactionsV2ViewModel(context: modelContext)
            loaded.reload()
            viewModel = loaded
        }
        .onChange(of: includesInactive) { _, value in
            viewModel?.reload(includeInactive: value)
        }
        .sheet(item: $editorRequest) { request in
            TransactionEditorV2(request: request) { _ in
                viewModel?.reload(includeInactive: includesInactive)
            }
        }
        .confirmationDialog("Desativar recorrência?", isPresented: deactivateBinding) {
            Button(AppStrings.text(.delete), role: .destructive) {
                if let recurringToDeactivate {
                    viewModel?.deactivate(recurringToDeactivate)
                }
                self.recurringToDeactivate = nil
            }
            Button(AppStrings.text(.cancel), role: .cancel) {
                recurringToDeactivate = nil
            }
        }
    }

    private var deactivateBinding: Binding<Bool> {
        Binding(
            get: { recurringToDeactivate != nil },
            set: { if !$0 { recurringToDeactivate = nil } }
        )
    }

    private func newRequest() -> V2TransactionEditorRequest {
        V2TransactionEditorRequest(
            mode: .monthlyExpense,
            periodKey: V2PeriodKey(date: .now, calendar: .current).rawValue,
            title: "",
            amountMinorUnits: 0,
            currencyCode: AppPreferences.selectedCurrencyCode,
            minorUnitScale: 2,
            kind: TransactionKind.expense.rawValue,
            scheduledDate: .now,
            frequency: "monthly",
            occurrenceDay: Calendar.current.component(.day, from: .now)
        )
    }

    private func request(for row: RecurringTransactionV2) -> V2TransactionEditorRequest {
        V2TransactionEditorRequest(
            recurringTransactionID: row.id,
            mode: row.kind == TransactionKind.income.rawValue ? .salary : .monthlyExpense,
            periodKey: V2PeriodKey(date: row.startsAt, calendar: .current).rawValue,
            title: row.descriptionText,
            amountMinorUnits: row.amountMinorUnits,
            budgetPeriodKey: row.budgetPeriodRule == "nextMonth" ? V2PeriodKey(date: row.startsAt, calendar: .current).addingMonths(1).rawValue : nil,
            currencyCode: row.currencyCode,
            minorUnitScale: row.minorUnitScale,
            kind: row.kind,
            category: row.category,
            expenseName: row.expenseName,
            incomeDescription: row.incomeDescription,
            linkedCreditID: row.linkedCreditID,
            linkedSavingID: row.linkedSavingID,
            autoMarkPaidOnDay: row.autoMarkPaidOnDay,
            customIconBrandName: row.customIconBrandName,
            customIconBrandDomain: row.customIconBrandDomain,
            customIconURL: row.customIconURL,
            scheduledDate: row.startsAt,
            accountID: row.accountID,
            frequency: row.frequency,
            occurrenceDay: row.occurrenceDay,
            occurrenceWeekday: row.occurrenceWeekday,
            endsAt: row.endsAt
        )
    }

    private func scheduleText(for row: RecurringTransactionV2) -> String {
        var value = row.frequency
        if let day = row.occurrenceDay {
            value += " · dia \(day)"
        } else if let weekday = row.occurrenceWeekday {
            value += " · semana \(weekday)"
        }
        if row.status != "active" {
            value += " · \(row.status)"
        }
        return value
    }
}

/// A lista V2 com o enquadramento visual do ecrã de orçamento original.
struct RecurringTransactionsV2OriginalList: View {
    let rows: [RecurringTransactionV2]
    let emptyTitle: String
    let onEdit: (RecurringTransactionV2) -> Void
    let onDeactivate: (RecurringTransactionV2) -> Void

    @State private var expandedID: UUID?

    private var orderedRows: [RecurringTransactionV2] {
        rows.sorted {
            if $0.occurrenceDay != $1.occurrenceDay {
                return ($0.occurrenceDay ?? 99) < ($1.occurrenceDay ?? 99)
            }
            return $0.descriptionText.localizedCaseInsensitiveCompare($1.descriptionText) == .orderedAscending
        }
    }

    var body: some View {
        if orderedRows.isEmpty {
            ContentUnavailableView(emptyTitle, systemImage: "list.bullet.rectangle")
                .foregroundStyle(AppPalette.background)
                .frame(maxWidth: .infinity, minHeight: 180)
        } else {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 10) {
                    ForEach(orderedRows, id: \.id) { row in
                        recurringRow(row)
                    }
                }
                .padding(.vertical, 4)
            }
        }
    }

    private func recurringRow(_ row: RecurringTransactionV2) -> some View {
        let isExpanded = expandedID == row.id

        return VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(.snappy) {
                    expandedID = isExpanded ? nil : row.id
                }
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: row.kind == TransactionKind.income.rawValue ? "banknote.fill" : "arrow.triangle.2.circlepath")
                        .font(.title3)
                        .foregroundStyle(row.kind == TransactionKind.income.rawValue ? AppPalette.positive : AppPalette.primary)
                        .frame(width: 38, height: 38)
                        .background(AppPalette.primary.opacity(0.12), in: Circle())

                    VStack(alignment: .leading, spacing: 4) {
                        Text(row.descriptionText)
                            .font(.subheadline.bold())
                            .foregroundStyle(AppPalette.background)
                            .lineLimit(1)
                        Text(scheduleText(for: row))
                            .font(.caption)
                            .foregroundStyle(AppPalette.mutedText)
                    }

                    Spacer(minLength: 8)

                    Text(MoneyV2Value(
                        minorUnits: row.amountMinorUnits,
                        currencyCode: row.currencyCode,
                        minorUnitScale: row.minorUnitScale
                    ).decimalValue.formatted(.currency(code: row.currencyCode)))
                    .font(.subheadline.bold())
                    .foregroundStyle(AppPalette.background)

                    Image(systemName: "chevron.down")
                        .font(.caption.bold())
                        .rotationEffect(.degrees(isExpanded ? 180 : 0))
                        .foregroundStyle(AppPalette.mutedText)
                }
                .padding(12)
            }
            .buttonStyle(.plain)

            if isExpanded {
                HStack(spacing: 10) {
                    Button {
                        onEdit(row)
                    } label: {
                        Label(AppStrings.text(.editPrefix), systemImage: "pencil")
                            .frame(maxWidth: .infinity, minHeight: 38)
                            .background(AppPalette.paleOrange, in: RoundedRectangle(cornerRadius: 8))
                    }
                    .buttonStyle(.plain)

                    if row.status == "active" {
                        Button {
                            onDeactivate(row)
                            expandedID = nil
                        } label: {
                            Label("Desativar", systemImage: "pause.circle")
                                .frame(maxWidth: .infinity, minHeight: 38)
                                .background(AppPalette.separator, in: RoundedRectangle(cornerRadius: 8))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .font(.caption.bold())
                .foregroundStyle(AppPalette.background)
                .padding(.horizontal, 12)
                .padding(.bottom, 12)
            }
        }
        .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 14))
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .shadow(color: AppPalette.background.opacity(0.04), radius: 3, y: 1)
    }

    private func scheduleText(for row: RecurringTransactionV2) -> String {
        var text = row.frequency
        if let day = row.occurrenceDay {
            text += " · dia \(day)"
        } else if let weekday = row.occurrenceWeekday {
            text += " · semana \(weekday)"
        }
        return text
    }
}
