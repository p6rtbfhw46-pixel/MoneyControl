import SwiftUI

/// Grelha de calendário alimentada exclusivamente por ocorrências V2 materializadas.
struct CurrentAccountV2CalendarView: View {
    let month: Date
    let today: Date
    let days: [Int?]
    let weekdaySymbols: [String]
    let presentation: CurrentAccountV2DisplayState
    let onDaySelect: (Int) -> Void
    let onSelect: (UUID) -> Void
    let onEdit: (UUID) -> Void
    let onPay: (UUID) -> Void

    private var rowsByDay: [Int: [CurrentAccountV2CalendarRow]] {
        CurrentAccountV2CalendarData.rowsByDay(rows: presentation.rows)
    }

    var body: some View {
        VStack(spacing: 0) {
            LazyVGrid(
                columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7),
                spacing: 4
            ) {
                ForEach(weekdaySymbols, id: \.self) { symbol in
                    Text(symbol)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 4)
                }

                ForEach(Array(days.enumerated()), id: \.offset) { _, day in
                    dayCell(day)
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 8)

            Spacer(minLength: 0)
        }
        .background(AppPalette.appBackground)
    }

    @ViewBuilder
    private func dayCell(_ day: Int?) -> some View {
        if let day {
            let rows = rowsByDay[day] ?? []
            VStack(alignment: .leading, spacing: 4) {
                Text(String(day))
                    .font(.caption.weight(isToday(day) ? .bold : .regular))
                    .foregroundStyle(isToday(day) ? AppPalette.primary : .primary)
                    .frame(maxWidth: .infinity, alignment: .leading)

                ForEach(rows.prefix(3)) { row in
                    Button {
                        onSelect(row.id)
                    } label: {
                        HStack(spacing: 3) {
                            Circle()
                                .fill(row.kind == "income" ? Color.green : Color.red)
                                .frame(width: 5, height: 5)
                            Text(row.title)
                                .font(.caption2)
                                .lineLimit(1)
                            Spacer(minLength: 0)
                        }
                        .foregroundStyle(.primary)
                    }
                    .buttonStyle(.plain)
                    .contextMenu {
                        if row.status != "paid" && row.status != "received" {
                            Button {
                                onPay(row.id)
                            } label: {
                                Label(AppStrings.text(.pay), systemImage: "checkmark.circle")
                            }
                        }
                        Button {
                            onEdit(row.id)
                        } label: {
                            Label(AppStrings.text(.editPrefix), systemImage: "pencil")
                        }
                    }
                }

                if rows.count > 3 {
                    Text("+\(rows.count - 3)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 0)
            }
            .padding(6)
            .frame(minHeight: 76, alignment: .topLeading)
            .background(Color.white.opacity(0.65))
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .contentShape(Rectangle())
            .onTapGesture {
                onDaySelect(day)
            }
        } else {
            Color.clear
                .frame(minHeight: 76)
        }
    }

    private func isToday(_ day: Int) -> Bool {
        let calendar = Calendar.current
        return calendar.component(.day, from: today) == day
            && calendar.component(.month, from: today) == calendar.component(.month, from: month)
            && calendar.component(.year, from: today) == calendar.component(.year, from: month)
    }
}
