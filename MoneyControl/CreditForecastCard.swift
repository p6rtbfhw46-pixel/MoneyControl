import SwiftUI
import SwiftData
import Charts

private typealias Forecast = CreditForecast
private var onPad: Bool { UIDevice.current.userInterfaceIdiom == .pad }
private func tr(_ pt: String, _ en: String) -> String { AppStrings.localized(pt, en) }
private func cash(_ amount: Int64) -> String {
    let money = MoneyV2Value(minorUnits: amount, currencyCode: "EUR", minorUnitScale: 2)
    return NSDecimalNumber(decimal: money.decimalValue).doubleValue.currencyText
}
private func monthName(_ key: Int) -> String {
    let date = Date.monthStart(month: key % 100, year: key / 100)
    let label = date.formatted(.dateTime.locale(Locale(identifier: AppStrings.currentLocaleIdentifier)).month(.wide).year())
    return label.prefix(1).uppercased() + label.dropFirst()
}
private func duration(_ months: Int) -> String {
    let y = months / 12, m = months % 12
    var items: [String] = []
    if y > 0 { items.append("\(y) " + (y == 1 ? tr("ano","year") : tr("anos","years"))) }
    if m > 0 || y == 0 { items.append("\(m) " + (m == 1 ? tr("mês","month") : tr("meses","months"))) }
    return items.joined(separator: tr(" e ", " and "))
}
private func line(_ label: String, _ amount: Int64) -> some View {
    LabeledContent(label, value: cash(amount)).monospacedDigit()
}

struct CreditForecastCard: View {
    let loans: [CreditForecast.Loan]
    let revision: Int
    var currencyScope: String? = nil
    @Environment(\.modelContext) private var context
    private let preferences = CreditForecastPreferences(defaults: MoneyControlApp.setupPreferences)
    private var outstanding: [Forecast.Loan] { loans.filter { $0.debt > 0 } }
    @State private var forecast: Forecast?
    @State private var options = Forecast.Options(selected: [])
    @State private var result: Forecast.Comparison?
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var wide = false
    @State private var showLoans = false
    @State private var showStrategy = false
    @State private var showMonths = false
    @State private var details = false
    @State private var failed = false
    @State private var retry = 0

    @State private var colors: [UUID: Color] = [:]

    private func loanColors() -> [UUID: Color] {
        let palette: [Color] = [.blue, .purple, .orange, .teal, .pink, .indigo, .brown, .mint]
        return Dictionary(uniqueKeysWithValues: loans.map(\.id).sorted { $0.uuidString < $1.uuidString }
            .enumerated().map { index, id in
                let color = index < palette.count ? palette[index] :
                    Color(hue: (Double(index) * 0.618034).truncatingRemainder(dividingBy: 1), saturation: 0.76, brightness: 0.77)
                return (id, color)
            })
    }

    private struct Source: Equatable {
        let loans: [Forecast.Loan]
        let revision: Int
        let retry: Int
        let month: Int
        let currency: String?
    }

