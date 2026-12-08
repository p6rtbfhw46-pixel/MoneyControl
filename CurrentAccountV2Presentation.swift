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
    let isExcluded: Bool
    let isCancelled: Bool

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
