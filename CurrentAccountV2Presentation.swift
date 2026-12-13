import Foundation

struct CurrentAccountV2DisplayRow: Identifiable, Sendable, Equatable {
    let id: UUID
    let date: Date
    let title: String
    let amount: Decimal
    let paidAmount: Decimal
    let kind: String
    let status: String
    let category: String?
    let expenseName: String?
    let incomeDescription: String?
    let budgetPeriodKey: Int?
    let linkedCreditID: UUID?
    let linkedSavingID: UUID?
    let linkedCreditName: String?
    let linkedSavingName: String?
    let autoMarkPaidOnDay: Bool
    let customIconBrandName: String?
    let customIconBrandDomain: String?
    let customIconURL: String?
    let recurrenceFrequency: String?
    let recurrenceOccurrenceDay: Int?
    let recurrenceEndsAt: Date?
    let isFlexible: Bool
    let hasPaymentHistory: Bool
    let isExcluded: Bool
    let isCancelled: Bool

    init(
        id: UUID,
        date: Date,
        title: String,
        amount: Decimal,
        paidAmount: Decimal,
        kind: String,
        status: String,
        category: String?,
        expenseName: String? = nil,
        incomeDescription: String? = nil,
        budgetPeriodKey: Int? = nil,
        linkedCreditID: UUID? = nil,
        linkedSavingID: UUID? = nil,
        linkedCreditName: String? = nil,
        linkedSavingName: String? = nil,
        autoMarkPaidOnDay: Bool = false,
        customIconBrandName: String? = nil,
        customIconBrandDomain: String? = nil,
        customIconURL: String? = nil,
        recurrenceFrequency: String? = nil,
        recurrenceOccurrenceDay: Int? = nil,
        recurrenceEndsAt: Date? = nil,
        isFlexible: Bool = false,
        hasPaymentHistory: Bool = false,
        isExcluded: Bool,
        isCancelled: Bool
    ) {
        self.id = id
        self.date = date
        self.title = title
        self.amount = amount
        self.paidAmount = paidAmount
        self.kind = kind
        self.status = status
        self.category = category
        self.expenseName = expenseName
        self.incomeDescription = incomeDescription
        self.budgetPeriodKey = budgetPeriodKey
        self.linkedCreditID = linkedCreditID
        self.linkedSavingID = linkedSavingID
        self.linkedCreditName = linkedCreditName
        self.linkedSavingName = linkedSavingName
        self.autoMarkPaidOnDay = autoMarkPaidOnDay
        self.customIconBrandName = customIconBrandName
        self.customIconBrandDomain = customIconBrandDomain
        self.customIconURL = customIconURL
        self.recurrenceFrequency = recurrenceFrequency
        self.recurrenceOccurrenceDay = recurrenceOccurrenceDay
        self.recurrenceEndsAt = recurrenceEndsAt
        self.isFlexible = isFlexible
        self.hasPaymentHistory = hasPaymentHistory
        self.isExcluded = isExcluded
        self.isCancelled = isCancelled
    }

    init(
        id: UUID,
        date: Date,
        title: String,
        amount: Decimal,
        paidAmount: Decimal,
        kind: String,
        status: String,
        category: String?,
        isExcluded: Bool,
        isCancelled: Bool
    ) {
        self.init(
            id: id,
            date: date,
            title: title,
            amount: amount,
            paidAmount: paidAmount,
            kind: kind,
            status: status,
            category: category,
            expenseName: nil,
            isExcluded: isExcluded,
            isCancelled: isCancelled
        )
    }

    var isIncome: Bool {
        kind == "income"
    }

    var isPaidOrReceived: Bool {
        status == "paid" || status == "received"
    }

    var isPending: Bool {
        !isPaidOrReceived && !isCancelled && !isExcluded
    }

    var displayAmount: Decimal {
        isIncome ? amount : -amount
    }
}

/// DTO usado pela grelha de calendário. Cada ocorrência V2 já está
/// materializada, por isso o calendário não precisa de conhecer recorrências,
/// exclusões ou entidades SwiftData V1.
struct CurrentAccountV2CalendarRow: Identifiable, Sendable, Equatable {
    let id: UUID
    let day: Int
    let title: String
    let displayAmount: Decimal
    let kind: String
    let status: String
    let isExcluded: Bool
    let isCancelled: Bool

    init(row: CurrentAccountV2DisplayRow, calendar: Calendar = .current) {
        id = row.id
        day = calendar.component(.day, from: row.date)
        title = row.title
        displayAmount = row.displayAmount
        kind = row.kind
        status = row.status
        isExcluded = row.isExcluded
        isCancelled = row.isCancelled
    }
}