    var body: some View {
        let source = Source(loans: loans, revision: revision, retry: retry,
                            month: V2PeriodKey(date: .now, calendar: .current).rawValue, currency: currencyScope)
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                Image(systemName: "creditcard").font(.title2).foregroundStyle(AppPalette.primary)
                    .frame(width: 44, height: 44)
                    .background(AppPalette.primary.opacity(0.10), in: RoundedRectangle(cornerRadius: 12))
                VStack(alignment: .leading, spacing: 3) {
                    Text(AppStrings.text(.annualSimulationCreditTitle))
                        .font(.headline).foregroundStyle(AppPalette.background)
                    Text(tr("Escolha quanto do remanescente mensal quer usar", "Choose how much of your monthly surplus to use"))
                        .foregroundStyle(AppPalette.mutedText)
                }
            }
            if failed {
                Button(tr("Não foi possível calcular. Tentar novamente", "Unable to calculate. Retry")) { retry += 1 }
            } else if outstanding.isEmpty {
                Text(tr("Não há créditos por pagar.", "There are no outstanding loans."))
            } else if let forecast, forecast.loans == loans {
                controls(forecast)
                if options.selected.isEmpty {
                    Text(tr("Selecione pelo menos um crédito.", "Select at least one loan."))
                } else if let result, result.options == options {
                    Button { details = true } label: {
                        HStack {
                            Label(AppStrings.text(.annualSimulationDetailsAccessibility), systemImage: "calendar.badge.clock")
                            Spacer()
                            Image(systemName: "chevron.right")
                        }
                        .font(.subheadline.bold()).foregroundStyle(.white)
                        .padding(.horizontal, 14).frame(minHeight: 46)
                        .background(AppPalette.darkBlue, in: RoundedRectangle(cornerRadius: 12))
                    }.buttonStyle(.plain).accessibilityIdentifier("forecast.details")
                    Text(tr("A estimativa começa este mês e inclui os movimentos pendentes e as recorrências em vigor. Não inclui juros adicionais.",
                            "The estimate starts this month and includes pending and recurring transactions. It excludes additional interest."))
                        .foregroundStyle(AppPalette.mutedText)
                    summary(result, nil, tr("Resumo dos créditos selecionados", "Selected loans summary"))
                    ForecastChart(result: result, loans: loans, colors: colors)
                        .id(result.options.selected)
                    ForEach(loans.filter { options.selected.contains($0.id) }) { loan in
                        summary(result, loan.id, loan.name)
                    }
                } else { ProgressView() }
            } else { ProgressView() }
        }
        .font(onPad ? .subheadline : .caption).tint(AppPalette.primary)
        .onGeometryChange(for: Bool.self) { $0.size.width >= 530 } action: { wide = $0 }
        .padding(16).background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 18))
        .task(id: source) {
            failed = false
            result = nil
            forecast = nil
            guard !outstanding.isEmpty else {
                options = preferences.restore(loans: loans)
                return
            }
            do {
                let fresh = try await Forecast.load(container: context.container, loans: loans, now: .now, currency: currencyScope)
                try Task.checkCancellation()
                colors = loanColors()
                options = preferences.restore(loans: loans)
                forecast = fresh
            } catch { if !Task.isCancelled { failed = true } }
        }
        .onChange(of: options) { _, choices in
            guard forecast?.loans == loans else { return }
            preferences.save(choices, loans: loans)
        }
        .task(id: forecast == nil ? nil : options) {
            guard let forecast else { return }
            let request = options
            do {
                try await Task.sleep(for: .milliseconds(90))
                let response = try await forecast.compare(request)
                try Task.checkCancellation()
                if options == request { result = response }
            } catch { if !Task.isCancelled { failed = true } }
        }
        .sheet(isPresented: $details) {
            if let result, result.options == options, forecast?.loans == loans {
                let view = ForecastDetails(result: result, loans: loans, colors: colors)
                if onPad { view.presentationSizing(.page) } else { view }
            }
        }
    }

    @ViewBuilder private func controls(_ forecast: Forecast) -> some View {
        Picker(tr("Percentagem", "Percentage"), selection: $options.percent) {
            ForEach([25, 50, 75, 100], id: \.self) { Text("\($0)%").tag($0) }
        }.pickerStyle(.segmented)
        DisclosureGroup(isExpanded: $showLoans) {
            VStack(alignment: .leading, spacing: 12) {
                ForEach(outstanding) { loan in
                    Button {
                        if !options.selected.insert(loan.id).inserted { options.selected.remove(loan.id) }
                    } label: {
                        HStack {
                            Image(systemName: options.selected.contains(loan.id) ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(colors[loan.id] ?? AppPalette.primary)
                                .font(.title3)
                            VStack(alignment: .leading) {
                                Text(loan.name).bold().fixedSize(horizontal: false, vertical: true)
                                let plans = forecast.instalments[loan.id] ?? []
                                if plans.isEmpty {
                                    Text(tr("Sem prestação recorrente", "No recurring payment"))
                                }
                                ForEach(plans.indices, id: \.self) { i in
                                    let plan = plans[i]
                                    let frequency = frequencyName(plan.frequency)
                                    Text(frequency + " · " + cash(plan.amount))
                                }
                                Text(tr("Por pagar este mês · ", "Still due this month · ") + cash(forecast.budgets.first?.due[loan.id] ?? 0))
                            }
                            Spacer()
                            Text(cash(loan.debt)).fixedSize(horizontal: true, vertical: false)
                        }.foregroundStyle(AppPalette.background)
                    }
                    .multilineTextAlignment(.leading)
                    .accessibilityIdentifier("forecast.loan." + loan.id.uuidString)
                    .accessibilityAddTraits(options.selected.contains(loan.id) ? .isSelected : [])
                }
            }.padding(.vertical, 8)
        } label: {
            Text(tr("Créditos", "Loans") + " (\(options.selected.count)/\(outstanding.count))").bold()
        }
        line(tr("Dívida selecionada", "Selected debt"), loans.filter { options.selected.contains($0.id) }.reduce(0) { $0 + $1.debt })
        DisclosureGroup(isExpanded: $showMonths) {
            AllocationMonthGrid(excludedMonths: $options.excluded,
                months: (1...12).map { Date.monthStart(forMonthNumber: $0) }, tint: AppPalette.primary, showsRestore: false)
            Text(tr("Os reforços aplicam-se nos meses selecionados todos os anos. As prestações habituais mantêm-se.", "Extra payments repeat in the selected months each year. Regular payments continue as scheduled."))
                .foregroundStyle(AppPalette.mutedText).padding(.vertical, 8)
        } label: {
            Text(tr("Meses", "Months") + " (\(12 - options.excluded.count)/12)").bold()
        }
        DisclosureGroup(isExpanded: $showStrategy) {
            ForEach(Forecast.Strategy.allCases, id: \.rawValue) { strategy in
                Button {
                    options.strategy = strategy
                } label: {
                    HStack {
                        Image(systemName: options.strategy == strategy ? "checkmark.circle.fill" : "circle")
                        Text(strategyName(strategy))
                        Spacer()
                    }.frame(minHeight: 40).contentShape(Rectangle())
                }.accessibilityAddTraits(options.strategy == strategy ? .isSelected : [])
            }
        } label: {
            Text(tr("Distribuição", "Allocation") + " · " + strategyName(options.strategy)).bold()
        }
    }

    private func frequencyName(_ value: String) -> String {
        switch value.lowercased() {
        case "semi-annually": RecurrenceType.semiannual.title
        case "yearly": RecurrenceType.annual.title
        default: RecurrenceType(rawValue: value.lowercased())?.title ?? tr("Recorrente", "Recurring")
        }
    }

    private func strategyName(_ strategy: Forecast.Strategy) -> String {
        switch strategy {
        case .equal: tr("Partes iguais", "Equal shares")
        case .smallest: tr("Menor dívida", "Smallest debt")
        case .largest: tr("Maior dívida", "Largest debt")
        }
    }

    private func term(_ scenario: Forecast.Scenario, _ id: UUID?) -> String {
        guard let n = scenario.totals[id]?.duration else {
            return tr("Sem liquidação prevista em 50 anos", "No payoff projected within 50 years")
        }
        return n == 0 ? tr("Liquidado", "Paid off") : duration(n) + " · " + monthName(scenario.months[n - 1].budget.key)
    }

    @ViewBuilder private func summary(_ result: Forecast.Comparison, _ id: UUID?, _ title: String) -> some View {
        if let total = result.accelerated.totals[id], let base = result.normal.totals[id] {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    if let id { Circle().fill(colors[id] ?? AppPalette.primary).frame(width: 11, height: 11) }
                    Text(title).font(.headline).foregroundStyle(AppPalette.background)
                        .accessibilityIdentifier(id == nil ? "forecast.total" : "forecast.loanTitle")
                }
                if let after = total.duration {
                    Text(tr("Liquidação estimada", "Estimated payoff")).foregroundStyle(AppPalette.mutedText)
                    Text(duration(after)).font(.title2.bold()).foregroundStyle(AppPalette.income)
                    if let before = base.duration, before > after {
                        Label(tr("Tempo ganho · ", "Time saved · ") + duration(before - after), systemImage: "calendar.badge.clock")
                            .foregroundStyle(AppPalette.income).bold()
                    }
                    Divider()
                }
                line(tr("Dívida inicial","Initial debt"), total.initial)
                let horizontal = onPad && wide && typeSize <= .large
                let layout = horizontal ? AnyLayout(HStackLayout(alignment: .top, spacing: 14))
                                        : AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
                layout {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(tr("Sem reforços","Without extra payments")).bold()
                        Text(term(result.normal, id)).font(.subheadline.bold()).foregroundStyle(AppPalette.mediumBlue)
                        line(tr("Prestações acumuladas","Total scheduled payments"), base.regular)
                        line(tr("Dívida após 12 meses","Debt after 12 months"), base.afterYear)
                    }.frame(maxWidth: .infinity, alignment: .leading)
                    if !horizontal { Divider() }
                    VStack(alignment: .leading, spacing: 8) {
                        Text(tr("Com reforços","With extra payments")).bold()
                        Text(term(result.accelerated, id)).font(.subheadline.bold()).foregroundStyle(AppPalette.income).accessibilityIdentifier("forecast.term")
                        line(tr("Prestações acumuladas","Total scheduled payments"), total.regular)
                        line(tr("Dívida após 12 meses","Debt after 12 months"), total.afterYear)
                        line(tr("Reforços acumulados","Total extra payments"), total.extra)
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }
                Text(tr("Os totais incluem os pagamentos até à liquidação ou ao limite de 50 anos.", "Totals cover the time until payoff, up to 50 years."))
                    .font(onPad ? .footnote : .caption)
                    .foregroundStyle(AppPalette.mutedText)
            }.padding(12).background(id == nil ? AppPalette.primary.opacity(0.1) : AppPalette.appBackground,
                                    in: RoundedRectangle(cornerRadius: 12))
        }
    }

}

