import Foundation
import SwiftData

@MainActor
final class RecurringTransactionServiceV2 {
    private let context: ModelContext
    private let calendar: Calendar

    init(context: ModelContext, calendar: Calendar = .autoupdatingCurrent) {
        self.context = context
        self.calendar = calendar
    }

    func create(
        startsAt: Date,
        endsAt: Date?,
        frequency: String,
        occurrenceDay: Int?,
        occurrenceWeekday: Int?,
        description: String,
        amountMinorUnits: Int64,
        currencyCode: String,
        kind: String,
        category: String?,
        expenseName: String? = nil,
        incomeDescription: String? = nil,
        linkedCreditID: UUID? = nil,
        linkedSavingID: UUID? = nil,
        autoMarkPaidOnDay: Bool = false,
        customIconBrandName: String? = nil,
        customIconBrandDomain: String? = nil,
        customIconURL: String? = nil,
        accountID: UUID?,
        budgetPeriodRule: String?
    ) throws -> RecurringTransactionV2 {
        guard amountMinorUnits > 0 else { throw RecurringTransactionServiceV2Error.invalidAmount }
        try validateSchedule(
            startsAt: startsAt,
            endsAt: endsAt,
            frequency: frequency,
            occurrenceDay: occurrenceDay,
            occurrenceWeekday: occurrenceWeekday
        )
        let stableIdentity = "recurring::\(UUID().uuidString.lowercased())"
        let recurring = RecurringTransactionV2(
            stableIdentity: stableIdentity,
            revisionID: "\(stableIdentity)::revision:1",
            startsAt: startsAt,
            endsAt: endsAt,
            frequency: frequency,
            occurrenceDay: occurrenceDay,
            occurrenceWeekday: occurrenceWeekday,
            descriptionText: description,
            amountMinorUnits: amountMinorUnits,
            currencyCode: currencyCode,
            minorUnitScale: 2,
            kind: kind,
            category: category,
            expenseName: expenseName,
            incomeDescription: incomeDescription,
            linkedCreditID: linkedCreditID,
            linkedSavingID: linkedSavingID,
            autoMarkPaidOnDay: autoMarkPaidOnDay,
            customIconBrandName: customIconBrandName,
            customIconBrandDomain: customIconBrandDomain,
            customIconURL: customIconURL,
            accountID: accountID,
            budgetPeriodRule: budgetPeriodRule,
            isAutomatic: autoMarkPaidOnDay
        )
        do {
            context.insert(recurring)
            try RecurrenceGenerationServiceV2(context: context, calendar: calendar)
                .ensureCurrentWindow(persist: false, startingAt: startsAt)
            try AutomaticPaymentServiceV2(context: context).settleDueTransactions(persist: false)
            try context.save()
            return recurring
        } catch {
            context.rollback()
            throw error
        }
    }

    func update(
        id: UUID,
        effectiveFrom: Date? = nil,
        startsAt: Date? = nil,
        description: String,
        amountMinorUnits: Int64,
        frequency: String,
        occurrenceDay: Int?,
        occurrenceWeekday: Int?,
        endsAt: Date?,
        kind: String,
        category: String?,
        expenseName: String? = nil,
        incomeDescription: String? = nil,
        linkedCreditID: UUID? = nil,
        linkedSavingID: UUID? = nil,
        autoMarkPaidOnDay: Bool = false,
        customIconBrandName: String? = nil,
        customIconBrandDomain: String? = nil,
        customIconURL: String? = nil,
        accountID: UUID?,
        budgetPeriodRule: String?
    ) throws {
        guard let recurring = try recurring(id: id) else {
            throw RecurringTransactionServiceV2Error.notFound(id)
        }
        guard amountMinorUnits > 0 else { throw RecurringTransactionServiceV2Error.invalidAmount }
        try validateSchedule(
            startsAt: startsAt ?? recurring.startsAt,
            endsAt: endsAt,
            frequency: frequency,
            occurrenceDay: occurrenceDay,
            occurrenceWeekday: occurrenceWeekday
        )

        do {
            if let startsAt { recurring.startsAt = startsAt }
            recurring.accountID = accountID
            recurring.budgetPeriodRule = budgetPeriodRule
            recurring.descriptionText = description
            recurring.amountMinorUnits = amountMinorUnits
            recurring.frequency = frequency
            recurring.occurrenceDay = occurrenceDay
            recurring.occurrenceWeekday = occurrenceWeekday
            recurring.endsAt = endsAt
            recurring.kind = kind
            recurring.category = category
            recurring.expenseName = expenseName
            recurring.incomeDescription = incomeDescription
            recurring.linkedCreditID = linkedCreditID
            recurring.linkedSavingID = linkedSavingID
            recurring.autoMarkPaidOnDay = autoMarkPaidOnDay
            recurring.isAutomatic = autoMarkPaidOnDay
            recurring.customIconBrandName = customIconBrandName
            recurring.customIconBrandDomain = customIconBrandDomain
            recurring.customIconURL = customIconURL
            recurring.revisionID = "\(recurring.stableIdentity)::revision:\(Int(Date().timeIntervalSince1970))"
            recurring.updatedAt = .now

            let now = Date()
            let cutoff = effectiveFrom ?? now
            let start = V2PeriodKey(date: cutoff, calendar: calendar).rawValue
            recurring.resumePeriodKey = max(start, recurring.resumePeriodKey ?? start)
            let futureDescriptor = FetchDescriptor<MonthlyTransactionV2>(
                predicate: #Predicate { transaction in
                    transaction.recurringTransactionID == id
                        && transaction.scheduledDate >= cutoff
                        && transaction.status == "projected"
                        && transaction.paidOrReceivedAmountMinorUnits == 0
                        && !transaction.isIndividuallyModified
                        && !transaction.isExcluded
                        && !transaction.isCancelled
                }
            )
            try removeProjections(try context.fetch(futureDescriptor))

            let markerDescriptor = FetchDescriptor<RecurrenceGenerationMarkerV2>(
                predicate: #Predicate { $0.scopeKey == "default" }
            )
            if let marker = try context.fetch(markerDescriptor).first {
                marker.lastCompletedPeriodKey = V2PeriodKey(
                    date: now,
                    calendar: calendar
                ).addingMonths(-1).rawValue
                marker.updatedAt = now
            }

            try RecurrenceGenerationServiceV2(context: context, calendar: calendar)
                .ensureCurrentWindow(persist: false)
            try AutomaticPaymentServiceV2(context: context).settleDueTransactions(persist: false)
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }

