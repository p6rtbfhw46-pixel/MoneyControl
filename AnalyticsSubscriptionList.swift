import SwiftUI

extension RecurringTransactionV2 {
    var isSubscriptionPlan: Bool {
        let type = expenseName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let label = type.isEmpty ? descriptionText : type
        return label.localizedCaseInsensitiveContains("subscr")
    }
}

struct SubscriptionCost {
    let annual: Decimal
    var monthly: Decimal { annual / 12 }

    init(_ plans: [RecurringTransactionV2], year: Int = Calendar.current.component(.year, from: .now)) {
        annual = plans.reduce(Decimal.zero) { total, plan in
            let count: Int
            switch plan.recurrence {
            case .weekly:
                let calendar = Calendar.current
                let weekday = plan.occurrenceWeekday ?? calendar.component(.weekday, from: plan.startsAt)
                let first = Date.monthStart(month: 1, year: year)
                let offset = (weekday - calendar.component(.weekday, from: first) + 7) % 7
                let days = calendar.range(of: .day, in: .year, for: first)?.count ?? 365
                count = 1 + (days - 1 - offset) / 7
            case .monthly: count = 12
            case .quarterly: count = 4
            case .semiannual: count = 2
            case .annual, .yearlyMonth: count = 1
            case nil: return total
            }
            let money = MoneyV2Value(minorUnits: plan.amountMinorUnits, currencyCode: plan.currencyCode,
                                     minorUnitScale: plan.minorUnitScale)
            return total + money.decimalValue * Decimal(count)
        }
    }
}

struct AnalyticsSubscriptionList: View {
    let transactions: [RecurringTransactionV2]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if transactions.isEmpty {
                ContentUnavailableView(
                    AppStrings.text(.noListData),
                    systemImage: "list.bullet.rectangle"
                )
                .foregroundStyle(AppPalette.background)
                .frame(maxWidth: .infinity, minHeight: 180)
            } else {
                ForEach(transactions) { transaction in
                    AnalyticsRow(
                        icon: ExpenseTypeIcon.name(for: AppStrings.text(.subscriptionsThisMonth)),
                        title: transaction.descriptionText.isEmpty ? AppStrings.text(.subscriptionsThisMonth) : transaction.descriptionText,
                        subtitle: subtitle(for: transaction),
                        value: NSDecimalNumber(decimal: MoneyV2Value(minorUnits: transaction.amountMinorUnits, currencyCode: transaction.currencyCode, minorUnitScale: transaction.minorUnitScale).decimalValue).doubleValue.currencyText,
                        tint: AppPalette.primary
                    )
                }
            }
        }
    }

    private func subtitle(for transaction: RecurringTransactionV2) -> String {
        var parts = [String]()
        if let recurrence = transaction.recurrence {
            parts.append(recurrence.title)
        }
        if transaction.recurrence == .weekly, let weekday = transaction.occurrenceWeekday {
            parts.append(Date.weekdayName(for: min(7, max(1, weekday))))
        } else if let day = transaction.occurrenceDay, day > 0 {
            parts.append("\(AppStrings.text(.day)) \(day)")
        }
        if transaction.recurrence == .annual {
            parts.append(Date.monthName(forMonthNumber: transaction.startsAt.monthNumber))
        }
        return parts.joined(separator: " - ")
    }
}

func analyticsTransactionTitle(for transaction: MoneyTransaction) -> String {
    let trimmedTitle = transaction.title.trimmingCharacters(in: .whitespacesAndNewlines)
    return trimmedTitle.isEmpty ? transaction.displayName : trimmedTitle
}
