//
//  TransactionEditor.swift
//  MoneyControl
//

import SwiftData
import SwiftUI

private enum TransactionIncomeType: CaseIterable, Identifiable {
    case salary
    case investments
    case earnings
    case pension
    case other

    var id: Self { self }

    var title: String {
        switch self {
        case .salary:
            "Salário"
        case .investments:
            "Investimentos"
        case .earnings:
            "Rendimentos"
        case .pension:
            "Pensão"
        case .other:
            "Outros"
        }
    }

    var iconName: String {
        switch self {
        case .salary:
            "briefcase.fill"
        case .investments:
            "chart.line.uptrend.xyaxis"
        case .earnings:
            "banknote.fill"
        case .pension:
            "person.crop.circle.badge.checkmark"
        case .other:
            "ellipsis.circle.fill"
        }
    }

    static func matching(_ title: String) -> TransactionIncomeType? {
        allCases.first { $0.title.compare(title, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame }
    }
}

private struct SavingProgressCurtain: View {
    let updatesRecurringPlanning: Bool

    var body: some View {
        ZStack {
            Color.black.opacity(0.32)
                .ignoresSafeArea()

            VStack(spacing: 12) {
                ProgressView()
                    .controlSize(.large)
                    .tint(AppPalette.background)

                Text("A guardar…")
                    .font(.headline)
                    .foregroundStyle(AppPalette.background)

                Text(updatesRecurringPlanning ? "A atualizar os planeamentos recorrentes." : "A concluir a gravação.")
                    .font(.subheadline)
                    .foregroundStyle(AppPalette.mutedText)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 20)
            .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 18))
            .shadow(color: .black.opacity(0.2), radius: 18, y: 8)
            .padding(.horizontal, 32)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isModal)
        .zIndex(4000)
    }
}

