import Foundation

struct LegacyTransactionSnapshot: Sendable, Equatable {
    let id: UUID
    let title: String
    let monthStart: Date
    let day: Int
    let amount: Double
    let kind: String
    let repeatsEveryMonth: Bool
    let recurrenceType: String?
    let recurrenceMonth: Int
    let recurrenceEndMonthStart: Date?
    let recurrenceDisabledFromMonthStart: Date?
    let accountID: UUID?
    let expenseCategory: String?
    let budgetMonthStart: Date?
}

struct MonthlyTransactionMigrationDraft: Sendable, Equatable {
    let occurrenceIdentity: String
    let occurrenceKey: String
    let periodKey: Int
    let scheduledDate: Date
    let descriptionText: String
    let scheduledAmountMinorUnits: Int64
    let currencyCode: String
    let minorUnitScale: Int
    let kind: String
    let accountID: UUID?
    let budgetPeriodKey: Int?
}

struct RecurringTransactionMigrationDraft: Sendable, Equatable {
    let stableIdentity: String
    let revisionID: String
    let startsAt: Date
    let endsAt: Date?
    let frequency: String
    let recurrenceMonth: Int
    let occurrenceDay: Int?
    let descriptionText: String
    let amountMinorUnits: Int64
    let currencyCode: String
    let minorUnitScale: Int
    let kind: String
    let category: String?
    let accountID: UUID?
}

struct DatabaseV2MigrationService {
    let calendar: Calendar
    let currencyCode: String
    let minorUnitScale: Int

    init(
        calendar: Calendar = .autoupdatingCurrent,
        currencyCode: String,
        minorUnitScale: Int
    ) {
        self.calendar = calendar
        self.currencyCode = currencyCode
        self.minorUnitScale = minorUnitScale
    }

    func recurringDraft(
        from snapshot: LegacyTransactionSnapshot
    ) -> RecurringTransactionMigrationDraft? {
        guard snapshot.repeatsEveryMonth || snapshot.recurrenceType != nil else {
            return nil
        }

        let frequency = normalizedFrequency(snapshot.recurrenceType)
        let amount = MoneyV2Value(
            legacyDouble: snapshot.amount,
            currencyCode: currencyCode,
            minorUnitScale: minorUnitScale
        )

        return RecurringTransactionMigrationDraft(
            stableIdentity: stableIdentity(for: snapshot.id),
            revisionID: revisionID(for: snapshot.id),
            startsAt: snapshot.monthStart,
            endsAt: snapshot.recurrenceEndMonthStart,
            frequency: frequency,
            recurrenceMonth: snapshot.recurrenceMonth,
            occurrenceDay: snapshot.day,
            descriptionText: snapshot.title,
            amountMinorUnits: amount.minorUnits,
            currencyCode: currencyCode,
            minorUnitScale: minorUnitScale,
            kind: snapshot.kind,
            category: snapshot.expenseCategory,
            accountID: snapshot.accountID
        )
    }

    func transactionDraft(
        from snapshot: LegacyTransactionSnapshot,
        occurrenceToken: String = "one-off"
    ) -> MonthlyTransactionMigrationDraft {
        let amount = MoneyV2Value(
            legacyDouble: snapshot.amount,
            currencyCode: currencyCode,
            minorUnitScale: minorUnitScale
        )
        let period = V2PeriodKey(date: snapshot.monthStart, calendar: calendar)
        let identity = "\(stableIdentity(for: snapshot.id))::\(occurrenceToken)"

        return MonthlyTransactionMigrationDraft(
            occurrenceIdentity: identity,
            occurrenceKey: identity,
            periodKey: period.rawValue,
            scheduledDate: scheduledDate(for: snapshot, period: period),
            descriptionText: snapshot.title,
            scheduledAmountMinorUnits: amount.minorUnits,
            currencyCode: currencyCode,
            minorUnitScale: minorUnitScale,
            kind: snapshot.kind,
            accountID: snapshot.accountID,
            budgetPeriodKey: snapshot.budgetMonthStart.map {
                V2PeriodKey(date: $0, calendar: calendar).rawValue
            }
        )
    }

    func occurrenceToken(
        from snapshot: LegacyTransactionSnapshot,
        frequency: String,
        periodKey: Int
    ) -> String {
        let period = V2PeriodKey(rawValue: periodKey)
        guard frequency == "weekly" else {
            return "\(periodKey)-\(frequency)-slot"
        }

        let scheduledDate = scheduledDate(for: snapshot, period: period)
        let weekday = calendar.component(.weekday, from: scheduledDate)
        guard let periodStart = period.startDate else {
            return "\(periodKey)-weekly-\(weekday)-1"
        }

        let day = calendar.component(.day, from: scheduledDate)
        var ordinal = 0
        for currentDay in 1...day {
            guard let date = calendar.date(byAdding: .day, value: currentDay - 1, to: periodStart) else {
                continue
            }
            if calendar.component(.weekday, from: date) == weekday {
                ordinal += 1
            }
        }
        return "\(periodKey)-weekly-\(weekday)-\(max(ordinal, 1))"
    }

    func stableIdentity(for legacyID: UUID) -> String {
        "legacy:\(legacyID.uuidString.lowercased())"
    }

    func revisionID(for legacyID: UUID) -> String {
        "\(stableIdentity(for: legacyID))::revision:1"
    }

    private func normalizedFrequency(_ value: String?) -> String {
        switch value?.lowercased() {
        case "weekly":
            return "weekly"
        case "quarterly":
            return "quarterly"
        case "semiannual", "semi-annually":
            return "semiannual"
        case "annual", "yearly", "yearlymonth":
            return "annual"
        default:
            return "monthly"
        }
    }

    private func scheduledDate(
        for snapshot: LegacyTransactionSnapshot,
        period: V2PeriodKey
    ) -> Date {
        guard let periodStart = period.startDate else {
            return snapshot.monthStart
        }
        let lastDay = calendar.range(of: .day, in: .month, for: periodStart)?.count ?? snapshot.day
        let validDay = min(max(snapshot.day, 1), lastDay)
        return calendar.date(byAdding: .day, value: validDay - 1, to: periodStart)
            ?? snapshot.monthStart
    }
}
