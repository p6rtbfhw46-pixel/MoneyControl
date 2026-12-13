import Observation
import SwiftData
import SwiftUI

struct PlanningV2SummaryCard: View {
    let row: ManagementV2PlanningRow
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: row.status == "closed" ? "checkmark.circle.fill" : "calendar.badge.clock")
                .font(.title2).foregroundStyle(row.status == "closed" ? AppPalette.positive : AppPalette.primary)
                .frame(width: 46, height: 46).background(AppPalette.mintSurface, in: Circle())
            VStack(alignment: .leading, spacing: 4) {
                Text(row.name).font(.headline.bold()).foregroundStyle(AppPalette.background)
                Text(row.status).font(.caption.weight(.semibold)).foregroundStyle(AppPalette.mutedText)
            }
            Spacer()
            Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(AppPalette.mutedText)
        }
        .padding(16).background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 22))
        .shadow(color: AppPalette.background.opacity(0.08), radius: 12, y: 6)
    }
}

extension Notification.Name {
    static let planningDidChange = Notification.Name("SpendWisePlanningDidChange")
}

struct PlanningV2DetailView: View {
    @Environment(\.modelContext) private var modelContext
    let planningID: UUID
    @State private var viewModel: PlanningV2DetailViewModel?

    var body: some View {
        Group {
            if let viewModel, let header = viewModel.header {
                PlanningDetailView(viewModel: viewModel, planning: header)
            } else {
                ProgressView()
            }
        }
        .task(id: planningID) {
            let model = PlanningV2DetailViewModel(context: modelContext, planningID: planningID)
            model.reload()
            viewModel = model
        }
        .onReceive(NotificationCenter.default.publisher(for: .planningDidChange)) { _ in
            viewModel?.reload()
        }
    }
}

@MainActor
@Observable
final class PlanningV2DetailViewModel {
    private let repository: PlanningV2Repository
    private let context: ModelContext
    private(set) var header: ManagementV2PlanningRow?
    private(set) var plannedAmount = 0.0
    private var itemTotals: [UUID: Decimal] = [:]
    var displayItems: [PlanningItemDisplay] {
        guard let header else { return [] }
        return items.map { PlanningItemDisplay($0, plan: header, planned: plannedAmount, actual: itemTotals[$0.id] ?? 0) }
    }
    let planningID: UUID
    private(set) var planning: PlanningV2?
    private(set) var items: [PlanningItemV2] = []
    private(set) var movements: [PlanningMovementV2] = []

    init(context: ModelContext, planningID: UUID) {
        self.context = context
        repository = PlanningV2Repository(context: context)
        self.planningID = planningID
    }

    func reload() {
        do {
            planning = try repository.planning(id: planningID)
            items = try repository.items(planningID: planningID, limit: max(100, items.count))
            movements = try repository.movements(planningID: planningID)
            header = nil
            guard let plan = planning else { return }
            let id = planningID
            let currency = AppPreferences.selectedCurrencyCode
            func value(_ amount: Int64) -> Decimal {
                MoneyV2Value(minorUnits: amount, currencyCode: currency, minorUnitScale: 2).decimalValue
            }
            var targets = FetchDescriptor<PlanningItemV2>(predicate: #Predicate { $0.planningID == id })
            targets.propertiesToFetch = [\.targetAmountMinorUnits]
            var entries = FetchDescriptor<PlanningMovementV2>(predicate: #Predicate { $0.planningID == id })
            entries.propertiesToFetch = [\.amountMinorUnits, \.planningItemID]
            var planned: Decimal = 0
            var actual: Decimal = 0
            var count = 0
            try context.enumerate(targets, batchSize: 100) {
                count += 1
                planned += value($0.targetAmountMinorUnits)
            }
            var totals: [UUID: Decimal] = [:]
            try context.enumerate(entries, batchSize: 200) { entry in
                let amount = abs(value(entry.amountMinorUnits))
                actual += amount
                if let item = entry.planningItemID { totals[item, default: 0] += amount }
            }
            itemTotals = totals
            plannedAmount = NSDecimalNumber(decimal: planned).doubleValue
            header = ManagementV2PlanningRow(type: PlanningType(rawValue: plan.type ?? "") ?? .other,
                id: id, name: plan.name, status: plan.status,
                totalBudget: NSDecimalNumber(decimal: value(plan.totalBudgetMinorUnits ?? 0)).doubleValue,
                startDate: plan.startDate, endDate: plan.endDate, createdAt: plan.createdAt,
                itemCount: count, realAmount: NSDecimalNumber(decimal: actual).doubleValue)
        } catch {
            planning = nil
            header = nil
            items = []
            movements = []
            SaveResultNoticeCenter.shared.show(.failure(error.localizedDescription))
        }
    }

    func loadMoreItems(after id: UUID) {
        guard items.last?.id == id, items.count.isMultiple(of: 100) else { return }
        do {
            let page = try repository.items(planningID: planningID, offset: items.count)
            items.append(contentsOf: page)
        } catch { SaveResultNoticeCenter.shared.show(.failure(error.localizedDescription)) }
    }

    func loadMoreMovements(after effectID: String) {
        guard movements.last?.effectID == effectID, movements.count.isMultiple(of: 200) else { return }
        do {
            let page = try repository.movements(planningID: planningID, offset: movements.count)
            movements.append(contentsOf: page)
        } catch { SaveResultNoticeCenter.shared.show(.failure(error.localizedDescription)) }
    }
}
