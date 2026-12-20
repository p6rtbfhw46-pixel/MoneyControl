import Foundation
import SwiftData

nonisolated struct V2PeriodKey: Sendable, Equatable {
    let year: Int
    let month: Int

    var rawValue: Int {
        year * 100 + month
    }

    init(date: Date, calendar: Calendar) {
        let components = calendar.dateComponents([.year, .month], from: date)
        self.year = components.year ?? 0
        self.month = components.month ?? 0
    }

    init(rawValue: Int) {
        self.year = rawValue / 100
        self.month = rawValue % 100
    }

    var startDate: Date? {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .gmt
        return calendar.date(from: DateComponents(year: year, month: month, day: 1))
    }

    func addingMonths(_ value: Int) -> V2PeriodKey {
        let totalMonths = year * 12 + (month - 1) + value
        return V2PeriodKey(rawValue: (totalMonths / 12) * 100 + (totalMonths % 12) + 1)
    }
}

@MainActor
final class RecurrenceGenerationServiceV2 {
    private let context: ModelContext
    private let calendar: Calendar
    private let markerScopeKey: String

    init(
        context: ModelContext,
        calendar: Calendar = .autoupdatingCurrent,
        markerScopeKey: String = "default"
    ) {
        self.context = context
        self.calendar = calendar
        self.markerScopeKey = markerScopeKey
    }

    @discardableResult
    func refreshAfterInactivity(now: Date = .now) throws -> Bool {
        do {
            let generated = try ensureCurrentWindow(now: now, persist: false)
            let settled = try AutomaticPaymentServiceV2(context: context).settleDueTransactions(now: now, persist: false)
            if context.hasChanges { try context.save() }
            return generated || settled > 0
        } catch {
            context.rollback()
            throw error
        }
    }

    @discardableResult
    func ensureCurrentWindow(now: Date = .now, persist: Bool = true, startingAt: Date? = nil) throws -> Bool {
        do {
            let changed = try materialize(now: now, startingAt: startingAt)
            if persist && context.hasChanges { try context.save() }
            return changed
        } catch {
            context.rollback()
            throw error
        }
    }