enum CurrentAccountV2CalendarData {
    static func rowsByDay(
        rows: [CurrentAccountV2DisplayRow],
        calendar: Calendar = .current
    ) -> [Int: [CurrentAccountV2CalendarRow]] {
        var result: [Int: [CurrentAccountV2CalendarRow]] = [:]

        for row in rows {
            let calendarRow = CurrentAccountV2CalendarRow(row: row, calendar: calendar)
            result[calendarRow.day, default: []].append(calendarRow)
        }

        for day in result.keys {
            result[day]?.sort { first, second in
                if first.kind != second.kind {
                    return first.kind == "income"
                }
                if first.displayAmount != second.displayAmount {
                    return first.displayAmount > second.displayAmount
                }
                return first.title.localizedCaseInsensitiveCompare(second.title) == .orderedAscending
            }
        }

        return result
    }
}

struct CurrentAccountV2DisplaySummary: Sendable, Equatable {
    let openingBalance: Decimal
    let projectedIncome: Decimal
    let receivedIncome: Decimal
    let projectedExpenses: Decimal
    let paidExpenses: Decimal
    let unpaidExpenses: Decimal
    let projectedClosingBalance: Decimal
}

struct CurrentAccountV2DisplayAccount: Identifiable, Sendable, Equatable {
    let id: UUID
    let name: String
    let balance: Decimal
}

struct CurrentAccountV2DisplayState: Sendable, Equatable {
    let periodKey: Int
    let minorUnitScale: Int
    let rows: [CurrentAccountV2DisplayRow]
    let summary: CurrentAccountV2DisplaySummary?
    let accounts: [CurrentAccountV2DisplayAccount]
    let matchingRowCount: Int

    init(snapshot: CurrentAccountV2Snapshot, minorUnitScale: Int) {
        periodKey = snapshot.periodKey
        self.minorUnitScale = minorUnitScale
        rows = snapshot.transactions.map {
            CurrentAccountV2DisplayRow(
                id: $0.id,
                date: $0.scheduledDate,
                title: $0.descriptionText,
                amount: Self.decimal($0.scheduledAmountMinorUnits, scale: minorUnitScale),
                paidAmount: Self.decimal($0.paidOrReceivedAmountMinorUnits, scale: minorUnitScale),
                kind: $0.kind,
                status: $0.status,
                category: $0.category,
                expenseName: $0.expenseName,
                incomeDescription: $0.incomeDescription,
                budgetPeriodKey: $0.budgetPeriodKey,
                linkedCreditID: $0.linkedCreditID,
                linkedSavingID: $0.linkedSavingID,
                linkedCreditName: $0.linkedCreditName,
                linkedSavingName: $0.linkedSavingName,
                autoMarkPaidOnDay: $0.autoMarkPaidOnDay,
                customIconBrandName: $0.customIconBrandName,
                customIconBrandDomain: $0.customIconBrandDomain,
                customIconURL: $0.customIconURL,
                recurrenceFrequency: $0.recurrenceFrequency,
                recurrenceOccurrenceDay: $0.recurrenceOccurrenceDay,
                recurrenceEndsAt: $0.recurrenceEndsAt,
                isFlexible: $0.isFlexible,
                hasPaymentHistory: $0.hasPaymentHistory,
                isExcluded: $0.isExcluded,
                isCancelled: $0.isCancelled
            )
        }
        summary = snapshot.summary.map {
            CurrentAccountV2DisplaySummary(
                openingBalance: Self.decimal($0.openingBalanceMinorUnits, scale: minorUnitScale),
                projectedIncome: Self.decimal($0.projectedIncomeMinorUnits, scale: minorUnitScale),
                receivedIncome: Self.decimal($0.receivedIncomeMinorUnits, scale: minorUnitScale),
                projectedExpenses: Self.decimal($0.projectedExpensesMinorUnits, scale: minorUnitScale),
                paidExpenses: Self.decimal($0.paidExpensesMinorUnits, scale: minorUnitScale),
                unpaidExpenses: Self.decimal($0.unpaidExpensesMinorUnits, scale: minorUnitScale),
                projectedClosingBalance: Self.decimal($0.projectedClosingBalanceMinorUnits, scale: minorUnitScale)
            )
        }
        accounts = snapshot.accountBalances.map {
            CurrentAccountV2DisplayAccount(
                id: $0.id,
                name: $0.name,
                balance: Self.decimal($0.currentBalanceMinorUnits, scale: $0.minorUnitScale)
            )
        }
        matchingRowCount = snapshot.matchingTransactionCount
    }

    private static func decimal(_ minorUnits: Int64, scale: Int) -> Decimal {
        guard scale > 0 else { return Decimal(minorUnits) }
        let divisor = (0..<scale).reduce(Decimal(1)) { value, _ in value * 10 }
        return Decimal(minorUnits) / divisor
    }
}
