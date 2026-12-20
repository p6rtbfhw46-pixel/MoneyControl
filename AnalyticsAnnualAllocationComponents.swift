import SwiftUI
import Charts

struct SavingsReinforcement {
    struct Month: Identifiable {
        let detail: SavingsPotentialMonthDetail
        let excluded: Bool
        let extra: Decimal
        let cumulative: Decimal
        var id: Date { detail.month }
    }

    let months: [Month]
    var total: Decimal { months.last?.cumulative ?? 0 }

    init(details: [SavingsPotentialMonthDetail], percent: Int, excluded: Set<Int>) {
        var sum = Decimal.zero
        months = details.map { detail in
            let skip = excluded.contains(detail.month.monthNumber)
            let remaining = max(0, Decimal(detail.income) - Decimal(detail.expenses))
            var value = skip ? 0 : remaining * Decimal(percent) / 100
            var extra = Decimal.zero
            NSDecimalRound(&extra, &value, 2, .bankers)
            sum += extra
            return Month(detail: detail, excluded: skip, extra: extra, cumulative: sum)
        }
    }

    func firstMonth(reaching gap: Decimal) -> Date? {
        guard gap > 0 else { return nil }
        return months.first { $0.cumulative >= gap }?.id
    }
}

private func savingCash(_ amount: Decimal) -> String {
    NSDecimalNumber(decimal: amount).doubleValue.currencyText
}

struct AnnualAllocationSimulationCard: View {
    let details: [SavingsPotentialMonthDetail]
    let accounts: [ManagementV2AssetRow]
    let total: Double
    @AppStorage("savingsForecast.percent", store: MoneyControlApp.setupPreferences) private var percent = 25
    @AppStorage("savingsForecast.excluded", store: MoneyControlApp.setupPreferences) private var mask = 0
    @AppStorage("savingsForecast.destination", store: MoneyControlApp.setupPreferences) private var destination = ""
    @State private var showsMonths = false
    @State private var showDetails = false
    private let tint = AppPalette.savings
    private var excluded: Set<Int> {
        get { Set((1...12).filter { mask & (1 << $0) != 0 }) }
        nonmutating set { mask = newValue.reduce(0) { $0 | (1 << $1) } }
    }
    private var selected: ManagementV2AssetRow? {
        accounts.first { $0.id.uuidString == destination }
    }
    private func title(_ account: ManagementV2AssetRow) -> String {
        let detail = account.details?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return detail.isEmpty || detail == account.name ? account.name : account.name + " · " + detail
    }