private struct ForecastDetails: View {
    let result: Forecast.Comparison
    let loans: [Forecast.Loan]
    let colors: [UUID: Color]
    @Environment(\.dismiss) private var dismiss
    @State private var expanded: Set<Int> = []
    @State private var paymentColumns = 1
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        NavigationStack {
            List {
                Text(tr("O reforço é o valor a pagar além das prestações habituais. A simulação não efetua pagamentos.",
                        "Pay the highlighted amount on top of your regular payments to follow this plan. No payments are made automatically."))
                ForEach(result.years) { year in
                    Section {
                        Button {
                            if !expanded.insert(year.id).inserted { expanded.remove(year.id) }
                        } label: {
                            HStack {
                                Text(String(year.id)).font(.headline)
                                Spacer()
                                Image(systemName: expanded.contains(year.id) ? "chevron.up" : "chevron.down")
                            }
                        }.accessibilityIdentifier("forecast.year.\(year.id)")
                        VStack(alignment: .leading, spacing: 6) {
                            line(tr("Dívida inicial","Opening debt"), year.opening)
                            line(tr("Prestações","Scheduled payments"), year.regular)
                            line(tr("Reforços","Extra payments"), year.extra)
                            let end = year.opening - year.regular - year.extra
                            line(tr("Dívida final","Closing debt"), end)
                            progress(end)
                            ForEach(loans.filter { year.paid.contains($0.id) }) { loan in
                                HStack(alignment: .top, spacing: 8) {
                                    Image(systemName: "checkmark.seal.fill")
                                        .foregroundStyle(AppPalette.savings)
                                        .accessibilityHidden(true)
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(tr("Liquidado", "Paid off"))
                                            .font(.subheadline.bold()).foregroundStyle(AppPalette.savings)
                                        Text(loan.name).fixedSize(horizontal: false, vertical: true)
                                    }
                                }
                                .padding(.vertical, 4)
                                .accessibilityElement(children: .combine)
                                .accessibilityIdentifier("forecast.paidLoan")
                            }
                        }
                        if expanded.contains(year.id) {
                            ForEach(year.months, id: \.budget.key) { month in
                                DisclosureGroup {
                                    monthDetail(month)
                                    DisclosureGroup(tr("Como foi calculado?", "How is this calculated?")) {
                                        calculation(month)
                                    }
                                } label: {
                                    monthlyTarget(month)
                                }
                            }
                        }
                    }
                }
            }.font(onPad ? .body : .caption).tint(AppPalette.primary)
                .onGeometryChange(for: Int.self) { size in
                    max(1, Int((size.size.width - 100) / 275))
                } action: { paymentColumns = $0 }
                .navigationTitle(AppStrings.text(.annualSimulationCreditTitle)).navigationBarTitleDisplayMode(.inline)
                .toolbar { Button(tr("Concluído", "Done")) { dismiss() } }
        }
    }

    private func progress(_ balance: Int64) -> some View {
        let initial = result.accelerated.totals[nil]?.initial ?? 0
        let ratio = initial == 0 ? 1 : 1 - Double(balance) / Double(initial)
        return ProgressView(value: ratio) {
            Text(tr("Dívida liquidada · ", "Debt paid off · ") + ratio.formatted(.percent.precision(.fractionLength(1))))
        }
    }

    private func monthlyTarget(_ month: Forecast.Month) -> some View {
        let amount = month.available - month.unused
        let name = monthName(month.budget.key)
        return HStack {
            Text(name).font(onPad ? .body.weight(.medium) : .subheadline.weight(.medium))
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text(tr("Reforço", "Extra payment")).font(onPad ? .footnote.weight(.medium) : .caption2.weight(.medium))
                Text(cash(amount)).font(onPad ? .title3.bold().monospacedDigit() : .headline.monospacedDigit())
            }
            .foregroundStyle(amount > 0 ? AppPalette.darkBlue : AppPalette.mutedText)
            .padding(.horizontal, 10).padding(.vertical, 6)
            .background(amount > 0 ? AppPalette.income.opacity(0.18) : AppPalette.appBackground,
                        in: RoundedRectangle(cornerRadius: 10))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name)
        .accessibilityValue(tr("Reforço ", "Extra payment ") + cash(amount))
    }

    private func monthDetail(_ month: Forecast.Month) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            if month.available == month.unused {
                if result.options.excluded.contains(month.budget.key % 100) {
                    Text(tr("Não selecionou este mês para reforços.", "Extra payments are off for this month."))
                } else if month.balance == 0 {
                    Text(tr("As prestações habituais liquidam a dívida.", "Regular payments clear the debt."))
                } else {
                    Text(tr("Este mês não há saldo disponível para reforçar o pagamento.", "There is no surplus for an extra payment this month."))
                }
            }
            let payments = month.payments.filter { result.options.selected.contains($0.id) && $0.opening > 0 }
            let count = onPad && typeSize <= .large ? min(paymentColumns, max(1, payments.count)) : 1
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12, alignment: .top), count: count),
                      alignment: .leading, spacing: 10) {
                ForEach(payments, id: \.id) { payment in
                    VStack(alignment: .leading, spacing: 5) {
                        HStack {
                            Circle().fill(colors[payment.id] ?? .blue).frame(width: 10, height: 10)
                            Text(loans.first { $0.id == payment.id }?.name ?? "").font(.subheadline.bold())
                                .accessibilityIdentifier("forecast.paymentLoan")
                        }
                        line(tr("Prestação habitual", "Regular payment"), payment.regular)
                        line(tr("Reforço", "Extra payment"), payment.extra)
                            .font(.subheadline.bold()).foregroundStyle(AppPalette.mediumBlue)
                        Divider()
                        line(tr("Total a pagar", "Total to pay"), payment.regular + payment.extra).bold()
                    }
                    .padding(onPad ? 12 : 0)
                    .background(onPad ? AppPalette.appBackground : .clear, in: RoundedRectangle(cornerRadius: 12))
                }
            }
        }.accessibilityElement(children: .contain)
    }

    private func calculation(_ month: Forecast.Month) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            line(tr("Rendimentos previstos","Expected income"), month.budget.income)
            line(tr("Despesas, incluindo prestações","Expenses including regular payments"),
                 month.budget.income - month.remainder)
            if month.released > 0 {
                Text(tr("As despesas já incluem uma redução de ", "Expenses already reflect a reduction of ")
                     + cash(month.released) + tr(" nas prestações.", " in regular payments."))
                    .foregroundStyle(AppPalette.mutedText)
            }
            line(tr("Remanescente","Remainder"), month.remainder)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(tr("Remanescente","Remainder"))
                .accessibilityValue(cash(month.remainder))
                .accessibilityIdentifier("forecast.remainder")
            if !result.options.excluded.contains(month.budget.key % 100) && month.remainder > 0 {
                line(tr("Disponível para reforço", "Available for extra payments") + " (\(result.options.percent)%)", month.available)
            }
            if month.unused > 0 {
                Text(tr("Depois de liquidar a dívida, sobram ", "After paying off the debt, you have ")
                     + cash(month.unused) + tr(".", " left."))
            }
            ForEach(month.payments, id: \.id) { payment in
                if payment.opening > 0 {
                    Divider()
                    Text(loans.first { $0.id == payment.id }?.name ?? "").bold()
                        .accessibilityIdentifier("forecast.calculationLoan")
                    line(tr("Dívida inicial","Opening debt"), payment.opening)
                    if !result.options.selected.contains(payment.id) {
                        line(tr("Prestação habitual", "Regular payment"), payment.regular)
                    }
                    line(tr("Dívida final","Closing debt"), payment.closing)
                }
            }
            progress(month.balance)
        }.accessibilityElement(children: .contain)
    }
}

