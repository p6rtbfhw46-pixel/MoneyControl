import Foundation

struct CurrentAccountCardSnapshot: Sendable {
    struct Transaction: Sendable {
        let id: UUID
        let day: Int
        let monthStart: Date
        let amount: Double
        let kind: String
        let recurrence: String?
        let recurrenceMonth: Int
        let recurrenceEndMonthStart: Date?
        let recurrenceDisabledFromMonthStart: Date?
        let budgetAllocation: String
        let budgetMonthStart: Date?
    }

    struct Payment: Sendable {
        let transactionID: UUID
        let monthStart: Date
        let amountPaid: Double?
        let occurrenceDay: Int?
    }

    struct Exclusion: Sendable {
        let transactionID: UUID
        let monthStart: Date
        let occurrenceDay: Int?
    }

    struct Account: Sendable {
        let id: UUID
        let initialBalance: Double
    }

    struct Movement: Sendable {
        let accountID: UUID
        let amount: Double
        let date: Date
        let kind: String
        let transactionID: UUID?
    }

    let selectedMonth: Date
    let now: Date
    let transactions: [Transaction]
    let payments: [Payment]
    let exclusions: [Exclusion]
    let accounts: [Account]
    let movements: [Movement]
    var reconciledTotal: Double? = nil
}

struct CurrentAccountPlanningResult: Sendable, Equatable {
    let monthUnpaidExpenses: Double
    let monthRemainingCalculation: MonthRemainingCalculation
}

enum CurrentAccountCardCalculator {
    nonisolated static func calculate(_ snapshot: CurrentAccountCardSnapshot) -> CurrentAccountPlanningResult {
        let engine = Engine(snapshot: snapshot)
        return CurrentAccountPlanningResult(
            monthUnpaidExpenses: engine.monthSummary(in: snapshot.selectedMonth).unpaid,
            monthRemainingCalculation: engine.remainingCalculation()
        )
    }

    private struct Summary {
        let income: Double
        let unpaid: Double
    }

    private struct ReceiptKey: Hashable {
        let transactionID: UUID
        let day: Date
    }

    private struct Engine {
        let snapshot: CurrentAccountCardSnapshot
        let calendar = Calendar.current

        func remainingCalculation() -> MonthRemainingCalculation {
            let currentMonth = monthStart(snapshot.now)
            let selectedMonth = monthStart(snapshot.selectedMonth)
            guard let maximumMonth = calendar.date(byAdding: .month, value: 2, to: currentMonth),
                  selectedMonth >= currentMonth,
                  selectedMonth <= maximumMonth
            else {
                return MonthRemainingCalculation(base: 0, income: 0, unpaidExpenses: 0)
            }

            let totalBalance = snapshot.reconciledTotal ?? (snapshot.accounts.isEmpty
                ? legacyAvailableBalance(until: snapshot.now)
                : snapshot.accounts.reduce(0) { $0 + $1.initialBalance }
                    + snapshot.movements.reduce(0) { total, movement in
                        snapshot.accounts.contains { $0.id == movement.accountID }
                            ? total + movement.amount
                            : total
                    })
            let byID = Dictionary(uniqueKeysWithValues: snapshot.transactions.map { ($0.id, $0) })
            let reserved = snapshot.movements.reduce(0.0) { total, movement in
                guard movement.kind == "income", movement.date <= snapshot.now,
                      let id = movement.transactionID, let transaction = byID[id],
                      budgetMonth(for: transaction, receivedMonth: movement.date) > currentMonth
                else { return total }
                return total + movement.amount
            }
            let receipts = Set(snapshot.movements.compactMap { movement -> ReceiptKey? in
                guard movement.kind == "income", let id = movement.transactionID else { return nil }
                return ReceiptKey(transactionID: id, day: calendar.startOfDay(for: movement.date))
            })
            let pendingIncome = visibleTransactions(in: currentMonth)
                .filter { $0.kind == "income" && budgetMonth(for: $0, receivedMonth: currentMonth) == currentMonth }
                .reduce(0.0) { total, transaction in
                    total + occurrenceDays(for: transaction, in: currentMonth).reduce(0.0) { subtotal, day in
                        let date = calendar.startOfDay(for: date(in: currentMonth, day: day))
                        guard !receipts.contains(ReceiptKey(transactionID: transaction.id, day: date)) else { return subtotal }
                        return subtotal + scheduledAmount(for: transaction, in: currentMonth, occurrenceDay: transaction.recurrence == "weekly" ? day : nil)
                    }
                }

            var result = MonthRemainingCalculation(
                base: totalBalance - reserved,
                income: pendingIncome,
                unpaidExpenses: monthSummary(in: currentMonth).unpaid
            )
            var projected = calendar.date(byAdding: .month, value: 1, to: currentMonth).map(monthStart)
            while let month = projected, month <= selectedMonth {
                let summary = monthSummary(in: month)
                result = MonthRemainingCalculation(base: result.result, income: summary.income, unpaidExpenses: summary.unpaid)
                projected = calendar.date(byAdding: .month, value: 1, to: month).map(monthStart)
            }
            return result
        }

