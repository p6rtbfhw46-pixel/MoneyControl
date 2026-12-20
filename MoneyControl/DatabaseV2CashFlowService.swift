import Foundation
import SwiftData

/// Maintains month-end cash balances from signed postings in effective-date order.
@MainActor
struct MonthlyCashFlowServiceV2 {
    let context: ModelContext

    func refresh(changes: [Int: Int64] = [:], rebuild: Bool = false) throws {
        // Rebuild once for stores whose mixed transfers predate incremental updates.
        let markerKey = "monthly-cash-flow-v2"
        var markerQuery = FetchDescriptor<RecurrenceGenerationMarkerV2>(predicate: #Predicate { $0.scopeKey == markerKey })
        markerQuery.fetchLimit = 1
        let marker = try context.fetch(markerQuery).first
        let rescan = rebuild || marker == nil
        var amounts = changes
        if rescan {
            amounts.removeAll()
            var query = FetchDescriptor<AccountMovementV2>()
            query.propertiesToFetch = [\.occurredAt, \.amountMinorUnits]
            func accumulate(_ movement: AccountMovementV2) {
                let key = V2PeriodKey(date: movement.occurredAt, calendar: .current).rawValue
                amounts[key, default: 0] += movement.amountMinorUnits
            }
            if context.hasChanges {
                // Include unsaved inserts and deletions in the active financial operation.
                for movement in try context.fetch(query) { accumulate(movement) }
            } else {
                try context.enumerate(query, batchSize: 200) { accumulate($0) }
            }
            if marker == nil { context.insert(RecurrenceGenerationMarkerV2(scopeKey: markerKey)) }
        }

        let snapshots = try context.fetch(FetchDescriptor<MonthlySummaryV2>())
        var byMonth = Dictionary(uniqueKeysWithValues: snapshots.map { ($0.periodKey, $0) })
        let periods = MonthlyPeriodV2Repository(context: context)
        for key in amounts.keys where byMonth[key] == nil {
            let month = V2PeriodKey(rawValue: key)
            let period = try periods.periodOrCreate(periodKey: key, year: month.year, month: month.month)
            let summary = MonthlySummaryV2(periodKey: key, periodID: period.id)
            context.insert(summary)
            byMonth[key] = summary
        }

        var opening = try context.fetch(FetchDescriptor<SpendAccountV2>()).reduce(Int64(0)) { $0 + $1.initialBalanceMinorUnits }
        for key in byMonth.keys.sorted() {
            guard let summary = byMonth[key] else { continue }
            let previous = rescan ? 0 : (summary.cashMovementMinorUnits ?? 0)
            let flow = previous + amounts[key, default: 0]
            let closing = opening + flow
            let projected = opening + summary.projectedIncomeMinorUnits - summary.projectedExpensesMinorUnits
            if summary.cashMovementMinorUnits != flow { summary.cashMovementMinorUnits = flow }
            if summary.openingBalanceMinorUnits != opening { summary.openingBalanceMinorUnits = opening }
            if summary.actualClosingBalanceMinorUnits != closing { summary.actualClosingBalanceMinorUnits = closing }
            if summary.projectedClosingBalanceMinorUnits != projected { summary.projectedClosingBalanceMinorUnits = projected }
            opening = closing
        }
    }

    func apply(_ amount: Int64, on date: Date) throws {
        try refresh(changes: [V2PeriodKey(date: date, calendar: .current).rawValue: amount])
    }
}