struct TransactionEditor: View {
    @Environment(\.dismiss) private var dismiss
    @Query(filter: #Predicate<CreditAccountV2> { $0.status == "active" }, sort: \CreditAccountV2.name)
    private var activeCreditAccounts: [CreditAccountV2]
    @Query(filter: #Predicate<SavingAccountV2> { $0.status == "active" }, sort: \SavingAccountV2.name)
    private var activeSavingAccounts: [SavingAccountV2]
    @Query(sort: \SpendAccountV2.name) private var spendAccounts: [SpendAccountV2]
    @AppStorage(AppPreferences.selectedCurrencyCodeKey) private var selectedCurrencyCode = ""

    let request: V2TransactionEditorRequest
    let onSaved: (SaveResultNotice) -> Void
    let onV2Save: (V2TransactionEditorDraft) throws -> Void

    @State private var title = ""
    @State private var selectedIncomeType: TransactionIncomeType = .salary
    @State private var incomeDescription = ""
    @State private var day = 1
    @State private var hasSelectedDay = true
    @State private var amountValue = 0.0
    @State private var expenseCategory: ExpenseCategory?
    @State private var expenseName = ""
    @State private var selectedRecurrenceType: RecurrenceType = .monthly
    @State private var recurrenceMonth = Calendar.current.component(.month, from: Date())
    @State private var selectedIncomeWeekday = Calendar.current.component(.weekday, from: Date())
    @State private var hasEndDate = false
    @State private var endMonth = Calendar.current.component(.month, from: Date())
    @State private var endYear = Calendar.current.component(.year, from: Date())
    @State private var showsDayPicker = false
    @State private var validationMessage: String?
    @State private var markExpenseAsPaid = false
    @State private var didLoad = false
    @State private var showsSingleMonthRecurringEditInfo = false
    @State private var hasConfirmedSingleMonthRecurringEditInfo = false
    @State private var showsValueBelowPaidConfirmation = false
    @State private var showsCloseBudgetConfirmation = false
    @State private var hasConfirmedValueBelowPaid = false
    @State private var showsValueAbovePaidConfirmation = false
    @State private var hasConfirmedValueAbovePaid = false
    @State private var hasDeclinedValueAbovePaid = false
    @State private var selectedCreditID: UUID?
    @State private var selectedSavingID: UUID?
    @State private var selectedAccountID: UUID?
    @State private var selectedTransactionDate = Date()
    @State private var budgetAllocation: BudgetAllocation = .currentMonth
    @State private var autoMarkPaidOnDay = false
    @State private var customBudgetMonth = Calendar.current.component(.month, from: Date())
    @State private var customBudgetYear = Calendar.current.component(.year, from: Date())
    @State private var showsRecurrenceSettings = false
    @State private var showsInlineDayPicker = false
    @State private var isClassificationSectionExpanded = true
    @State private var customIconBrandName: String?
    @State private var customIconBrandDomain: String?
    @State private var customIconURL: String?
    @State private var isSaving = false

    init(
        request: V2TransactionEditorRequest,
        onSaved: @escaping (SaveResultNotice) -> Void = { _ in },
        onV2Save: @escaping (V2TransactionEditorDraft) throws -> Void
    ) {
        self.request = request
        self.onSaved = onSaved
        self.onV2Save = onV2Save
    }

    private var mode: TransactionEditorMode { request.mode }
    private var pickerMonth: Date { Date.monthStart(forMonthNumber: recurrenceMonth) }
    private var endYearRange: [Int] {
        let currentYear = Calendar.current.component(.year, from: Date())
        return Array(currentYear...(currentYear + 30))
    }
    private var selectedEndMonthStart: Date {
        Date.monthStart(month: endMonth, year: endYear)
    }
    private var isSingleMonthRecurringEdit: Bool {
        request.transactionID != nil && request.recurringTransactionID != nil
    }
    private var canMarkExpenseAsPaid: Bool {
        mode == .expense && !request.isEditing
    }
    private var shouldShowCreditPicker: Bool {
        mode.needsExpenseClassification
            && expenseCategory == .savingsAndDebt
            && isDebtAmortizationExpense
            && !activeCreditAccounts.isEmpty
    }
    private var shouldShowSavingPicker: Bool {
        mode.needsExpenseClassification
            && expenseCategory == .savingsAndDebt
            && isSavingExpense
            && !activeSavingAccounts.isEmpty
    }
    private var orderedSpendAccounts: [SpendAccountV2] {
        spendAccounts.sorted { lhs, rhs in
            if lhs.isPrimary != rhs.isPrimary {
                return lhs.isPrimary
            }
            return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
        }
    }
    private var defaultSpendAccountID: UUID? {
        spendAccounts.first(where: \.isPrimary)?.id ?? spendAccounts.first?.id
    }
    private var resolvedSpendAccountID: UUID? {
        validSpendAccountID(selectedAccountID) ?? request.accountID ?? defaultSpendAccountID
    }
    private var shouldShowAccountPicker: Bool {
        !orderedSpendAccounts.isEmpty && (mode.needsExpenseClassification || isIncomeMode)
    }

    private var isDebtAmortizationExpense: Bool {
        let normalizedName = normalizedExpenseName
        return normalizedName.contains("amort") || normalizedName.contains("divida") || normalizedName.contains("debt")
    }
    private var isSavingExpense: Bool {
        let normalizedName = normalizedExpenseName
        return normalizedName.contains("poup") || normalizedName.contains("saving")
    }
    private var normalizedExpenseName: String {
        expenseName
            .folding(options: .diacriticInsensitive, locale: .current)
            .lowercased()
    }
    private var paidAmountForEditedMonth: Double {
        guard mode.needsExpenseClassification else { return 0 }
        return request.amount(request.paidAmountMinorUnits)
    }
    private var isEditedExpenseFullyPaid: Bool {
        guard mode.needsExpenseClassification, request.isEditing else { return false }
        return paidAmountForEditedMonth >= request.amount(request.amountMinorUnits)
    }
    private var canCloseBudgetWithConsumedValue: Bool {
        guard mode.needsExpenseClassification,
              request.isEditing,
              paidAmountForEditedMonth > 0,
              paidAmountForEditedMonth < amountValue
        else { return false }

        return request.transactionID != nil
    }
    private var closeBudgetConfirmationMessage: String {
        let isPortuguese = AppStrings.currentLanguage == .portuguese
        if isPortuguese {
            return "Este orçamento vai ser editado apenas neste registo. O valor orçamentado era \(amountValue.currencyText) e vai passar para \(paidAmountForEditedMonth.currencyText), que já está pago. Depois disto, o orçamento fica fechado como pago."
        }

        return "This budget will be edited only for this entry. The budgeted value was \(amountValue.currencyText) and will become \(paidAmountForEditedMonth.currencyText), which is already paid. After this, the budget is closed as paid."
    }
    private var canMoveEditedExpenseDate: Bool {
        mode.needsExpenseClassification && request.isEditing && (mode == .expense || isSingleMonthRecurringEdit)
    }
    private var isIncomeMode: Bool {
        mode == .income || mode == .salary
    }
    private var isPresetSavingExpenseRequest: Bool {
        guard mode.needsExpenseClassification,
              request.category == ExpenseCategory.savingsAndDebt.rawValue,
              let initialExpenseName = request.expenseName
        else { return false }

        let normalizedName = initialExpenseName
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
            .lowercased()
        return normalizedName.contains("poup") || normalizedName.contains("saving")
    }
    private var canUseIncomeReceivedDatePicker: Bool {
        mode == .income
    }
    private var shouldShowBudgetAllocation: Bool {
        mode == .salary && !isSingleMonthRecurringEdit
    }
    private var selectedIncomeReceivedMonthStart: Date {
        canUseIncomeReceivedDatePicker ? selectedTransactionDate.monthStart : request.month.monthStart
    }
    private var selectedIncomeReceivedDay: Int {
        canUseIncomeReceivedDatePicker ? Calendar.current.component(.day, from: selectedTransactionDate) : day
    }
    private var selectedCustomBudgetMonthStart: Date {
        Date.monthStart(month: customBudgetMonth, year: customBudgetYear)
    }
    private var selectedBudgetMonthStart: Date {
        switch budgetAllocation {
        case .currentMonth:
            selectedIncomeReceivedMonthStart
        case .nextMonth:
            selectedIncomeReceivedMonthStart.nextMonthStart
        case .custom:
            selectedCustomBudgetMonthStart
        }
    }
    private var shouldShowRecurrenceMonthHint: Bool {
        (mode == .monthlyExpense || mode == .salary)
            && selectedRecurrenceType != .monthly
            && selectedRecurrenceType != .weekly
            && !isSingleMonthRecurringEdit
    }
    private var shouldShowAutoMarkPaidToggle: Bool {
        mode.needsExpenseClassification
            && (mode == .monthlyExpense || mode == .periodicExpense)
            && hasSelectedDay
            && selectedRecurrenceDay > 0
            && !isSingleMonthRecurringEdit
    }
    private var selectedRecurrenceDay: Int {
        if selectedRecurrenceType == .weekly {
            return selectedIncomeWeekday
        }
        if isIncomeMode {
            return selectedIncomeReceivedDay
        }
        return day
    }
    private var recurrenceOptions: [RecurrenceType] {
        mode == .salary ? RecurrenceType.incomeSelectableCases : RecurrenceType.selectableCases
    }
    private var currentMonthDay: Int {
        min(Calendar.current.component(.day, from: Date()), request.month.daysInMonth)
    }
    private var isRequestMonthCurrent: Bool {
        Calendar.current.isDate(request.month, equalTo: Date(), toGranularity: .month)
    }
    private var selectedExpenseMonthStart: Date {
        usesExpenseDayCardPicker ? request.month.monthStart : (canMoveEditedExpenseDate ? selectedTransactionDate.monthStart : request.month.monthStart)
    }
    private var selectedExpenseDay: Int {
        usesExpenseDayCardPicker ? day : (canMoveEditedExpenseDate ? Calendar.current.component(.day, from: selectedTransactionDate) : day)
    }
    private var usesExpenseDayCardPicker: Bool {
        mode.needsExpenseClassification
            && (mode != .monthlyExpense || isSingleMonthRecurringEdit)
            && !(mode == .salary && selectedRecurrenceType == .weekly)
    }
    private var resolvedIncomeTitle: String {
        selectedIncomeType == .other ? title : selectedIncomeType.title
    }
    private var expenseCategoryBinding: Binding<ExpenseCategory?> {
        Binding(
            get: { expenseCategory },
            set: { newCategory in
                if expenseCategory != newCategory {
                    expenseName = ""
                    selectedCreditID = nil
                    selectedSavingID = nil
                }
                expenseCategory = newCategory
            }
        )
    }
    private var incomeTypePicker: some View {
        VStack(alignment: .leading, spacing: 10) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(TransactionIncomeType.allCases) { type in
                        selectorCard(
                            title: type.title,
                            systemImage: type.iconName,
                            isSelected: selectedIncomeType == type
                        ) {
                            selectedIncomeType = type
                            if type != .other {
                                title = type.title
                            } else {
                                title = ""
                            }
                        }
                    }
                }
                .padding(.horizontal, 2)
            }

            if selectedIncomeType == .other {
                TextField(AppStrings.text(.name), text: $title, prompt: Text(AppStrings.text(.incomeNamePrompt)).foregroundStyle(AppPalette.background.opacity(0.65)))
                    .foregroundStyle(AppPalette.background)
                    .tint(AppPalette.primary)
                    .padding(12)
                    .background(AppPalette.appBackground, in: RoundedRectangle(cornerRadius: 12))
            }
        }
    }

    private var incomeDescriptionField: some View {
        TextField("Descrição", text: $incomeDescription, prompt: Text("Descrição").foregroundStyle(AppPalette.background.opacity(0.65)))
            .foregroundStyle(AppPalette.background)
            .tint(AppPalette.primary)
            .textInputAutocapitalization(.sentences)
            .padding(12)
            .background(AppPalette.appBackground, in: RoundedRectangle(cornerRadius: 12))
    }

    private var recurrenceCardPicker: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionLabel(AppStrings.text(.periodicity), systemImage: "arrow.triangle.2.circlepath")

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(recurrenceOptions) { recurrence in
                        selectorCard(
                            title: recurrence.title,
                            systemImage: recurrenceIconName(for: recurrence),
                            isSelected: selectedRecurrenceType == recurrence
                        ) {
                            selectedRecurrenceType = recurrence
                            if recurrence == .weekly {
                                hasSelectedDay = true
                            }
                        }
                    }
                }
                .padding(.horizontal, 2)
            }
        }
    }

    private var recurrenceMonthCardPicker: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionLabel(AppStrings.text(.month), systemImage: "calendar")

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(1...12, id: \.self) { month in
                        selectorCard(
                            title: Date.monthName(forMonthNumber: month),
                            systemImage: "calendar",
                            isSelected: recurrenceMonth == month
                        ) {
                            recurrenceMonth = month
                        }
                    }
                }
                .padding(.horizontal, 2)
            }
        }
    }

    private var weekdayCardPicker: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionLabel("Dia da semana", systemImage: "calendar.badge.clock")

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(1...7, id: \.self) { weekday in
                        selectorCard(
                            title: weekdayName(for: weekday),
                            systemImage: "calendar",
                            isSelected: selectedIncomeWeekday == weekday
                        ) {
                            selectedIncomeWeekday = weekday
                        }
                    }
                }
                .padding(.horizontal, 2)
            }
        }
    }

    private var dayCardPicker: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionLabel(dateFieldTitle, systemImage: "calendar")

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    selectorCard(
                        title: AppStrings.text(.noSpecificDay),
                        systemImage: "calendar.badge.minus",
                        isSelected: hasSelectedDay && day == 0
                    ) {
                        hasSelectedDay = true
                        day = 0
                        autoMarkPaidOnDay = false
                    }

                    selectorCard(
                        title: isRequestMonthCurrent ? "Hoje" : nil,
                        systemImage: "calendar",
                        isSelected: hasSelectedDay && day == currentMonthDay,
                        iconText: "\(currentMonthDay)"
                    ) {
                        hasSelectedDay = true
                        day = currentMonthDay
                    }

                    selectorCard(
                        title: "Outro dia",
                        systemImage: "calendar.badge.plus",
                        isSelected: hasSelectedDay && day > 0 && day != currentMonthDay,
                        iconText: hasSelectedDay && day > 0 && day != currentMonthDay ? "\(day)" : nil
                    ) {
                        withAnimation(.snappy) {
                            showsInlineDayPicker.toggle()
                        }
                    }
                }
                .padding(.horizontal, 2)
            }

            if showsInlineDayPicker {
                inlineDayPicker
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
    }

    private var incomeReceivedDayCardPicker: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionLabel(dateFieldTitle, systemImage: "calendar.badge.clock")

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 2), spacing: 10) {
                selectorCard(
                    title: "Hoje",
                    systemImage: "calendar",
                    isSelected: day == currentMonthDay,
                    fixedWidth: false,
                    iconText: "\(currentMonthDay)"
                ) {
                    day = currentMonthDay
                    hasSelectedDay = true
                    showsInlineDayPicker = false
                }

                selectorCard(
                    title: "Outro dia",
                    systemImage: "calendar.badge.plus",
                    isSelected: day > 0 && day != currentMonthDay,
                    fixedWidth: false,
                    iconText: day > 0 && day != currentMonthDay ? "\(day)" : nil
                ) {
                    withAnimation(.snappy) {
                        showsInlineDayPicker.toggle()
                    }
                }
            }

            if showsInlineDayPicker {
                inlineDayPicker
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
    }

    private var inlineDayPicker: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 7)

        return LazyVGrid(columns: columns, spacing: 8) {
            ForEach(1...request.month.daysInMonth, id: \.self) { pickerDay in
                Button {
                    day = pickerDay
                    hasSelectedDay = true
                    withAnimation(.snappy) {
                        showsInlineDayPicker = false
                    }
                } label: {
                    Text("\(pickerDay)")
                        .font(.subheadline.bold())
                        .frame(maxWidth: .infinity, minHeight: 38)
                        .foregroundStyle(day == pickerDay ? AppPalette.surface : AppPalette.background)
                        .background(day == pickerDay ? AppPalette.background : AppPalette.surface, in: RoundedRectangle(cornerRadius: 8))
                        .overlay {
                            RoundedRectangle(cornerRadius: 8)
                                .stroke(AppPalette.background.opacity(0.16), lineWidth: 1)
                        }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(10)
        .background(AppPalette.appBackground, in: RoundedRectangle(cornerRadius: 12))
    }

    private var budgetAllocationCardPicker: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionLabel(AppStrings.text(.budgetAllocationCurrentMonth), systemImage: "calendar")

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 2), spacing: 10) {
                selectorCard(
                    title: "Mês atual",
                    systemImage: "calendar",
                    isSelected: budgetAllocation == .currentMonth,
                    fixedWidth: false
                ) {
                    budgetAllocation = .currentMonth
                }

                selectorCard(
                    title: "Próximo mês",
                    systemImage: "calendar.badge.plus",
                    isSelected: budgetAllocation == .nextMonth,
                    fixedWidth: false
                ) {
                    budgetAllocation = .nextMonth
                }
            }

            Text(budgetAllocationDescription)
                .font(.caption)
                .foregroundStyle(AppPalette.mutedText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppPalette.background.opacity(0.08), in: RoundedRectangle(cornerRadius: 14))
        .overlay {
            RoundedRectangle(cornerRadius: 14)
                .stroke(AppPalette.background.opacity(0.18), lineWidth: 1)
        }
    }

    private func sectionLabel(_ title: String, systemImage: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: systemImage)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AppPalette.surface)
                .frame(width: 30, height: 30)
                .background(AppPalette.background, in: Circle())

            Text(title)
                .font(.headline.bold())
                .foregroundStyle(AppPalette.background)
        }
    }

    private func selectorCard(
        title: String?,
        systemImage: String,
        isSelected: Bool,
        fixedWidth: Bool = true,
        iconText: String? = nil,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(spacing: 8) {
                ZStack(alignment: .topTrailing) {
                    ZStack {
                        if let iconText {
                            Text(iconText)
                                .font(.title3.bold())
                                .foregroundStyle(isSelected ? AppPalette.positive : AppPalette.background)
                        } else {
                            Image(systemName: systemImage)
                                .font(.title3.weight(.semibold))
                                .foregroundStyle(isSelected ? AppPalette.positive : AppPalette.background)
                        }
                    }
                    .frame(width: 46, height: 46)
                    .background(isSelected ? AppPalette.positive.opacity(0.12) : AppPalette.appBackground, in: Circle())

                    if isSelected {
                        Image(systemName: "checkmark")
                            .font(.caption.bold())
                            .foregroundStyle(AppPalette.surface)
                            .frame(width: 22, height: 22)
                            .background(AppPalette.positive, in: Circle())
                            .offset(x: 8, y: -8)
                    }
                }

                if let title {
                    Text(title)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(isSelected ? AppPalette.positive : AppPalette.background)
                        .lineLimit(2)
                        .multilineTextAlignment(.center)
                        .minimumScaleFactor(0.75)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.vertical, 10)
            .padding(.horizontal, 6)
            .frame(minWidth: fixedWidth ? 112 : 0, maxWidth: fixedWidth ? 112 : .infinity, minHeight: 104)
            .background(isSelected ? AppPalette.positive.opacity(0.08) : AppPalette.appBackground, in: RoundedRectangle(cornerRadius: 14))
            .overlay {
                RoundedRectangle(cornerRadius: 14)
                    .stroke(isSelected ? AppPalette.positive.opacity(0.55) : AppPalette.separator, lineWidth: isSelected ? 1.5 : 1)
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func recurrenceIconName(for recurrence: RecurrenceType) -> String {
        switch recurrence {
        case .weekly:
            "calendar.badge.clock"
        case .monthly:
            "calendar.badge.clock"
        case .quarterly:
            "calendar"
        case .semiannual:
            "calendar"
        case .annual, .yearlyMonth:
            "calendar.circle"
        }
    }

    private var recurrenceSummaryText: String {
        if isSingleMonthRecurringEdit {
            return singleMonthRecurringEditMessage
        }

        if mode == .periodicExpense {
            return "\(AppStrings.text(.annualRecurrence)) - \(Date.monthName(forMonthNumber: recurrenceMonth))"
        }

        var parts = [selectedRecurrenceType.title]

        if selectedRecurrenceType == .weekly {
            parts.append(weekdayName(for: selectedIncomeWeekday))
        } else if shouldShowRecurrenceMonthHint {
            parts.append(Date.monthName(forMonthNumber: recurrenceMonth))
        }

        if (mode == .monthlyExpense || mode == .salary) && selectedRecurrenceType != .weekly && hasSelectedDay {
            parts.append(daySelectionText)
        }

        if mode == .monthlyExpense && hasEndDate {
            parts.append("\(AppStrings.text(.endDate)) \(selectedEndMonthStart.monthTitle)")
        }

        return parts.joined(separator: " - ")
    }

    private var recurrenceNavigationRow: some View {
        Group {
            if isSingleMonthRecurringEdit {
                recurrenceSummaryRow(showsDisclosure: false)
            } else {
                Button {
                    showsRecurrenceSettings = true
                } label: {
                    recurrenceSummaryRow(showsDisclosure: true)
                }
                .buttonStyle(.plain)
                .contentShape(Rectangle())
            }
        }
    }

    private func recurrenceSummaryRow(showsDisclosure: Bool) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(AppStrings.text(.recurrence))
                    .foregroundStyle(AppPalette.background)

                Text(recurrenceSummaryText)
                    .font(.caption)
                    .foregroundStyle(AppPalette.mutedText)
                    .lineLimit(2)
            }

            Spacer(minLength: 12)

            if showsDisclosure {
                Image(systemName: "chevron.right")
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(AppPalette.primary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }

    private var recurrenceSettingsPage: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if isSingleMonthRecurringEdit {
                    recurrenceSettingsOnlyMessage
                } else if mode == .periodicExpense {
                    recurrenceMonthCardPicker
                } else {
                    recurrenceCardPicker

                    if mode == .salary && selectedRecurrenceType != .weekly {
                        incomeReceivedDayCardPicker
                    }

                    if (mode == .salary || mode == .monthlyExpense) && selectedRecurrenceType == .weekly {
                        weekdayCardPicker
                    }

                    if shouldShowRecurrenceMonthHint {
                        recurrenceMonthCardPicker
                    }

                    if mode == .monthlyExpense && selectedRecurrenceType != .weekly {
                        dayCardPicker
                    }

                    if mode == .monthlyExpense && shouldShowAutoMarkPaidToggle {
                        Toggle(AppStrings.text(.autoMarkPaidOnDay), isOn: $autoMarkPaidOnDay)
                            .tint(AppPalette.primary)
                            .padding(14)
                            .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 14))
                    }

                    if mode == .monthlyExpense {
                        VStack(alignment: .leading, spacing: 12) {
                            Toggle(AppStrings.text(.endDate), isOn: $hasEndDate)
                                .tint(AppPalette.primary)

                            if hasEndDate {
                                Picker(AppStrings.text(.month), selection: $endMonth) {
                                    ForEach(1...12, id: \.self) { month in
                                        Text(Date.monthName(forMonthNumber: month)).tag(month)
                                    }
                                }
                                .tint(AppPalette.primary)

                                Picker(AppStrings.text(.year), selection: $endYear) {
                                    ForEach(endYearRange, id: \.self) { year in
                                        Text("\(year)").tag(year)
                                    }
                                }
                                .tint(AppPalette.primary)
                            }
                        }
                        .padding(14)
                        .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 14))
                    }
                }
            }
            .padding(16)
        }
        .background(AppPalette.appBackground)
        .navigationTitle(AppStrings.text(.recurrence))
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder
    private var editorFormContent: some View {
        if isPresetSavingExpenseRequest {
            presetSavingExpenseInfoSection
            classificationSection
            recurrenceSections
            detailsSection
        } else {
            closeBudgetSection
            detailsSection
            classificationSection
            recurrenceSections
        }
        BrandIconPickerSection(
            selectedBrandName: $customIconBrandName,
            selectedBrandDomain: $customIconBrandDomain,
            selectedBrandIconURL: $customIconURL,
            suggestedSearchText: brandIconSearchSuggestion
        )
    }

    private var brandIconSearchSuggestion: String {
        let trimmedIncomeDescription = incomeDescription.trimmingCharacters(in: .whitespacesAndNewlines)
        if isIncomeMode, !trimmedIncomeDescription.isEmpty {
            return trimmedIncomeDescription
        }
        return title.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    @ViewBuilder
    private var presetSavingExpenseInfoSection: some View {
        Section {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "info.circle.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppPalette.savings)
                    .padding(.top, 2)

                Text(AppStrings.text(.newSavingExpenseInfo))
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(AppPalette.background)
                    .fixedSize(horizontal: false, vertical: true)

                Spacer(minLength: 0)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(AppPalette.savings.opacity(0.10), in: RoundedRectangle(cornerRadius: 14))
            .overlay {
                RoundedRectangle(cornerRadius: 14)
                    .stroke(AppPalette.savings.opacity(0.22), lineWidth: 1)
            }
        }
        .listRowBackground(Color.clear)
    }

    @ViewBuilder
    private var closeBudgetSection: some View {
        if canCloseBudgetWithConsumedValue {
            Section {
                Button {
                    showsCloseBudgetConfirmation = true
                } label: {
                    Label(AppStrings.text(.closeBudgetWithConsumedValue), systemImage: "checkmark.seal.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppPalette.background)
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 12))
                        .overlay {
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(AppPalette.mediumBlue.opacity(0.35), lineWidth: 1)
                        }
                }
                .buttonStyle(.plain)
                .listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 0, trailing: 16))
            } footer: {
                Text("\(paidAmountForEditedMonth.currencyText) já pagos de \(amountValue.currencyText).")
            }
            .listRowBackground(Color.clear)
        }
    }

    @ViewBuilder
    private var classificationSection: some View {
        if mode.needsExpenseClassification {
            Section {
                Button {
                    withAnimation(.snappy) {
                        isClassificationSectionExpanded.toggle()
                    }
                } label: {
                    HStack(spacing: 8) {
                        Text(AppStrings.text(.classification))
                            .font(.subheadline.bold())
                            .foregroundStyle(AppPalette.background)

                        Spacer()

                        if !expenseName.isEmpty, !isClassificationSectionExpanded {
                            Text(expenseName)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(expenseCategory?.color ?? AppPalette.background)
                                .lineLimit(1)
                        }

                        Image(systemName: "chevron.down")
                            .font(.caption.bold())
                            .foregroundStyle(AppPalette.mutedText)
                            .rotationEffect(.degrees(isClassificationSectionExpanded ? 180 : 0))
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                if isClassificationSectionExpanded {
                    HStack(spacing: 10) {
                        Text(AppStrings.text(.category503020))
                            .font(.subheadline.bold())
                            .foregroundStyle(AppPalette.background)

                        HelpIconButton(
                            title: AppStrings.text(.rule503020Title),
                            message: AppStrings.text(.rule503020Help),
                            arrowEdge: .bottom
                        )

                        Spacer()
                    }

                    ExpenseCategorySegmentedPicker(selection: expenseCategoryBinding)
                    .tutorialField(.newExpenseClassification)

                    if let expenseCategory {
                        ExpenseTypeHorizontalPicker(
                            title: AppStrings.text(.expenseType),
                            names: expenseCategory.names,
                            tint: expenseCategory.color,
                            selection: $expenseName
                        )
                    } else {
                        ExpenseTypeHorizontalPicker(
                            title: AppStrings.text(.expenseType),
                            names: ExpenseCategory.needs.names,
                            tint: ExpenseCategory.needs.color,
                            selection: $expenseName
                        )
                        .onAppear {
                            expenseCategory = .needs
                        }
                    }

                    linkedCreditPicker
                    linkedSavingPicker
                }
            }
            .listRowBackground(AppPalette.surface)
        }
    }

    private func assetLabel(_ name: String, details: String?) -> String {
        let detail = details?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return detail.isEmpty ? name : "\(name) - \(detail)"
    }

    @ViewBuilder
    private var linkedCreditPicker: some View {
        if shouldShowCreditPicker {
            HStack(spacing: 10) {
                Picker(CreditStrings.text(.credit), selection: normalizedSelectedCreditID) {
                    Text(CreditStrings.text(.selectCredit)).tag(nil as UUID?)
                    ForEach(activeCreditAccounts) { credit in
                        Text(assetLabel(credit.name, details: credit.details)).tag(credit.id as UUID?)
                    }
                }
                .accessibilityIdentifier("transaction.linkedCredit")
                .tint(AppPalette.background)

                HelpIconButton(
                    title: AppStrings.text(.linkedTrackingOptionalHelpTitle),
                    message: AppStrings.text(.linkedTrackingOptionalHelpMessage)
                )
            }
            if let credit = activeCreditAccounts.first(where: { $0.id == selectedCreditID }) {
                repaymentPreview(credit)
            }
        }
    }

    private func repaymentPreview(_ credit: CreditAccountV2) -> some View {
        let debt = max(0, credit.currentBalanceMinorUnits)
        let scheduled = MoneyV2Value(legacyDouble: amountValue, currencyCode: credit.currencyCode, minorUnitScale: 2).minorUnits
        let pending = max(0, scheduled - request.paidAmountMinorUnits)
        let remaining = max(0, debt - pending)
        func money(_ units: Int64) -> String {
            let value = MoneyV2Value(minorUnits: units, currencyCode: credit.currencyCode, minorUnitScale: 2)
            return NSDecimalNumber(decimal: value.decimalValue).doubleValue.currencyText
        }
        return VStack(alignment: .leading, spacing: 8) {
            LabeledContent(AppStrings.localized("Dívida atual", "Current debt"), value: money(debt))
            LabeledContent(request.paidAmountMinorUnits > 0
                ? AppStrings.localized("Por pagar neste movimento", "Still due on this payment")
                : AppStrings.localized("Pagamento agendado", "Scheduled payment"), value: money(pending))
            Divider()
            LabeledContent(AppStrings.localized("Dívida após o pagamento", "Debt after payment"), value: money(remaining))
                .font(.subheadline.bold()).foregroundStyle(AppPalette.mediumBlue)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("transaction.remainingDebt")
            if pending > debt {
                Text(AppStrings.localized("O pagamento excede a dívida em ", "Payment exceeds the debt by ") + money(pending))
                    .foregroundStyle(AppPalette.primary).bold()
            }
        }
        .font(.caption.monospacedDigit())
        .padding(12)
        .background(AppPalette.mediumBlue.opacity(0.09), in: RoundedRectangle(cornerRadius: 12))
    }

    @ViewBuilder
    private var linkedSavingPicker: some View {
        if shouldShowSavingPicker {
            HStack(spacing: 10) {
                Picker(SavingsStrings.text(.saving), selection: normalizedSelectedSavingID) {
                    Text(SavingsStrings.text(.selectSaving)).tag(nil as UUID?)
                    ForEach(activeSavingAccounts) { saving in
                        Text(assetLabel(saving.name, details: saving.details)).tag(saving.id as UUID?)
                    }
                }
                .accessibilityIdentifier("transaction.linkedSaving")
                .tint(AppPalette.background)

                HelpIconButton(
                    title: AppStrings.text(.linkedTrackingOptionalHelpTitle),
                    message: AppStrings.text(.linkedTrackingOptionalHelpMessage)
                )
            }
        }
    }

    @ViewBuilder
    private var linkedSpendAccountPicker: some View {
        if shouldShowAccountPicker {
            VStack(alignment: .leading, spacing: 10) {
                sectionLabel(AppStrings.text(.account), systemImage: "wallet.pass.fill")

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(orderedSpendAccounts) { account in
                            spendAccountCard(account)
                        }
                    }
                    .padding(.horizontal, 2)
                }
            }
        }
    }

    private func spendAccountCard(_ account: SpendAccountV2) -> some View {
        let isSelected = resolvedSpendAccountID == account.id
        let balance = Double(account.currentBalanceMinorUnits) / pow(10, Double(account.minorUnitScale))
        let icon = SpendAccountIcon.allCases.first { $0.rawValue == account.iconName || $0.systemName == account.iconName } ?? .wallet

        return Button {
            selectedAccountID = account.id
        } label: {
            HStack(spacing: 10) {
                TransactionBrandIconView(brandIconURL: account.brand.url, brandDomain: account.brand.domain,
                    fallbackSystemName: icon.systemName, color: isSelected ? AppPalette.surface : (SpendAccountColor(rawValue: account.colorName)?.color ?? AppPalette.mediumBlue),
                    background: .clear, size: 36)

                VStack(alignment: .leading, spacing: 2) {
                    Text(account.name)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(isSelected ? AppPalette.surface : AppPalette.background)
                        .lineLimit(1)
                    Text(balance.currencyText)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(isSelected ? AppPalette.surface.opacity(0.88) : AppPalette.mutedText)
                        .lineLimit(1)
                }
            }
            .frame(width: 180, height: 72, alignment: .leading)
            .padding(.horizontal, 12)
            .background(isSelected ? AppPalette.background : AppPalette.appBackground, in: RoundedRectangle(cornerRadius: 14))
            .overlay {
                RoundedRectangle(cornerRadius: 14)
                    .stroke(isSelected ? AppPalette.background : AppPalette.separator, lineWidth: 1)
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var normalizedSelectedAccountID: Binding<UUID?> {
        Binding(
            get: { resolvedSpendAccountID },
            set: { selectedAccountID = $0 }
        )
    }

    private var normalizedSelectedCreditID: Binding<UUID?> {
        Binding(
            get: { validCreditID(selectedCreditID) },
            set: { selectedCreditID = $0 }
        )
    }

    private var normalizedSelectedSavingID: Binding<UUID?> {
        Binding(
            get: { validSavingID(selectedSavingID) },
            set: { selectedSavingID = $0 }
        )
    }

    private func validSpendAccountID(_ id: UUID?) -> UUID? {
        guard let id, spendAccounts.contains(where: { $0.id == id }) else { return nil }
        return id
    }

    private func validCreditID(_ id: UUID?) -> UUID? {
        guard let id, activeCreditAccounts.contains(where: { $0.id == id }) else { return nil }
        return id
    }

    private func validSavingID(_ id: UUID?) -> UUID? {
        guard let id, activeSavingAccounts.contains(where: { $0.id == id }) else { return nil }
        return id
    }

    @ViewBuilder
    private var recurrenceSections: some View {
        if mode == .monthlyExpense {
            Section(AppStrings.text(.recurrence)) {
                recurrenceNavigationRow
            }
            .listRowBackground(AppPalette.surface)
        }

        if mode == .periodicExpense {
            Section(AppStrings.text(.recurrence)) {
                recurrenceNavigationRow
            }
            .listRowBackground(AppPalette.surface)
        }
    }

    private var detailsSection: some View {
        Section {
            detailsFields
        }
        .listRowBackground(AppPalette.surface)
    }

    @ViewBuilder
    private var detailsFields: some View {
        if isIncomeMode && !isSingleMonthRecurringEdit {
            incomeTypePicker
        } else {
            titleField
            .tutorialField(.newExpenseName)
        }

        MoneyAmountPicker(
            title: AppStrings.text(.value),
            amount: $amountValue,
            maximumAmount: 1_000_000,
            onConfirm: save
        )
        .id("amount.entry")
        .tutorialField(.newExpenseAmount)

        if mode == .salary {
            recurrenceNavigationRow
        }

        if usesExpenseDayCardPicker {
            dayCardPicker
            .tutorialField(.newExpenseDate)
        } else if mode != .monthlyExpense && mode != .salary {
            Button {
                showsDayPicker = true
            } label: {
                HStack {
                    Text(dateFieldTitle)
                    Spacer()
                    Text(daySelectionText)
                        .foregroundStyle(AppPalette.mutedText)
                }
            }
            .foregroundStyle(AppPalette.background)
        }

        if mode != .monthlyExpense && shouldShowAutoMarkPaidToggle {
            Toggle(AppStrings.text(.autoMarkPaidOnDay), isOn: $autoMarkPaidOnDay)
                .tint(AppPalette.primary)
        }

        linkedSpendAccountPicker
        .tutorialField(.newExpenseAccount)

        if shouldShowBudgetAllocation {
            budgetAllocationCardPicker
        }

        if isIncomeMode {
            incomeDescriptionField
        }

        paymentStatusRow
        .tutorialField(.newExpensePaymentStatus)
    }

    private var titleField: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(mode.needsExpenseClassification ? AppStrings.text(.freeText) : AppStrings.text(.name))
                .font(.subheadline.bold())
                .foregroundStyle(AppPalette.background)

            TextField(
                "",
                text: $title,
                prompt: Text(mode.needsExpenseClassification ? AppStrings.text(.freeText) : AppStrings.text(.name))
                    .foregroundStyle(AppPalette.background.opacity(0.65))
            )
            .foregroundStyle(AppPalette.background)
            .tint(AppPalette.primary)
            .padding(12)
            .background(AppPalette.appBackground, in: RoundedRectangle(cornerRadius: 12))
            .overlay {
                RoundedRectangle(cornerRadius: 12)
                    .stroke(AppPalette.separator, lineWidth: 1)
            }
        }
    }

    @ViewBuilder
    private var paymentStatusRow: some View {
        if canMarkExpenseAsPaid {
            HStack(spacing: 12) {
                sectionLabel(markExpenseAsPaid ? AppStrings.text(.paidExpense) : AppStrings.text(.unpaidExpense), systemImage: "doc.text.fill")

                Spacer()

                Toggle("", isOn: $markExpenseAsPaid)
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .tint(AppPalette.primary)
                    .fixedSize()

                HelpIconButton(
                    title: AppStrings.text(.paidToggleHelpTitle),
                    message: AppStrings.text(.paidToggleHelpMessage)
                )
            }
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Text(request.titleOverride ?? mode.navigationTitle(isEditing: request.isEditing))
                    .font(.largeTitle.bold())
                    .foregroundStyle(AppPalette.background)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16)
                    .padding(.top, 0)
                    .padding(.bottom, 4)

                Form {
                    editorFormContent
                }
                .keepAmountActionsVisible()
                .scrollContentBackground(.hidden)
                .background(AppPalette.appBackground)
            }
            .tutorialForm(.newExpense, eligible: mode == .expense && !request.isEditing && !isPresetSavingExpenseRequest)
            .validationToast($validationMessage)
            .foregroundStyle(AppPalette.background)
            .tint(AppPalette.background)
            .background(AppPalette.appBackground)
            .navigationTitle("")
            .toolbarBackground(AppPalette.appBackground, for: .navigationBar)
            .toolbarColorScheme(.light, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(AppStrings.text(.cancel)) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(AppStrings.text(.save), action: save)
                }
            }
            .sheet(isPresented: $showsDayPicker) {
                if canUseIncomeReceivedDatePicker {
                    TransactionDatePicker(selectedDate: $selectedTransactionDate, title: dateFieldTitle)
                } else {
                    DayPicker(
                        month: mode == .periodicExpense ? pickerMonth : request.month,
                        selectedDay: $day,
                        allowsWholeMonthExpense: mode == .expense || mode == .monthlyExpense,
                        isWholeMonthExpenseSelected: hasSelectedDay && day == 0,
                        onSelection: { selectedDay in
                            hasSelectedDay = true
                            if selectedDay <= 0 {
                                autoMarkPaidOnDay = false
                            }
                        }
                    )
                }
            }
            .sheet(isPresented: $showsRecurrenceSettings) {
                NavigationStack {
                    recurrenceSettingsPage
                        .toolbar {
                            ToolbarItem(placement: .confirmationAction) {
                                Button(AppStrings.text(.ok)) {
                                    showsRecurrenceSettings = false
                                }
                            }
                        }
                }
            }
            .confirmationNotice(
                isPresented: $showsSingleMonthRecurringEditInfo,
                title: "Editar apenas este mês",
                message: singleMonthRecurringEditMessage
            ) {
                hasConfirmedSingleMonthRecurringEditInfo = true
                save()
            }
            .confirmationNotice(
                isPresented: $showsCloseBudgetConfirmation,
                title: "Fechar orçamento?",
                message: closeBudgetConfirmationMessage,
                onConfirm: closeBudgetWithConsumedValue
            )
            .confirmationNotice(
                isPresented: $showsValueBelowPaidConfirmation,
                title: AppStrings.text(.valueBelowPaidTitle),
                message: AppStrings.text(.valueBelowPaidMessage)
            ) {
                hasConfirmedValueBelowPaid = true
                amountValue = paidAmountForEditedMonth
                save()
            }
            .alert(AppStrings.text(.valueAbovePaidTitle), isPresented: $showsValueAbovePaidConfirmation) {
                Button(AppStrings.text(.no)) {
                    hasDeclinedValueAbovePaid = true
                    save()
                }
                Button(AppStrings.text(.yes)) {
                    hasConfirmedValueAbovePaid = true
                    save()
                }
            } message: {
                Text(AppStrings.text(.valueAbovePaidMessage))
            }
            .overlay {
                if isSaving {
                    SavingProgressCurtain(
                        updatesRecurringPlanning: request.recurringTransactionID != nil || mode == .monthlyExpense || mode == .periodicExpense || mode == .salary
                    )
                }
            }
            .onAppear(perform: loadInitialValues)
            .id(selectedCurrencyCode)
        }
    }

    private var parsedValue: Double? {
        amountValue > 0 ? amountValue : nil
    }

    private var daySelectionText: String {
        if canMoveEditedExpenseDate || canUseIncomeReceivedDatePicker {
            let formatter = DateFormatter()
            formatter.locale = SpendWiseRegionalFormat.locale
            formatter.calendar = SpendWiseRegionalFormat.calendar
            formatter.dateStyle = .medium
            formatter.timeStyle = .none
            return formatter.string(from: selectedTransactionDate)
        }
        if !hasSelectedDay {
            return AppStrings.text(.select)
        }
        if mode.needsExpenseClassification && day <= 0 {
            return AppStrings.text(.noSpecificDay)
        }
        return "\(day)"
    }

    private var requiresExplicitDaySelection: Bool {
        guard mode.needsExpenseClassification else { return false }
        if mode == .monthlyExpense || mode == .periodicExpense {
            return true
        }
        return !request.isEditing && !isRequestMonthCurrent
    }

    private var explicitDayValidationMessage: String {
        let month = request.month.formatted(
            .dateTime
                .locale(Locale(identifier: AppStrings.currentLocaleIdentifier))
                .month(.wide)
                .year()
        )
        if AppStrings.currentLanguage == .portuguese {
            return "Selecione o dia do agendamento para \(month)."
        }
        return "Select the schedule day for \(month)."
    }

    private var dateFieldTitle: String {
        guard !isIncomeMode else { return AppStrings.text(.receivedDate) }

        let selectedMonth = mode == .periodicExpense ? pickerMonth : request.month
        let monthNumber = Calendar.current.component(.month, from: selectedMonth)
        let monthName = Date.monthName(forMonthNumber: monthNumber)
        return "\(AppStrings.text(.day)) - \(monthName)"
    }

    private var budgetAllocationDescription: String {
        switch budgetAllocation {
        case .currentMonth:
            AppStrings.text(.budgetAllocationCurrentMonthDescription)
        case .nextMonth:
            AppStrings.text(.budgetAllocationNextMonthDescription)
        case .custom:
            AppStrings.text(.budgetAllocationCustomMonthDescription)
        }
    }

    private var singleMonthRecurringEditMessage: String {
        mode == .salary ? AppStrings.text(.recurringIncomeSettingsOnlyMessage) : AppStrings.text(.recurrenceSettingsOnlyMessage)
    }

    private var recurrenceSettingsOnlyMessage: some View {
        Text(singleMonthRecurringEditMessage)
            .font(.subheadline)
            .foregroundStyle(AppPalette.mutedText)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.vertical, 4)
    }

    private func showValidation(_ message: String) {
        validationMessage = message
    }

    private func closeBudgetWithConsumedValue() {
        guard canCloseBudgetWithConsumedValue else { return }
        hasConfirmedValueBelowPaid = true
        hasConfirmedSingleMonthRecurringEditInfo = true
        amountValue = paidAmountForEditedMonth
        save()
    }

    private func loadInitialValues() {
        guard !didLoad else { return }
        didLoad = true

        let calendar = Calendar.current
        let date = request.scheduledDate
        selectedAccountID = request.accountID ?? defaultSpendAccountID
        selectedCreditID = request.linkedCreditID
        selectedSavingID = request.linkedSavingID
        customIconBrandName = request.customIconBrandName
        customIconBrandDomain = request.customIconBrandDomain
        customIconURL = request.customIconURL
        autoMarkPaidOnDay = request.autoMarkPaidOnDay
        incomeDescription = request.incomeDescription ?? ""
        title = request.title
        if !title.isEmpty { updateIncomeTypeSelection(for: title) }
        amountValue = request.amount(request.amountMinorUnits)
        expenseCategory = ExpenseCategory(rawValue: request.category ?? "") ?? (mode.needsExpenseClassification ? .needs : nil)
        expenseName = request.expenseName ?? (request.category == nil ? nil : expenseCategory?.names.first) ?? ""
        recurrenceMonth = calendar.component(.month, from: date)
        selectedIncomeWeekday = request.occurrenceWeekday ?? calendar.component(.weekday, from: date)
        selectedTransactionDate = date
        isClassificationSectionExpanded = !request.isEditing
        if request.isEditingSeries {
            selectedRecurrenceType = RecurrenceType(rawValue: request.frequency) ?? .monthly
            day = request.seriesDay
            hasSelectedDay = true
        } else if request.isEditing || date != request.month || request.startsMarkedAsPaid {
            day = request.wholeMonthExpense ? 0 : calendar.component(.day, from: date)
            hasSelectedDay = true
        } else {
            day = min(currentMonthDay, request.month.daysInMonth)
            hasSelectedDay = !requiresExplicitDaySelection || isRequestMonthCurrent
            selectedTransactionDate = request.month.date(day: max(day, 1))
        }
        let budget = request.budgetPeriodKey ?? request.periodKey
        if budget == request.periodKey { budgetAllocation = .currentMonth }
        else if budget == V2PeriodKey(rawValue: request.periodKey).addingMonths(1).rawValue { budgetAllocation = .nextMonth }
        else { budgetAllocation = mode == .salary ? .currentMonth : .custom }
        customBudgetMonth = V2PeriodKey(rawValue: budget).month
        customBudgetYear = V2PeriodKey(rawValue: budget).year
        if let end = request.endsAt, request.isEditingSeries {
            hasEndDate = true
            endMonth = calendar.component(.month, from: end)
            endYear = calendar.component(.year, from: end)
        }
        markExpenseAsPaid = request.startsMarkedAsPaid && canMarkExpenseAsPaid
    }

    private func updateIncomeTypeSelection(for value: String) {
        guard isIncomeMode else { return }

        if let matchingType = TransactionIncomeType.matching(value) {
            selectedIncomeType = matchingType
            title = matchingType.title
        } else {
            selectedIncomeType = .other
            title = value
        }
    }

    private func save() {
        validationMessage = nil

        if mode.needsExpenseClassification {
            let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmedTitle.isEmpty else {
                showValidation(AppStrings.text(.fillFreeText))
                return
            }

            guard let parsedValue else {
                showValidation(AppStrings.text(.fillValue))
                return
            }

            guard !requiresExplicitDaySelection || hasSelectedDay else {
                showValidation(explicitDayValidationMessage)
                return
            }

            guard let expenseCategory else {
                showValidation(AppStrings.text(.selectExpenseType))
                return
            }

            guard !expenseName.isEmpty else {
                showValidation(AppStrings.text(.selectExpenseName))
                return
            }

            if paidAmountForEditedMonth > parsedValue && !hasConfirmedValueBelowPaid {
                showsValueBelowPaidConfirmation = true
                return
            }

            if isEditedExpenseFullyPaid,
               request.isEditing,
               parsedValue > request.amount(request.amountMinorUnits),
               !hasConfirmedValueAbovePaid,
               !hasDeclinedValueAbovePaid {
                showsValueAbovePaidConfirmation = true
                return
            }

            if isSingleMonthRecurringEdit && !hasConfirmedSingleMonthRecurringEditInfo {
                showsSingleMonthRecurringEditInfo = true
                return
            }

            let value = max(parsedValue, paidAmountForEditedMonth)
            persist(makeV2Draft(
                    title: trimmedTitle,
                    value: value,
                    kind: TransactionKind.expense.rawValue,
                    category: expenseCategory.rawValue,
                    expenseName: expenseName,
                    scheduledDate: selectedExpenseMonthStart.date(day: max(selectedExpenseDay, 1))
            ))
        } else {
            let rawTitle = isIncomeMode ? resolvedIncomeTitle : title
            let trimmedTitle = rawTitle.trimmingCharacters(in: .whitespaces)
            guard !trimmedTitle.isEmpty else {
                showValidation(AppStrings.text(.fillName))
                return
            }

            guard let parsedValue else {
                showValidation(AppStrings.text(.fillValue))
                return
            }

            if isSingleMonthRecurringEdit && !hasConfirmedSingleMonthRecurringEditInfo {
                showsSingleMonthRecurringEditInfo = true
                return
            }

            persist(makeV2Draft(
                    title: trimmedTitle,
                    value: parsedValue,
                    kind: TransactionKind.income.rawValue,
                    category: nil,
                    scheduledDate: selectedIncomeReceivedMonthStart.date(day: max(selectedIncomeReceivedDay, 1))
            ))
        }
    }

    private func makeV2Draft(
        title: String,
        value: Double,
        kind: String,
        category: String?,
        expenseName: String? = nil,
        scheduledDate: Date
    ) -> V2TransactionEditorDraft {
        let isRecurring = mode == .monthlyExpense || mode == .periodicExpense || mode == .salary
        let frequency: String
        if mode == .periodicExpense || selectedRecurrenceType == .yearlyMonth {
            frequency = "annual"
        } else {
            frequency = selectedRecurrenceType.rawValue
        }

        let recurrence: RecurrenceType = mode == .periodicExpense ? .annual : selectedRecurrenceType
        let start = isRecurring && !isSingleMonthRecurringEdit && (!request.isEditingSeries || recurrence.intervalInMonths > 1)
            ? request.seriesStart(recurrence: recurrence, selectedMonth: recurrenceMonth, day: selectedRecurrenceDay)
            : scheduledDate
        return V2TransactionEditorDraft(
            title: title,
            value: value,
            kind: kind,
            category: category,
            expenseName: expenseName,
            incomeDescription: incomeDescription.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : incomeDescription.trimmingCharacters(in: .whitespacesAndNewlines),
            linkedCreditID: expenseCategory == .savingsAndDebt && isDebtAmortizationExpense ? selectedCreditID : nil,
            linkedSavingID: expenseCategory == .savingsAndDebt && isSavingExpense && !isDebtAmortizationExpense ? selectedSavingID : nil,
            autoMarkPaidOnDay: shouldShowAutoMarkPaidToggle && autoMarkPaidOnDay,
            customIconBrandName: customIconBrandName,
            customIconBrandDomain: customIconBrandDomain,
            customIconURL: customIconURL,
            scheduledDate: start,
            accountID: resolvedSpendAccountID,
            frequency: isRecurring ? frequency : "monthly",
            occurrenceDay: isRecurring && selectedRecurrenceType != .weekly && selectedRecurrenceDay > 0 ? selectedRecurrenceDay : nil,
            occurrenceWeekday: isRecurring && selectedRecurrenceType == .weekly ? selectedIncomeWeekday : nil,
            endsAt: isRecurring && hasEndDate ? selectedEndMonthStart.nextMonthStart.addingTimeInterval(-1) : nil,
            budgetPeriodKey: kind == "income" ? V2PeriodKey(date: selectedBudgetMonthStart, calendar: .current).rawValue : nil,
            budgetPeriodRule: kind == "income" ? budgetAllocation.rawValue : nil,
            wholeMonthExpense: kind == "expense" && day == 0,
            markAsPaid: !isRecurring && kind == TransactionKind.expense.rawValue && markExpenseAsPaid
        )
    }

    private func persist(_ draft: V2TransactionEditorDraft) {
        do {
            try onV2Save(draft)
            onSaved(.saved(saveSuccessMessage))
            dismiss()
        } catch {
            showValidation(error.localizedDescription)
        }
    }

    private var saveSuccessMessage: String {
        let isNewRecord = !request.isEditing
        if isIncomeMode {
            return AppStrings.text(isNewRecord ? .incomeCreatedMessage : .incomeUpdatedMessage)
        } else {
            return AppStrings.text(isNewRecord ? .budgetExpenseCreatedMessage : .budgetExpenseUpdatedMessage)
        }
    }

    private func weekdayName(for weekday: Int) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: AppStrings.currentLocaleIdentifier)
        return formatter.weekdaySymbols[min(max(weekday, 1), 7) - 1]
    }


}