        func monthSummary(in rawMonth: Date) -> Summary {
            let month = monthStart(rawMonth)
            let visible = visibleTransactions(in: month)
            let income = incomeOccurrences(budgetedIn: month).reduce(0.0) { $0 + scheduledAmount(for: $1, in: month) }
            let unpaid = visible.filter { $0.kind == "expense" }.reduce(0.0) {
                $0 + max(scheduledAmount(for: $1, in: month) - paidAmount(for: $1, in: month), 0)
            }
            return Summary(income: income, unpaid: unpaid)
        }

        func incomeOccurrences(budgetedIn budgetMonth: Date) -> [CurrentAccountCardSnapshot.Transaction] {
            guard let first = snapshot.transactions.filter({ $0.kind == "income" }).map({ monthStart($0.monthStart) }).min() else { return [] }
            return months(from: first, through: budgetMonth).flatMap { receivedMonth in
                visibleTransactions(in: receivedMonth).filter {
                    $0.kind == "income" && self.budgetMonth(for: $0, receivedMonth: receivedMonth) == monthStart(budgetMonth)
                }
            }
        }

        func visibleTransactions(in month: Date) -> [CurrentAccountCardSnapshot.Transaction] {
            snapshot.transactions.filter { occurs($0, in: month) && !occurrenceDays(for: $0, in: month).isEmpty }
        }

        func occurs(_ transaction: CurrentAccountCardSnapshot.Transaction, in rawMonth: Date) -> Bool {
            let month = monthStart(rawMonth)
            if transaction.recurrenceDisabledFromMonthStart.map({ month >= monthStart($0) }) == true { return false }
            if transaction.recurrenceEndMonthStart.map({ month >= monthStart($0) }) == true { return false }
            if isExcluded(transaction.id, month: month, occurrenceDay: nil) { return false }
            let activation = monthStart(transaction.monthStart)
            switch transaction.recurrence {
            case "weekly", "monthly": return month >= activation
            case "quarterly", "semiannual", "annual":
                guard month >= activation else { return false }
                let interval = transaction.recurrence == "quarterly" ? 3 : transaction.recurrence == "semiannual" ? 6 : 12
                let anchor = transaction.recurrenceMonth > 0 ? transaction.recurrenceMonth : calendar.component(.month, from: activation)
                return ((calendar.component(.month, from: month) - anchor + 12) % 12).isMultiple(of: interval)
            case "yearlyMonth":
                return month >= activation && calendar.component(.month, from: month) == transaction.recurrenceMonth
            default: return month == activation
            }
        }

        func occurrenceDays(for transaction: CurrentAccountCardSnapshot.Transaction, in rawMonth: Date) -> [Int] {
            let month = monthStart(rawMonth)
            var days: [Int]
            if transaction.recurrence == "weekly" {
                let weekday = min(max(transaction.day, 1), 7)
                days = (1...daysInMonth(month)).filter { calendar.component(.weekday, from: date(in: month, day: $0)) == weekday }
            } else {
                days = [transaction.day <= 0 ? 1 : min(transaction.day, daysInMonth(month))]
            }
            if month == monthStart(transaction.monthStart) {
                let activationDay = calendar.component(.day, from: transaction.monthStart)
                days = days.filter { $0 >= activationDay }
            }
            return days.filter { !isExcluded(transaction.id, month: month, occurrenceDay: transaction.recurrence == "weekly" ? $0 : nil) }
        }

        func scheduledAmount(for transaction: CurrentAccountCardSnapshot.Transaction, in month: Date, occurrenceDay: Int? = nil) -> Double {
            if transaction.recurrence == "weekly" {
                return occurrenceDay == nil ? transaction.amount * Double(occurrenceDays(for: transaction, in: month).count) : transaction.amount
            }
            return transaction.amount
        }