    func deactivate(id: UUID) throws {
        try stop(id: id, status: "inactive")
    }

    func deleteFuture(id: UUID) throws {
        try stop(id: id, status: "deleted")
    }

    private func stop(id: UUID, status: String) throws {
        guard let recurring = try recurring(id: id) else { throw RecurringTransactionServiceV2Error.notFound(id) }
        guard recurring.status != "deleted" && recurring.status != status else { return }
        let current = V2PeriodKey(date: .now, calendar: calendar).rawValue
        do {
            recurring.status = status
            recurring.updatedAt = .now
            let descriptor = FetchDescriptor<MonthlyTransactionV2>(predicate: #Predicate {
                $0.recurringTransactionID == id && $0.periodKey > current && $0.status == "projected" &&
                    $0.paidOrReceivedAmountMinorUnits == 0 && !$0.isIndividuallyModified && !$0.isExcluded && !$0.isCancelled
            })
            try removeProjections(context.fetch(descriptor))
            try context.save()
        } catch { context.rollback(); throw error }
    }

    func activate(id: UUID) throws {
        guard let recurring = try recurring(id: id) else { throw RecurringTransactionServiceV2Error.notFound(id) }
        guard recurring.status == "inactive" else { return }
        do {
            recurring.status = "active"
            recurring.updatedAt = .now
            recurring.resumePeriodKey = V2PeriodKey(date: .now, calendar: calendar).addingMonths(1).rawValue
            try RecurrenceGenerationServiceV2(context: context, calendar: calendar).ensureCurrentWindow(persist: false)
            try context.save()
        } catch { context.rollback(); throw error }
    }

    private func removeProjections(_ transactions: [MonthlyTransactionV2]) throws {
        let affected = Set(transactions.flatMap { [$0.periodKey, $0.budgetPeriodKey ?? $0.periodKey] })
        for row in transactions { context.delete(row) }
        let periods = MonthlyPeriodV2Repository(context: context)
        for key in affected {
            if try periods.period(periodKey: key) != nil {
                try MonthlySummaryServiceV2(context: context).rebuildSummary(periodKey: key, persist: false)
            }
        }
    }

    private func recurring(id: UUID) throws -> RecurringTransactionV2? {
        var descriptor = FetchDescriptor<RecurringTransactionV2>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    private func validateSchedule(
        startsAt: Date,
        endsAt: Date?,
        frequency: String,
        occurrenceDay: Int?,
        occurrenceWeekday: Int?
    ) throws {
        let normalizedFrequency = frequency.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard ["weekly", "monthly", "quarterly", "semiannual", "annual"].contains(normalizedFrequency) else {
            throw RecurringTransactionServiceV2Error.invalidFrequency
        }
        guard endsAt == nil || endsAt! >= startsAt else {
            throw RecurringTransactionServiceV2Error.invalidEndDate
        }
        if normalizedFrequency == "weekly" {
            guard let occurrenceWeekday, (1...7).contains(occurrenceWeekday) else {
                throw RecurringTransactionServiceV2Error.invalidOccurrenceWeekday
            }
        } else if let occurrenceDay, !(1...31).contains(occurrenceDay) {
            throw RecurringTransactionServiceV2Error.invalidOccurrenceDay
        }
    }


}

enum RecurringTransactionServiceV2Error: Error, Equatable {
    case invalidAmount
    case invalidFrequency
    case invalidOccurrenceDay
    case invalidOccurrenceWeekday
    case invalidEndDate
    case notFound(UUID)
}