struct DayPicker: View {
    @Environment(\.dismiss) private var dismiss
    let month: Date
    @Binding var selectedDay: Int
    var allowsWholeMonthExpense = false
    var isWholeMonthExpenseSelected = false
    var onSelection: ((Int) -> Void)? = nil

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 7)

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                LazyVGrid(columns: columns, spacing: 8) {
                    ForEach(1...month.daysInMonth, id: \.self) { day in
                        Button {
                            selectedDay = day
                            onSelection?(day)
                            dismiss()
                        } label: {
                            Text("\(day)")
                                .font(.headline)
                                .frame(maxWidth: .infinity, minHeight: 42)
                                .background(day == selectedDay ? AppPalette.background : AppPalette.surface, in: RoundedRectangle(cornerRadius: 8))
                                .foregroundStyle(day == selectedDay ? AppPalette.surface : AppPalette.background)
                                .overlay {
                                    RoundedRectangle(cornerRadius: 8).stroke(AppPalette.background.opacity(0.18), lineWidth: 1)
                                }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding()

                if allowsWholeMonthExpense {
                    Button {
                        selectedDay = 0
                        onSelection?(0)
                        dismiss()
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: isWholeMonthExpenseSelected ? "checkmark.square.fill" : "square")
                                .font(.title3.weight(.semibold))
                                .foregroundStyle(isWholeMonthExpenseSelected ? AppPalette.primary : AppPalette.mutedText)
                                .frame(width: 28, height: 28)

                            Text(AppStrings.text(.noSpecificDay))
                                .font(.headline)
                                .foregroundStyle(AppPalette.background)

                            Spacer()
                        }
                        .padding(.horizontal, 14)
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 12))
                        .overlay {
                            RoundedRectangle(cornerRadius: 12).stroke(AppPalette.background.opacity(0.18), lineWidth: 1)
                        }
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal)
                    .padding(.bottom, 12)
                }

                Spacer(minLength: 0)
            }
            .background(AppPalette.appBackground.ignoresSafeArea())
            .environment(\.locale, SpendWiseRegionalFormat.locale)
            .environment(\.calendar, SpendWiseRegionalFormat.calendar)
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(AppPalette.appBackground, for: .navigationBar)
            .toolbarColorScheme(.light, for: .navigationBar)
            .tint(AppPalette.background)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(AppStrings.text(.cancel)) { dismiss() }
                }
            }
        }
        .presentationDetents([.height(allowsWholeMonthExpense ? 490 : 420)])
        .presentationDragIndicator(.visible)
    }
}