        func paidAmount(for transaction: CurrentAccountCardSnapshot.Transaction, in month: Date) -> Double {
            guard transaction.kind == "expense" else { return 0 }
            if transaction.recurrence == "weekly" {
                return occurrenceDays(for: transaction, in: month).reduce(0) { $0 + paidAmount(for: transaction, in: month, occurrenceDay: $1) }
            }
            return paidAmount(for: transaction, in: month, occurrenceDay: nil)
        }

        func paidAmount(for transaction: CurrentAccountCardSnapshot.Transaction, in month: Date, occurrenceDay: Int?) -> Double {
            let scheduled = scheduledAmount(for: transaction, in: month, occurrenceDay: occurrenceDay)
            let relevant = snapshot.payments.filter { $0.transactionID == transaction.id && monthStart($0.monthStart) == monthStart(month) }
            if transaction.recurrence == "weekly", let occurrenceDay {
                let exact = relevant.filter { $0.occurrenceDay == occurrenceDay }.reduce(0.0) { $0 + ($1.amountPaid ?? scheduled) }
                let fullScheduled = scheduledAmount(for: transaction, in: month)
                let legacy = relevant.filter { $0.occurrenceDay == nil }.reduce(0.0) { $0 + ($1.amountPaid ?? fullScheduled) }
                let earlier = occurrenceDays(for: transaction, in: month).filter { $0 < occurrenceDay }.reduce(0.0) { $0 + scheduledAmount(for: transaction, in: month, occurrenceDay: $1) }
                return min(exact + min(max(legacy - earlier, 0), scheduled), scheduled)
            }
            return min(relevant.reduce(0.0) { $0 + ($1.amountPaid ?? scheduled) }, scheduled)
        }

        func legacyAvailableBalance(until now: Date) -> Double {
            guard let first = snapshot.transactions.map({ monthStart($0.monthStart) }).min() else { return 0 }
            let today = calendar.component(.day, from: now)
            return months(from: first, through: monthStart(now)).reduce(0.0) { balance, month in
                let limit = month == monthStart(now) ? today : daysInMonth(month)
                return visibleTransactions(in: month).reduce(balance) { value, transaction in
                    if transaction.kind == "income" {
                        let amount = occurrenceDays(for: transaction, in: month).filter { $0 <= limit }.reduce(0.0) {
                            $0 + scheduledAmount(for: transaction, in: month, occurrenceDay: transaction.recurrence == "weekly" ? $1 : nil)
                        }
                        return value + amount
                    }
                    return value - paidAmount(for: transaction, in: month)
                }
            }
        }

        func budgetMonth(for transaction: CurrentAccountCardSnapshot.Transaction, receivedMonth: Date) -> Date {
            switch transaction.budgetAllocation {
            case "nextMonth": return calendar.date(byAdding: .month, value: 1, to: monthStart(receivedMonth)).map(monthStart) ?? monthStart(receivedMonth)
            case "custom": return transaction.budgetMonthStart.map(monthStart) ?? monthStart(receivedMonth)
            default: return monthStart(receivedMonth)
            }
        }

        func isExcluded(_ id: UUID, month: Date, occurrenceDay: Int?) -> Bool {
            snapshot.exclusions.contains { $0.transactionID == id && monthStart($0.monthStart) == monthStart(month) && ($0.occurrenceDay == nil || $0.occurrenceDay == occurrenceDay) }
        }

        func months(from first: Date, through last: Date) -> [Date] {
            var result: [Date] = []
            var month = monthStart(first)
            let end = monthStart(last)
            while month <= end {
                result.append(month)
                guard let next = calendar.date(byAdding: .month, value: 1, to: month) else { break }
                month = monthStart(next)
            }
            return result
        }

        func monthStart(_ date: Date) -> Date {
            calendar.date(from: calendar.dateComponents([.year, .month], from: date)) ?? date
        }

        func daysInMonth(_ date: Date) -> Int { calendar.range(of: .day, in: .month, for: date)?.count ?? 31 }

        func date(in month: Date, day: Int) -> Date {
            var components = calendar.dateComponents([.year, .month], from: month)
            components.day = min(max(day, 1), daysInMonth(month))
            return calendar.date(from: components) ?? month
        }
    }
}