    var body: some View {
        let plan = SavingsReinforcement(details: details, percent: percent, excluded: excluded)
        let opening = selected?.balance.decimalValue ?? Decimal(total)
        let name = selected.map(title) ?? AppStrings.text(.annualSimulationTotal)
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                Image(systemName: "banknote.fill").font(.title2).foregroundStyle(tint)
                    .frame(width: 44, height: 44)
                    .background(tint.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
                VStack(alignment: .leading, spacing: 4) {
                    Text(AppStrings.text(.annualSimulationSavingsTitle)).font(.headline)
                    Text(AppStrings.localized("Escolha quanto do remanescente mensal quer poupar num ano simulado.",
                                              "Choose how much of your monthly surplus to save in a sample year."))
                        .font(.subheadline).foregroundStyle(AppPalette.mutedText)
                }
            }
            Picker(AppStrings.localized("Percentagem", "Percentage"), selection: $percent) {
                ForEach([25, 50, 75, 100], id: \.self) { Text("\($0)%").tag($0) }
            }.pickerStyle(.segmented)
            if !accounts.isEmpty {
                Menu {
                    Picker(AppStrings.localized("Poupança", "Savings account"), selection: Binding(
                        get: { selected?.id.uuidString ?? "" }, set: { destination = $0 }
                    )) {
                        Text(AppStrings.text(.annualSimulationTotal)).tag("")
                        ForEach(accounts) { account in Text(title(account)).tag(account.id.uuidString) }
                    }
                } label: {
                    HStack {
                        Image(systemName: "wallet.bifold")
                        Text(name).multilineTextAlignment(.leading)
                        Spacer()
                        Image(systemName: "chevron.up.chevron.down")
                    }
                    .font(.subheadline.bold()).padding(.horizontal, 12).frame(minHeight: 44)
                    .background(AppPalette.appBackground, in: RoundedRectangle(cornerRadius: 12))
                }.accessibilityIdentifier("savings.destination")
            }
            AnnualAllocationMonthSelector(isExpanded: $showsMonths,
                excludedMonths: Binding(get: { excluded }, set: { excluded = $0 }),
                months: details.map(\.month), tint: tint)
            VStack(alignment: .leading, spacing: 7) {
                Text("\(AppStrings.text(.annualSimulationAnnualAllocation)): \(savingCash(plan.total))")
                    .font(.subheadline.bold())
                FinancialFormulaLine(label: AppStrings.text(.annualSimulationCurrentSaved), value: savingCash(opening))
                FinancialFormulaLine(label: AppStrings.text(.annualSimulationProjectedSaved),
                                     value: savingCash(opening + plan.total), emphasized: true)
                if let account = selected, let target = account.limitOrTargetMinorUnits, target > 0 {
                    let goal = MoneyV2Value(minorUnits: target, currencyCode: account.currencyCode, minorUnitScale: 2).decimalValue
                    goalView(plan, goal: goal, opening: opening)
                }
            }.padding(12).background(tint.opacity(0.10), in: RoundedRectangle(cornerRadius: 12))
            Button { showDetails = true } label: {
                HStack {
                    Label(AppStrings.text(.annualSimulationDetailsAccessibility), systemImage: "calendar.badge.clock")
                    Spacer()
                    Image(systemName: "chevron.right")
                }.font(.subheadline.bold()).foregroundStyle(.white)
                    .padding(.horizontal, 14).frame(minHeight: 46)
                    .background(AppPalette.darkBlue, in: RoundedRectangle(cornerRadius: 12))
            }.buttonStyle(.plain)
            if plan.total > 0 {
                Text(AppStrings.localized("Reforço acumulado", "Cumulative contributions")).font(.subheadline.bold())
                Chart(plan.months) { month in
                    BarMark(x: .value("Month", month.id.monthNumber),
                            y: .value("Total", NSDecimalNumber(decimal: month.cumulative).doubleValue))
                        .foregroundStyle(tint.gradient).cornerRadius(4)
                        .accessibilityLabel(Date.monthName(forMonthNumber: month.id.monthNumber))
                        .accessibilityValue(savingCash(month.cumulative))
                }
                .chartXAxis {
                    AxisMarks(values: Array(1...12)) { value in
                        if let n = value.as(Int.self) {
                            AxisValueLabel { Text(String(Date.monthName(forMonthNumber: n).prefix(1))) }
                        }
                    }
                }.frame(height: 155)
            } else {
                Text(excluded.count == 12 ? AppStrings.localized("Inclua pelo menos um mês.", "Include at least one month.")
                     : AppStrings.text(.annualSimulationNoPositiveRemaining)).font(.subheadline)
            }
            Text(AppStrings.localized("De janeiro a dezembro, apenas com receitas e despesas recorrentes. Sem juros nem transferências reais.",
                                      "January to December, using recurring income and expenses only. No interest or actual transfers."))
                .font(.caption).foregroundStyle(AppPalette.mutedText)
        }
        .foregroundStyle(AppPalette.background)
        .padding(16)
        .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 18))
        .overlay { RoundedRectangle(cornerRadius: 18).stroke(tint.opacity(0.35)) }
        .sheet(isPresented: $showDetails) {
            AnnualAllocationDetailsView(name: name, plan: plan, percent: percent) { showDetails = false }
        }
    }

    private func goalView(_ plan: SavingsReinforcement, goal: Decimal, opening: Decimal) -> some View {
        let gap = goal - opening
        return VStack(alignment: .leading, spacing: 6) {
            Divider()
            FinancialFormulaLine(label: AppStrings.localized("Objetivo", "Goal"), value: savingCash(goal))
            ProgressView(value: min(1, max(0, NSDecimalNumber(decimal: (opening + plan.total) / goal).doubleValue))).tint(tint)
            if gap <= 0 {
                Label(AppStrings.localized("Objetivo já atingido", "Goal already reached"), systemImage: "checkmark.seal.fill")
            } else if let date = plan.firstMonth(reaching: gap) {
                Label(AppStrings.localized("Objetivo atingido em ", "Goal reached in ") + Date.monthName(forMonthNumber: date.monthNumber), systemImage: "flag.fill")
            } else {
                Text(AppStrings.localized("Faltariam ", "Still needed ") + savingCash(gap - plan.total))
            }
        }.font(.subheadline.bold())
    }
}