struct TransactionDatePicker: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var selectedDate: Date
    var title = AppStrings.text(.day)

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                DatePicker(title, selection: $selectedDate, displayedComponents: .date)
                    .datePickerStyle(.graphical)
                    .tint(AppPalette.primary)
                    .padding(.horizontal)
                    .padding(.top, 0)
                    .environment(\.locale, SpendWiseRegionalFormat.locale)
                    .environment(\.calendar, SpendWiseRegionalFormat.calendar)

                Spacer(minLength: 0)
            }
            .background(AppPalette.appBackground.ignoresSafeArea())
            .environment(\.locale, SpendWiseRegionalFormat.locale)
            .environment(\.calendar, SpendWiseRegionalFormat.calendar)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(AppPalette.appBackground, for: .navigationBar)
            .toolbarColorScheme(.light, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(AppStrings.text(.cancel)) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(AppStrings.text(.ok)) { dismiss() }
                }
            }
        }
        .presentationDetents([.height(500)])
        .presentationDragIndicator(.visible)
    }
}

private struct ExpenseCategorySegmentedPicker: View {
    @Binding var selection: ExpenseCategory?

    var body: some View {
        GeometryReader { proxy in
            HStack(spacing: 0) {
                ForEach(ExpenseCategory.allCases) { category in
                    Button {
                        select(category)
                    } label: {
                        Text(category.title)
                            .font(.system(size: 13, weight: .semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(1)
                            .allowsTightening(true)
                            .padding(.horizontal, 6)
                            .foregroundStyle(selection == category ? AppPalette.surface : AppPalette.background)
                            .frame(maxWidth: .infinity, minHeight: 42)
                            .background {
                                if selection == category {
                                    selectedSegmentBackground(for: category)
                                }
                            }
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selection == category ? .isSelected : [])
                }
            }
            .contentShape(Capsule())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        selectCategory(at: value.location.x, width: proxy.size.width)
                    }
            )
            .padding(4)
            .segmentContainerBackground()
        }
        .frame(height: 52)
    }

