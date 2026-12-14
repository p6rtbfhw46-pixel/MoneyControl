import SwiftUI

extension RecurringTransactionV2 {
    var isSubscriptionPlan: Bool {
        let type = expenseName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let label = type.isEmpty ? descriptionText : type
        return label.localizedCaseInsensitiveContains("subscr")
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
        let dateStyle = Date.FormatStyle(date: .abbreviated, time: .omitted)
            .locale(Locale(identifier: AppStrings.currentLocaleIdentifier))
        var parts = [transaction.startsAt.formatted(dateStyle)]
        if let recurrence = transaction.recurrence {
            parts.append(recurrence.title)
        }
        if let day = transaction.occurrenceDay {
            parts.append("\(AppStrings.text(.day)) \(day)")
        }
        return parts.joined(separator: " - ")
    }
}

func analyticsTransactionTitle(for transaction: MoneyTransaction) -> String {
    let trimmedTitle = transaction.title.trimmingCharacters(in: .whitespacesAndNewlines)
    return trimmedTitle.isEmpty ? transaction.displayName : trimmedTitle
}