private struct MonthSelectorDisclosureStyle: DisclosureGroupStyle {
    let tint: Color

    func makeBody(configuration: Configuration) -> some View {
        VStack(spacing: 0) {
            Button {
                withAnimation(.snappy) { configuration.isExpanded.toggle() }
            } label: {
                HStack(spacing: 0) {
                    configuration.label
                    Image(systemName: "chevron.down.circle.fill")
                        .font(.title2)
                        .foregroundStyle(tint)
                        .rotationEffect(.degrees(configuration.isExpanded ? 180 : 0))
                        .frame(width: 44, height: 44)
                        .accessibilityHidden(true)
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if configuration.isExpanded {
                configuration.content
            }
        }
    }
}

struct AnnualAllocationMonthSelector: View {
    @Binding var isExpanded: Bool
    @Binding var excludedMonths: Set<Int>

    let months: [Date]
    let tint: Color

    var body: some View {
        DisclosureGroup(isExpanded: $isExpanded) {
            AllocationMonthGrid(excludedMonths: $excludedMonths, months: months, tint: tint)
        } label: {
            Text(AppStrings.text(.annualSimulationMonthsTitle))
                .font(.caption.bold())
                .foregroundStyle(AppPalette.background)
        }
        .disclosureGroupStyle(MonthSelectorDisclosureStyle(tint: tint))
        .tint(tint)
    }

}

struct AllocationMonthGrid: View {
    @Binding var excludedMonths: Set<Int>
    let months: [Date]
    let tint: Color
    var showsRestore = true

    var body: some View {
        if showsRestore && !excludedMonths.isEmpty {
            HStack {
                Spacer()
                Button(AppStrings.text(.annualSimulationRestoreMonths)) {
                    excludedMonths.removeAll()
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(tint)
                .buttonStyle(.plain)
            }
        }

        LazyVGrid(
            columns: [GridItem(.adaptive(minimum: 70), spacing: 8)],
            spacing: 8
        ) {
            ForEach(months, id: \.self) { month in
                monthButton(month)
            }
        }
        .padding(.top, 8)
    }

    private func monthButton(_ month: Date) -> some View {
        let monthNumber = month.monthNumber
        let isExcluded = excludedMonths.contains(monthNumber)
        let monthName = month.formatted(
            .dateTime
                .locale(Locale(identifier: AppStrings.currentLocaleIdentifier))
                .month(.abbreviated)
        ).capitalized
        let accessibilityFormat = isExcluded
            ? AppStrings.text(.annualSimulationMonthExcluded)
            : AppStrings.text(.annualSimulationMonthIncluded)

        return Button {
            if isExcluded {
                excludedMonths.remove(monthNumber)
            } else {
                excludedMonths.insert(monthNumber)
            }
        } label: {
            HStack(spacing: 4) {
                Image(
                    systemName: isExcluded
                        ? "xmark.circle.fill"
                        : "checkmark.circle.fill"
                )
                .font(.caption2)

                Text(monthName)
                    .font(.caption.weight(.semibold))
                    .strikethrough(isExcluded)
                    .lineLimit(1)
            }
            .foregroundStyle(isExcluded ? AppPalette.mutedText : tint)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .background(
                isExcluded ? AppPalette.appBackground : tint.opacity(0.12),
                in: RoundedRectangle(cornerRadius: 9)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 9)
                    .stroke(
                        isExcluded
                            ? AppPalette.mutedText.opacity(0.35)
                            : tint.opacity(0.35),
                        lineWidth: 1
                    )
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(String(format: accessibilityFormat, monthName))
    }
}

struct AnnualAllocationMonthDetailCard: View {
    let month: Date
    let isExcluded: Bool
    let income: Double
    let expenses: Double
    let remaining: Double
    let allocationPercentage: Int
    let appliedValue: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(monthName)
                .font(.headline)
                .foregroundStyle(isExcluded ? AppPalette.mutedText : AppPalette.background)
                .strikethrough(isExcluded)

            if isExcluded {
                Label(
                    AppStrings.text(.annualSimulationExcludedCalculation),
                    systemImage: "xmark.circle.fill"
                )
                .font(.caption.bold())
                .foregroundStyle(AppPalette.primary)
            }

            FinancialFormulaLine(
                label: AppStrings.text(.annualSimulationMonthlyIncome),
                value: income.currencyText
            )
            FinancialFormulaLine(
                label: AppStrings.text(.annualSimulationMonthlyExpenses),
                value: expenses.currencyText
            )
            FinancialFormulaLine(
                label: AppStrings.text(.annualSimulationMonthlyRemaining),
                value: remaining.currencyText
            )

            Divider()

            FinancialFormulaLine(
                label: AppStrings.localized("Reforço mensal", "Monthly contribution") + " (\(allocationPercentage)%)",
                value: appliedValue.currencyText, emphasized: true
            )
            .padding(10)
            .background(AppPalette.savings.opacity(0.1), in: RoundedRectangle(cornerRadius: 10))
        }
        .padding(14)
        .background(
            isExcluded ? AppPalette.appBackground.opacity(0.7) : AppPalette.surface,
            in: RoundedRectangle(cornerRadius: 14)
        )
        .overlay {
            if isExcluded {
                RoundedRectangle(cornerRadius: 14)
                    .stroke(
                        AppPalette.mutedText.opacity(0.35),
                        style: StrokeStyle(lineWidth: 1, dash: [5])
                    )
            }
        }
        .opacity(isExcluded ? 0.72 : 1)
    }

    private var monthName: String {
        month.formatted(
            .dateTime
                .locale(Locale(identifier: AppStrings.currentLocaleIdentifier))
                .month(.wide)
        ).capitalized
    }

}

struct FinancialFormulaLine: View {
    let label: String
    let value: String
    var emphasized = false

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(label)
                .font(emphasized ? .subheadline.bold() : .subheadline)
                .foregroundStyle(emphasized ? AppPalette.background : AppPalette.mutedText)

            Spacer(minLength: 8)

            Text(value)
                .font(
                    emphasized
                        ? .subheadline.bold().monospacedDigit()
                        : .subheadline.monospacedDigit()
                )
                .foregroundStyle(emphasized ? AppPalette.savings : AppPalette.background)
                .multilineTextAlignment(.trailing)
        }
    }
}

private struct AnnualAllocationDetailsView: View {
    let name: String
    let plan: SavingsReinforcement
    let percent: Int
    let onDone: () -> Void

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 12) {
                    Text(AppStrings.text(.annualSimulationExplanation))
                        .font(.subheadline).foregroundStyle(AppPalette.mutedText)
                    ForEach(plan.months) { item in
                        AnnualAllocationMonthDetailCard(
                            month: item.id, isExcluded: item.excluded,
                            income: item.detail.income, expenses: item.detail.expenses,
                            remaining: max(0, item.detail.remaining),
                            allocationPercentage: percent,
                            appliedValue: NSDecimalNumber(decimal: item.extra).doubleValue
                        )
                    }
                    FinancialFormulaLine(label: AppStrings.text(.annualSimulationAnnualAllocation),
                                         value: savingCash(plan.total), emphasized: true)
                        .padding(16).background(AppPalette.savings.opacity(0.12), in: RoundedRectangle(cornerRadius: 14))
                }.padding(16)
            }
            .background(AppPalette.appBackground)
            .navigationTitle(name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(AppStrings.text(.savingsPotentialDone), action: onDone)
                }
            }
        }
        .presentationDragIndicator(.visible)
    }
}