    @ViewBuilder
    private func selectedSegmentBackground(for category: ExpenseCategory) -> some View {
        if #available(iOS 26.0, macOS 26.0, *) {
            Capsule()
                .fill(category.color.opacity(0.78))
                .glassEffect(.regular.tint(category.color).interactive(), in: Capsule())
        } else {
            Capsule()
                .fill(
                    LinearGradient(
                        colors: [category.color.opacity(0.92), category.color],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay {
                    Capsule()
                        .stroke(AppPalette.surface.opacity(0.55), lineWidth: 1)
                }
                .shadow(color: category.color.opacity(0.25), radius: 6, y: 2)
        }
    }

    private func select(_ category: ExpenseCategory) {
        withAnimation(.snappy(duration: 0.18)) {
            selection = category
        }
    }

    private func selectCategory(at locationX: CGFloat, width: CGFloat) {
        guard width > 0 else { return }
        let segmentWidth = width / CGFloat(ExpenseCategory.allCases.count)
        let rawIndex = Int((locationX / segmentWidth).rounded(.down))
        let index = min(max(rawIndex, 0), ExpenseCategory.allCases.count - 1)
        let category = ExpenseCategory.allCases[index]

        guard selection != category else { return }
        select(category)
    }
}

private extension View {
    @ViewBuilder
    func segmentContainerBackground() -> some View {
        if #available(iOS 26.0, macOS 26.0, *) {
            self
                .glassEffect(.regular.interactive(), in: Capsule())
                .overlay {
                    Capsule()
                        .stroke(AppPalette.surface.opacity(0.55), lineWidth: 1)
                }
        } else {
            self
                .background(.ultraThinMaterial, in: Capsule())
                .overlay {
                    Capsule()
                        .stroke(AppPalette.surface.opacity(0.75), lineWidth: 1)
                }
                .shadow(color: AppPalette.background.opacity(0.06), radius: 8, y: 3)
        }
    }
}

private enum SpendWiseRegionalFormat {
    static var locale: Locale {
        Locale(identifier: AppStrings.currentLocaleIdentifier)
    }

    static var calendar: Calendar {
        var calendar = Calendar.autoupdatingCurrent
        calendar.locale = locale
        return calendar
    }
}

private extension Date {
    var regionMonthTitle: String {
        let formatter = DateFormatter()
        formatter.locale = SpendWiseRegionalFormat.locale
        formatter.calendar = SpendWiseRegionalFormat.calendar
        formatter.setLocalizedDateFormatFromTemplate("MMMM yyyy")
        let title = formatter.string(from: self)
        return title.prefix(1).uppercased() + title.dropFirst()
    }
}