    private func materialize(now: Date, startingAt: Date?) throws -> Bool {
        let current = V2PeriodKey(date: now, calendar: calendar)
        let upperBound = current.addingMonths(12)
        let marker = try generationMarker()

        let firstPeriod: V2PeriodKey
        if let lastCompleted = marker.lastCompletedPeriodKey {
            // The marker is a high-water mark, not a reason to skip the
            // current window. If the app was inactive, start at the first
            // missing period; if a new recurrence was added after the marker,
            // rescan from the current period so its occurrences are created.
            firstPeriod = min(
                current.rawValue,
                V2PeriodKey(rawValue: lastCompleted).addingMonths(1).rawValue
            ).periodKey
        } else {
            firstPeriod = current
        }

        guard firstPeriod.rawValue <= upperBound.rawValue else { return false }

        let recurringTransactions = try context.fetch(
            FetchDescriptor<RecurringTransactionV2>(
                predicate: #Predicate { $0.status == "active" }
            )
        )

        var changedPeriods = Set<Int>()
        var period = startingAt.map { V2PeriodKey(rawValue: min(firstPeriod.rawValue, V2PeriodKey(date: $0, calendar: calendar).rawValue)) } ?? firstPeriod
        while period.rawValue <= upperBound.rawValue {
            let monthlyPeriod = try periodModel(for: period)
            _ = try summaryModel(for: period, periodID: monthlyPeriod.id)

            let key = period.rawValue
            // Look up only the candidate identities, including occurrences moved to another month.
            var pending: [(series: RecurringTransactionV2, date: Date, identity: String)] = []
            for series in recurringTransactions where (series.resumePeriodKey ?? key) <= key {
                for occurrence in VirtualScheduleV2(series, calendar: calendar).dates(in: period) {
                    let identity = V2OccurrenceIdentity.occurrenceIdentity(stableIdentity: series.stableIdentity,
                                                                         occurrenceToken: occurrence.token)
                    pending.append((series, occurrence.date, identity))
                }
            }
            if !pending.isEmpty {
                var identities = Set(try context.fetch(FetchDescriptor<RecurrenceExclusionV2>(
                    predicate: #Predicate { $0.periodKey == key }
                )).map(\.exclusionIdentity))
                for offset in stride(from: 0, to: pending.count, by: 200) {
                    let ids = pending.dropFirst(offset).prefix(200).map(\.identity)
                    var query = FetchDescriptor<MonthlyTransactionV2>(predicate: #Predicate { ids.contains($0.occurrenceIdentity) })
                    query.propertiesToFetch = [\.occurrenceIdentity]
                    identities.formUnion(try context.fetch(query).map(\.occurrenceIdentity))
                }
                for occurrence in pending where identities.insert(occurrence.identity).inserted {
                    let recurringTransaction = occurrence.series
                    let occurrenceIdentity = occurrence.identity
                    let transaction = MonthlyTransactionV2(
                        occurrenceIdentity: occurrenceIdentity,
                        periodID: monthlyPeriod.id,
                        periodKey: period.rawValue,
                        recurringTransactionID: recurringTransaction.id,
                        occurrenceKey: occurrenceIdentity,
                        revisionID: recurringTransaction.revisionID,
                        scheduledDate: occurrence.date,
                        descriptionText: recurringTransaction.descriptionText,
                        scheduledAmountMinorUnits: recurringTransaction.amountMinorUnits,
                        currencyCode: recurringTransaction.currencyCode,
                        kind: recurringTransaction.kind,
                        category: recurringTransaction.category,
                        expenseName: recurringTransaction.expenseName,
                        incomeDescription: recurringTransaction.incomeDescription,
                        linkedCreditID: recurringTransaction.linkedCreditID,
                        linkedSavingID: recurringTransaction.linkedSavingID,
                        autoMarkPaidOnDay: recurringTransaction.autoMarkPaidOnDay,
                        customIconBrandName: recurringTransaction.customIconBrandName,
                        customIconBrandDomain: recurringTransaction.customIconBrandDomain,
                        customIconURL: recurringTransaction.customIconURL,
                        accountID: recurringTransaction.accountID,
                        budgetPeriodKey: recurringTransaction.budgetPeriodRule == "nextMonth" ? period.addingMonths(1).rawValue : nil,
                        isAutomatic: recurringTransaction.isAutomatic
                    )
                    transaction.wholeMonthExpense = recurringTransaction.kind == "expense"
                        && recurringTransaction.occurrenceDay == nil && recurringTransaction.occurrenceWeekday == nil
                    context.insert(transaction)
                    changedPeriods.insert(key)
                    if transaction.kind == "income", let budgetKey = transaction.budgetPeriodKey {
                        changedPeriods.insert(budgetKey)
                    }
                }
            }

            period = period.addingMonths(1)
        }

        let summaries = MonthlySummaryServiceV2(context: context)
        for key in changedPeriods.sorted() {
            _ = try periodModel(for: V2PeriodKey(rawValue: key))
            try summaries.rebuildSummary(periodKey: key, persist: false)
        }
        try MonthlyCashFlowServiceV2(context: context).refresh()
        let advanced = marker.lastCompletedPeriodKey != upperBound.rawValue
        if advanced || !changedPeriods.isEmpty {
            marker.lastCompletedPeriodKey = upperBound.rawValue
            marker.updatedAt = now
        }
        return advanced || !changedPeriods.isEmpty
    }

    private func generationMarker() throws -> RecurrenceGenerationMarkerV2 {
        var descriptor = FetchDescriptor<RecurrenceGenerationMarkerV2>(
            predicate: #Predicate { $0.scopeKey == markerScopeKey }
        )
        descriptor.fetchLimit = 1

        if let existing = try context.fetch(descriptor).first {
            return existing
        }

        let marker = RecurrenceGenerationMarkerV2(scopeKey: markerScopeKey)
        context.insert(marker)
        return marker
    }

    private func periodModel(for period: V2PeriodKey) throws -> MonthlyPeriodV2 {
        let periodKey = period.rawValue
        var descriptor = FetchDescriptor<MonthlyPeriodV2>(
            predicate: #Predicate { $0.periodKey == periodKey }
        )
        descriptor.fetchLimit = 1

        if let existing = try context.fetch(descriptor).first {
            return existing
        }

        guard let startDate = period.startDate else {
            throw RecurrenceGenerationError.invalidPeriod(period.rawValue)
        }

        let model = MonthlyPeriodV2(
            periodKey: period.rawValue,
            year: period.year,
            month: period.month,
            now: startDate
        )
        context.insert(model)
        return model
    }

    private func summaryModel(for period: V2PeriodKey, periodID: UUID) throws -> MonthlySummaryV2 {
        let periodKey = period.rawValue
        var descriptor = FetchDescriptor<MonthlySummaryV2>(
            predicate: #Predicate { $0.periodKey == periodKey }
        )
        descriptor.fetchLimit = 1

        if let existing = try context.fetch(descriptor).first {
            return existing
        }

        let summary = MonthlySummaryV2(periodKey: period.rawValue, periodID: periodID)
        context.insert(summary)
        return summary
    }

}

// Both the materializer and read-only forecasts use the same calendar and identity tokens.
nonisolated struct VirtualScheduleV2: Sendable {
    let calendar: Calendar
    let startsAt: Date
    let endsAt: Date?
    let frequency: String
    let occurrenceDay: Int?
    let occurrenceWeekday: Int?

    init(_ series: RecurringTransactionV2, calendar: Calendar) {
        self.calendar = calendar
        startsAt = series.startsAt
        endsAt = series.endsAt
        frequency = series.frequency
        occurrenceDay = series.occurrenceDay
        occurrenceWeekday = series.occurrenceWeekday
    }

    func dates(in period: V2PeriodKey) -> [(date: Date, token: String)] {
        guard let periodStart = calendar.date(from: DateComponents(year: period.year, month: period.month, day: 1)) else {
            return []
        }

        if let endDate = self.endsAt, endDate < periodStart {
            return []
        }

        let frequency = self.frequency.lowercased()
        let monthDistance = monthsBetween(
            from: V2PeriodKey(date: self.startsAt, calendar: calendar),
            to: period
        )

        if frequency == "weekly" {
            return weeklyDates(period: period)
        }

        let interval: Int
        switch frequency {
        case "monthly":
            interval = 1
        case "quarterly":
            interval = 3
        case "semiannual", "semi-annually":
            interval = 6
        case "annual", "yearly":
            interval = 12
        default:
            return []
        }

        guard monthDistance >= 0, monthDistance % interval == 0 else {
            return []
        }

        guard let date = date(in: period) else {
            return []
        }

        guard calendar.startOfDay(for: date) >= calendar.startOfDay(for: self.startsAt),
              self.endsAt.map({ date <= $0 }) ?? true else {
            return []
        }

        return [(date, "\(period.rawValue)-\(frequency)-slot")]
    }

    private func weeklyDates(
        period: V2PeriodKey
    ) -> [(date: Date, token: String)] {
        guard let periodStart = calendar.date(from: DateComponents(year: period.year, month: period.month, day: 1)) else {
            return []
        }

        guard let days = calendar.range(of: .day, in: .month, for: periodStart) else {
            return []
        }
        let weekday = self.occurrenceWeekday ?? calendar.component(.weekday, from: self.startsAt)
        var matches: [(Date, Int)] = []

        for day in days {
            guard let date = calendar.date(byAdding: .day, value: day - 1, to: periodStart) else {
                continue
            }
            if calendar.component(.weekday, from: date) == weekday {
                matches.append((date, matches.count + 1))
            }
        }

        return matches.filter { date, _ in
            date >= calendar.startOfDay(for: self.startsAt) && (self.endsAt.map { date <= $0 } ?? true)
        }.map { date, ordinal in
            (date, "\(period.rawValue)-weekly-\(weekday)-\(ordinal)")
        }
    }

    private func date(
        in period: V2PeriodKey
    ) -> Date? {
        guard let periodStart = calendar.date(from: DateComponents(year: period.year, month: period.month, day: 1)) else {
            return nil
        }

        let day = self.occurrenceDay
            ?? calendar.component(.day, from: self.startsAt)
        let validDay = min(
            day,
            calendar.range(of: .day, in: .month, for: periodStart)?.count ?? day
        )
        return calendar.date(byAdding: .day, value: validDay - 1, to: periodStart)
    }

    private func monthsBetween(from start: V2PeriodKey, to end: V2PeriodKey) -> Int {
        (end.year - start.year) * 12 + end.month - start.month
    }
}

enum RecurrenceGenerationError: Error, Equatable {
    case invalidPeriod(Int)
}

private extension Int {
    var periodKey: V2PeriodKey {
        V2PeriodKey(rawValue: self)
    }
}
