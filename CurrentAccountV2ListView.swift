import SwiftUI

/// A conta corrente V2 usa o mesmo enquadramento de cabeçalho da interface
/// original, mas recebe somente DTOs do read model V2.
struct CurrentAccountV2ListView: View {
    let presentation: CurrentAccountV2DisplayState
    let usesSidebarNavigation: Bool
    let loadNextPage: () -> Void
    let onEdit: (UUID) -> Void
    let onPay: (UUID) -> Void
    let onDelete: (UUID) -> Void
    let onExclude: (UUID) -> Void
    let paymentFilter: CurrentAccountPaymentFilter
    let incomeFilter: CurrentAccountIncomeFilter
    let filteredCategories: Set<ExpenseCategory>
    let filteredExpenseType: String
    let freeTextFilter: String
    let sortOrder: CurrentAccountSortOrder
    let onScrollDirectionChanged: (Bool) -> Void

    @State private var expandedRowID: UUID?
    @State private var pendingDeleteRowID: UUID?

    private var hasActiveFilters: Bool {
        paymentFilter != .all || incomeFilter != .all || !filteredCategories.isEmpty ||
            !filteredExpenseType.isEmpty || !freeTextFilter.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var deleteConfirmationTitle: String {
        guard let row = presentation.rows.first(where: { $0.id == pendingDeleteRowID }) else {
            return AppStrings.text(.deleteConfirmation)
        }
        let type = AppStrings.text(row.isIncome ? .incomeLowercase : .expenseLowercase)
        return "\(AppStrings.text(.deleteConfirmation)) - \(type) \(NSDecimalNumber(decimal: row.amount).doubleValue.currencyText)"
    }

    private var visibleRows: [CurrentAccountV2DisplayRow] {
        presentation.rows
            .filter { row in
                if row.isIncome {
                    switch incomeFilter {
                    case .all: break
                    case .received where !row.isPaidOrReceived: return false
                    case .pending where row.isPaidOrReceived: return false
                    default: break
                    }
                } else {
                    switch paymentFilter {
                    case .all: break
                    case .paid where !row.isPaidOrReceived: return false
                    case .unpaid where row.isPaidOrReceived: return false
                    default: break
                    }
                }

                if !filteredCategories.isEmpty {
                    guard let category = row.category,
                          filteredCategories.contains(where: { $0.rawValue == category }) else {
                        return false
                    }
                }

                if !filteredExpenseType.isEmpty,
                   !(row.expenseName ?? row.title).localizedCaseInsensitiveContains(filteredExpenseType) {
                    return false
                }

                let query = freeTextFilter.trimmingCharacters(in: .whitespacesAndNewlines)
                return query.isEmpty
                    || row.title.localizedCaseInsensitiveContains(query)
                    || (row.expenseName ?? row.title).localizedCaseInsensitiveContains(query)
            }
            .sorted { first, second in
                switch sortOrder {
                case .dateNewestFirst:
                    return first.date > second.date
                case .dateOldestFirst:
                    return first.date < second.date
                case .amountHighestFirst:
                    return abs(NSDecimalNumber(decimal: first.amount).doubleValue) > abs(NSDecimalNumber(decimal: second.amount).doubleValue)
                case .amountLowestFirst:
                    return abs(NSDecimalNumber(decimal: first.amount).doubleValue) < abs(NSDecimalNumber(decimal: second.amount).doubleValue)
                case .nameAscending:
                    return first.title.localizedCaseInsensitiveCompare(second.title) == .orderedAscending
                case .paymentStatusNewestFirst, .currentPaymentStatusOrder:
                    if first.isPending != second.isPending { return first.isPending }
                    if sortOrder == .currentPaymentStatusOrder && !first.isPending { return first.date < second.date }
                    return first.date > second.date
                }
            }
    }

    private var todayRows: [CurrentAccountV2DisplayRow] {
        guard presentation.periodKey == Self.periodKey(for: Date()) else { return [] }
        let today = Calendar.current.component(.day, from: Date())
        return visibleRows.filter {
            Calendar.current.component(.day, from: $0.date) == today && !$0.isFlexible
        }
    }

    private var overdueRows: [CurrentAccountV2DisplayRow] {
        guard presentation.periodKey == Self.periodKey(for: Date()) else { return [] }
        let today = Calendar.current.startOfDay(for: Date())
        return visibleRows.filter {
            !$0.isIncome && !$0.isFlexible && $0.date < today && !$0.isPaidOrReceived
        }
    }

    private var flexibleRows: [CurrentAccountV2DisplayRow] {
        visibleRows.filter { $0.isFlexible && !$0.isPaidOrReceived }
    }

    private var groupedRows: [CurrentAccountV2DisplayRow] {
        let groupedIDs = Set(todayRows.map(\.id) + overdueRows.map(\.id) + flexibleRows.map(\.id))
        return visibleRows.filter { !groupedIDs.contains($0.id) }
    }

    var body: some View {
        List {
                if !overdueRows.isEmpty {
                    groupCard(title: AppStrings.text(.overdue), rows: overdueRows)
                }
                if !todayRows.isEmpty {
                    groupCard(title: AppStrings.text(.today), rows: todayRows)
                }
                if !flexibleRows.isEmpty {
                    flexibleGroupCard(rows: flexibleRows)
                }
                ForEach(groupedRows) { row in
                    rowView(row)
                    .listRowSeparator(.hidden)
                    .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
                    .listRowBackground(AppPalette.appBackground)
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        if row.isPending {
                            Button {
                                onPay(row.id)
                            } label: {
                                Label(AppStrings.text(.pay), systemImage: "checkmark.circle")
                            }
                            .tint(AppPalette.primary)
                        }

                        Button(role: .destructive) {
                            pendingDeleteRowID = row.id
                        } label: {
                            Label(AppStrings.text(.delete), systemImage: "trash")
                        }
                    }
                    .swipeActions(edge: .leading, allowsFullSwipe: false) {
                        Button {
                            onEdit(row.id)
                        } label: {
                            Label(AppStrings.text(.editPrefix), systemImage: "pencil")
                        }
                        .tint(.blue)

                        if row.recurrenceFrequency != nil && !row.isPaidOrReceived && !row.isCancelled {
                            Button {
                                onExclude(row.id)
                            } label: {
                                Label(AppStrings.text(.onlyThisMonth), systemImage: "calendar.badge.minus")
                            }
                            .tint(.orange)
                        }
                    }
            }
            if presentation.rows.count < presentation.matchingRowCount {
                Color.clear.frame(height: 1)
                    .listRowSeparator(.hidden)
                    .accessibilityHidden(true)
                    .task(id: presentation.rows.count) { loadNextPage() }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(AppPalette.appBackground)
        .simultaneousGesture(
            DragGesture(minimumDistance: 12)
                .onChanged { value in
                    guard abs(value.translation.height) > 12 else { return }
                    onScrollDirectionChanged(value.translation.height < 0)
                }
        )
        .overlay {
            if visibleRows.isEmpty {
                ContentUnavailableView(
                    AppStrings.text(hasActiveFilters ? .noFilteredTransactions : .noTransactions),
                    systemImage: "calendar",
                    description: Text(AppStrings.text(hasActiveFilters ? .noFilteredTransactionsDescription : .noTransactionsDescription))
                )
                .foregroundStyle(AppPalette.background)
            }
        }
        .alert(deleteConfirmationTitle, isPresented: Binding(
            get: { pendingDeleteRowID != nil },
            set: { if !$0 { pendingDeleteRowID = nil } }
        )) {
            Button(AppStrings.text(.cancel), role: .cancel) {
                pendingDeleteRowID = nil
            }
            Button(AppStrings.text(.delete), role: .destructive) {
                if let pendingDeleteRowID {
                    onDelete(pendingDeleteRowID)
                }
                self.pendingDeleteRowID = nil
            }
        }
    }

    private func rowView(_ row: CurrentAccountV2DisplayRow) -> some View {
        let isExpanded = expandedRowID == row.id

        return VStack(spacing: 0) {
            if !row.isIncome,
               row.paidAmount > 0,
               row.paidAmount < row.amount {
                GeometryReader { proxy in
                    let total = NSDecimalNumber(decimal: row.amount).doubleValue
                    let paid = NSDecimalNumber(decimal: row.paidAmount).doubleValue
                    let ratio = total > 0 ? min(max(paid / total, 0), 1) : 0
                    ZStack(alignment: .leading) {
                        AppPalette.separator
                        LinearGradient(
                            colors: [AppPalette.primary, AppPalette.primary.opacity(0)],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                        .frame(width: max(proxy.size.width, 0) * ratio)
                    }
                }
                .frame(height: 4)
            }

            Button {
                withAnimation(.snappy) {
                    expandedRowID = isExpanded ? nil : row.id
                }
            } label: {
                HStack(spacing: 8) {
                    transactionIcon(for: row)

                    VStack(alignment: .leading, spacing: 3) {
                        Text(compactTitle(for: row))
                            .font(.subheadline.bold())
                            .foregroundStyle(AppPalette.background)
                            .lineLimit(1)
                        compactSubtitleView(for: row)
                    }

                    Spacer(minLength: 8)

                    VStack(alignment: .trailing, spacing: 3) {
                        Text(Self.amount(row.isIncome ? row.amount : abs(row.amount)))
                            .font(.subheadline.bold())
                            .foregroundStyle(row.isIncome ? AppPalette.positive : AppPalette.primary)
                        if row.isIncome {
                            Text(statusTitle(for: row))
                                .font(.caption.bold())
                                .foregroundStyle(row.isPaidOrReceived ? AppPalette.positive : AppPalette.mutedText)
                        } else {
                            Text(paymentStatusText(for: row))
                                .font(.caption.bold())
                                .foregroundStyle(row.isPaidOrReceived ? AppPalette.positive : AppPalette.mutedText)
                        }
                    }

                    Image(systemName: "chevron.down")
                        .font(.caption.bold())
                        .rotationEffect(.degrees(isExpanded ? 180 : 0))
                        .foregroundStyle(AppPalette.mutedText)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if isExpanded {
                VStack(alignment: .leading, spacing: 10) {
                    Text(expandedDetailText(for: row))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppPalette.mutedText)

                    if !row.isIncome {
                        paymentProgress(for: row)
                    }

                    HStack(spacing: 10) {
                        if !row.isIncome && !row.isCancelled && !row.isExcluded {
                            cardAction(
                                title: row.isPaidOrReceived
                                    && row.hasPaymentHistory
                                    ? AppStrings.text(.paymentHistory)
                                    : AppStrings.text(.pay),
                                systemImage: row.isPaidOrReceived
                                    && row.hasPaymentHistory
                                    ? "clock.arrow.circlepath"
                                    : "creditcard",
                                tint: AppPalette.background,
                                background: AppPalette.mintSurface
                            ) {
                                onPay(row.id)
                            }
                            .disabled(row.isPaidOrReceived && !row.hasPaymentHistory)
                        }
                        cardAction(
                            title: AppStrings.text(.editPrefix),
                            systemImage: "pencil",
                            tint: AppPalette.background,
                            width: row.isIncome ? nil : 94
                        ) {
                            onEdit(row.id)
                        }
                        Button(role: .destructive) {
                            pendingDeleteRowID = row.id
                        } label: {
                            Image(systemName: "trash")
                                .font(.subheadline.bold())
                                .frame(width: 44, height: 40)
                                .background(AppPalette.destructive, in: RoundedRectangle(cornerRadius: 8))
                                .foregroundStyle(.white)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(AppStrings.text(.delete))
                    }
                    .font(.caption.bold())
                }
                .foregroundStyle(AppPalette.background)
                .padding(.horizontal, 12)
                .padding(.bottom, 12)
            }
        }
        .opacity(row.isExcluded || row.isCancelled ? 0.55 : 1)
        .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 14))
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .shadow(color: AppPalette.background.opacity(0.04), radius: 3, y: 1)
    }

    private func groupCard(title: String, rows: [CurrentAccountV2DisplayRow]) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title)
                .font(.subheadline.bold())
                .foregroundStyle(AppPalette.background)
                .frame(height: 18, alignment: .center)
            VStack(spacing: 8) {
                ForEach(rows) { row in rowView(row) }
            }
            .padding(.vertical, 2)
        }
        .padding(.horizontal, 10)
        .padding(.top, 7)
        .padding(.bottom, 12)
        .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 14))
        .overlay { RoundedRectangle(cornerRadius: 14).stroke(AppPalette.separator, lineWidth: 1) }
        .shadow(color: AppPalette.background.opacity(0.04), radius: 3, y: 1)
        .listRowSeparator(.hidden)
        .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
        .listRowBackground(AppPalette.appBackground)
    }

    private func flexibleGroupCard(rows: [CurrentAccountV2DisplayRow]) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 8) {
                Text("\(rows.count)")
                    .font(.caption.bold())
                    .foregroundStyle(AppPalette.surface)
                    .frame(width: 24, height: 24)
                    .background(AppPalette.mediumBlue, in: Circle())
                Text(AppStrings.text(.flexible))
                    .font(.subheadline.bold())
                    .foregroundStyle(AppPalette.background)
                Spacer()
            }
            VStack(spacing: 8) {
                ForEach(rows) { row in rowView(row) }
            }
            .padding(.vertical, 2)
        }
        .padding(.horizontal, 10)
        .padding(.top, 7)
        .padding(.bottom, 12)
        .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 14))
        .overlay { RoundedRectangle(cornerRadius: 14).stroke(AppPalette.separator, lineWidth: 1) }
        .shadow(color: AppPalette.background.opacity(0.04), radius: 3, y: 1)
        .listRowSeparator(.hidden)
        .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
        .listRowBackground(AppPalette.appBackground)
    }

    private func cardAction(
        title: String,
        systemImage: String,
        tint: Color,
        background: Color = AppPalette.paleOrange,
        width: CGFloat? = nil,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
                .foregroundStyle(tint)
                .frame(minWidth: width ?? 0, maxWidth: width == nil ? .infinity : nil, minHeight: 40)
                .background(background, in: RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
    }

    private func compactTitle(for row: CurrentAccountV2DisplayRow) -> String {
        if row.isIncome, let description = row.incomeDescription?.trimmingCharacters(in: .whitespacesAndNewlines), !description.isEmpty {
            return description
        }
        if let linkedName = row.linkedCreditName ?? row.linkedSavingName, !linkedName.isEmpty {
            return row.title.isEmpty ? linkedName : "\(row.title) - \(linkedName)"
        }
        return row.title
    }

    @ViewBuilder
    private func compactSubtitleView(for row: CurrentAccountV2DisplayRow) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 0) {
                Text(displayedDayDescription(for: row)).fontWeight(.bold)
                if row.isIncome || !compactTitle(for: row).isEmpty {
                    Text(" - \(row.isIncome ? row.title : (row.expenseName ?? row.category.map { ExpenseCategory(rawValue: $0)?.title ?? $0 } ?? ""))")
                }
            }
            .lineLimit(1)
            if let frequency = row.recurrenceFrequency {
                Text(frequencyTitle(frequency)).lineLimit(1)
            }
        }
        .font(.caption)
        .foregroundStyle(AppPalette.mutedText)
    }

    private func displayedDayDescription(for row: CurrentAccountV2DisplayRow) -> String {
        if row.isFlexible { return AppStrings.text(.flexible) }
        return "\(AppStrings.text(.day)) \(Calendar.current.component(.day, from: row.date))"
    }

    private func expandedDetailText(for row: CurrentAccountV2DisplayRow) -> String {
        var parts: [String] = []
        if let category = row.category, let categoryValue = ExpenseCategory(rawValue: category) {
            parts.append(categoryValue.title)
        }
        if let frequency = row.recurrenceFrequency {
            parts.append(frequencyTitle(frequency))
        } else if !row.isIncome {
            parts.append(AppStrings.text(.onlyThisMonth))
        }
        if row.autoMarkPaidOnDay {
            parts.append(AppStrings.text(.autoPaidOnDaySummary))
        }
        if let endsAt = row.recurrenceEndsAt {
            parts.append("\(AppStrings.text(.endDate)) \(endsAt.formatted(.dateTime.locale(Locale(identifier: AppStrings.currentLocaleIdentifier)).month(.abbreviated).year()))")
        }
        return parts.joined(separator: " · ")
    }

    private func paymentStatusText(for row: CurrentAccountV2DisplayRow) -> String {
        let total = NSDecimalNumber(decimal: abs(row.amount)).doubleValue
        let paid = NSDecimalNumber(decimal: row.paidAmount).doubleValue
        let remainingSpend = max(total - paid, 0)
        if paid >= total {
            return AppStrings.text(.paid)
        }
        if paid > 0 {
            let prefix = usesRemainingSpendStatus(for: row)
                ? AppStrings.text(.canStillSpend)
                : AppStrings.text(.notPaid)
            return "\(prefix) \(remainingSpend.currencyText)"
        }
        return usesRemainingSpendStatus(for: row)
            ? AppStrings.text(.unusedExpense)
            : AppStrings.text(.notPaid)
    }

    private func usesRemainingSpendStatus(for row: CurrentAccountV2DisplayRow) -> Bool {
        let value = (row.expenseName ?? row.category.map { ExpenseCategory(rawValue: $0)?.title ?? $0 } ?? "")
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return Self.remainingSpendExpenseNames.contains(value)
    }

    private static let remainingSpendExpenseNames: Set<String> = [
        "alimentacao: compras de supermercado",
        "transportes: transporte publico, prestacoes e combustivel",
        "refeicoes fora de casa",
        "viagens e ferias",
        "atividades de lazer e entretenimento",
        "roupa e acessorios"
    ]

    private func compactPaymentStatus(for row: CurrentAccountV2DisplayRow) -> some View {
        let total = NSDecimalNumber(decimal: abs(row.amount)).doubleValue
        let paid = NSDecimalNumber(decimal: row.paidAmount).doubleValue
        let ratio = total > 0 ? min(max(paid / total, 0), 1) : 0

        return VStack(alignment: .trailing, spacing: 3) {
            Text("\(AppStrings.text(.paid)) \(ratio.formatted(.percent.precision(.fractionLength(0))))")
                .font(.caption2.bold())
                .foregroundStyle(AppPalette.background)
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    AppPalette.separator
                    AppPalette.mediumGreen.frame(width: proxy.size.width * ratio)
                }
            }
            .frame(width: 92, height: 7)
            .clipShape(Capsule())
            Text("\(paid.currencyText) \(AppStrings.text(.ofAmount)) \(total.currencyText)")
                .font(.caption2)
                .foregroundStyle(AppPalette.mutedText)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
    }

    private func frequencyTitle(_ frequency: String) -> String {
        switch frequency.lowercased() {
        case "weekly": return "Semanal"
        case "monthly": return "Mensal"
        case "quarterly": return "Trimestral"
        case "semiannual", "semi-annually": return "Semestral"
        case "annual", "yearly": return "Anual"
        default: return frequency
        }
    }

    private func transactionIcon(for row: CurrentAccountV2DisplayRow) -> some View {
        let category = row.category.flatMap(ExpenseCategory.init(rawValue:))
        let color = row.isIncome ? AppPalette.positive : (category?.color ?? AppPalette.primary)
        let background = row.isIncome ? AppPalette.mintSurface : color.opacity(0.18)
        return TransactionBrandIconView(
            brandIconURL: row.customIconURL,
            brandDomain: row.customIconBrandDomain,
            fallbackSystemName: iconName(for: row),
            color: color,
            background: background,
            size: 44
        )
    }

    private func paymentProgress(for row: CurrentAccountV2DisplayRow) -> some View {
        let total = NSDecimalNumber(decimal: abs(row.amount)).doubleValue
        let paid = NSDecimalNumber(decimal: row.paidAmount).doubleValue
        let ratio = total > 0 ? min(max(paid / total, 0), 1) : 0

        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(AppStrings.text(.paid)).font(.caption.bold())
                Spacer()
                Text(ratio.formatted(.percent.precision(.fractionLength(0))))
                    .font(.caption.bold())
            }
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    AppPalette.separator
                    AppPalette.mediumGreen.frame(width: proxy.size.width * ratio)
                }
            }
            .frame(height: 7)
            .clipShape(Capsule())
            Text("\(paid.currencyText) \(AppStrings.text(.ofAmount)) \(total.currencyText)")
                .font(.caption)
                .foregroundStyle(AppPalette.mutedText)
        }
    }

    private func statusTitle(for row: CurrentAccountV2DisplayRow) -> String {
        if row.isCancelled { return "Cancelado" }
        if row.isExcluded { return "Excluído" }
        if row.isPaidOrReceived { return row.isIncome ? AppStrings.text(.received) : AppStrings.text(.paid) }
        if row.paidAmount > 0 {
            let total = NSDecimalNumber(decimal: abs(row.amount)).doubleValue
            let paid = NSDecimalNumber(decimal: row.paidAmount).doubleValue
            return "\(AppStrings.text(.canStillSpend)) \(max(total - paid, 0).currencyText)"
        }
        return row.isIncome ? AppStrings.text(.pendingReceipt) : AppStrings.text(.notPaid)
    }

    private static func amount(_ value: Decimal) -> String {
        NSDecimalNumber(decimal: value).doubleValue.currencyText
    }

    private static func periodKey(for date: Date) -> Int {
        let components = Calendar.current.dateComponents([.year, .month], from: date)
        return (components.year ?? 0) * 100 + (components.month ?? 0)
    }

    private func iconName(for row: CurrentAccountV2DisplayRow) -> String {
        if row.isIncome { return "banknote.fill" }
        return ExpenseTypeIcon.name(for: row.expenseName ?? row.title)
    }
}