private struct ForecastChart: View {
    let result: Forecast.Comparison
    let loans: [Forecast.Loan]
    let colors: [UUID: Color]
    @State private var position = 0.0
    @State private var tappedMonth: Int?

    private var lastMonth: Int { max(result.normal.months.count, result.accelerated.months.count) }
    private var span: Int { min(12, lastMonth) }
    private var start: Int { min(lastMonth - span, max(0, Int(position.rounded()))) }
    private var focus: Int {
        if let tappedMonth, tappedMonth > start, tappedMonth <= start + span { return tappedMonth }
        return start + 1
    }

    private func balance(_ scenario: Forecast.Scenario) -> Int64 {
        scenario.months.indices.contains(focus - 1) ? scenario.months[focus - 1].balance : 0
    }

    private var monthSummary: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(period(focus - 1)).font(.subheadline.bold()).accessibilityIdentifier("forecast.focus")
            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .leading, spacing: 4) {
                    Label(tr("Sem reforços", "Without extra payments"), systemImage: "square.fill")
                    Text(cash(balance(result.normal))).font(.subheadline.bold().monospacedDigit())
                    Text(tr("Linha tracejada", "Dashed line")).font(.caption2).foregroundStyle(AppPalette.mutedText)
                }.foregroundStyle(AppPalette.mediumBlue)
                Spacer(minLength: 0)
                VStack(alignment: .trailing, spacing: 4) {
                    Label(tr("Com reforços", "With extra payments"), systemImage: "circle.fill")
                    Text(cash(balance(result.accelerated))).font(.subheadline.bold().monospacedDigit())
                    Text(tr("Linha contínua", "Solid line")).font(.caption2).foregroundStyle(AppPalette.mutedText)
                }.multilineTextAlignment(.trailing).foregroundStyle(AppPalette.income)
            }.font(.caption.weight(.medium))
        }
        .padding(10)
        .background(AppPalette.mediumBlue.opacity(0.09), in: RoundedRectangle(cornerRadius: 10))
    }

    private var selected: [Int] {
        loans.indices.filter { result.options.selected.contains(loans[$0].id) }
    }

    private func period(_ offset: Int) -> String {
        guard let key = result.normal.months.first?.budget.key else { return "" }
        return monthName(V2PeriodKey(rawValue: key).addingMonths(offset).rawValue)
    }

    var body: some View {
        if !result.normal.months.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text(tr("Evolução da dívida", "Debt over time")).font(.headline)
                HStack {
                    Button { withAnimation { position = Double(max(0, start - 1)) } } label: {
                        Image(systemName: "chevron.left").frame(width: 40, height: 44)
                    }.disabled(start == 0).accessibilityLabel(tr("Mês anterior", "Previous month"))
                    Spacer()
                    Text(span == 1 ? period(start) : period(start) + " – " + period(start + span - 1))
                        .bold().multilineTextAlignment(.center).accessibilityIdentifier("forecast.range")
                    Spacer()
                    Button { withAnimation { position = Double(min(lastMonth - span, start + 1)) } } label: {
                        Image(systemName: "chevron.right").frame(width: 40, height: 44)
                    }.disabled(start + span >= lastMonth).accessibilityLabel(tr("Mês seguinte", "Next month"))
                }
                plot
                .frame(height: onPad ? 275 : 200)
                .background(AppPalette.appBackground.opacity(0.58), in: RoundedRectangle(cornerRadius: 14))
                .accessibilityIdentifier("forecast.chart")
                monthSummary
                ForEach(selected, id: \.self) { i in
                    let loan = loans[i]
                    let name = HStack(spacing: 6) {
                        Circle().fill(colors[loan.id] ?? .blue).frame(width: 10, height: 10)
                        Text(loan.name).bold().fixedSize(horizontal: false, vertical: true)
                    }
                    let terms = HStack {
                        payoff(result.normal, loan.id, false)
                        Spacer(minLength: 8)
                        payoff(result.accelerated, loan.id, true)
                    }
                    ViewThatFits(in: .horizontal) {
                        HStack {
                            name.fixedSize()
                            Spacer()
                            terms.fixedSize()
                        }
                        VStack(alignment: .leading, spacing: 6) {
                            name
                            terms
                        }
                    }
                }
            }.foregroundStyle(AppPalette.background)
        }
    }

    private func payoff(_ scenario: Forecast.Scenario, _ id: UUID, _ extra: Bool) -> some View {
        let value = scenario.totals[id]?.duration.map(duration) ?? tr("> 50 anos", "> 50 years")
        return Label(value, systemImage: extra ? "circle.fill" : "square.fill")
            .font(onPad ? .footnote.bold() : .caption.bold()).foregroundStyle(extra ? AppPalette.income : AppPalette.mediumBlue)
            .accessibilityLabel((extra ? tr("Com reforços", "With extra payments") :
                                    tr("Sem reforços", "Without extra payments")) + " " + value)
    }

    private var plot: some View {
        // Keep a buffer on each side so long projections only draw nearby marks.
        let lower = max(0, start - 12)
        let upper = min(lastMonth, start + 24)
        let peak = selected.map { loans[$0].debt }.max() ?? 0
        return Chart {
            RuleMark(x: .value(tr("Mês", "Month"), focus))
                .foregroundStyle(AppPalette.mutedText.opacity(0.32))
            ForEach(selected, id: \.self) { i in
                series(i, result.normal, lower...upper, false)
                series(i, result.accelerated, lower...upper, true)
            }
        }
        .chartXScale(domain: 0...lastMonth)
        .chartScrollableAxes(.horizontal)
        .chartXVisibleDomain(length: Double(span))
        .chartScrollPosition(x: $position)
        .chartYScale(domain: 0...max(1, Double(peak) / 100), range: .plotDimension(startPadding: 6, endPadding: 8))
        .chartYAxis {
            AxisMarks(position: .leading, values: .automatic(desiredCount: 5)) {
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                AxisValueLabel()
            }
        }
        .chartGesture { proxy in
            SpatialTapGesture().onEnded { tap in
                guard let month: Double = proxy.value(atX: tap.location.x) else { return }
                tappedMonth = min(start + span, max(start + 1, Int(month.rounded())))
            }
        }
        .chartXAxis {
            AxisMarks(values: Array(max(1, lower)...upper)) { axis in
                if let month = axis.as(Int.self), month.isMultiple(of: 2) || (onPad && month < 100) {
                    AxisValueLabel(centered: false, anchor: .top, collisionResolution: .disabled) {
                        Text(String(month)).font(.caption2)
                    }
                }
            }
        }
        .padding(.bottom, 18)
        .overlay(alignment: .bottomLeading) {
            Text(tr("Mês da simulação", "Simulation month"))
                .font(.caption2).foregroundStyle(AppPalette.mutedText)
        }
        .padding(10)
        .chartLegend(.hidden)
    }

    @ChartContentBuilder private func series(_ i: Int, _ scenario: Forecast.Scenario,
                                             _ window: ClosedRange<Int>, _ extra: Bool) -> some ChartContent {
        let loan = loans[i]
        let end = scenario.totals[loan.id]?.duration ?? scenario.months.count
        let name = loan.id.uuidString + (extra ? "-extra" : "-base")
        if end >= window.lowerBound {
            ForEach(window.lowerBound...min(end, window.upperBound), id: \.self) { index in
                let amount = index == 0 ? loan.debt : scenario.months[index - 1].payments[i].closing
                let tint = colors[loan.id] ?? .blue
                if extra {
                    AreaMark(x: .value(tr("Mês", "Month"), index),
                             yStart: .value("0", 0.0), yEnd: .value(tr("Dívida", "Debt"), Double(amount) / 100),
                             series: .value(tr("Crédito", "Loan"), name))
                        .foregroundStyle(LinearGradient(colors: [tint.opacity(0.14), tint.opacity(0.01)],
                                                       startPoint: .top, endPoint: .bottom))
                        .accessibilityHidden(true)
                }
                if index == focus && amount > 0 {
                    PointMark(x: .value(tr("Mês", "Month"), index), y: .value(tr("Dívida", "Debt"), Double(amount) / 100))
                        .symbol(extra ? .circle : .square).symbolSize(65).foregroundStyle(tint)
                }
                LineMark(x: .value(tr("Mês", "Month"), index),
                         y: .value(tr("Dívida", "Debt"), Double(amount) / 100),
                         series: .value(tr("Crédito", "Loan"), name))
                    .foregroundStyle(tint.opacity(extra ? 0.92 : 0.68))
                    .lineStyle(StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round, dash: extra ? [] : [6, 8]))
                    .accessibilityLabel(loan.name + (extra ? tr(" com reforços", " with extra payments") :
                                                        tr(" sem reforços", " without extra payments")))
            }
            if end <= window.upperBound && scenario.totals[loan.id]?.duration != nil {
                PointMark(x: .value(tr("Mês", "Month"), end), y: .value(tr("Dívida", "Debt"), 0.0))
                    .symbol(extra ? .circle : .square).symbolSize(extra ? 55 : 100)
                    .foregroundStyle(extra ? AppPalette.income : AppPalette.mediumBlue)
            }
        }
    }
}
