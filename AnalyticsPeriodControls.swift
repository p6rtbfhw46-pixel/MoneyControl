import SwiftUI

struct AnalyticsPeriodControls: View {
    @Binding var period: AnalyticsPeriod
    @Binding var selectedMonthOffset: Int
    @Binding var selectedYear: Int
    let years: [Int]

    let monthOffsets: [Int]
    let selectedMonth: Date

    var body: some View {
        VStack(spacing: 10) {
            AnalyticsPeriodPicker(selection: $period)
            .tutorialTarget(.analyticsMonthYearPeriod)

            if period == .month || !years.isEmpty {
                HStack(spacing: 12) {
                    periodArrow(systemImage: "chevron.left", step: -1)
                    Text(period == .month ? selectedMonth.monthTitle : String(selectedYear))
                        .font(.subheadline.bold())
                        .foregroundStyle(AppPalette.background)
                        .frame(maxWidth: .infinity)
                    periodArrow(systemImage: "chevron.right", step: 1)
                }
            }
        }
    }

    private func periodArrow(systemImage: String, step: Int) -> some View {
        let options = period == .month ? monthOffsets : years
        let selected = period == .month ? $selectedMonthOffset : $selectedYear
        let target = (options.firstIndex(of: selected.wrappedValue) ?? 0) + step
        let enabled = options.indices.contains(target)
        return monthArrowButton(systemImage: systemImage) {
            guard enabled else { return }
            withAnimation(.snappy) { selected.wrappedValue = options[target] }
        }
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.35)
        .accessibilityIdentifier(step < 0 ? "analytics.previousPeriod" : "analytics.nextPeriod")
    }

    private func monthArrowButton(
        systemImage: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.headline.weight(.semibold))
                .foregroundStyle(AppPalette.primary)
                .frame(width: 38, height: 34)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }


}

struct AnalyticsExpenseTabPicker: View {
    @Binding var selection: AnalyticsExpenseTab

    var body: some View {
        Picker("", selection: $selection) {
            Text(AppStrings.text(.whereSpent)).tag(AnalyticsExpenseTab.whereSpent)
            Text(AppStrings.text(.budgetRule)).tag(AnalyticsExpenseTab.budgetRule)
        }
        .pickerStyle(.segmented)
        .tint(AppPalette.background)
    }
}

struct AnalyticsPhoneTabPicker: View {
    @Binding var selection: AnalyticsSidebarTab

    let tabs: [AnalyticsSidebarTab]

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(tabs) { tab in
                    let isSelected = selection == tab

                    Button {
                        selection = tab
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: tab.systemImage)
                                .font(.caption.weight(.bold))

                            Text(title(for: tab))
                                .font(.caption.weight(.semibold))
                                .lineLimit(1)
                        }
                        .foregroundStyle(isSelected ? AppPalette.surface : AppPalette.background)
                        .padding(.horizontal, 12)
                        .frame(height: 38)
                        .background(
                            isSelected ? AppPalette.background : AppPalette.surface,
                            in: Capsule()
                        )
                        .overlay {
                            Capsule()
                                .stroke(
                                    AppPalette.separator.opacity(isSelected ? 0 : 0.7),
                                    lineWidth: 1
                                )
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 2)
        }
    }

    private func title(for tab: AnalyticsSidebarTab) -> String {
        switch tab {
        case .summaries:
            "Insights"
        default:
            tab.title
        }
    }
}

struct AnalyticsMonthYearExpenseCard<Content: View>: View {
    @Binding var period: AnalyticsPeriod
    @Binding var selectedMonthOffset: Int
    @Binding var selectedYear: Int
    let years: [Int]
    @Binding var selectedExpenseTab: AnalyticsExpenseTab

    let title: String
    let total: Double
    let monthOffsets: [Int]
    let selectedMonth: Date
    let content: Content

    init(
        title: String,
        total: Double,
        period: Binding<AnalyticsPeriod>,
        selectedMonthOffset: Binding<Int>,
        selectedYear: Binding<Int>,
        years: [Int],
        selectedExpenseTab: Binding<AnalyticsExpenseTab>,
        monthOffsets: [Int],
        selectedMonth: Date,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.total = total
        self._period = period
        self._selectedMonthOffset = selectedMonthOffset
        self._selectedYear = selectedYear
        self.years = years
        self._selectedExpenseTab = selectedExpenseTab
        self.monthOffsets = monthOffsets
        self.selectedMonth = selectedMonth
        self.content = content()
    }

    var body: some View {
        AnalyticsChartCard(title: title, total: total) {
            VStack(alignment: .leading, spacing: 14) {
                AnalyticsPeriodControls(
                    period: $period,
                    selectedMonthOffset: $selectedMonthOffset,
                    selectedYear: $selectedYear,
                    years: years,
                    monthOffsets: monthOffsets,
                    selectedMonth: selectedMonth
                )
                AnalyticsExpenseTabPicker(selection: $selectedExpenseTab)
                .tutorialTarget(.analyticsMonthYearBreakdown)
                content
            }
        }
    }
}
