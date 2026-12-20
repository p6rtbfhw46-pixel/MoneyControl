import SwiftUI

struct CurrentAccountV2CalendarDayView: View {
    let date: Date
    let rows: [CurrentAccountV2CalendarRow]
    let periodKey: Int
    let onEdit: (UUID) -> Void
    let onPay: (UUID) -> Void
    let onDelete: (UUID) -> Void
    @State private var expanded: UUID?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(date.formatted(.dateTime.day().month(.wide).locale(Locale(identifier: AppStrings.currentLocaleIdentifier))))
                    .font(.headline.bold())
                    .foregroundStyle(AppPalette.background)
                let unit = rows.count == 1 ? AppStrings.localized("registo", "transaction") : AppStrings.localized("registos", "transactions")
                Text("\(rows.count) \(unit)")
                    .font(.caption)
                    .foregroundStyle(AppPalette.mutedText)
            }
            if rows.isEmpty {
                ContentUnavailableView(AppStrings.text(.noTransactions), systemImage: "calendar",
                                       description: Text(AppStrings.text(.noTransactionsDescription)))
                    .frame(height: 180)
            } else {
                ScrollView {
                    LazyVStack(spacing: 10) {
                        ForEach(rows) { item in
                            CalendarTransactionCard(row: item.row, periodKey: periodKey, expanded: $expanded,
                                                    onEdit: onEdit, onPay: onPay, onDelete: onDelete)
                        }
                    }
                }
                .frame(idealHeight: min(CGFloat(rows.count) * 112 + (expanded == nil ? 0 : 160), 460), maxHeight: 460)
            }
        }
        .padding(14)
        .frame(idealWidth: 448)
        .background(AppPalette.appBackground)
    }
}
