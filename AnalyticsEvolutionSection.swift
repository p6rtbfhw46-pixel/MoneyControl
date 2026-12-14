import SwiftUI

struct AnalyticsEvolutionSection: View {
    @Binding var selectedKind: LightweightEvolutionKind
    @Binding var expandedMarkerID: Date?

    let points: [LightweightEvolutionPoint]
    let isLoading: Bool
    let currentValue: String
    let maximumValue: String
    let monthEndValue: String
    let savingsPoints: [LightweightEvolutionPoint]
    let savingsValue: String
    let creditPoints: [LightweightEvolutionPoint]
    let creditValue: String
    private var hasChartData: Bool {
        points.contains { abs($0.value) > 0.009 }
    }

    private var showsMiniSummaries: Bool {
        !savingsPoints.isEmpty && !creditPoints.isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            kindSelector

            if isLoading {
                ProgressView(AppStrings.text(.temporalEvolutionLoading))
                    .tint(selectedKind.tint)
                    .frame(maxWidth: .infinity, minHeight: 180)
            } else if points.isEmpty {
                Text(AppStrings.text(.temporalEvolutionUnavailable))
                    .foregroundStyle(AppPalette.mutedText)
                    .frame(maxWidth: .infinity, minHeight: 120)
            } else {
                metrics
                chartContent
            }
        }
        .padding()
        .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 16))
        .shadow(color: AppPalette.background.opacity(0.06), radius: 12, y: 6)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(AppStrings.text(.temporalEvolution))
                .font(.headline.bold())
                .foregroundStyle(AppPalette.background)

            Text(AppStrings.text(.temporalEvolutionSubtitle))
                .font(.caption)
                .foregroundStyle(AppPalette.mutedText)
        }
    }

    private var kindSelector: some View {
        HStack(spacing: 8) {
            ForEach(LightweightEvolutionKind.allCases) { kind in
                AnalyticsEvolutionSegment(
                    kind: kind,
                    isSelected: selectedKind == kind
                ) {
                    withAnimation(.snappy) {
                        expandedMarkerID = nil
                        selectedKind = kind
                    }
                }
            }
        }
    }

    private var metrics: some View {
        HStack(alignment: .top, spacing: 14) {
            AnalyticsEvolutionMetric(
                icon: selectedKind.systemImage,
                title: selectedKind.currentMetricTitle,
                value: currentValue,
                tint: selectedKind.tint
            )
            AnalyticsEvolutionMetric(
                icon: "chart.line.uptrend.xyaxis",
                title: AppStrings.text(.maximum),
                value: maximumValue,
                tint: selectedKind.tint
            )
            AnalyticsEvolutionMetric(
                icon: "calendar.badge.clock",
                title: AppStrings.text(.expectedEndOfMonth),
                value: monthEndValue,
                tint: selectedKind.tint
            )
        }
    }

    @ViewBuilder
    private var chartContent: some View {
        if hasChartData {
            AnalyticsEvolutionLegend(kind: selectedKind)

            if let point = points.first(where: { $0.id == expandedMarkerID }) ?? points.first(where: { Calendar.current.isDateInToday($0.month) }) {
                HStack {
                    Text(point.month.formatted(date: .abbreviated, time: .omitted))
                        .accessibilityIdentifier("evolution.date")
                    Text(AppStrings.text(point.month > Date() ? .forecast : .history))
                        .foregroundStyle(AppPalette.mutedText)
                    Spacer()
                    Text(point.value.currencyText).monospacedDigit().bold()
                        .accessibilityIdentifier("evolution.amount")
                }
                .font(.subheadline)
                .foregroundStyle(AppPalette.background)
                .padding(10)
                .background(selectedKind.tint.opacity(0.09), in: RoundedRectangle(cornerRadius: 10))
            }

            AnalyticsEvolutionChart(
                points: points,
                kind: selectedKind,
                today: Date(),
                expandedMarkerID: $expandedMarkerID
            )
            .id(selectedKind)
            .frame(height: 220)

            Text(AppStrings.currentLanguage == .portuguese
                 ? "A previsão inclui o que falta pagar ou receber. Os valores flexíveis e vencidos deste mês entram no fim do mês."
                 : "The forecast includes outstanding amounts. Flexible and overdue items for this month are included at month-end.")
                .font(.caption2)
                .foregroundStyle(AppPalette.mutedText)

            if showsMiniSummaries {
                AnalyticsEvolutionMiniSummaries(
                    savingsPoints: savingsPoints,
                    savingsValue: savingsValue,
                    creditPoints: creditPoints,
                    creditValue: creditValue
                )
            }
        } else {
            Text(AppStrings.text(.temporalEvolutionNoData))
                .font(.subheadline)
                .foregroundStyle(AppPalette.mutedText)
                .frame(maxWidth: .infinity, minHeight: 120)
                .multilineTextAlignment(.center)
        }
    }
}
