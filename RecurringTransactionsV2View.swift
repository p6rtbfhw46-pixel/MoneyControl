import Observation
import SwiftData
import SwiftUI

extension Notification.Name {
    static let recurringPlansDidChange = Notification.Name("SpendWiseRecurringPlansDidChange")
}

@MainActor
@Observable
final class RecurringTransactionsV2ViewModel {
    private let repository: RecurringTransactionV2Repository
    private let context: ModelContext
    private(set) var rows: [RecurringTransactionV2] = []
    private(set) var simulation: RecurringYearSimulation?
    private(set) var errorMessage: String?

    init(context: ModelContext) {
        self.context = context
        self.repository = RecurringTransactionV2Repository(context: context)
    }

    private var simulationCurrency: String?

    func setSimulationCurrency(_ currency: String?) {
        guard simulationCurrency != currency else { return }
        simulationCurrency = currency
        simulation = RecurringYearSimulation(plans: simulationPlans)
    }

    private var simulationPlans: [RecurringTransactionV2] {
        guard let simulationCurrency else { return rows }
        return rows.filter { $0.currencyCode == simulationCurrency }
    }

    func reload(includeInactive: Bool = false) {
        do {
            rows = try repository.transactions(status: includeInactive ? nil : "active")
            simulation = includeInactive ? nil : RecurringYearSimulation(plans: simulationPlans)
            errorMessage = nil
        } catch {
            rows = []
            simulation = nil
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
