import SwiftUI

/// iPad calendar. Only the selected month's materialized V2 occurrences are grouped.
struct CurrentAccountV2CalendarView: View {
    let month: Date
    let today: Date
    let days: [Int?]
    let weekdaySymbols: [String]
    let presentation: CurrentAccountV2DisplayState
    let onEdit: (UUID) -> Void
    let onPay: (UUID) -> Void
    let onDelete: (UUID) -> Void

    var body: some View {
        let grouped = CurrentAccountV2CalendarData.rowsByDay(rows: presentation.rows)
        ScrollView {
            VStack(spacing: 10) {
                CurrentAccountCalendarWeekdayHeader(symbols: weekdaySymbols)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 7), spacing: 8) {
                    ForEach(days.enumerated(), id: \.offset) { _, day in
                        if let day {
                            let date = month.date(day: day)
                            CalendarDayCell(day: day, date: date, isToday: Calendar.current.isDate(date, inSameDayAs: today),
                                            rows: grouped[day] ?? [], periodKey: presentation.periodKey,
                                            onEdit: onEdit, onPay: onPay, onDelete: onDelete)
                        } else {
                            Color.clear.frame(minHeight: 144)
                        }
                    }
                }
            }
            .padding(.horizontal)
            .padding(.top, 4)
            .padding(.bottom, 18)
        }
        .accessibilityIdentifier("calendar.grid")
    }
}

private struct CalendarDayCell: View {
    let day: Int
    let date: Date
    let isToday: Bool
    let rows: [CurrentAccountV2CalendarRow]
    let periodKey: Int
    let onEdit: (UUID) -> Void
    let onPay: (UUID) -> Void
    let onDelete: (UUID) -> Void
    @State private var showsDay = false
    @State private var selected: CurrentAccountV2CalendarRow?

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Button { showsDay = true } label: {
                CurrentAccountCalendarDayLabel(day: day, isToday: isToday)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .accessibilityIdentifier("calendar.day.\(day)")
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 24), spacing: 4)], alignment: .leading, spacing: 5) {
                ForEach(rows.prefix(9)) { item in
                    let row = item.row
                    let color = row.isIncome ? AppPalette.positive : ExpenseCategory(rawValue: row.category ?? "")?.color ?? AppPalette.primary
                    Button { selected = item } label: {
                        CurrentAccountCalendarTransactionLabel(
                            icon: row.isIncome ? "banknote.fill" : ExpenseTypeIcon.name(for: row.expenseName ?? row.title),
                            textColor: color,
                            backgroundColor: row.isIncome ? AppPalette.mintSurface : color.opacity(0.18),
                            statusColor: row.isPaidOrReceived ? AppPalette.positive : AppPalette.primary
                        )
                    }
                    .accessibilityLabel(row.title)
                    .accessibilityValue(NSDecimalNumber(decimal: row.amount).doubleValue.currencyText)
                }
                if rows.count > 9 {
                    Button { showsDay = true } label: {
                        CurrentAccountCalendarMoreLabel(hiddenCount: rows.count - 9)
                    }
                    .accessibilityIdentifier("calendar.more.\(day)")
                }
            }
            .frame(maxWidth: 84)
            Spacer(minLength: 0)
        }
        .buttonStyle(.plain)
        .padding(.vertical, 7)
        .padding(.horizontal, 3)
        .frame(maxWidth: .infinity, minHeight: 144, maxHeight: .infinity, alignment: .topLeading)
        .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 12))
        .overlay {
            RoundedRectangle(cornerRadius: 12)
                .stroke(isToday ? AppPalette.primary.opacity(0.45) : AppPalette.separator, lineWidth: 1)
                .allowsHitTesting(false)
        }
        .popover(isPresented: $showsDay) {
            CurrentAccountV2CalendarDayView(date: date, rows: rows, periodKey: periodKey,
                                            onEdit: onEdit, onPay: onPay, onDelete: onDelete)
                .presentationCompactAdaptation(.popover)
        }
        .popover(item: $selected) { item in
            CurrentAccountV2CalendarDetailView(row: item.row, periodKey: periodKey,
                                               onEdit: onEdit, onPay: onPay, onDelete: onDelete)
                .presentationCompactAdaptation(.popover)
        }
    }
}
