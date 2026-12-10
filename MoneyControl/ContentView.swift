//
//  ContentView.swift
//  MoneyControl
//
//  Created by Paulo Gaio on 29/07/2026.
//

import SwiftData
import SwiftUI
import Charts
import UIKit
import UserNotifications

private enum MainTab: CaseIterable, Identifiable {
    case currentAccount
    case credits
    case management

    var id: Self { self }

    var title: String {
        switch self {
        case .currentAccount:
            AppStrings.text(.currentAccount)
        case .credits:
            AppStrings.text(.credits)
        case .management:
            AppStrings.text(.management)
        }
    }

    var systemImage: String {
        switch self {
        case .currentAccount:
            "list.bullet.rectangle"
        case .credits:
            "chart.bar"
        case .management:
            "square.grid.2x2"
        }
    }

    var bannerColor: Color {
        switch self {
        case .currentAccount:
            AppPalette.mediumBlue
        case .credits:
            AppPalette.positive
        case .management:
            AppPalette.purple
        }
    }
}

private enum PhoneTab: Hashable, Identifiable {
    case currentAccount
    case credits
    case management
    case filters

    var id: Self { self }

    var mainTab: MainTab? {
        switch self {
        case .currentAccount:
            .currentAccount
        case .credits:
            .credits
        case .management:
            .management
        case .filters:
            nil
        }
    }
}


private enum CurrentAccountSidebarTab: CaseIterable, Identifiable {
    case monthlyList
    case calendar

    var id: Self { self }

    var title: String {
        switch self {
        case .monthlyList:
            AppStrings.text(.currentAccountMonthlyList)
        case .calendar:
            AppStrings.text(.currentAccountCalendar)
        }
    }

    var systemImage: String {
        switch self {
        case .monthlyList:
            "list.bullet.rectangle"
        case .calendar:
            "calendar"
        }
    }
}

enum CurrentAccountPaymentFilter: String, CaseIterable, Identifiable {
    case all
    case paid
    case unpaid

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all:
            AppStrings.text(.all)
        case .paid:
            AppStrings.text(.paidPlural)
        case .unpaid:
            AppStrings.text(.unpaidPlural)
        }
    }
}

enum CurrentAccountIncomeFilter: String, CaseIterable, Identifiable {
    case all
    case received
    case pending

    var id: String { rawValue }

    var title: String {
        let isPortuguese = AppStrings.currentLanguage == .portuguese
        switch self {
        case .all:
            return AppStrings.text(.all)
        case .received:
            return isPortuguese ? "Recebidos" : "Received"
        case .pending:
            return isPortuguese ? "Por receber" : "Pending"
        }
    }
}

enum CurrentAccountSortOrder: String, CaseIterable, Identifiable {
    case paymentStatusNewestFirst
    case currentPaymentStatusOrder
    case dateNewestFirst
    case dateOldestFirst
    case amountHighestFirst
    case amountLowestFirst
    case nameAscending

    var id: String { rawValue }

    var title: String {
        let isPortuguese = AppStrings.currentLanguage == .portuguese
        switch self {
        case .paymentStatusNewestFirst:
            return isPortuguese ? "Por pagar e pagas — mais recente primeiro" : "Unpaid and paid — newest first"
        case .currentPaymentStatusOrder:
            return isPortuguese ? "Por pagar mais recentes primeiro — Pagas mais antigas primeiro" : "Newest unpaid first — Oldest paid first"
        case .dateNewestFirst:
            return isPortuguese ? "Data — mais recente primeiro" : "Date — newest first"
        case .dateOldestFirst:
            return isPortuguese ? "Data — mais antiga primeiro" : "Date — oldest first"
        case .amountHighestFirst:
            return isPortuguese ? "Valor — maior primeiro" : "Amount — highest first"
        case .amountLowestFirst:
            return isPortuguese ? "Valor — menor primeiro" : "Amount — lowest first"
        case .nameAscending:
            return isPortuguese ? "Texto livre — A a Z" : "Free text — A to Z"
        }
    }

    var systemImage: String {
        switch self {
        case .paymentStatusNewestFirst:
            "checkmark.circle.fill"
        case .currentPaymentStatusOrder:
            "clock.arrow.circlepath"
        case .dateNewestFirst:
            "calendar.badge.clock"
        case .dateOldestFirst:
            "calendar"
        case .amountHighestFirst:
            "arrow.down.circle"
        case .amountLowestFirst:
            "arrow.up.circle"
        case .nameAscending:
            "textformat.abc"
        }
    }
}

@MainActor
@Observable
private final class CurrentAccountScrollState {
    var isHidden = false
}

private struct PhoneCurrentAccountActionsOverlay: View {
    let activeFilterCount: Int
    let scrollState: CurrentAccountScrollState
    let showsSavingAction: Bool
    let showsCreditAction: Bool
    let activePlannings: [Planning]
    let onExpense: () -> Void
    let onIncome: () -> Void
    let onSaving: () -> Void
    let onCredit: () -> Void
    let onReceipt: () -> Void
    let onFilters: () -> Void
    let onPlanning: (Planning) -> Void

    @State private var showsQuickActions = false

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
                if showsQuickActions {
                    Rectangle()
                        .fill(.ultraThinMaterial)
                        .opacity(0.82)
                        .ignoresSafeArea()
                        .contentShape(Rectangle())
                        .onTapGesture {
                            withAnimation(.snappy) {
                                showsQuickActions = false
                            }
                        }
                        .transition(.opacity)
                }

                VStack(alignment: .trailing, spacing: 10) {
                    if showsQuickActions {
                        quickActions
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                    }

                    ForEach(activePlannings) { planning in
                        planningButton(planning)
                    }

                    bottomActionButton(
                        systemImage: showsQuickActions ? "xmark" : "plus",
                        accessibilityLabel: AppStrings.text(.add)
                    ) {
                        withAnimation(.snappy) {
                            showsQuickActions.toggle()
                        }
                    }

                    bottomActionButton(
                        systemImage: "line.3.horizontal.decrease",
                        badge: activeFilterCount > 0 ? "\(activeFilterCount)" : nil,
                        accessibilityLabel: AppStrings.text(.filters)
                    ) {
                        showsQuickActions = false
                        onFilters()
                    }

                }
                .padding(.trailing, 18)
                .padding(.bottom, 44)
                .offset(y: scrollState.isHidden ? 180 : 0)
                .opacity(scrollState.isHidden ? 0 : 1)
                .allowsHitTesting(!scrollState.isHidden)
                .animation(.snappy, value: scrollState.isHidden)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
    }

    private var quickActions: some View {
        VStack(alignment: .trailing, spacing: 10) {
            quickActionButton(
                title: AppStrings.text(.expense),
                imageName: "QuickActionDespesa",
                action: closeAndRun(onExpense)
            )

            quickActionButton(
                title: AppStrings.text(.income),
                imageName: "QuickActionReceita",
                action: closeAndRun(onIncome)
            )

            if showsSavingAction {
                quickActionButton(
                    title: SavingsStrings.text(.saving),
                    imageName: "QuickActionPoupanca",
                    action: closeAndRun(onSaving)
                )
            }

            if showsCreditAction {
                quickActionButton(
                    title: CreditStrings.text(.credit),
                    imageName: "QuickActionCredito",
                    action: closeAndRun(onCredit)
                )
            }

            quickActionButton(
                title: AppStrings.text(.readReceipt),
                imageName: "QuickActionLerFatura",
                action: closeAndRun(onReceipt)
            )
        }
    }

    private func closeAndRun(_ action: @escaping () -> Void) -> () -> Void {
        {
            showsQuickActions = false
            action()
        }
    }

    private func quickActionButton(title: String, imageName: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Text(title)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(AppPalette.background)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                    .frame(width: 124, height: 34)
                    .background(AppPalette.surface.opacity(0.98), in: Capsule())
                    .shadow(color: AppPalette.background.opacity(0.12), radius: 8, y: 4)

                Image(imageName)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 58, height: 58)
                    .shadow(color: AppPalette.background.opacity(0.18), radius: 12, y: 7)

            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }

    private func planningButton(_ planning: Planning) -> some View {
        Button {
            showsQuickActions = false
            onPlanning(planning)
        } label: {
            Image(systemName: planning.planningType.iconName)
                .font(.title3.weight(.bold))
                .foregroundStyle(planning.planningType.color)
                .frame(width: 58, height: 58)
                .background(AppPalette.surface.opacity(0.96), in: Circle())
                .overlay {
                    Circle()
                        .stroke(planning.planningType.color.opacity(0.35), lineWidth: 1)
                }
                .shadow(color: AppPalette.background.opacity(0.18), radius: 12, y: 7)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(planning.name)
    }

    private func bottomActionButton(
        systemImage: String,
        badge: String? = nil,
        accessibilityLabel: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            ZStack(alignment: .topTrailing) {
                Image(systemName: systemImage)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(AppPalette.background.opacity(0.82))
                    .frame(width: 58, height: 58)
                    .background {
                        Circle()
                            .fill(AppPalette.surface.opacity(0.58))
                            .overlay {
                                Circle()
                                    .stroke(.black.opacity(0.6), lineWidth: 0.4)
                            }
                            .shadow(color: AppPalette.background.opacity(0.12), radius: 12, y: 6)
                    }
                    .contentShape(Circle())

                if let badge {
                    Text(badge)
                        .font(.caption2.bold())
                        .foregroundStyle(AppPalette.surface)
                        .frame(width: 22, height: 22)
                        .background(AppPalette.primary, in: Circle())
                        .offset(x: 2, y: -2)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityLabel)
    }
}

private struct ExpenseNoticeItem {
    let transaction: MoneyTransaction
    let month: Date
    let occurrenceDay: Int?

    var day: Int {
        occurrenceDay ?? transaction.effectiveDay(in: month)
    }
}

private enum SubscriptionAnalysisScope: String, CaseIterable, Identifiable {
    case monthly
    case all

    var id: String { rawValue }

    var title: String {
        switch self {
        case .monthly:
            AppStrings.text(.monthlyRecurrence)
        case .all:
            AppStrings.text(.all)
        }
    }
}

private struct ExpenseNotice: Identifiable {
    let id = UUID()
    let title: String
    let message: String
}

private struct OverdueExpenseNoticeSheet: View {
    let title: String
    let message: String
    let onConfirm: (Bool) -> Void

    @State private var suppressForToday = true

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text(message)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    Button {
                        suppressForToday.toggle()
                    } label: {
                        Label {
                            Text(AppStrings.text(.doNotShowAgainToday))
                        } icon: {
                            Image(systemName: suppressForToday ? "checkmark.square.fill" : "square")
                                .foregroundStyle(suppressForToday ? AppPalette.primary : AppPalette.mutedText)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(suppressForToday ? .isSelected : [])
                }
                .padding()
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(AppStrings.text(.ok)) {
                        onConfirm(suppressForToday)
                    }
                }
            }
        }
        .interactiveDismissDisabled()
        .presentationDetents([.medium, .large])
    }
}

private struct PaymentEditorRequest: Identifiable {
    let id = UUID()
    let transaction: MoneyTransaction
    let month: Date
    let occurrenceDay: Int?
    let initialAmount: Double
}

private struct SavingsHistoryRequest: Identifiable {
    let month: Date

    var id: Date { month }
}

private struct SavingsHistoryLine: Identifiable {
    let id = UUID()
    let title: String
    let subtitle: String
    let amount: Double
    let icon: String
}


private extension View {
    func analyticsDetailDestinations(
        saving: Binding<SavingAccount?>,
        credit: Binding<CreditAccount?>
    ) -> some View {
        navigationDestination(item: saving) { saving in
            SavingDetailView(saving: saving)
        }
        .navigationDestination(item: credit) { credit in
            CreditDetailView(credit: credit)
        }
    }
}


private struct ExpensePaymentReminder: Sendable {
    let identifier: String
    let title: String
    let body: String
    let fireDate: Date
}

struct ContentView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    // V1 collections are no longer queried by the original root. V2 ViewModels
    // own normal reads; these empty compatibility values are only used by legacy
    // helper code that is being removed area by area.
    private let transactions: [MoneyTransaction] = []
    private let payments: [ExpensePayment] = []
    private let paymentHistory: [PaymentHistoryEntry] = []
    private let exclusions: [RecurrenceExclusion] = []
    private let creditAccounts: [CreditAccount] = []
    private let creditMovements: [CreditMovement] = []
    private let savingAccounts: [SavingAccount] = []
    private let savingMovements: [SavingMovement] = []
    private let spendAccounts: [SpendAccount] = []
    private let accountMovements: [AccountMovement] = []
    private let plannings: [Planning] = []

    @AppStorage(AppPreferences.selectedCurrencyCodeKey) private var selectedCurrencyCode = ""
    @AppStorage(AppColorPalette.storageKey) private var selectedColorPalette = AppColorPalette.original.rawValue
    @AppStorage(AppPreferences.notificationsEnabledKey) private var notificationsEnabled = true
    @AppStorage(AppPreferences.launchPaymentReminderEnabledKey) private var launchPaymentReminderEnabled = true
    @AppStorage(AppPreferences.overdueExpenseNoticeSuppressedAtKey) private var overdueExpenseNoticeSuppressedAt = 0.0
    @AppStorage(AppPreferences.showsCurrentAccountBalanceCardKey) private var showsCurrentAccountBalanceCard = true
    @AppStorage(AppPreferences.showsCurrentAccountPlanningCardsKey) private var showsCurrentAccountPlanningCards = true
    @AppStorage("currentAccountPaymentFilter") private var storedPaymentFilter = CurrentAccountPaymentFilter.all.rawValue
    @AppStorage("currentAccountIncomeFilter") private var storedIncomeFilter = CurrentAccountIncomeFilter.all.rawValue
    @AppStorage("currentAccountFilteredCategories") private var storedFilteredCategories = ""
    @AppStorage("currentAccountFilteredExpenseType") private var storedFilteredExpenseType = ""
    @AppStorage("currentAccountFreeTextFilter") private var storedFreeTextFilter = ""
    @AppStorage("currentAccountSortOrder") private var storedSortOrder = CurrentAccountSortOrder.currentPaymentStatusOrder.rawValue
    @State private var selectedMonthOffset = 0
    @State private var monthNavigationDirection = 1
    @State private var selectedTab: MainTab = .currentAccount
    @State private var selectedPhoneTab: PhoneTab = .currentAccount
    @State private var currentAccountScrollState = CurrentAccountScrollState()
    @State private var managementNavigationResetID = UUID()
    @State private var showsPhoneAccountsManagement = false
    @State private var selectedCurrentAccountSidebarTab: CurrentAccountSidebarTab = .monthlyList
    @State private var selectedAnalyticsSidebarTab: AnalyticsSidebarTab = .overview
    @State private var analyticsSavingsCreditsFilter: AnalyticsSavingsCreditsFilter = .all
    @State private var selectedManagementSidebarTab: ManagementSidebarTab = .accounts
    @State private var selectedAnalyticsExpenseTab: AnalyticsExpenseTab = .whereSpent
    @State private var selectedAnalyticsPeriod: AnalyticsPeriod = .month
    @State private var selectedAnalyticsMonthOffset = 0
    @State private var selectedSubscriptionAnalysisScope: SubscriptionAnalysisScope = .monthly
    @State private var selectedAnalyticsHistoryFilterMode: AnalyticsHistoryFilterMode = .month
    @State private var selectedAnalyticsHistoryMonthOffset = 0
    @State private var analyticsHistoryStartDate = Date().monthStart
    @State private var analyticsHistoryEndDate = Date()
    @State private var selectedLightweightEvolutionKind: LightweightEvolutionKind = .balance
    @State private var selectedAnalyticsSavingDetail: SavingAccount?
    @State private var selectedAnalyticsCreditDetail: CreditAccount?
    @State private var analyticsExpenseDetailRequest: AnalyticsExpenseDetailRequest?
    @State private var lightweightEvolutionTable: LightweightEvolutionTable = .empty
    @State private var lightweightEvolutionSignatureSnapshot = ""
    @State private var isLightweightEvolutionLoading = false
    @State private var expandedLightweightEvolutionMarkerID: Date?
    @State private var selectedAdviceIndex = 0
    @State private var showsSavingsPotentialDetails = false
    @State private var annualAllocationPercentage = 25
    @State private var showsAnnualAllocationMonths = false
    @State private var excludedAnnualAllocationMonths: Set<Int> = []
    @State private var annualAllocationDetailsKind: AnnualAllocationSimulationKind?
    @State private var v2TransactionEditorRequest: V2TransactionEditorRequest?
    @State private var saveNoticeCenter = SaveResultNoticeCenter.shared
    @State private var v2PaymentEditorRequest: V2PaymentEditorRequest?
    @State private var v2CalendarDetailRow: CurrentAccountV2DisplayRow?
    @State private var v2CalendarDayRequest: CurrentAccountV2CalendarDayRequest?
    @State private var isProcessingPaymentChange = false
    @State private var currentAccountCreditMovementRequest: CurrentAccountCreditMovementRequest?
    @State private var selectedPlanningShortcut: Planning?
    @State private var calendarDayRequest: CalendarDayRequest?
    @State private var calendarDayExpandedTransactionID: UUID?
    @State private var showsSettings = false
    @State private var settingsInitialTab: SettingsTab = .budget
    @State private var showsQuickActions = false
    @State private var showsRecurringQuickActions = false
    @State private var showsReceiptScanner = false
    @State private var showsFilters = false
    @State private var showsUnpaidExpensesBreakdown = false
    @State private var monthRemainingBreakdownRequest: MonthRemainingBreakdownRequest?
    @State private var paymentFilter: CurrentAccountPaymentFilter = .all
    @State private var incomeFilter: CurrentAccountIncomeFilter = .all
    @State private var filteredCategories: Set<ExpenseCategory> = []
    @State private var filteredExpenseType = ""
    @State private var freeTextFilter = ""
    @State private var sortOrder: CurrentAccountSortOrder = .currentPaymentStatusOrder
    @State private var filtersAffectSummaryCards = false
    @State private var expenseNotice: ExpenseNotice?
    @State private var overdueExpenseNotice: ExpenseNotice?
    @State private var savingsHistoryRequest: SavingsHistoryRequest?
    @State private var currentAccountSummaryMetrics: CurrentAccountSummaryMetrics?
    @State private var currentAccountSummaryMetricsSignature: Int?
    @State private var currentAccountV2ViewModel: CurrentAccountV2ViewModel?
    @State private var managementAccountsV2ViewModel: AccountsV2ViewModel?
    @State private var managementCreditsV2ViewModel: CreditAccountsV2ViewModel?
    @State private var managementSavingsV2ViewModel: SavingAccountsV2ViewModel?
    @State private var managementPlanningV2ViewModel: PlanningV2ViewModel?
    @State private var managementRecurringV2ViewModel: RecurringTransactionsV2ViewModel?
    @State private var analyticsV2ViewModel: AnalyticsV2ViewModel?
    @State private var v2AuditHistoryRows: [AuditHistoryV2Row] = []
    @State private var didLoadStoredFilters = false
    @State private var didCheckOverdueExpenses = false
    @State private var didRunStartupMaintenance = false
    @State private var didFinishStartupMaintenance = false

    private let monthOffsets = Array(-12...12)
    private var selectedMonth: Date { Calendar.current.date(byAdding: .month, value: selectedMonthOffset, to: Date().monthStart) ?? Date().monthStart }
    private var selectedMonthV2PeriodKey: Int {
        let components = Calendar.current.dateComponents([.year, .month], from: selectedMonth)
        return (components.year ?? 0) * 100 + (components.month ?? 0)
    }

    private var currentAccountV2KindFilter: String? {
        switch (paymentFilter, incomeFilter) {
        case (.all, .all):
            return nil
        case (.all, _):
            return "income"
        case (_, .all):
            return "expense"
        default:
            return nil
        }
    }

    private var currentAccountV2StatusFilter: String? {
        switch (paymentFilter, incomeFilter) {
        case (.paid, .all), (.all, .received):
            return "paid"
        case (.unpaid, .all), (.all, .pending):
            return "unpaid"
        default:
            return nil
        }
    }

    private var currentAccountV2ReloadSignature: String {
        let kind = currentAccountV2KindFilter ?? "all"
        let status = currentAccountV2StatusFilter ?? "all"
        return "\(selectedMonthV2PeriodKey)-\(kind)-\(status)"
    }

    private func v2PeriodKey(for date: Date) -> Int {
        let components = Calendar.current.dateComponents([.year, .month], from: date)
        return (components.year ?? 0) * 100 + (components.month ?? 0)
    }
    private var currentMonth: Date { Date().monthStart }
    private var managementRecurringMonthlyBalance: Double {
        if let rows = managementRecurringV2ViewModel?.rows {
            let income = rows
                .filter { $0.status == "active" && $0.kind == TransactionKind.income.rawValue && $0.frequency == "monthly" }
                .reduce(Int64.zero) { $0 + $1.amountMinorUnits }
            let expenses = rows
                .filter { $0.status == "active" && $0.kind == TransactionKind.expense.rawValue && $0.frequency == "monthly" }
                .reduce(Int64.zero) { $0 + $1.amountMinorUnits }
            let scale = rows.first?.minorUnitScale ?? 2
            return NSDecimalNumber(decimal: MoneyV2Value(minorUnits: income - expenses, currencyCode: rows.first?.currencyCode ?? "EUR", minorUnitScale: scale).decimalValue).doubleValue
        }
        return 0
    }
    private var managementTotalSaved: Double {
        if let rows = managementSavingsV2ViewModel?.rows {
            return NSDecimalNumber(decimal: rows.reduce(Decimal.zero) { $0 + $1.balance.decimalValue }).doubleValue
        }
        return 0
    }
    private var managementTotalDebt: Double {
        if let rows = managementCreditsV2ViewModel?.rows {
            return NSDecimalNumber(decimal: rows.reduce(Decimal.zero) { $0 + $1.balance.decimalValue }).doubleValue
        }
        return 0
    }
    private var managementActivePlanningCount: Int {
        if let rows = managementPlanningV2ViewModel?.rows {
            return rows.filter { $0.status == "active" }.count
        }
        return 0
    }

    private var activePlanningShortcuts: [Planning] {
        plannings
            .filter { $0.planningStatus == .active }
            .sorted { first, second in
                if first.createdAt != second.createdAt {
                    return first.createdAt > second.createdAt
                }
                return first.name.localizedCaseInsensitiveCompare(second.name) == .orderedAscending
            }
    }

    private var managementActivePlanningSummary: String {
        if AppStrings.currentLanguage == .portuguese {
            return managementActivePlanningCount == 1 ? "Ativo" : "Ativos"
        } else {
            return managementActivePlanningCount == 1 ? "Active" : "Active"
        }
    }
    private var primarySpendAccount: SpendAccount? {
        spendAccounts.first(where: \.isPrimary) ?? spendAccounts.first
    }
    private var totalSpendAccountsBalance: Double {
        if let rows = managementAccountsV2ViewModel?.rows, !rows.isEmpty,
           let first = rows.first {
            let total = MoneyV2Value(
                minorUnits: managementAccountsV2ViewModel?.totalBalanceMinorUnits ?? 0,
                currencyCode: first.currencyCode,
                minorUnitScale: first.minorUnitScale
            )
            return NSDecimalNumber(decimal: total.decimalValue).doubleValue
        }
        return 0
    }
    private var primarySpendAccountBalance: Double? {
        primarySpendAccount?.balance(with: accountMovements)
    }
    private var hasMultipleSpendAccounts: Bool {
        spendAccounts.count > 1
    }
    private var selectedMonthShowsCurrentDay: Bool {
        Calendar.current.isDate(selectedMonth, equalTo: Date(), toGranularity: .month)
    }
    private var shouldShowMonthUnpaidCard: Bool {
        selectedMonth.monthStart >= currentMonth.monthStart
    }
    private var currentDayNumber: Int {
        Calendar.current.component(.day, from: Date())
    }
    private var calculator: MoneyCalculationService {
        MoneyCalculationService(transactions: transactions, payments: payments, exclusions: exclusions)
    }
    private var selectedTransactions: [MoneyTransaction] { calculator.visibleTransactions(in: selectedMonth) }
    private var selectedFilteredTransactions: [MoneyTransaction] { filteredTransactions(in: selectedMonth) }
    private var currentMonthTransactions: [MoneyTransaction] { calculator.visibleTransactions(in: currentMonth) }
    private var currentYear: Int { Calendar.current.component(.year, from: Date()) }
    private var currentYearMonths: [Date] {
        MoneyCalculationService.monthsInYear(currentYear)
    }
    private var notificationScheduleSignature: Int {
        var hasher = Hasher()
        hasher.combine(notificationsEnabled)
        hasher.combine(Calendar.current.component(.year, from: Date()))
        hasher.combine(Calendar.current.component(.month, from: Date()))
        hasher.combine(currentAccountV2ViewModel?.presentation?.rows.count ?? 0)
        return hasher.finalize()
    }

    private var currentAccountBalanceOnlySignature: Int {
        var hasher = Hasher()
        let monthStart = selectedMonth.monthStart
        hasher.combine(selectedMonthOffset)
        hasher.combine(filtersAffectSummaryCards)
        if filtersAffectSummaryCards {
            hasher.combine(paymentFilter.rawValue)
            hasher.combine(incomeFilter.rawValue)
            hasher.combine(filteredExpenseType)
            hasher.combine(freeTextFilter)
            filteredCategories
                .map(\.rawValue)
                .sorted()
                .forEach { hasher.combine($0) }
        }

        // Keep this signature cheap: do not resolve recurrences or build
        // the filtered month list while SwiftUI is presenting the new month.
        transactions.forEach { transaction in
            hasher.combine(transaction.id)
            hasher.combine(transaction.amount)
            hasher.combine(transaction.day)
            hasher.combine(transaction.kind)
            hasher.combine(transaction.recurrenceType)
            hasher.combine(transaction.recurrenceEndMonthStart)
        }

        payments
            .filter { $0.monthStart == monthStart }
            .forEach { payment in
                hasher.combine(payment.transactionID)
                hasher.combine(payment.occurrenceDay)
                hasher.combine(payment.amountPaid)
            }

        exclusions
            .filter { $0.monthStart == monthStart }
            .forEach { exclusion in
                hasher.combine(exclusion.transactionID)
                hasher.combine(exclusion.occurrenceDay)
            }

        spendAccounts.forEach { account in
            hasher.combine(account.id)
            hasher.combine(account.name)
            hasher.combine(account.initialBalance)
            hasher.combine(account.isPrimary)
        }

        accountMovements.forEach { movement in
            hasher.combine(movement.accountID)
            hasher.combine(movement.amount)
            hasher.combine(movement.date)
        }

        return hasher.finalize()
    }

    private var currentAccountSummarySignature: Int {
        var hasher = Hasher()
        hasher.combine(selectedMonthOffset)
        hasher.combine(filtersAffectSummaryCards)
        if filtersAffectSummaryCards {
            hasher.combine(paymentFilter.rawValue)
            hasher.combine(incomeFilter.rawValue)
            hasher.combine(filteredExpenseType)
            hasher.combine(freeTextFilter)
            filteredCategories
                .map(\.rawValue)
                .sorted()
                .forEach { hasher.combine($0) }
        }

        transactions.forEach { transaction in
            hasher.combine(transaction.id)
            hasher.combine(transaction.title)
            hasher.combine(transaction.displayName)
            hasher.combine(transaction.kind)
            hasher.combine(transaction.expenseCategory)
            hasher.combine(transaction.day)
            hasher.combine(transaction.amount)
            hasher.combine(transaction.monthStart)
            hasher.combine(transaction.recurrenceType)
            hasher.combine(transaction.recurrenceMonth)
            hasher.combine(transaction.recurrenceEndMonthStart)
            hasher.combine(transaction.budgetAllocationType)
            hasher.combine(transaction.budgetMonthStart)
        }

        payments.forEach { payment in
            hasher.combine(payment.transactionID)
            hasher.combine(payment.monthStart)
            hasher.combine(payment.occurrenceDay)
            hasher.combine(payment.amountPaid)
        }

        exclusions.forEach { exclusion in
            hasher.combine(exclusion.transactionID)
            hasher.combine(exclusion.monthStart)
        }

        spendAccounts.forEach { account in
            hasher.combine(account.id)
            hasher.combine(account.initialBalance)
            hasher.combine(account.isPrimary)
        }

        accountMovements.forEach { movement in
            hasher.combine(movement.accountID)
            hasher.combine(movement.amount)
            hasher.combine(movement.date)
        }

        return hasher.finalize()
    }

    private var activeFilterCount: Int {
        var count = 0
        if paymentFilter != .all { count += 1 }
        if incomeFilter != .all { count += 1 }
        if !filteredCategories.isEmpty { count += 1 }
        if !filteredExpenseType.isEmpty { count += 1 }
        if !freeTextFilter.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { count += 1 }
        return count
    }
    private var shouldApplyFiltersToSummaryCards: Bool {
        filtersAffectSummaryCards && activeFilterCount > 0
    }
    private var selectedMonthExpenseTypeOptions: [ExpenseTypePoint] {
        var options: [String: ExpenseTypePoint] = [:]

        // The V2 current-account screen is no longer backed by the legacy
        // transaction query. Keep the original filter populated from the V2
        // presentation rows so newly created expense types remain selectable.
        currentAccountV2ViewModel?.presentation?.rows
            .filter { !$0.isIncome && !($0.expenseName ?? $0.title).isEmpty }
            .forEach { row in
                let category = ExpenseCategory(rawValue: row.category ?? "") ?? .needs
                let expenseName = row.expenseName ?? row.title
                let key = "\(category.rawValue)-\(expenseName)"
                options[key] = ExpenseTypePoint(title: expenseName, category: category, amount: 0)
            }

        return options.values.sorted { first, second in
            first.title.localizedCaseInsensitiveCompare(second.title) == .orderedAscending
        }
    }
    private var accountOccurrencesUntilToday: [TransactionOccurrence] {
        calculator.accountOccurrencesUntilToday(now: Date())
    }
    private var accountSummary: AccountSummary {
        calculator.accountSummary(until: Date())
    }
    private var futureBudgetReservations: [ReservedIncomeSummary] {
        accountSummary.reservedForFutureBudgets
    }
    private var firstFutureBudgetReservation: ReservedIncomeSummary? {
        futureBudgetReservations.first
    }
    private var futureBudgetReservationTotal: Double {
        accountSummary.reservedForFutureBudgetsTotal
    }
    private var futureBudgetReservationFootnote: String {
        guard let firstFutureBudgetReservation else { return "" }
        let total = futureBudgetReservationTotal
        return String(
            format: AppStrings.text(.reservedForBudgetSummary),
            total.currencyText,
            firstFutureBudgetReservation.budgetMonth.monthTitle
        )
    }
    private var balanceCardFootnote: String {
        var parts: [String] = []
        if hasMultipleSpendAccounts {
            parts.append(String(format: AppStrings.text(.totalAllAccountsSummary), totalSpendAccountsBalance.currencyText))
        }
        if !futureBudgetReservationFootnote.isEmpty {
            parts.append(futureBudgetReservationFootnote)
        }
        return parts.joined(separator: "\n")
    }
    private var balanceHelpText: String {
        guard let firstFutureBudgetReservation, futureBudgetReservationTotal > 0 else {
            return AppStrings.text(.balanceThisMonthHelp)
        }

        return String(
            format: AppStrings.text(.reservedBalanceHelpMessage),
            inAccount.currencyText,
            futureBudgetReservationTotal.currencyText,
            firstFutureBudgetReservation.budgetMonth.monthTitle,
            currentMonth.monthTitle
        )
    }

    private var monthUnpaidExpenses: Double {
        guard shouldApplyFiltersToSummaryCards else {
            return unpaidExpenses(in: selectedMonth)
        }

        return selectedFilteredTransactions
            .filter { $0.kind == TransactionKind.expense.rawValue }
            .reduce(0) { total, transaction in
                total + filteredUnpaidAmount(for: transaction, in: selectedMonth)
            }
    }

    private func filteredUnpaidAmount(for transaction: MoneyTransaction, in month: Date) -> Double {
        transaction.occurrenceDays(in: month, exclusions: exclusions).reduce(0) { total, day in
            let occurrenceDay = transaction.recurrence == .weekly ? day : nil
            let scheduledAmount = transaction.scheduledAmount(in: month, occurrenceDay: occurrenceDay)
            let paidAmount = paidAmount(for: transaction, in: month, occurrenceDay: occurrenceDay)
            let isPaid = paidAmount >= scheduledAmount

            if paymentFilter == .paid && !isPaid { return total }
            if paymentFilter == .unpaid && isPaid { return total }

            return total + max(scheduledAmount - paidAmount, 0)
            }
    }

    private func unpaidExpenses(in month: Date) -> Double {
        calculator.monthSummary(in: month).unpaidExpenses
    }

    private var unpaidExpenseLines: [UnpaidExpenseLine] {
        let sourceTransactions = shouldApplyFiltersToSummaryCards ? selectedFilteredTransactions : selectedTransactions

        return sourceTransactions
            .filter { $0.kind == TransactionKind.expense.rawValue }
            .flatMap { transaction in
                transaction.occurrenceDays(in: selectedMonth, exclusions: exclusions).compactMap { day -> UnpaidExpenseLine? in
                    let occurrenceDay = transaction.recurrence == .weekly ? day : nil
                    let scheduledAmount = transaction.scheduledAmount(in: selectedMonth, occurrenceDay: occurrenceDay)
                    let paidAmount = paidAmount(for: transaction, in: selectedMonth, occurrenceDay: occurrenceDay)
                    let remainingAmount = max(scheduledAmount - paidAmount, 0)
                    guard remainingAmount > 0.005 else { return nil }

                    return UnpaidExpenseLine(
                        title: unpaidExpenseTitle(for: transaction),
                        subtitle: unpaidExpenseSubtitle(for: transaction, day: day),
                        day: day,
                        scheduledAmount: scheduledAmount,
                        paidAmount: paidAmount,
                        remainingAmount: remainingAmount,
                        isWeekly: transaction.recurrence == .weekly
                    )
                }
            }
            .sorted { first, second in
                if first.day != second.day { return first.day < second.day }
                return first.title.localizedCaseInsensitiveCompare(second.title) == .orderedAscending
            }
    }

    private var unpaidExpenseLinesTotal: Double {
        unpaidExpenseLines.reduce(0) { $0 + $1.remainingAmount }
    }

    private func unpaidExpenseTitle(for transaction: MoneyTransaction) -> String {
        let title = transaction.title.trimmingCharacters(in: .whitespacesAndNewlines)
        return title.isEmpty ? transaction.displayName : title
    }

    private func unpaidExpenseSubtitle(for transaction: MoneyTransaction, day: Int) -> String {
        var parts = ["Dia \(day)"]

        if transaction.recurrence == .weekly {
            parts.append(AppStrings.text(.weeklyRecurrence))
        }

        if !transaction.displayName.isEmpty, transaction.displayName != transaction.title {
            parts.append(transaction.displayName)
        }

        return parts.joined(separator: " - ")
    }

    private var monthIncome: Double {
        calculator.monthSummary(in: selectedMonth).income
    }

    private var monthExpenses: Double {
        calculator.monthSummary(in: selectedMonth).expenses
    }

    private var incomeUntilToday: Double {
        accountSummary.incomeUntilToday
    }

    private var paidExpensesUntilToday: Double {
        accountSummary.paidExpensesUntilToday
    }

    private var inAccount: Double { primarySpendAccountBalance ?? accountSummary.availableBalance }
    private var totalAvailableBalance: Double {
        spendAccounts.isEmpty ? accountSummary.availableBalance : totalSpendAccountsBalance
    }
    private var currentSpendableBalance: Double {
        totalAvailableBalance - futureBudgetReservationTotal
    }

    private func auditBalanceAfter(delta: Double = 0) -> Double {
        totalAvailableBalance + delta
    }

    private func insertAuditLog(
        action: AuditLogAction,
        title: String,
        details: String = "",
        note: String = "",
        amount: Double = 0,
        balanceAfter: Double? = nil,
        accountID: UUID? = nil,
        relatedAccountID: UUID? = nil,
        transactionID: UUID? = nil,
        paymentHistoryID: UUID? = nil,
        creditID: UUID? = nil,
        savingID: UUID? = nil,
        date: Date = Date()
    ) {
        let currencyCode = selectedCurrencyCode.isEmpty ? "EUR" : selectedCurrencyCode
        let amountValue = MoneyV2Value(legacyDouble: amount, currencyCode: currencyCode, minorUnitScale: 2)
        let balanceValue = MoneyV2Value(
            legacyDouble: balanceAfter ?? auditBalanceAfter(),
            currencyCode: currencyCode,
            minorUnitScale: 2
        )
        let eventIdentity = [
            "ui-audit",
            action.rawValue,
            transactionID?.uuidString ?? "none",
            paymentHistoryID?.uuidString ?? "none",
            String(date.timeIntervalSince1970)
        ].joined(separator: "::")

        try? AuditLogServiceV2(context: modelContext).append(
            eventIdentity: eventIdentity,
            date: date,
            action: action.rawValue,
            title: title,
            details: details,
            note: note,
            amountMinorUnits: amountValue.minorUnits,
            balanceAfterMinorUnits: balanceValue.minorUnits,
            accountID: accountID,
            relatedAccountID: relatedAccountID,
            transactionID: transactionID,
            paymentHistoryID: paymentHistoryID,
            creditID: creditID,
            savingID: savingID
        )
    }
    private var isSelectedMonthInSpendableWindow: Bool {
        guard let maximumMonth = Calendar.current.date(byAdding: .month, value: 2, to: currentMonth) else {
            return Calendar.current.isDate(selectedMonth, equalTo: currentMonth, toGranularity: .month)
        }

        return selectedMonth >= currentMonth && selectedMonth <= maximumMonth.monthStart
    }
    private var monthRemaining: Double? {
        guard isSelectedMonthInSpendableWindow else { return nil }

        let calendar = Calendar.current
        let selectedMonthStart = selectedMonth.monthStart
        let currentMonthStart = currentMonth.monthStart
        let pendingCurrentMonthIncome = currentAccountPendingIncome(
            in: currentMonthStart,
            using: calculator
        )
        var projectedRemaining = currentSpendableBalance + pendingCurrentMonthIncome - unpaidExpenses(in: currentMonthStart)

        guard selectedMonthStart > currentMonthStart else {
            return shouldApplyFiltersToSummaryCards
                ? currentSpendableBalance + pendingCurrentMonthIncome - monthUnpaidExpenses
                : projectedRemaining
        }

        var projectedMonth = calendar.date(byAdding: .month, value: 1, to: currentMonthStart)?.monthStart
        while let month = projectedMonth, month <= selectedMonthStart {
            let summary = calculator.monthSummary(in: month)
            projectedRemaining += summary.income - summary.unpaidExpenses
            projectedMonth = calendar.date(byAdding: .month, value: 1, to: month)?.monthStart
        }

        return projectedRemaining
    }
    @MainActor
    private func refreshCurrentAccountSummaryMetrics(for signature: Int) async {
        guard currentAccountSummaryMetrics == nil || currentAccountSummaryMetricsSignature != signature else {
            return
        }

        currentAccountSummaryMetrics = nil

        // The balance is independent and available immediately.
        currentAccountSummaryMetrics = makeCurrentAccountBalanceOnlyMetrics(
            monthUnpaidExpenses: 0,
            isMonthUnpaidLoading: true
        )
        currentAccountSummaryMetricsSignature = signature

        // Present the month first. The unpaid card owns this separate,
        // cancellable background calculation.
        try? await Task.sleep(for: .milliseconds(300))
        guard !Task.isCancelled else { return }

        let month = selectedMonth
        let unpaidExpenses = currentAccountMonthUnpaidExpenses(in: month)

        guard !Task.isCancelled,
              signature == currentAccountBalanceOnlySignature
        else { return }

        currentAccountSummaryMetrics = makeCurrentAccountBalanceOnlyMetrics(
            monthUnpaidExpenses: unpaidExpenses,
            isMonthUnpaidLoading: false
        )
    }

    private func currentAccountSummaryBackgroundMonths(now: Date) -> [Date] {
        let currentMonthStart = now.monthStart
        let selectedMonthStart = selectedMonth.monthStart
        guard let firstMonth = transactions.map(\.monthStart.monthStart).min() else {
            return [currentMonthStart, selectedMonthStart]
        }

        let lastMonth = max(currentMonthStart, selectedMonthStart)
        return months(from: firstMonth, through: lastMonth)
    }

    private func currentAccountMonthUnpaidExpenses(in month: Date) -> Double {
        let monthStart = month.monthStart
        let monthPayments = payments.filter { $0.monthStart == monthStart }
        let monthExclusions = exclusions.filter { $0.monthStart == monthStart }

        // Resolve visibility using only records capable of affecting this month.
        let scopedCalculator = MoneyCalculationService(
            transactions: transactions,
            payments: monthPayments,
            exclusions: monthExclusions
        )
        let visibleTransactions = scopedCalculator.visibleTransactions(in: month)
        let monthCalculator = MoneyCalculationService(
            transactions: visibleTransactions,
            payments: monthPayments,
            exclusions: monthExclusions
        )

        guard shouldApplyFiltersToSummaryCards else {
            return monthCalculator.monthSummary(in: month).unpaidExpenses
        }

        let receivedIncomeKeys = receivedIncomeKeys
        return visibleTransactions
            .filter {
                transactionMatchesCurrentAccountFilters(
                    $0,
                    in: month,
                    receivedIncomeKeys: receivedIncomeKeys
                )
            }
            .filter { $0.kind == TransactionKind.expense.rawValue }
            .reduce(0) { total, transaction in
                total + transaction.occurrenceDays(in: month, exclusions: monthExclusions)
                    .reduce(0) { occurrenceTotal, day in
                        let occurrenceDay = transaction.recurrence == .weekly ? day : nil
                        let scheduled = transaction.scheduledAmount(
                            in: month,
                            occurrenceDay: occurrenceDay
                        )
                        let paid = monthCalculator.paidAmount(
                            for: transaction,
                            in: month,
                            occurrenceDay: occurrenceDay
                        )
                        return occurrenceTotal + max(scheduled - paid, 0)
                    }
            }
    }

    private func makeCurrentAccountBalanceOnlyMetrics(
        monthUnpaidExpenses: Double,
        isMonthUnpaidLoading: Bool
    ) -> CurrentAccountSummaryMetrics {
        let orderedSpendAccounts = spendAccounts.sorted { first, second in
            if first.isPrimary != second.isPrimary {
                return first.isPrimary
            }
            return first.createdAt < second.createdAt
        }
        let accountBalances = orderedSpendAccounts.map { account in
            SpendAccountBalanceMetric(
                id: account.id,
                name: account.name,
                balance: account.balance(with: accountMovements)
            )
        }
        let totalBalance = accountBalances.reduce(0) { $0 + $1.balance }
        let primaryBalance = accountBalances.first?.balance
        let fallbackBalance = spendAccounts.isEmpty
            ? MoneyCalculationService(
                transactions: transactions,
                payments: payments,
                exclusions: exclusions
            ).accountSummary(until: Date()).availableBalance
            : totalBalance
        let balanceFootnote = accountBalances.count > 1
            ? String(format: AppStrings.text(.totalAllAccountsSummary), totalBalance.currencyText)
            : ""

        return CurrentAccountSummaryMetrics(
            inAccount: primaryBalance ?? fallbackBalance,
            accountBalances: accountBalances,
            monthUnpaidExpenses: monthUnpaidExpenses,
            isMonthUnpaidLoading: isMonthUnpaidLoading,
            monthRemainingCalculation: nil,
            monthRemainingFootnote: "",
            balanceHelpText: AppStrings.text(.balanceThisMonthHelp),
            balanceFootnote: balanceFootnote,
            balanceHelpTitle: nil
        )
    }

    private func makeCurrentAccountSummaryMetrics(
        backgroundResult: MoneyCalculationBackgroundResult
    ) -> CurrentAccountSummaryMetrics {
        let calculator = MoneyCalculationService(transactions: transactions, payments: payments, exclusions: exclusions)
        let accountSummary = backgroundResult.accountSummary
        let orderedSpendAccounts = spendAccounts.sorted { first, second in
            if first.isPrimary != second.isPrimary {
                return first.isPrimary
            }
            return first.createdAt < second.createdAt
        }
        let accountBalances = orderedSpendAccounts.map { account in
            SpendAccountBalanceMetric(
                id: account.id,
                name: account.name,
                balance: account.balance(with: accountMovements)
            )
        }
        let totalSpendAccountsBalance = spendAccounts.reduce(0) { $0 + $1.balance(with: accountMovements) }
        let primarySpendAccount = spendAccounts.first(where: \.isPrimary) ?? spendAccounts.first
        let primarySpendAccountBalance = primarySpendAccount?.balance(with: accountMovements)
        let inAccount = primarySpendAccountBalance ?? accountSummary.availableBalance
        let totalAvailableBalance = spendAccounts.isEmpty ? accountSummary.availableBalance : totalSpendAccountsBalance
        let futureBudgetReservations = accountSummary.reservedForFutureBudgets
        let firstFutureBudgetReservation = futureBudgetReservations.first
        let futureBudgetReservationTotal = accountSummary.reservedForFutureBudgetsTotal
        let futureBudgetReservationFootnote: String

        if let firstFutureBudgetReservation {
            futureBudgetReservationFootnote = String(
                format: AppStrings.text(.reservedForBudgetSummary),
                futureBudgetReservationTotal.currencyText,
                firstFutureBudgetReservation.budgetMonth.monthTitle
            )
        } else {
            futureBudgetReservationFootnote = ""
        }

        var balanceFootnoteParts: [String] = []
        if spendAccounts.count > 1 {
            balanceFootnoteParts.append(String(format: AppStrings.text(.totalAllAccountsSummary), totalSpendAccountsBalance.currencyText))
        }
        if !futureBudgetReservationFootnote.isEmpty {
            balanceFootnoteParts.append(futureBudgetReservationFootnote)
        }

        let balanceHelpText: String
        if let firstFutureBudgetReservation, futureBudgetReservationTotal > 0 {
            balanceHelpText = String(
                format: AppStrings.text(.reservedBalanceHelpMessage),
                inAccount.currencyText,
                futureBudgetReservationTotal.currencyText,
                firstFutureBudgetReservation.budgetMonth.monthTitle,
                currentMonth.monthTitle
            )
        } else {
            balanceHelpText = AppStrings.text(.balanceThisMonthHelp)
        }

        let monthUnpaidExpenses = currentAccountMonthUnpaidExpenses(
            using: calculator,
            backgroundResult: backgroundResult
        )
        let currentSpendableBalance = totalAvailableBalance - futureBudgetReservationTotal
        let pendingCurrentMonthIncome = currentAccountPendingIncome(
            in: currentMonth,
            using: calculator
        )
        let monthRemainingCalculation = currentAccountMonthRemainingCalculation(
            backgroundResult: backgroundResult,
            currentSpendableBalance: currentSpendableBalance,
            pendingCurrentMonthIncome: pendingCurrentMonthIncome,
            monthUnpaidExpenses: monthUnpaidExpenses
        )
        let monthRemainingFootnote = currentAccountMonthRemainingFootnote(
            backgroundResult: backgroundResult,
            monthUnpaidExpenses: monthUnpaidExpenses
        )

        return CurrentAccountSummaryMetrics(
            inAccount: inAccount,
            accountBalances: accountBalances,
            monthUnpaidExpenses: monthUnpaidExpenses,
            isMonthUnpaidLoading: false,
            monthRemainingCalculation: monthRemainingCalculation,
            monthRemainingFootnote: monthRemainingFootnote,
            balanceHelpText: balanceHelpText,
            balanceFootnote: balanceFootnoteParts.joined(separator: "\n"),
            balanceHelpTitle: futureBudgetReservationTotal > 0 ? AppStrings.text(.reservedBalanceHelpTitle) : nil
        )
    }

    private func currentAccountMonthUnpaidExpenses(
        using calculator: MoneyCalculationService,
        backgroundResult: MoneyCalculationBackgroundResult
    ) -> Double {
        guard shouldApplyFiltersToSummaryCards else {
            return backgroundResult.monthSummaries[selectedMonth.monthStart]?.unpaidExpenses ?? 0
        }

        return filteredTransactions(in: selectedMonth)
            .filter { $0.kind == TransactionKind.expense.rawValue }
            .reduce(0) { total, transaction in
                total + filteredUnpaidAmount(for: transaction, in: selectedMonth)
            }
    }

    private func currentAccountMonthRemainingCalculation(
        backgroundResult: MoneyCalculationBackgroundResult,
        currentSpendableBalance: Double,
        pendingCurrentMonthIncome: Double,
        monthUnpaidExpenses: Double
    ) -> MonthRemainingCalculation? {
        guard isSelectedMonthInSpendableWindow else { return nil }

        let calendar = Calendar.current
        let selectedMonthStart = selectedMonth.monthStart
        let currentMonthStart = currentMonth.monthStart
        let currentMonthUnpaid = shouldApplyFiltersToSummaryCards && selectedMonthStart == currentMonthStart
            ? monthUnpaidExpenses
            : backgroundResult.monthSummaries[currentMonthStart]?.unpaidExpenses ?? 0
        var calculation = MonthRemainingCalculation(
            base: currentSpendableBalance,
            income: pendingCurrentMonthIncome,
            unpaidExpenses: currentMonthUnpaid
        )

        guard selectedMonthStart > currentMonthStart else {
            return calculation
        }

        var projectedMonth = calendar.date(byAdding: .month, value: 1, to: currentMonthStart)?.monthStart
        while let month = projectedMonth, month <= selectedMonthStart {
            guard let summary = backgroundResult.monthSummaries[month] else { break }
            calculation = MonthRemainingCalculation(
                base: calculation.result,
                income: summary.income,
                unpaidExpenses: summary.unpaidExpenses
            )
            projectedMonth = calendar.date(byAdding: .month, value: 1, to: month)?.monthStart
        }

        return calculation
    }

    private func currentAccountPendingIncome(
        in month: Date,
        using calculator: MoneyCalculationService
    ) -> Double {
        let monthStart = month.monthStart
        let incomeTransactions = shouldApplyFiltersToSummaryCards
            ? filteredTransactions(in: monthStart)
            : calculator.visibleTransactions(in: monthStart)
        let receivedKeys = receivedIncomeKeys

        return incomeTransactions
            .filter {
                $0.kind == TransactionKind.income.rawValue
                    && $0.isBudgeted(in: monthStart, receivedMonth: monthStart)
            }
            .reduce(0) { total, transaction in
                let pendingAmount = transaction
                    .occurrenceDays(in: monthStart, exclusions: exclusions)
                    .filter { day in
                        !receivedKeys.contains(
                            IncomeReceiptKey(
                                transactionID: transaction.id,
                                date: monthStart.date(day: day)
                            )
                        )
                    }
                    .reduce(0) { subtotal, day in
                        subtotal + transaction.scheduledAmount(
                            in: monthStart,
                            occurrenceDay: transaction.recurrence == .weekly ? day : nil
                        )
                    }
                return total + pendingAmount
            }
    }

    private func currentAccountMonthRemainingFootnote(
        backgroundResult: MoneyCalculationBackgroundResult,
        monthUnpaidExpenses: Double
    ) -> String {
        guard Calendar.current.isDate(selectedMonth, equalTo: currentMonth, toGranularity: .month) else { return "" }

        let previousUnpaidExpenses = previousMonthsUnpaidExpensesTotal(
            backgroundResult: backgroundResult
        )
        guard previousUnpaidExpenses > 0.005 else { return "" }

        let totalUnpaidExpenses = previousUnpaidExpenses + monthUnpaidExpenses
        return String(
            format: AppStrings.text(.monthRemainingUnpaidBreakdown),
            previousUnpaidExpenses.currencyText,
            monthUnpaidExpenses.currencyText,
            totalUnpaidExpenses.currencyText
        )
    }

    private func previousMonthsUnpaidExpensesTotal(
        backgroundResult: MoneyCalculationBackgroundResult
    ) -> Double {
        guard let firstMonth = transactions.map(\.monthStart.monthStart).min(),
              let previousMonth = Calendar.current.date(byAdding: .month, value: -1, to: currentMonth)?.monthStart,
              firstMonth <= previousMonth
        else { return 0 }

        return months(from: firstMonth, through: previousMonth)
            .reduce(0) { total, month in
                total + (backgroundResult.monthSummaries[month]?.unpaidExpenses ?? 0)
            }
    }
    private var selectedAnalyticsMonth: Date {
        Calendar.current.date(byAdding: .month, value: selectedAnalyticsMonthOffset, to: Date().monthStart) ?? Date().monthStart
    }
    private var analyticsMonths: [Date] {
        selectedAnalyticsPeriod == .month ? [selectedAnalyticsMonth] : currentYearMonths
    }
    private var analyticsCategoryExpenses: [CategoryExpensePoint] {
        (analyticsV2ViewModel?.categoryExpenses(in: analyticsMonths) ?? [])
            .map { CategoryExpensePoint(category: $0.category, amount: sanitizedChartAmount($0.amount)) }
    }
    private var analyticsExpenseTotal: Double {
        analyticsCategoryExpenses.reduce(0) { $0 + $1.amount }
    }
    private var analyticsExpenseTypePoints: [ExpenseTypePoint] {
        (analyticsV2ViewModel?.expenseTypePoints(in: analyticsMonths) ?? [])
            .map { ExpenseTypePoint(title: $0.title, category: $0.category, amount: sanitizedChartAmount($0.amount)) }
            .filter { $0.amount > 0 }
    }

    private func analyticsExpenseDetailLines(
        for request: AnalyticsExpenseDetailRequest
    ) -> [AnalyticsExpenseDetailLine] {
        analyticsV2ViewModel?.expenseDetailLines(
            title: request.title,
            category: request.category,
            months: request.months
        ) ?? []
    }
    private var budgetReferencePoints: [CategoryExpensePoint] {
        [
            CategoryExpensePoint(category: .needs, amount: 50),
            CategoryExpensePoint(category: .wants, amount: 30),
            CategoryExpensePoint(category: .savingsAndDebt, amount: 20)
        ]
    }
    private var configuredSubscriptions: [RecurringTransactionV2] {
        return (managementRecurringV2ViewModel?.rows ?? [])
            .filter { row in
                row.kind.lowercased() != "income"
                    && row.status == "active"
                    && normalized(row.descriptionText).contains("subscr")
            }
            .sorted {
                if $0.descriptionText != $1.descriptionText {
                    return $0.descriptionText.localizedCaseInsensitiveCompare($1.descriptionText) == .orderedAscending
                }
                return $0.startsAt < $1.startsAt
            }
    }
    private var displayedConfiguredSubscriptions: [RecurringTransactionV2] {
        switch selectedSubscriptionAnalysisScope {
        case .monthly:
            configuredSubscriptions.filter { $0.frequency.lowercased() == "monthly" }
        case .all:
            configuredSubscriptions
        }
    }
    private var linkedSavingMovementIDs: Set<UUID> {
        Set(transactions.compactMap(\.linkedSavingMovementID))
    }

    private func savingsHistoryAmount(in month: Date) -> Double {
        savingsHistoryLines(in: month).reduce(0) { $0 + $1.amount }
    }

    private func savingsHistoryLines(in month: Date) -> [SavingsHistoryLine] {
        let currentAccountLines = calculator.visibleTransactions(in: month)
            .filter { transaction in
                guard transaction.kind == TransactionKind.expense.rawValue else { return false }
                let searchableText = normalized("\(transaction.displayName) \(transaction.title)")
                return searchableText.contains("poup") || searchableText.contains("saving")
            }
            .map { transaction in
                SavingsHistoryLine(
                    title: analyticsTransactionTitle(for: transaction),
                    subtitle: "\(AppStrings.text(.currentAccountSavingSource)) · \(transaction.dayDescription(in: month))",
                    amount: transaction.amount,
                    icon: "list.bullet.rectangle"
                )
            }

        let initialLines = savingAccounts
            .filter { Calendar.current.isDate($0.createdAt, equalTo: month, toGranularity: .month) && $0.initialAmount > 0 }
            .map { saving in
                SavingsHistoryLine(
                    title: saving.displayName,
                    subtitle: AppStrings.text(.initialSavingAmount),
                    amount: saving.initialAmount,
                    icon: "target"
                )
            }

        let directDepositLines = savingMovements
            .filter { movement in
                Calendar.current.isDate(movement.date, equalTo: month, toGranularity: .month)
                    && movement.kind == .deposit
                    && movement.linkedTransactionID == nil
                    && !linkedSavingMovementIDs.contains(movement.id)
            }
            .map { movement in
                SavingsHistoryLine(
                    title: movement.note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? savingName(for: movement.savingID) : movement.note,
                    subtitle: "\(AppStrings.text(.directSavingMovement)) · \(movement.date.formatted(.dateTime.day().month(.abbreviated)))",
                    amount: abs(movement.amount),
                    icon: "banknote.fill"
                )
            }

        return (currentAccountLines + initialLines + directDepositLines)
            .sorted { first, second in
                if first.amount != second.amount { return first.amount > second.amount }
                return first.title.localizedCaseInsensitiveCompare(second.title) == .orderedAscending
            }
    }

    private func savingName(for id: UUID) -> String {
        savingAccounts.first { $0.id == id }?.name ?? SavingsStrings.text(.saving)
    }
    private var analyticsAnalysisTitle: String {
        switch selectedAnalyticsPeriod {
        case .month:
            "\(AppStrings.text(.monthAnalysis)) \(selectedAnalyticsMonth.monthTitle)"
        case .year:
            "\(AppStrings.text(.annualBalance)) \(currentYear)"
        }
    }
    private var navigationTitle: String {
        switch selectedTab {
        case .currentAccount:
            usesSidebarNavigation ? selectedCurrentAccountSidebarTab.title : AppStrings.text(.appName)
        case .credits:
            usesSidebarNavigation ? selectedAnalyticsSidebarTab.title : AppStrings.text(.credits)
        case .management:
            usesSidebarNavigation ? selectedManagementSidebarTab.title : AppStrings.text(.management)
        }
    }

    private func categoryExpenses(in month: Date) -> [CategoryExpensePoint] {
        calculator.categoryExpenses(in: month)
    }

    private func expenseTypePoints(in months: [Date]) -> [ExpenseTypePoint] {
        calculator.expenseTypePoints(in: months, fallbackTitle: AppStrings.text(.expense), paidOnly: false)
    }

    private func sanitizedChartAmount(_ amount: Double) -> Double {
        amount.isFinite ? max(amount, 0) : 0
    }

    private func incomeTotal(in month: Date) -> Double {
        calculator.incomeTotal(in: month)
    }

    private func paidExpenseTotal(in month: Date) -> Double {
        calculator.paidExpenseTotal(in: month)
    }

    private func categoryAmount(in month: Date, category: ExpenseCategory, paidOnly: Bool) -> Double {
        calculator.categoryAmount(in: month, category: category, paidOnly: paidOnly)
    }

    private func expenseAmount(in month: Date, matching keywords: [String], paidOnly: Bool) -> Double {
        calculator.expenseAmount(in: month, matching: keywords, paidOnly: paidOnly)
    }

    private func normalized(_ value: String) -> String {
        MoneyCalculationService.normalized(value)
    }

    private func filteredTransactions(in month: Date) -> [MoneyTransaction] {
        let receivedIncomeKeys = receivedIncomeKeys
        return calculator
            .visibleTransactions(in: month)
            .filter { transactionMatchesCurrentAccountFilters($0, in: month, receivedIncomeKeys: receivedIncomeKeys) }
    }

    private func transactionMatchesCurrentAccountFilters(
        _ transaction: MoneyTransaction,
        in month: Date,
        receivedIncomeKeys: Set<IncomeReceiptKey>
    ) -> Bool {
        if transaction.kind == TransactionKind.expense.rawValue,
           paymentFilter != .all,
           !transactionHasOccurrenceMatchingPaymentFilter(transaction, in: month) {
            return false
        }

        if transaction.kind == TransactionKind.income.rawValue,
           incomeFilter != .all,
           !transactionHasOccurrenceMatchingIncomeFilter(transaction, in: month, receivedIncomeKeys: receivedIncomeKeys) {
            return false
        }

        if !filteredCategories.isEmpty {
            guard transaction.kind == TransactionKind.expense.rawValue,
                  let category = ExpenseCategory(rawValue: transaction.expenseCategory ?? ""),
                  filteredCategories.contains(category)
            else { return false }
        }

        if !filteredExpenseType.isEmpty {
            guard transaction.kind == TransactionKind.expense.rawValue,
                  transaction.displayName == filteredExpenseType
            else { return false }
        }

        let searchText = normalized(freeTextFilter.trimmingCharacters(in: .whitespacesAndNewlines))
        if !searchText.isEmpty {
            let transactionText = normalized("\(transaction.displayName) \(transaction.title) \(transaction.detailText(in: month))")
            guard transactionText.contains(searchText) else { return false }
        }

        return true
    }

    private func transactionHasOccurrenceMatchingPaymentFilter(_ transaction: MoneyTransaction, in month: Date) -> Bool {
        transaction.occurrenceDays(in: month, exclusions: exclusions).contains { day in
            let occurrenceDay = transaction.recurrence == .weekly ? day : nil
            let scheduledAmount = transaction.scheduledAmount(in: month, occurrenceDay: occurrenceDay)
            let paidAmount = paidAmount(for: transaction, in: month, occurrenceDay: occurrenceDay)
            let isPaid = paidAmount >= scheduledAmount

            switch paymentFilter {
            case .all:
                return true
            case .paid:
                return isPaid
            case .unpaid:
                return !isPaid
            }
        }
    }

    private func transactionHasOccurrenceMatchingIncomeFilter(
        _ transaction: MoneyTransaction,
        in month: Date,
        receivedIncomeKeys: Set<IncomeReceiptKey>
    ) -> Bool {
        transaction.occurrenceDays(in: month, exclusions: exclusions).contains { day in
            let receivedDate = month.monthStart.date(day: transaction.recurrence == .weekly ? day : transaction.effectiveDay(in: month))
            let isReceived = receivedIncomeKeys.contains(IncomeReceiptKey(transactionID: transaction.id, date: receivedDate))

            switch incomeFilter {
            case .all:
                return true
            case .received:
                return isReceived
            case .pending:
                return !isReceived
            }
        }
    }

    private var receivedIncomeKeys: Set<IncomeReceiptKey> {
        Set(accountMovements.compactMap { movement in
            guard movement.kind == .income, let transactionID = movement.transactionID else { return nil }
            return IncomeReceiptKey(transactionID: transactionID, date: movement.date)
        })
    }

    private func incomeWasReceived(
        _ transaction: MoneyTransaction,
        in month: Date,
        occurrenceDay: Int?
    ) -> Bool {
        guard transaction.kind == TransactionKind.income.rawValue else { return false }
        let day = transaction.recurrence == .weekly
            ? (occurrenceDay ?? transaction.effectiveDay(in: month))
            : transaction.effectiveDay(in: month)
        return receivedIncomeKeys.contains(
            IncomeReceiptKey(transactionID: transaction.id, date: month.monthStart.date(day: day))
        )
    }

    private func clearCurrentAccountFilters() {
        paymentFilter = .all
        incomeFilter = .all
        filteredCategories = []
        filteredExpenseType = ""
        freeTextFilter = ""
    }

    var body: some View {
        let _ = selectedColorPalette

        Group {
            if usesSidebarNavigation {
                sidebarNavigation
            } else {
                phoneNavigation
            }
        }
        .accessibilityIdentifier("app.main")
        .sheet(item: $v2TransactionEditorRequest) { request in
            TransactionEditorV2(request: request, onSaved: showSaveToast)
        }
        .sheet(item: $v2PaymentEditorRequest) { request in
            PaymentEditorV2(request: request, onSaved: showSaveToast)
        }
        .sheet(item: $v2CalendarDetailRow) { row in
            CurrentAccountV2CalendarDetailView(
                row: row,
                onEdit: { openV2TransactionEditor(row.id) },
                onPay: { openV2PaymentEditor(row.id) }
            )
        }
        .sheet(item: $v2CalendarDayRequest) { request in
            CurrentAccountV2CalendarDayView(
                day: request.day,
                month: selectedMonth,
                rows: currentAccountV2ViewModel?.presentation?.rows.filter {
                    Calendar.current.component(.day, from: $0.date) == request.day
                } ?? [],
                onSelect: openV2CalendarDetail,
                onPay: openV2PaymentEditor
            )
        }
        .sheet(item: $currentAccountCreditMovementRequest) { request in
            CurrentAccountCreditMovementEditor(request: request)
        }
        .sheet(isPresented: $showsSettings) {
            SettingsEditor()
        }
        .sheet(isPresented: $showsFilters) {
            CurrentAccountFilterView(
                paymentFilter: $paymentFilter,
                incomeFilter: $incomeFilter,
                filteredCategories: $filteredCategories,
                filteredExpenseType: $filteredExpenseType,
                freeTextFilter: $freeTextFilter,
                filtersAffectSummaryCards: $filtersAffectSummaryCards,
                sortOrder: $sortOrder,
                expenseTypeOptions: selectedMonthExpenseTypeOptions,
                onClear: clearCurrentAccountFilters
            )
        }
        .sheet(isPresented: $showsUnpaidExpensesBreakdown) {
            UnpaidExpensesBreakdownSheet(
                month: selectedMonth,
                lines: unpaidExpenseLines,
                total: unpaidExpenseLinesTotal
            )
        }
        .sheet(item: $monthRemainingBreakdownRequest) { request in
            MonthRemainingBreakdownSheet(
                month: request.month,
                calculation: request.calculation
            )
        }
        .sheet(isPresented: $showsReceiptScanner) {
            receiptScannerSheet
        }
        .sheet(item: $savingsHistoryRequest) { request in
            SavingsHistorySheet(
                month: request.month,
                lines: savingsHistoryLines(in: request.month),
                total: savingsHistoryAmount(in: request.month)
            )
        }
        .sheet(item: $analyticsExpenseDetailRequest) { request in
            AnalyticsExpenseDetailSheet(
                request: request,
                lines: analyticsExpenseDetailLines(for: request)
            )
        }
        .alert(item: $expenseNotice) { notice in
            Alert(
                title: Text(notice.title),
                message: Text(notice.message),
                dismissButton: .default(Text(AppStrings.text(.ok)))
            )
        }
        .sheet(item: $overdueExpenseNotice) { notice in
            OverdueExpenseNoticeSheet(
                title: notice.title,
                message: notice.message,
                onConfirm: { suppressForToday in
                    if suppressForToday {
                        overdueExpenseNoticeSuppressedAt = Date().timeIntervalSinceReferenceDate
                    }
                    overdueExpenseNotice = nil
                }
            )
        }
        .task {
            await handleStartupMaintenance()
        }
        .task(id: currentAccountV2ReloadSignature) {
            if currentAccountV2ViewModel == nil {
                currentAccountV2ViewModel = CurrentAccountV2ViewModel(context: modelContext)
            }
            currentAccountV2ViewModel?.reload(
                periodKey: selectedMonthV2PeriodKey,
                kind: currentAccountV2KindFilter,
                status: currentAccountV2StatusFilter
            )
        }
        .task {
            let accounts = AccountsV2ViewModel(context: modelContext)
            let credits = CreditAccountsV2ViewModel(context: modelContext)
            let savings = SavingAccountsV2ViewModel(context: modelContext)
            let planning = PlanningV2ViewModel(context: modelContext)
            let recurring = RecurringTransactionsV2ViewModel(context: modelContext)
            accounts.reload()
            credits.reload()
            savings.reload()
            planning.reload()
            recurring.reload()
            managementAccountsV2ViewModel = accounts
            managementCreditsV2ViewModel = credits
            managementSavingsV2ViewModel = savings
            managementPlanningV2ViewModel = planning
            managementRecurringV2ViewModel = recurring
        }
        .task {
            let viewModel = AnalyticsV2ViewModel(context: modelContext)
            viewModel.reload()
            analyticsV2ViewModel = viewModel
        }
        .task(id: auditHistoryRefreshSignature) {
            do {
                v2AuditHistoryRows = try AuditHistoryV2Repository(context: modelContext)
                    .rows(
                        startDate: analyticsHistoryDateBounds.start,
                        endDateExclusive: analyticsHistoryDateBounds.endExclusive
                    )
            } catch {
                v2AuditHistoryRows = []
            }
        }
        .task {
            await monitorCalendarDayChanges()
        }
        .onReceive(NotificationCenter.default.publisher(for: .spendWiseStoreDidRestore)) { _ in
            reloadV2PresentationAfterRestore()
        }
        .onChange(of: scenePhase) { _, newPhase in
            guard newPhase == .active, didFinishStartupMaintenance else { return }
            Task { @MainActor in
                await refreshDueAutomaticMovements()
            }
        }
        .task(id: notificationScheduleSignature) {
            await refreshExpensePaymentNotifications()
        }
        .onChange(of: paymentFilter) { _, _ in persistCurrentAccountFilters() }
        .onChange(of: incomeFilter) { _, _ in persistCurrentAccountFilters() }
        .onChange(of: filteredCategories) { _, _ in persistCurrentAccountFilters() }
        .onChange(of: filteredExpenseType) { _, _ in persistCurrentAccountFilters() }
        .onChange(of: freeTextFilter) { _, _ in persistCurrentAccountFilters() }
        .onChange(of: sortOrder) { _, _ in persistCurrentAccountFilters() }
        .overlay(alignment: .top) {
            if let notice = saveNoticeCenter.notice {
                SaveResultToast(notice: notice, onDismiss: saveNoticeCenter.dismiss)
                    .padding(.horizontal, 16)
                    .padding(.top, 12)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .zIndex(2000)
            }
        }
        .overlay {
            if isProcessingPaymentChange {
                ZStack {
                    Color.black.opacity(0.16)
                        .ignoresSafeArea()

                    ProgressView(AppStrings.currentLanguage == .portuguese ? "A atualizar pagamento…" : "Updating payment…")
                        .padding(.horizontal, 22)
                        .padding(.vertical, 18)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
                        .shadow(radius: 12)
                }
                .transition(.opacity)
                .zIndex(3000)
            }
        }
        .allowsHitTesting(!isProcessingPaymentChange)
        .id(selectedCurrencyCode)
    }

    private func performPaymentChange(_ change: @escaping @MainActor () -> Void) {
        guard !isProcessingPaymentChange else { return }
        isProcessingPaymentChange = true

        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(250))
            change()
            await Task.yield()
            isProcessingPaymentChange = false
        }
    }

    private func showSaveToast(_ notice: SaveResultNotice) {
        saveNoticeCenter.show(notice)
        v2TransactionEditorRequest = nil
        reloadCurrentAccountV2()
    }

    private func reloadCurrentAccountV2() {
        if currentAccountV2ViewModel == nil {
            currentAccountV2ViewModel = CurrentAccountV2ViewModel(context: modelContext)
        }
        currentAccountV2ViewModel?.reload(
            periodKey: selectedMonthV2PeriodKey,
            kind: currentAccountV2KindFilter,
            status: currentAccountV2StatusFilter
        )
    }

    private var receiptScannerSheet: some View {
        ReceiptScannerView(
            onComplete: handleReceiptScanResult,
            onCancel: { showsReceiptScanner = false },
            onFailure: handleReceiptScanFailure
        )
    }

    private var usesSidebarNavigation: Bool {
        UIDevice.current.userInterfaceIdiom != .phone
    }

    private var phoneTabSelection: Binding<PhoneTab> {
        Binding(
            get: { selectedPhoneTab },
            set: { newValue in
                selectedPhoneTab = newValue
                handlePhoneTabSelection(newValue)
            }
        )
    }

    private var phoneNavigation: some View {
        TabView(selection: phoneTabSelection) {
            phoneCurrentAccountNavigation
            .tabItem {
                Label(MainTab.currentAccount.title, systemImage: MainTab.currentAccount.systemImage)
            }
            .tag(PhoneTab.currentAccount)

            phoneCreditsNavigation
            .tabItem {
                Label(MainTab.credits.title, systemImage: MainTab.credits.systemImage)
            }
            .tag(PhoneTab.credits)

            phoneManagementNavigation
            .id(managementNavigationResetID)
            .tabItem {
                Label(MainTab.management.title, systemImage: MainTab.management.systemImage)
            }
            .tag(PhoneTab.management)

        }
        .tint(selectedPhoneTabTint)
        .minimizeTabBarOnScrollDownIfAvailable()
        .overlay {
            if selectedPhoneTab == .currentAccount {
                PhoneCurrentAccountActionsOverlay(
                    activeFilterCount: activeFilterCount,
                    scrollState: currentAccountScrollState,
                    showsSavingAction: hasActiveSavings,
                    showsCreditAction: hasActiveCredits,
                    activePlannings: activePlanningShortcuts,
                    onExpense: {
                        openV2NewTransaction(mode: .expense, date: selectedMonth)
                    },
                    onIncome: {
                        openV2NewTransaction(mode: .income, date: selectedMonth)
                    },
                    onSaving: {
                        openPresetExpense(title: AppStrings.text(.newSavingExpense), expenseName: savingExpenseName)
                    },
                    onCredit: openCurrentAccountCreditMovement,
                    onReceipt: openReceiptScanner,
                    onFilters: {
                        showsFilters = true
                    },
                    onPlanning: { planning in
                        selectedPlanningShortcut = planning
                    }
                )
            }
        }
        .sheet(item: $selectedPlanningShortcut) { planning in
            NavigationStack {
                PlanningDetailView(planning: planning)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button(AppStrings.text(.ok)) {
                                selectedPlanningShortcut = nil
                            }
                        }
                    }
            }
        }
    }

    private var showsPhoneAnalyticsBackButton: Bool {
        selectedAnalyticsSidebarTab == .savingsCredits || selectedAnalyticsSidebarTab == .history
    }

    private var selectedPhoneTabTint: Color {
        switch selectedPhoneTab {
        case .currentAccount, .filters:
            MainTab.currentAccount.bannerColor
        case .credits:
            MainTab.credits.bannerColor
        case .management:
            MainTab.management.bannerColor
        }
    }

    private func phoneNavigationTitle(for tab: MainTab) -> String {
        switch tab {
        case .currentAccount:
            AppStrings.text(.appName)
        case .credits:
            AppStrings.text(.credits)
        case .management:
            AppStrings.text(.management)
        }
    }

    private func handlePhoneTabSelection(_ tab: PhoneTab) {
        if tab == .currentAccount {
            reloadCurrentAccountV2()
        }
        if let mainTab = tab.mainTab {
            if tab == .credits && selectedTab != .credits {
                selectedAnalyticsSidebarTab = .overview
            }
            if tab == .management && selectedTab != .management {
                managementNavigationResetID = UUID()
            }
            selectMainTab(mainTab)
        } else {
            guard selectedTab == .currentAccount else {
                selectedPhoneTab = phoneTab(for: selectedTab)
                return
            }

            selectedPhoneTab = .currentAccount
            selectMainTab(.currentAccount)
            showsFilters = true
        }
    }

    private func phoneTab(for tab: MainTab) -> PhoneTab {
        switch tab {
        case .currentAccount:
            .currentAccount
        case .credits:
            .credits
        case .management:
            .management
        }
    }

    private var phoneCurrentAccountNavigation: some View {
        PhoneTabNavigationRoot(
            title: phoneNavigationTitle(for: .currentAccount),
            content: {
                if selectedPhoneTab == .currentAccount || selectedPhoneTab == .filters {
                    currentAccountView
                } else {
                    PhoneActionPlaceholder()
                }
            },
            leading: {
                AppIconView()
            },
            trailing: {
                settingsToolbarButton
            }
        )
    }

    private var phoneCreditsNavigation: some View {
        PhoneTabNavigationRoot(
            title: phoneNavigationTitle(for: .credits),
            content: {
                Group {
                    if selectedPhoneTab == .credits {
                        creditsView
                    } else {
                        PhoneActionPlaceholder()
                    }
                }
                .analyticsDetailDestinations(
                    saving: $selectedAnalyticsSavingDetail,
                    credit: $selectedAnalyticsCreditDetail
                )
            },
            leading: {
                if showsPhoneAnalyticsBackButton {
                    analyticsBackButton
                } else {
                    AppIconView()
                }
            },
            trailing: {
                settingsToolbarButton
            }
        )
    }

    private var phoneManagementNavigation: some View {
        PhoneTabNavigationRoot(
            title: phoneNavigationTitle(for: .management),
            content: {
                Group {
                    if selectedPhoneTab == .management {
                        managementView
                    } else {
                        PhoneActionPlaceholder()
                    }
                }
                .navigationDestination(isPresented: $showsPhoneAccountsManagement) {
                    managementAccountsView
                }
            },
            leading: {
                AppIconView()
            },
            trailing: {
                settingsToolbarButton
            }
        )
    }

    private var sidebarNavigation: some View {
        SidebarNavigationLayout(
            sidebar: {
                sidebarMenu
            },
            detail: {
                mainContent
            },
            bottomActions: {
                sidebarQuickActionsArea
            }
        )
    }

    private var mainContent: some View {
        SidebarMainContent(
            title: navigationTitle,
            selectedSaving: $selectedAnalyticsSavingDetail,
            selectedCredit: $selectedAnalyticsCreditDetail,
            content: {
                switch selectedTab {
                case .currentAccount:
                    currentAccountView
                case .credits:
                    creditsView
                case .management:
                    managementView
                }
            },
            trailing: {
                settingsToolbarButton
            }
        )
    }

    private var sidebarMenu: some View {
        List {
            Section {
                ForEach(CurrentAccountSidebarTab.allCases) { tab in
                    currentAccountSidebarMenuButton(for: tab)
                }
            } header: {
                currentAccountSidebarHeader
            }

            Section {
                sidebarSummaryTiles
                    .listRowInsets(EdgeInsets(top: 4, leading: 12, bottom: 8, trailing: 12))
                    .listRowBackground(Color.clear)
            }

            Section {
                ForEach(AnalyticsSidebarTab.allCases) { tab in
                    analyticsSidebarMenuButton(for: tab)
                }
            } header: {
                SidebarSectionHeaderLabel(title: AppStrings.text(.analyticsMenuTitle), systemImage: MainTab.credits.systemImage)
            }

            Section {
                managementSidebarMenuButton(for: .accounts)
                managementSidebarMenuButton(for: .recurringExpenses)
                managementSidebarMenuButton(for: .recurringIncome)
            } header: {
                recurringSidebarHeader
            }

            Section {
                ForEach([ManagementSidebarTab.savings, ManagementSidebarTab.credits, ManagementSidebarTab.planning]) { tab in
                    managementSidebarMenuButton(for: tab)
                }
            } header: {
                SidebarSectionHeaderLabel(title: AppStrings.text(.management), systemImage: MainTab.management.systemImage)
            }
        }
        .listStyle(.sidebar)
        .scrollContentBackground(.hidden)
        .background(AppPalette.appBackground)
        .navigationTitle(AppStrings.text(.appName))
    }

    private func sidebarMenuButton(for tab: MainTab) -> some View {
        Button {
            selectMainTab(tab)
        } label: {
            Label(tab.title, systemImage: tab.systemImage)
                .font(.body.weight(selectedTab == tab ? .semibold : .regular))
                .foregroundStyle(selectedTab == tab ? AppPalette.primary : AppPalette.background)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .listRowBackground(selectedTab == tab ? AppPalette.paleOrange.opacity(0.55) : Color.clear)
    }

    private var currentAccountSidebarHeader: some View {
        CurrentAccountSidebarHeader(
            systemImage: MainTab.currentAccount.systemImage,
            activeFilterCount: activeFilterCount,
            showsQuickActions: showsQuickActions,
            onFilters: {
                selectMainTab(.currentAccount)
                showsFilters = true
            },
            onAdd: {
                selectMainTab(.currentAccount)
                withAnimation(.snappy) {
                    showsRecurringQuickActions = false
                    showsQuickActions.toggle()
                }
            }
        )
    }

    private var recurringSidebarHeader: some View {
        RecurringSidebarHeader(
            showsQuickActions: showsRecurringQuickActions,
            onAdd: {
                selectedManagementSidebarTab = .recurringExpenses
                selectMainTab(.management)
                withAnimation(.snappy) {
                    showsQuickActions = false
                    showsRecurringQuickActions.toggle()
                }
            }
        )
    }

    private func currentAccountSidebarMenuButton(for tab: CurrentAccountSidebarTab) -> some View {
        SidebarSubmenuButton(
            title: tab.title,
            systemImage: tab.systemImage,
            isSelected: selectedTab == .currentAccount && selectedCurrentAccountSidebarTab == tab
        ) {
            selectedCurrentAccountSidebarTab = tab
            selectMainTab(.currentAccount)
        }
    }

    private func analyticsSidebarMenuButton(for tab: AnalyticsSidebarTab) -> some View {
        SidebarSubmenuButton(
            title: tab.title,
            systemImage: tab.systemImage,
            isSelected: selectedTab == .credits && selectedAnalyticsSidebarTab == tab
        ) {
            if tab == .savingsCredits {
                analyticsSavingsCreditsFilter = .all
            }
            selectedAnalyticsSidebarTab = tab
            selectMainTab(.credits)
        }
    }

    private func managementSidebarMenuButton(for tab: ManagementSidebarTab) -> some View {
        SidebarSubmenuButton(
            title: tab.title,
            systemImage: tab.systemImage,
            isSelected: selectedTab == .management && selectedManagementSidebarTab == tab
        ) {
            selectedManagementSidebarTab = tab
            selectMainTab(.management)
        }
    }

    private var sidebarSummaryTiles: some View {
        let presentation = currentAccountV2ViewModel?.presentation
        let summary = presentation?.summary
        let primaryBalance = presentation?.accounts.first.map {
            NSDecimalNumber(decimal: $0.balance).doubleValue
        } ?? 0
        let v2MonthRemaining = summary.map {
            NSDecimalNumber(decimal: $0.openingBalance + $0.projectedIncome - $0.unpaidExpenses).doubleValue
        }
        let v2Unpaid = summary.map {
            NSDecimalNumber(decimal: $0.unpaidExpenses).doubleValue
        } ?? 0

        return SidebarSummaryTiles(
            balance: primaryBalance,
            balanceHelpText: AppStrings.text(.balanceThisMonthHelp),
            reservationFootnote: "",
            hasFutureReservation: false,
            shouldShowMonthUnpaid: selectedMonth.monthStart >= currentMonth.monthStart,
            monthUnpaid: v2Unpaid,
            monthRemaining: v2MonthRemaining,
            onMonthUnpaidTap: {
                showsUnpaidExpensesBreakdown = true
            },
            onMonthRemainingTap: {
                presentMonthRemainingBreakdown(
                    currentAccountSummaryMetrics?.monthRemainingCalculation
                )
            }
        )
    }

    private var sidebarQuickActionsArea: some View {
        Group {
            if showsQuickActions && selectedTab == .currentAccount {
                quickActionsBar
                    .padding(.vertical, 8)
                    .background(AppPalette.appBackground)
            } else if showsRecurringQuickActions && selectedTab == .management {
                recurringQuickActionsBar
                    .padding(.vertical, 8)
                    .background(AppPalette.appBackground)
            }
        }
    }


    @ViewBuilder
    private var currentAccountView: some View {
        if usesSidebarNavigation && selectedCurrentAccountSidebarTab == .calendar {
            currentAccountCalendarView
        } else {
            currentAccountMonthlyListView
        }
    }

    @ViewBuilder
    private var currentAccountMonthlyListView: some View {
        if let presentation = currentAccountV2ViewModel?.presentation {
            currentAccountV2MonthlyListView(presentation)
        } else {
            currentAccountV2LoadingView
        }
    }

    private var currentAccountV2LoadingView: some View {
        VStack(spacing: 0) {
            currentAccountHero
            if !usesSidebarNavigation {
                summaryBar
            }
            monthHeader
            Spacer(minLength: 24)
            ProgressView()
                .accessibilityLabel("A carregar a conta corrente")
            Spacer(minLength: 24)
        }
    }

    private func currentAccountV2MonthlyListView(
        _ presentation: CurrentAccountV2DisplayState
    ) -> some View {
        VStack(spacing: 0) {
            currentAccountHero

            if !usesSidebarNavigation {
                summaryBar
            }

            monthHeader

            CurrentAccountV2ListView(
                presentation: presentation,
                usesSidebarNavigation: usesSidebarNavigation,
                onEdit: openV2TransactionEditor,
                onPay: openV2PaymentEditor,
                onDelete: deleteV2Transaction,
                onExclude: excludeV2Transaction,
                paymentFilter: paymentFilter,
                incomeFilter: incomeFilter,
                filteredCategories: filteredCategories,
                filteredExpenseType: filteredExpenseType,
                freeTextFilter: freeTextFilter,
                sortOrder: sortOrder,
                onScrollDirectionChanged: { isScrollingDown in
                    guard currentAccountScrollState.isHidden != isScrollingDown else { return }
                    currentAccountScrollState.isHidden = isScrollingDown
                }
            )
            .id(selectedMonthOffset)
            .transition(monthPageTransition)
            .animation(.snappy, value: selectedMonthOffset)
        }
    }

    @ViewBuilder
    private var currentAccountCalendarView: some View {
        if let presentation = currentAccountV2ViewModel?.presentation {
            currentAccountV2CalendarView(presentation)
        } else {
            currentAccountV2LoadingView
        }
    }

    private func currentAccountV2CalendarView(
        _ presentation: CurrentAccountV2DisplayState
    ) -> some View {
        VStack(spacing: 0) {
            currentAccountHero

            if !usesSidebarNavigation {
                summaryBar
            }

            monthHeader

            CurrentAccountV2CalendarView(
                month: selectedMonth,
                today: Date(),
                days: monthCalendarDays,
                weekdaySymbols: calendarWeekdaySymbols,
                presentation: presentation,
                onDaySelect: { v2CalendarDayRequest = CurrentAccountV2CalendarDayRequest(day: $0) },
                onSelect: openV2CalendarDetail,
                onEdit: openV2TransactionEditor,
                onPay: openV2PaymentEditor
            )
            .id(selectedMonthOffset)
            .transition(monthPageTransition)
            .animation(.snappy, value: selectedMonthOffset)
        }
    }

    private var calendarWeekdaySymbols: [String] {
        CurrentAccountCalendarData.weekdaySymbols(
            localeIdentifier: AppStrings.currentLocaleIdentifier,
            firstWeekday: Calendar.current.firstWeekday
        )
    }

    private var monthCalendarDays: [Int?] {
        CurrentAccountCalendarData.calendarDays(
            in: selectedMonth,
            firstWeekday: Calendar.current.firstWeekday
        )
    }

    private var monthPageTransition: AnyTransition {
        let insertionEdge: Edge = monthNavigationDirection > 0 ? .trailing : .leading
        let removalEdge: Edge = monthNavigationDirection > 0 ? .leading : .trailing

        return .asymmetric(
            insertion: .move(edge: insertionEdge).combined(with: .opacity),
            removal: .move(edge: removalEdge).combined(with: .opacity)
        )
    }

    private var monthHeader: some View {
        CurrentAccountMonthHeader(
            month: selectedMonth,
            showsCurrentDay: selectedMonthShowsCurrentDay,
            currentDayNumber: currentDayNumber,
            usesSidebarNavigation: usesSidebarNavigation,
            canMoveToPreviousMonth: selectedMonthOffset > (monthOffsets.first ?? 0),
            canMoveToNextMonth: selectedMonthOffset < (monthOffsets.last ?? 0),
            moveToPreviousMonth: { moveMonth(by: -1) },
            moveToNextMonth: { moveMonth(by: 1) }
        )
    }

    private func moveMonth(by value: Int) {
        monthNavigationDirection = value
        let nextOffset = selectedMonthOffset + value
        selectedMonthOffset = min(max(nextOffset, monthOffsets.first ?? 0), monthOffsets.last ?? 0)
    }

    private var monthNavigationBar: some View {
        BudgetStatusCard(
            month: selectedMonth,
            transactions: selectedTransactions,
            payments: payments,
            budgetIncome: monthIncome,
            isCompact: true
        )
    }

    private var sidebarMonthFooterBar: some View {
        monthNavigationBar
    }

    private func areaHeroImage(
        _ name: String,
        aspectRatio: CGFloat,
        horizontalPadding: CGFloat? = nil
    ) -> some View {
        AreaHeroImage(
            name: name,
            aspectRatio: aspectRatio,
            horizontalPadding: horizontalPadding ?? 12,
            usesSidebarNavigation: usesSidebarNavigation
        )
    }

    private var currentAccountHero: some View {
        ZStack(alignment: .topTrailing) {
            areaHeroImage(
                localizedHeroAsset(portuguese: "CurrentAccountHero", english: "CurrentAccountHeroEnglish"),
                aspectRatio: currentAccountHeroAspectRatio
            )

            Button {
                let shouldShowCards = !(showsCurrentAccountBalanceCard || showsCurrentAccountPlanningCards)
                showsCurrentAccountBalanceCard = shouldShowCards
                showsCurrentAccountPlanningCards = shouldShowCards
            } label: {
                Image(systemName: showsCurrentAccountBalanceCard || showsCurrentAccountPlanningCards ? "eye" : "eye.slash")
                    .font(.system(size: usesSidebarNavigation ? 19 : 17, weight: .semibold))
                    .foregroundStyle(AppPalette.surface)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel(
                showsCurrentAccountBalanceCard || showsCurrentAccountPlanningCards
                    ? (AppStrings.currentLanguage == .portuguese ? "Ocultar cartões da conta corrente" : "Hide current account cards")
                    : (AppStrings.currentLanguage == .portuguese ? "Mostrar cartões da conta corrente" : "Show current account cards")
            )
            .padding(.top, usesSidebarNavigation ? 20 : 16)
            .padding(.trailing, usesSidebarNavigation ? 28 : 24)
        }
    }

    private func localizedHeroAsset(portuguese: String, english: String) -> String {
        AppStrings.currentLanguage == .portuguese ? portuguese : english
    }

    private func localizedAreaHeroImage(
        imageName: String,
        title: String,
        subtitle: String,
        aspectRatio: CGFloat,
        horizontalPadding: CGFloat? = nil
    ) -> some View {
        let sidePadding = horizontalPadding ?? 12
        let effectiveAspectRatio = usesSidebarNavigation ? aspectRatio / 0.8 : aspectRatio
        let textMaxWidth: CGFloat = usesSidebarNavigation ? 500 : 235
        let textLeadingPadding: CGFloat = usesSidebarNavigation ? 54 : 28

        return ZStack(alignment: .leading) {
            Image(imageName)
                .resizable()
                .scaledToFill()

            VStack(alignment: .leading, spacing: usesSidebarNavigation ? 14 : 10) {
                Text(title)
                    .font(.system(size: usesSidebarNavigation ? 42 : 28, weight: .bold))
                    .foregroundStyle(AppPalette.surface)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)

                Text(subtitle)
                    .font(.system(size: usesSidebarNavigation ? 24 : 16, weight: .regular))
                    .foregroundStyle(AppPalette.surface)
                    .lineSpacing(3)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: textMaxWidth, alignment: .leading)
            .padding(.leading, textLeadingPadding)
        }
        .frame(maxWidth: .infinity)
        .aspectRatio(effectiveAspectRatio, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 24))
        .shadow(color: AppPalette.background.opacity(0.10), radius: 18, y: 8)
        .padding(.horizontal, sidePadding)
        .padding(.top, 8)
        .padding(.bottom, 8)
    }

    private var currentAccountHeroAspectRatio: CGFloat {
        usesSidebarNavigation ? 1334.0 / 310.0 : 1334.0 / 250.0
    }

    @ViewBuilder
    private var creditsView: some View {
        if usesSidebarNavigation {
            sidebarCreditsView
        } else {
            phoneCreditsView
        }
    }

    private var sidebarCreditsView: some View {
        SidebarAnalyticsScreen(
            heroName: localizedHeroAsset(portuguese: "AnalyticsHero", english: "AnalyticsHeroEnglish")
        ) {
            selectedAnalyticsContent
        }
    }

    private var phoneCreditsView: some View {
        PhoneAnalyticsScreen(
            heroName: localizedHeroAsset(portuguese: "AnalyticsHero", english: "AnalyticsHeroEnglish"),
            selection: $selectedAnalyticsSidebarTab,
            tabs: phoneAnalyticsTabs,
            onAppear: normalizePhoneAnalyticsTabIfNeeded
        ) {
            selectedAnalyticsContent
        }
    }

    private var phoneAnalyticsTabs: [AnalyticsSidebarTab] {
        [.overview, .monthYear, .summaries]
    }

    private var phoneRenderableAnalyticsTabs: [AnalyticsSidebarTab] {
        phoneAnalyticsTabs + [.savingsCredits, .history]
    }

    private func normalizePhoneAnalyticsTabIfNeeded() {
        guard !usesSidebarNavigation,
              !phoneRenderableAnalyticsTabs.contains(selectedAnalyticsSidebarTab)
        else { return }

        selectedAnalyticsSidebarTab = .overview
    }

    private func openAnalyticsTab(
        _ tab: AnalyticsSidebarTab,
        savingsCreditsFilter: AnalyticsSavingsCreditsFilter = .all
    ) {
        if tab == .savingsCredits {
            analyticsSavingsCreditsFilter = savingsCreditsFilter
        }
        selectedAnalyticsSidebarTab = usesSidebarNavigation || phoneRenderableAnalyticsTabs.contains(tab) ? tab : .overview
        selectedPhoneTab = .credits
        selectMainTab(.credits)
    }

    @ViewBuilder
    private var selectedAnalyticsContent: some View {
        switch selectedAnalyticsSidebarTab {
        case .overview:
            analyticsOverviewContent
        case .monthYear:
            analyticsMonthYearCard
        case .summaries:
            analyticsSummariesContent
        case .savingsCredits:
            analyticsSavingsCreditsContent
        case .history:
            analyticsHistoryCard
        }
    }

    private var analyticsOverviewContent: some View {
        AnalyticsOverviewSection(
            netWorthTotal: analyticsNetWorthTotal,
            netWorthVariationRatio: analyticsNetWorthVariationRatio,
            trendHelpMessage: analyticsNetWorthTrendHelpMessage,
            currentAccountBalance: analyticsCurrentAccountBalance,
            savingsTotal: analyticsSavingsTotal,
            creditDebtTotal: analyticsCreditDebtTotal,
            usesWideLayout: usesSidebarNavigation,
            onCurrentAccount: {
                selectedPhoneTab = .currentAccount
                selectMainTab(.currentAccount)
            },
            onSavings: {
                openAnalyticsTab(.savingsCredits, savingsCreditsFilter: .savings)
            },
            onCredits: {
                openAnalyticsTab(.savingsCredits, savingsCreditsFilter: .credits)
            },
            onSavingsCredits: {
                openAnalyticsTab(.savingsCredits)
            },
            onHistory: {
                openAnalyticsTab(.history)
            }
        ) {
            analyticsQuickSummaryCardsGrid
        }
    }

    private var analyticsMonthYearCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            AnalyticsMonthYearExpenseCard(
                title: analyticsAnalysisTitle,
                total: analyticsExpenseTotal,
                period: $selectedAnalyticsPeriod,
                selectedMonthOffset: $selectedAnalyticsMonthOffset,
                selectedExpenseTab: $selectedAnalyticsExpenseTab,
                monthOffsets: monthOffsets,
                selectedMonth: selectedAnalyticsMonth
            ) {
                analyticsExpenseTabContent
            }

            lightweightEvolutionSection
        }
    }

    private var lightweightEvolutionUnavailableSection: some View {
        AnalyticsEvolutionUnavailableCard()
    }

    @ViewBuilder
    private var analyticsExpenseTabContent: some View {
        switch selectedAnalyticsExpenseTab {
        case .whereSpent:
            AnalyticsExpenseTypeBreakdown(
                points: analyticsExpenseTypePoints,
                total: analyticsExpenseTotal
            ) { point in
                analyticsExpenseDetailRequest = AnalyticsExpenseDetailRequest(
                    title: point.title,
                    category: point.category,
                    months: analyticsMonths,
                    amount: point.amount,
                    total: analyticsExpenseTotal
                )
            }
        case .budgetRule:
            AnalyticsBudgetRuleComparison(
                actualPoints: analyticsCategoryExpenses,
                referencePoints: budgetReferencePoints,
                actualTotal: analyticsExpenseTotal
            )
        }
    }

    private var lightweightEvolutionSection: some View {
        let points = sanitizedLightweightEvolutionPoints(
            lightweightEvolutionTable.points(for: selectedLightweightEvolutionKind)
        )
        let currentValue = currentLightweightEvolutionValue(
            for: selectedLightweightEvolutionKind
        )
        let maxValue = points.map(\.value).max() ?? 0
        let monthEndValue = points.last(where: {
            Calendar.current.isDate($0.month, equalTo: Date(), toGranularity: .month)
        })?.value ?? currentValue
        let savingsPoints = sanitizedLightweightEvolutionPoints(
            lightweightEvolutionTable.points(for: .savings)
        )
        let creditPoints = sanitizedLightweightEvolutionPoints(
            lightweightEvolutionTable.points(for: .credits)
        )

        return AnalyticsEvolutionSection(
            selectedKind: $selectedLightweightEvolutionKind,
            expandedMarkerID: $expandedLightweightEvolutionMarkerID,
            points: points,
            isLoading: isLightweightEvolutionLoading,
            currentValue: displayedLightweightEvolutionRoundedValue(
                currentValue,
                for: selectedLightweightEvolutionKind
            ),
            maximumValue: displayedLightweightEvolutionRoundedValue(
                maxValue,
                for: selectedLightweightEvolutionKind
            ),
            monthEndValue: displayedLightweightEvolutionRoundedValue(
                monthEndValue,
                for: selectedLightweightEvolutionKind
            ),
            savingsPoints: savingsPoints,
            savingsValue: displayedLightweightEvolutionValue(
                currentLightweightEvolutionValue(for: .savings),
                for: .savings
            ),
            creditPoints: creditPoints,
            creditValue: displayedLightweightEvolutionValue(
                currentLightweightEvolutionValue(for: .credits),
                for: .credits
            ),
            onLoad: scheduleLightweightEvolutionTableRefreshIfNeeded
        )
    }


    private var analyticsSavingsCreditsContent: some View {
        VStack(spacing: 16) {
            if analyticsSavingsCreditsFilter != .credits {
                if !(managementRecurringV2ViewModel?.rows ?? []).isEmpty {
                    annualAllocationSimulationCard(for: .savings)
                }
                analyticsSavingsCard
            }

            if analyticsSavingsCreditsFilter != .savings {
                if !(managementRecurringV2ViewModel?.rows ?? []).isEmpty {
                    annualAllocationSimulationCard(for: .credits)
                }
                analyticsCreditsCard
            }
        }
        .sheet(item: $annualAllocationDetailsKind) { kind in
            annualAllocationDetailsSheet(for: kind)
        }
    }

    private var analyticsBackButton: some View {
        TopToolbarIconButton(
            systemImage: "chevron.left",
            accessibilityLabel: "Voltar"
        ) {
            selectedAnalyticsSidebarTab = .overview
        }
    }

    @ViewBuilder
    private var managementView: some View {
        if usesSidebarNavigation {
            ManagementSidebarScreen(
                heroName: localizedHeroAsset(portuguese: "ManagementHero", english: "ManagementHeroEnglish")
            ) {
                selectedManagementSidebarContent
            }
        } else {
            managementCardsView
        }
    }

    @ViewBuilder
    private var selectedManagementSidebarContent: some View {
        switch selectedManagementSidebarTab {
        case .accounts:
            managementAccountsView
        case .recurringExpenses:
            BudgetSettingsView(openingList: 0)
        case .recurringIncome:
            BudgetSettingsView(openingList: 1)
        case .savings:
            SavingsSettingsView()
        case .credits:
            CreditsSettingsView()
        case .planning:
            planningManagementView
        }
    }

    private var managementCardsView: some View {
        ManagementOverviewScreen(
            heroName: localizedHeroAsset(portuguese: "ManagementHero", english: "ManagementHeroEnglish"),
            recurringMonthlyBalance: managementRecurringMonthlyBalance,
            accountCount: spendAccounts.count,
            accountsBalance: totalSpendAccountsBalance,
            totalSaved: managementTotalSaved,
            totalDebt: managementTotalDebt,
            activePlanningSummary: managementActivePlanningSummary,
            activePlanningCount: managementActivePlanningCount
        )
        .navigationDestination(for: ManagementSidebarTab.self) { tab in
            managementDestination(for: tab)
        }
    }

    @ViewBuilder
    private func managementDestination(for tab: ManagementSidebarTab) -> some View {
        switch tab {
        case .accounts:
            managementAccountsView
        case .recurringExpenses, .recurringIncome:
            BudgetSettingsView(openingList: tab == .recurringIncome ? 1 : 0)
        case .savings:
            SavingsSettingsView()
        case .credits:
            CreditsSettingsView()
        case .planning:
            planningManagementView
        }
    }

    @ViewBuilder
    private var planningManagementView: some View {
        PlanningV2OnlyManagementView()
    }

    @ViewBuilder
    private var analyticsSummariesContent: some View {
        savingsPotentialCard
        AnalyticsAdviceCarousel(selectedIndex: $selectedAdviceIndex)
        analyticsListsCard
    }

    private var analyticsListsCard: some View {
        AnalyticsChartCard(
            title: AppStrings.text(.subscriptionsThisMonth),
            total: displayedConfiguredSubscriptions.reduce(0) {
                $0 + NSDecimalNumber(decimal: MoneyV2Value(minorUnits: $1.amountMinorUnits, currencyCode: $1.currencyCode, minorUnitScale: $1.minorUnitScale).decimalValue).doubleValue
            }
        ) {
            subscriptionScopePicker
        } content: {
            AnalyticsSubscriptionList(transactions: displayedConfiguredSubscriptions)
        }
    }

    private var subscriptionScopePicker: some View {
        Picker("", selection: $selectedSubscriptionAnalysisScope) {
            ForEach(SubscriptionAnalysisScope.allCases) { scope in
                Text(scope.title).tag(scope)
            }
        }
        .pickerStyle(.segmented)
        .tint(AppPalette.background)
        .frame(width: 150)
    }

    private var analyticsQuickSummaryCardsGrid: some View {
        let largestSavingV2 = analyticsV2SavingRows.max { $0.balanceMinorUnits < $1.balanceMinorUnits }
        let largestCreditV2 = analyticsV2CreditRows.max { $0.balanceMinorUnits < $1.balanceMinorUnits }
        return AnalyticsQuickSummaryCards(
            savingSubtitle: largestSavingV2?.name ?? AppStrings.text(.noSavings),
            savingValue: largestSavingV2.map { NSDecimalNumber(decimal: $0.balance.decimalValue).doubleValue.currencyText } ?? Double.zero.currencyText,
            creditIcon: "creditcard",
            creditSubtitle: largestCreditV2?.name ?? AppStrings.text(.noCredits),
            creditValue: largestCreditV2.map { (-NSDecimalNumber(decimal: $0.balance.decimalValue).doubleValue).currencyText } ?? Double.zero.currencyText,
            savingsAction: { openAnalyticsTab(.savingsCredits, savingsCreditsFilter: .savings) },
            creditsAction: { openAnalyticsTab(.savingsCredits, savingsCreditsFilter: .credits) }
        )
        .frame(maxWidth: .infinity)
    }

    private var annualAllocationFraction: Double {
        Double(annualAllocationPercentage) / 100
    }

    private var annualRecurringAllocation: Double {
        monthlyRecurringSavingsDetails.reduce(0) { total, detail in
            guard !excludedAnnualAllocationMonths.contains(detail.month.monthNumber) else {
                return total
            }
            return total + max(detail.remaining, 0) * annualAllocationFraction
        }
    }

    private func annualPlannedCreditPayments(for creditID: UUID) -> Double {
        let linkedPlans = managementRecurringV2ViewModel?.rows.filter {
            $0.kind.lowercased() != "income" && $0.accountID == creditID && $0.status == "active"
        } ?? []

        return currentYearMonths.reduce(0) { total, month in
            guard !excludedAnnualAllocationMonths.contains(month.monthNumber) else {
                return total
            }

            let monthlyPayment = linkedPlans.reduce(0.0) { $0 + simulatedRecurringAmountV2(for: $1, in: month) }
            return total + monthlyPayment
        }
    }

    private func simulatedRecurringAmountV2(
        for recurring: RecurringTransactionV2,
        in month: Date
    ) -> Double {
        let calendar = Calendar.current
        guard let interval = calendar.dateInterval(of: .month, for: month),
              recurring.startsAt < interval.end,
              recurring.endsAt.map({ $0 >= interval.start }) ?? true
        else { return 0 }

        let start = calendar.dateComponents([.year, .month], from: recurring.startsAt)
        let target = calendar.dateComponents([.year, .month], from: month)
        guard let startYear = start.year, let startMonth = start.month,
              let targetYear = target.year, let targetMonth = target.month
        else { return 0 }

        let monthOffset = (targetYear - startYear) * 12 + targetMonth - startMonth
        let frequency = recurring.frequency.lowercased()
        let occurs: Bool
        switch frequency {
        case "weekly":
            occurs = true
        case "quarterly":
            occurs = monthOffset >= 0 && monthOffset.isMultiple(of: 3)
        case "semiannual", "semi-annually", "halfyearly":
            occurs = monthOffset >= 0 && monthOffset.isMultiple(of: 6)
        case "annual", "yearly":
            occurs = monthOffset >= 0 && targetMonth == startMonth
        default:
            occurs = monthOffset >= 0
        }
        guard occurs else { return 0 }

        return NSDecimalNumber(decimal: MoneyV2Value(
            minorUnits: recurring.amountMinorUnits,
            currencyCode: recurring.currencyCode,
            minorUnitScale: recurring.minorUnitScale
        ).decimalValue).doubleValue
    }

    private func annualAllocationRows(
        for kind: AnnualAllocationSimulationKind
    ) -> [AnnualAllocationSimulationRow] {
        let allocation = annualRecurringAllocation

        switch kind {
        case .savings:
            return analyticsV2SavingRows.map { saving in
                let startingValue = NSDecimalNumber(decimal: saving.balance.decimalValue).doubleValue
                return AnnualAllocationSimulationRow(
                    id: saving.id.uuidString,
                    name: saving.name,
                    startingValue: startingValue,
                    plannedRecurringPaymentValue: 0,
                    allocatedValue: allocation,
                    projectedValue: startingValue + allocation
                )
            }
        case .credits:
            return analyticsV2CreditRows.map { credit in
                let startingValue = NSDecimalNumber(decimal: credit.balance.decimalValue).doubleValue
                let recurringPayments = annualPlannedCreditPayments(for: credit.id)
                let debtAfterRecurringPayments = max(startingValue - recurringPayments, 0)
                let appliedValue = min(debtAfterRecurringPayments, allocation)
                return AnnualAllocationSimulationRow(
                    id: credit.id.uuidString,
                    name: credit.name,
                    startingValue: startingValue,
                    plannedRecurringPaymentValue: min(startingValue, recurringPayments),
                    allocatedValue: appliedValue,
                    projectedValue: max(debtAfterRecurringPayments - allocation, 0)
                )
            }
        }
    }

    private func annualAllocationTotalRow(
        for kind: AnnualAllocationSimulationKind
    ) -> AnnualAllocationSimulationRow {
        let allocation = annualRecurringAllocation

        switch kind {
        case .savings:
            let startingValue = analyticsSavingsTotal
            return AnnualAllocationSimulationRow(
                id: "savings-total",
                name: AppStrings.text(.annualSimulationTotal),
                startingValue: startingValue,
                plannedRecurringPaymentValue: 0,
                allocatedValue: allocation,
                projectedValue: startingValue + allocation
            )
        case .credits:
            let startingValue = analyticsCreditDebtTotal
            let recurringPayments = analyticsV2CreditRows.reduce(0.0) { total, credit in
                let creditDebt = NSDecimalNumber(decimal: credit.balance.decimalValue).doubleValue
                let plannedPayments = annualPlannedCreditPayments(for: credit.id)
                return total + min(creditDebt, plannedPayments)
            }
            let debtAfterRecurringPayments = max(startingValue - recurringPayments, 0)
            return AnnualAllocationSimulationRow(
                id: "credits-total",
                name: AppStrings.text(.annualSimulationTotal),
                startingValue: startingValue,
                plannedRecurringPaymentValue: recurringPayments,
                allocatedValue: min(debtAfterRecurringPayments, allocation),
                projectedValue: max(debtAfterRecurringPayments - allocation, 0)
            )
        }
    }

    private func annualAllocationSimulationCard(
        for kind: AnnualAllocationSimulationKind
    ) -> some View {
        let tint = kind == .savings ? AppPalette.savings : AppPalette.primary
        let rows = annualAllocationRows(for: kind)
        let totalRow = annualAllocationTotalRow(for: kind)
        let title = kind == .savings
            ? AppStrings.text(.annualSimulationSavingsTitle)
            : AppStrings.text(.annualSimulationCreditTitle)
        let subtitle = String(
            format: AppStrings.text(.annualSimulationSubtitle),
            annualAllocationPercentage
        )
        let presentedRows = rows.map { row in
            AnnualAllocationRowPresentation(
                row: row,
                payoffEstimate: kind == .credits
                    ? annualCreditPayoffEstimate(for: row)
                    : nil
            )
        }
        let presentedTotal = AnnualAllocationRowPresentation(
            row: totalRow,
            payoffEstimate: kind == .credits
                ? annualCreditPayoffEstimate(for: totalRow)
                : nil
        )

        return AnnualAllocationSimulationCard(
            allocationPercentage: $annualAllocationPercentage,
            showsMonths: $showsAnnualAllocationMonths,
            excludedMonths: $excludedAnnualAllocationMonths,
            kind: kind,
            tint: tint,
            title: title,
            subtitle: subtitle,
            months: currentYearMonths,
            recurringAllocation: annualRecurringAllocation,
            rows: presentedRows,
            total: presentedTotal
        ) {
            annualAllocationDetailsKind = kind
        }
    }

    private func annualCreditPayoffEstimate(
        for row: AnnualAllocationSimulationRow
    ) -> String {
        let debt = row.startingValue
        guard debt > 0 else {
            return AppStrings.text(.annualSimulationAlreadyPaid)
        }

        let annualPayment = row.plannedRecurringPaymentValue + annualRecurringAllocation
        guard annualPayment > 0 else {
            return AppStrings.text(.annualSimulationPayoffUnavailable)
        }

        let estimatedMonthsValue = ceil((debt / annualPayment) * 12)
        guard estimatedMonthsValue.isFinite,
              estimatedMonthsValue <= Double(Int.max) else {
            return AppStrings.text(.annualSimulationPayoffUnavailable)
        }

        let estimatedMonths = max(Int(estimatedMonthsValue), 1)
        let duration = annualCreditPayoffDuration(months: estimatedMonths)
        return String(
            format: AppStrings.text(.annualSimulationPayoffEstimate),
            duration
        )
    }

    private func annualCreditPayoffDuration(months: Int) -> String {
        let years = months / 12
        let remainingMonths = months % 12
        var components: [String] = []

        if years > 0 {
            let yearUnit = years == 1
                ? AppStrings.text(.durationYearSingular)
                : AppStrings.text(.durationYearPlural)
            components.append("\(years) \(yearUnit)")
        }

        if remainingMonths > 0 {
            let monthUnit = remainingMonths == 1
                ? AppStrings.text(.durationMonthSingular)
                : AppStrings.text(.durationMonthPlural)
            components.append("\(remainingMonths) \(monthUnit)")
        }

        return components.joined(separator: " \(AppStrings.text(.durationAnd)) ")
    }

    private func annualAllocationDetailsSheet(
        for kind: AnnualAllocationSimulationKind
    ) -> some View {
        let tint = kind == .savings ? AppPalette.savings : AppPalette.primary
        let title = kind == .savings
            ? AppStrings.text(.annualSimulationSavingsTitle)
            : AppStrings.text(.annualSimulationCreditTitle)
        let months = monthlyRecurringSavingsDetails.map { detail in
            let isExcluded = excludedAnnualAllocationMonths.contains(detail.month.monthNumber)
            let positiveRemaining = max(detail.remaining, 0)

            return AnnualAllocationMonthPresentation(
                month: detail.month,
                isExcluded: isExcluded,
                income: detail.income,
                expenses: detail.expenses,
                remaining: positiveRemaining,
                allocationPercentage: annualAllocationPercentage,
                appliedValue: isExcluded ? 0 : positiveRemaining * annualAllocationFraction
            )
        }

        return AnnualAllocationDetailsView(
            kind: kind,
            title: title,
            tint: tint,
            months: months,
            annualAllocation: annualRecurringAllocation
        ) {
            annualAllocationDetailsKind = nil
        }
    }

    private var analyticsSavingsCard: some View {
        AnalyticsChartCard(title: SavingsStrings.text(.settingsTitle), total: analyticsSavingsTotal) {
            AnalyticsSavingsAccountList(
                accounts: analyticsV2SavingRows
            )
        }
    }

    private var analyticsCreditsCard: some View {
        AnalyticsChartCard(title: CreditStrings.text(.settingsTitle), total: analyticsCreditDebtTotal) {
            AnalyticsCreditAccountList(
                accounts: analyticsV2CreditRows
            )
        }
    }

    private var analyticsHistoryCard: some View {
        AnalyticsChartCard(
            title: AppStrings.text(.movementHistory),
            total: analyticsHistoryTotal
        ) {
            AnalyticsHistoryContent(
                filterMode: $selectedAnalyticsHistoryFilterMode,
                selectedMonthOffset: $selectedAnalyticsHistoryMonthOffset,
                startDate: $analyticsHistoryStartDate,
                endDate: $analyticsHistoryEndDate,
                monthOffsets: monthOffsets,
                selectedMonth: selectedAnalyticsHistoryMonth,
                lines: analyticsHistoryLines
            )
        }
    }

    private var analyticsSavingAccounts: [SavingAccount] {
        savingAccounts
            .filter { $0.savingStatus == .active }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    private var analyticsV2SavingRows: [ManagementV2AssetRow] {
        managementSavingsV2ViewModel?.rows.filter { $0.status == "active" } ?? []
    }

    private var analyticsCreditAccounts: [CreditAccount] {
        creditAccounts
            .filter { $0.creditStatus == .active }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    private var analyticsV2CreditRows: [ManagementV2AssetRow] {
        managementCreditsV2ViewModel?.rows.filter { $0.status == "active" } ?? []
    }

    private var analyticsSavingsTotal: Double {
        analyticsV2ViewModel?.snapshot?.savings ?? 0
    }

    private var analyticsCreditDebtTotal: Double {
        analyticsV2ViewModel?.snapshot?.creditDebt ?? 0
    }

    private var analyticsCurrentAccountBalance: Double {
        analyticsV2ViewModel?.snapshot?.currentAccount ?? 0
    }

    private var analyticsNetWorthTotal: Double {
        analyticsV2ViewModel?.snapshot?.netWorth ?? 0
    }

    private var previousAnalyticsNetWorthTotal: Double? {
        guard let previousMonth = Calendar.current.date(byAdding: .month, value: -1, to: currentMonth) else {
            return nil
        }
        return analyticsV2ViewModel?.netWorth(for: previousMonth)
    }

    private var analyticsNetWorthVariationRatio: Double? {
        guard let previousTotal = previousAnalyticsNetWorthTotal, abs(previousTotal) > 0.01 else { return nil }
        return (analyticsNetWorthTotal - previousTotal) / abs(previousTotal)
    }

    private var analyticsNetWorthTrendHelpMessage: String {
        guard let previousTotal = previousAnalyticsNetWorthTotal,
              let ratio = analyticsNetWorthVariationRatio
        else {
            return "Ainda não existe valor do mês anterior suficiente para calcular a variação."
        }

        let difference = analyticsNetWorthTotal - previousTotal
        return "Património atual: \(analyticsNetWorthTotal.currencyText)\nPatrimónio do mês anterior: \(previousTotal.currencyText)\nDiferença: \(difference.currencyText)\nPercentagem: \(difference.currencyText) ÷ \(abs(previousTotal).currencyText) = \(percentageText(abs(ratio), total: 1))"
    }

    private var lightweightEvolutionSignature: String {
        let transactionSignature = transactions
            .map { transaction in
                [
                    transaction.id.uuidString,
                    transaction.title,
                    transaction.displayName,
                    transaction.kind,
                    "\(transaction.day)",
                    "\(transaction.amount)",
                    transaction.monthStart.ISO8601Format(),
                    transaction.recurrenceType ?? "",
                    "\(transaction.recurrenceMonth)",
                    transaction.recurrenceEndMonthStart?.ISO8601Format() ?? "",
                    transaction.budgetAllocationType ?? "",
                    transaction.budgetMonthStart?.ISO8601Format() ?? ""
                ].joined(separator: "|")
            }
            .sorted()
            .joined(separator: ";")
        let paymentSignature = payments
            .map { "\($0.transactionID.uuidString)|\($0.monthStart.ISO8601Format())|\($0.occurrenceDay ?? -1)|\($0.amountPaid ?? -1)" }
            .sorted()
            .joined(separator: ";")
        let exclusionSignature = exclusions
            .map { "\($0.transactionID.uuidString)|\($0.monthStart.ISO8601Format())|\($0.occurrenceDay ?? -1)" }
            .sorted()
            .joined(separator: ";")
        let savingSignature = savingAccounts
            .map { "\($0.id.uuidString)|\($0.name)|\($0.initialAmount)|\($0.createdAt.ISO8601Format())|\($0.status)" }
            .sorted()
            .joined(separator: ";")
        let savingMovementSignature = savingMovements
            .map { "\($0.id.uuidString)|\($0.savingID.uuidString)|\($0.date.ISO8601Format())|\($0.type)|\($0.amount)" }
            .sorted()
            .joined(separator: ";")
        let creditSignature = creditAccounts
            .map { "\($0.id.uuidString)|\($0.name)|\($0.initialDebt)|\($0.createdAt.ISO8601Format())|\($0.status)" }
            .sorted()
            .joined(separator: ";")
        let creditMovementSignature = creditMovements
            .map { "\($0.id.uuidString)|\($0.creditID.uuidString)|\($0.date.ISO8601Format())|\($0.type)|\($0.amount)" }
            .sorted()
            .joined(separator: ";")

        return [
            transactionSignature,
            paymentSignature,
            exclusionSignature,
            savingSignature,
            savingMovementSignature,
            creditSignature,
            creditMovementSignature
        ].joined(separator: "#")
    }

    private func refreshLightweightEvolutionTableIfNeeded() {
        let signature = lightweightEvolutionSignature
        guard lightweightEvolutionSignatureSnapshot != signature || lightweightEvolutionTable.balance.isEmpty else { return }

        lightweightEvolutionTable = buildLightweightEvolutionTable()
        lightweightEvolutionSignatureSnapshot = signature
    }

    private func scheduleLightweightEvolutionTableRefreshIfNeeded() {
        guard !isLightweightEvolutionLoading else { return }
        let signature = lightweightEvolutionSignature
        if lightweightEvolutionSignatureSnapshot != signature {
            lightweightEvolutionTable = .empty
            lightweightEvolutionSignatureSnapshot = signature
        }

        let kind = selectedLightweightEvolutionKind
        guard lightweightEvolutionTable.points(for: kind).isEmpty else { return }

        isLightweightEvolutionLoading = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 80_000_000)
            let points = await buildLightweightEvolutionPoints(for: kind)
            lightweightEvolutionTable = lightweightEvolutionTable.replacing(points, for: kind)
            isLightweightEvolutionLoading = false

            if lightweightEvolutionTable.points(for: selectedLightweightEvolutionKind).isEmpty {
                scheduleLightweightEvolutionTableRefreshIfNeeded()
            }
        }
    }

    private func buildLightweightEvolutionPoints(for kind: LightweightEvolutionKind) async -> [LightweightEvolutionPoint] {
        switch kind {
        case .balance:
            return await lightweightBalanceEvolutionPoints()
        case .savings, .credits:
            return await lightweightAssetEvolutionPoints(for: kind)
        }
    }

    private func buildLightweightEvolutionTable() -> LightweightEvolutionTable {
        LightweightEvolutionTable(
            balance: lightweightEvolutionTable.balance,
            savings: lightweightEvolutionPoints(for: .savings),
            credits: lightweightEvolutionPoints(for: .credits)
        )
    }

    private func currentLightweightEvolutionValue(for kind: LightweightEvolutionKind) -> Double {
        switch kind {
        case .balance:
            inAccount
        case .savings:
            analyticsSavingsTotal
        case .credits:
            analyticsCreditDebtTotal
        }
    }

    private func lightweightEvolutionPoints(for kind: LightweightEvolutionKind) -> [LightweightEvolutionPoint] {
        let today = Calendar.current.startOfDay(for: Date())

        return (-60...90).compactMap { offset in
            guard let day = Calendar.current.date(byAdding: .day, value: offset, to: today) else { return nil }
            let value: Double

            switch kind {
            case .balance:
                value = projectedAccountBalance(until: day)
            case .savings:
                value = savingsBalance(until: day)
            case .credits:
                value = creditDebt(until: day)
            }

            let marker = lightweightEvolutionPreparedMarker(on: day, kind: kind)
            return LightweightEvolutionPoint(
                month: day,
                value: value,
                markerTitle: marker?.title,
                markerIcon: marker?.icon,
                markerTint: marker?.tint
            )
        }
    }

    private func lightweightAssetEvolutionPoints(for kind: LightweightEvolutionKind) async -> [LightweightEvolutionPoint] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        var points = [LightweightEvolutionPoint]()
        points.reserveCapacity(151)

        for offset in -60...90 {
            guard let day = calendar.date(byAdding: .day, value: offset, to: today) else { continue }
            let value = kind == .savings ? savingsBalance(until: day) : creditDebt(until: day)
            points.append(
                LightweightEvolutionPoint(
                    month: day,
                    value: value,
                    markerTitle: nil,
                    markerIcon: nil,
                    markerTint: nil
                )
            )

            if abs(offset).isMultiple(of: 10) {
                await Task.yield()
            }
        }

        return points
    }

    private func lightweightBalanceEvolutionPoints() async -> [LightweightEvolutionPoint] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        var valuesByDay = [Date: Double]()
        valuesByDay[today] = inAccount

        var futureBalance = inAccount
        for offset in 1...90 {
            guard let day = calendar.date(byAdding: .day, value: offset, to: today) else { continue }
            futureBalance += lightweightAccountBalanceEffect(on: day)
            valuesByDay[day] = futureBalance

            if offset.isMultiple(of: 10) {
                await Task.yield()
            }
        }

        var pastBalance = inAccount
        for offset in stride(from: -1, through: -60, by: -1) {
            guard let day = calendar.date(byAdding: .day, value: offset, to: today),
                  let nextDay = calendar.date(byAdding: .day, value: 1, to: day)
            else { continue }

            pastBalance -= lightweightAccountBalanceEffect(on: nextDay)
            valuesByDay[day] = pastBalance

            if abs(offset).isMultiple(of: 10) {
                await Task.yield()
            }
        }

        return (-60...90).compactMap { offset in
            guard let day = calendar.date(byAdding: .day, value: offset, to: today),
                  let value = valuesByDay[day]
            else { return nil }

            let marker = lightweightEvolutionPreparedMarker(on: day, kind: .balance)
            return LightweightEvolutionPoint(
                month: day,
                value: value,
                markerTitle: marker?.title,
                markerIcon: marker?.icon,
                markerTint: marker?.tint
            )
        }
    }

    private func lightweightAccountBalanceEffect(on day: Date) -> Double {
        let calendar = Calendar.current
        let targetDay = calendar.startOfDay(for: day)
        let month = targetDay.monthStart
        let dayNumber = calendar.component(.day, from: targetDay)
        let today = calendar.startOfDay(for: Date())
        var total = 0.0

        for transaction in calculator.visibleTransactions(in: month) {
            let occurrenceDays = transaction.occurrenceDays(in: month, exclusions: exclusions)
            guard occurrenceDays.contains(dayNumber) else { continue }

            let occurrenceDay = transaction.recurrence == .weekly ? dayNumber : nil
            if transaction.kind == TransactionKind.income.rawValue {
                let scheduledAmount = transaction.scheduledAmount(in: month, occurrenceDay: occurrenceDay)
                guard scheduledAmount.isFinite else { continue }
                total += scheduledAmount
            } else if targetDay <= today {
                let paidAmount = calculator.paidAmount(for: transaction, in: month, occurrenceDay: occurrenceDay)
                guard paidAmount.isFinite else { continue }
                total -= paidAmount
            } else {
                let scheduledAmount = transaction.scheduledAmount(in: month, occurrenceDay: occurrenceDay)
                guard scheduledAmount.isFinite else { continue }
                total -= scheduledAmount
            }
        }

        return total
    }

    private func projectedAccountBalance(until date: Date) -> Double {
        // Use the persisted V2 period closing aggregate. Missing periods are
        // intentionally left without a legacy reconstruction.
        return analyticsV2ViewModel?.closingBalance(for: date)
            ?? analyticsCurrentAccountBalance
    }

    private func savingsBalance(until date: Date) -> Double {
        analyticsV2ViewModel?.historicalSavingsBalance(for: date) ?? analyticsSavingsTotal
    }

    private func creditDebt(until date: Date) -> Double {
        analyticsV2ViewModel?.historicalCreditDebt(for: date) ?? analyticsCreditDebtTotal
    }

    private func sanitizedLightweightEvolutionPoints(_ points: [LightweightEvolutionPoint]) -> [LightweightEvolutionPoint] {
        var seenDays = Set<Date>()
        let calendar = Calendar.current

        return points.compactMap { point in
            guard point.value.isFinite else { return nil }

            let normalizedDay = calendar.startOfDay(for: point.month)
            guard seenDays.insert(normalizedDay).inserted else { return nil }

            return LightweightEvolutionPoint(
                month: normalizedDay,
                value: point.value,
                markerTitle: point.markerTitle,
                markerIcon: point.markerIcon,
                markerTint: point.markerTint
            )
        }
    }

    private func lightweightEvolutionPreparedMarker(on day: Date, kind: LightweightEvolutionKind) -> (title: String, icon: String, tint: Color)? {
        guard kind == .balance else { return nil }

        let calendar = Calendar.current
        let targetDay = calendar.startOfDay(for: day)
        let dayNumber = calendar.component(.day, from: targetDay)
        let today = calendar.startOfDay(for: Date())
        var selectedTitle = ""
        var selectedIcon = "banknote"
        var selectedTint = AppPalette.savings
        var selectedAmount = 0.0
        let minimumMarkerAmount = 100.0

        for transaction in calculator.visibleTransactions(in: targetDay.monthStart) {
            guard !transaction.isWholeMonthExpense else { continue }

            let occurrenceDays = transaction.occurrenceDays(in: targetDay.monthStart, exclusions: exclusions)
            guard occurrenceDays.contains(dayNumber) else { continue }

            let occurrenceDay = transaction.recurrence == .weekly ? dayNumber : nil
            let title = transaction.displayName.isEmpty ? transaction.title : transaction.displayName
            let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
            let amount: Double

            if transaction.kind == TransactionKind.expense.rawValue && targetDay <= today {
                amount = abs(calculator.paidAmount(for: transaction, in: targetDay.monthStart, occurrenceDay: occurrenceDay))
            } else {
                amount = abs(transaction.scheduledAmount(in: targetDay.monthStart, occurrenceDay: occurrenceDay))
            }

            guard !cleanTitle.isEmpty, amount >= minimumMarkerAmount, amount > selectedAmount else { continue }

            if transaction.kind == TransactionKind.income.rawValue {
                selectedTitle = cleanTitle
                selectedIcon = "banknote"
                selectedTint = AppPalette.savings
            } else {
                selectedTitle = cleanTitle
                selectedIcon = ExpenseTypeIcon.name(for: cleanTitle)
                selectedTint = AppPalette.primary
            }

            selectedAmount = amount
        }

        return selectedAmount > 0 ? (selectedTitle, selectedIcon, selectedTint) : nil
    }

    private func displayedLightweightEvolutionValue(_ value: Double, for kind: LightweightEvolutionKind) -> String {
        kind == .credits ? (-value).currencyText : value.currencyText
    }

    private func displayedLightweightEvolutionRoundedValue(_ value: Double, for kind: LightweightEvolutionKind) -> String {
        let displayedValue = kind == .credits ? -value : value
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencySymbol = "€"
        formatter.maximumFractionDigits = 0
        formatter.minimumFractionDigits = 0
        formatter.locale = Locale(identifier: AppStrings.currentLocaleIdentifier)
        return formatter.string(from: NSNumber(value: displayedValue)) ?? displayedValue.currencyText
    }

    private var auditHistoryRefreshSignature: String {
        "\(analyticsHistoryDateBounds.start.timeIntervalSince1970)-\(analyticsHistoryDateBounds.endExclusive.timeIntervalSince1970)"
    }

    private var selectedAnalyticsHistoryMonth: Date {
        Calendar.current.date(byAdding: .month, value: selectedAnalyticsHistoryMonthOffset, to: Date().monthStart) ?? Date().monthStart
    }

    private var analyticsHistoryDateBounds: (start: Date, endExclusive: Date) {
        if selectedAnalyticsHistoryFilterMode == .month {
            return (selectedAnalyticsHistoryMonth.monthStart, selectedAnalyticsHistoryMonth.nextMonthStart)
        }

        let firstDate = min(analyticsHistoryStartDate, analyticsHistoryEndDate)
        let lastDate = max(analyticsHistoryStartDate, analyticsHistoryEndDate)
        let start = Calendar.current.startOfDay(for: firstDate)
        let endStart = Calendar.current.startOfDay(for: lastDate)
        let endExclusive = Calendar.current.date(byAdding: .day, value: 1, to: endStart) ?? endStart.addingTimeInterval(86_400)
        return (start, endExclusive)
    }

    private var analyticsHistoryLines: [AnalyticsHistoryLine] {
        let bounds = analyticsHistoryDateBounds
        let auditLines = v2AuditHistoryRows.compactMap { row -> AnalyticsHistoryLine? in
            let action = AuditLogAction(rawValue: row.action) ?? .accountUpdated
            let value = NSDecimalNumber(
                decimal: MoneyV2Value(
                    minorUnits: row.amountMinorUnits,
                    currencyCode: selectedCurrencyCode.isEmpty ? "EUR" : selectedCurrencyCode,
                    minorUnitScale: 2
                ).decimalValue
            ).doubleValue
            let balanceText: String? = row.balanceAfterMinorUnits.map { balanceMinorUnits in
                let balance = NSDecimalNumber(
                    decimal: MoneyV2Value(
                        minorUnits: balanceMinorUnits,
                        currencyCode: selectedCurrencyCode.isEmpty ? "EUR" : selectedCurrencyCode,
                        minorUnitScale: 2
                    ).decimalValue
                ).doubleValue
                return AppStrings.currentLanguage == .portuguese
                    ? "Saldo total na altura: \(balance.currencyText)"
                    : "Total balance at the time: \(balance.currencyText)"
            }
            let note = [row.details, balanceText]
                .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
                .joined(separator: "\n")

            return AnalyticsHistoryLine(
                id: "audit-\(row.id.uuidString)",
                date: row.date,
                name: row.title,
                type: action.title,
                note: note,
                amount: value,
                amountText: value.currencyText,
                amountColor: value >= 0 ? AppPalette.positive : AppPalette.primary,
                icon: action.iconName,
                tint: action.tint
            )
        }

        if !auditLines.isEmpty {
            return auditLines.sorted { first, second in
                if first.date != second.date { return first.date > second.date }
                return first.name.localizedCaseInsensitiveCompare(second.name) == .orderedAscending
            }
        }

        let transactionByID = transactions.reduce(into: [UUID: MoneyTransaction]()) { result, transaction in
            result[transaction.id] = transaction
        }
        let creditByID = creditAccounts.reduce(into: [UUID: CreditAccount]()) { result, credit in
            result[credit.id] = credit
        }
        let savingByID = savingAccounts.reduce(into: [UUID: SavingAccount]()) { result, saving in
            result[saving.id] = saving
        }
        let accountByID = spendAccounts.reduce(into: [UUID: SpendAccount]()) { result, account in
            result[account.id] = account
        }

        let paymentLines = paymentHistory.compactMap { entry -> AnalyticsHistoryLine? in
            guard entry.paidAt >= bounds.start, entry.paidAt < bounds.endExclusive else { return nil }
            guard let transaction = transactionByID[entry.transactionID] else { return nil }
            let title = analyticsTransactionTitle(for: transaction)
            let type = transaction.kind == TransactionKind.income.rawValue
                ? AppStrings.text(.income)
                : transaction.displayName
            let tint = transaction.kind == TransactionKind.income.rawValue
                ? AppPalette.savings
                : (ExpenseCategory(rawValue: transaction.expenseCategory ?? "")?.color ?? AppPalette.primary)
            let amount = transaction.kind == TransactionKind.income.rawValue ? abs(entry.amount) : -abs(entry.amount)

            return AnalyticsHistoryLine(
                id: "payment-\(entry.id.uuidString)",
                date: entry.paidAt,
                name: title,
                type: "\(AppStrings.text(.currentAccount)) · \(type)",
                note: transaction.detailText(in: entry.monthStart),
                amount: amount,
                amountText: amount.currencyText,
                amountColor: amount >= 0 ? AppPalette.savings : AppPalette.primary,
                icon: transaction.kind == TransactionKind.income.rawValue ? "tray.and.arrow.down.fill" : ExpenseTypeIcon.name(for: transaction.displayName),
                tint: tint
            )
        }

        let creditLines = creditMovements.compactMap { movement -> AnalyticsHistoryLine? in
            guard movement.date >= bounds.start, movement.date < bounds.endExclusive else { return nil }
            let creditName = creditByID[movement.creditID]?.displayName ?? CreditStrings.text(.credit)

            return AnalyticsHistoryLine(
                id: "credit-\(movement.id.uuidString)",
                date: movement.date,
                name: creditName,
                type: "\(CreditStrings.text(.settingsTitle)) · \(movement.kind.title)",
                note: movement.note,
                amount: movement.balanceEffect,
                amountText: movement.signedAmountText,
                amountColor: movement.balanceEffect <= 0 ? AppPalette.positive : AppPalette.primary,
                icon: movement.kind.iconName,
                tint: movement.kind.tint
            )
        }

        let savingLines = savingMovements.compactMap { movement -> AnalyticsHistoryLine? in
            guard movement.date >= bounds.start, movement.date < bounds.endExclusive else { return nil }
            let savingName = savingByID[movement.savingID]?.displayName ?? SavingsStrings.text(.saving)

            return AnalyticsHistoryLine(
                id: "saving-\(movement.id.uuidString)",
                date: movement.date,
                name: savingName,
                type: "\(SavingsStrings.text(.settingsTitle)) · \(movement.kind.title)",
                note: movement.note,
                amount: movement.balanceEffect,
                amountText: movement.signedAmountText,
                amountColor: movement.balanceEffect >= 0 ? AppPalette.positive : AppPalette.primary,
                icon: movement.kind.iconName,
                tint: movement.kind.tint
            )
        }

        let accountLines = accountMovements.compactMap { movement -> AnalyticsHistoryLine? in
            guard movement.date >= bounds.start, movement.date < bounds.endExclusive else { return nil }
            guard movement.kind != .expensePayment else { return nil }

            let accountName = accountByID[movement.accountID]?.displayName ?? AppStrings.text(.accounts)
            var typeParts = [AppStrings.text(.accounts), movement.kind.title]
            if let relatedAccountID = movement.relatedAccountID,
               let relatedAccountName = accountByID[relatedAccountID]?.displayName {
                typeParts.append(relatedAccountName)
            }

            return AnalyticsHistoryLine(
                id: "account-\(movement.id.uuidString)",
                date: movement.date,
                name: accountName,
                type: typeParts.joined(separator: " · "),
                note: movement.note,
                amount: movement.amount,
                amountText: movement.signedAmountText,
                amountColor: movement.amount >= 0 ? AppPalette.positive : AppPalette.primary,
                icon: movement.kind.iconName,
                tint: movement.kind.tint
            )
        }

        return (paymentLines + creditLines + savingLines + accountLines)
            .sorted { first, second in
                if first.date != second.date { return first.date > second.date }
                return first.name.localizedCaseInsensitiveCompare(second.name) == .orderedAscending
            }
    }

    private var analyticsHistoryTotal: Double {
        analyticsHistoryLines.reduce(0) { $0 + abs($1.amount) }
    }

    private func monthlyAmountList(points: [MonthlyBalancePoint], value: @escaping (MonthlyBalancePoint) -> Double, systemImage: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            let visiblePoints = points.filter { value($0) > 0 }
            if visiblePoints.isEmpty {
                analyticsEmptyRow(systemImage: systemImage)
            } else {
                ForEach(visiblePoints) { point in
                    AnalyticsRow(
                        icon: systemImage,
                        title: point.month.monthTitle,
                        subtitle: "",
                        value: value(point).currencyText,
                        tint: AppPalette.savings
                    )
                }
            }
        }
    }

    private func analyticsEmptyRow(systemImage: String) -> some View {
        ContentUnavailableView(AppStrings.text(.noListData), systemImage: "list.bullet.rectangle")
            .foregroundStyle(AppPalette.background)
            .frame(maxWidth: .infinity, minHeight: 180)
    }

    private var monthlyRecurringSavingsDetails: [SavingsPotentialMonthDetail] {
        let plans = managementRecurringV2ViewModel?.rows.filter { $0.status == "active" } ?? []

        return currentYearMonths.map { month in
            let recurringIncome = plans
                .filter { $0.kind.lowercased() == "income" }
                .reduce(0.0) { total, transaction in
                    let receivedMonth = transaction.budgetPeriodRule?.lowercased() == "nextmonth"
                        ? month.previousMonthStart
                        : month
                    return total + simulatedRecurringAmountV2(for: transaction, in: receivedMonth)
                }
            let recurringExpenses = plans
                .filter { $0.kind.lowercased() != "income" }
                .reduce(0.0) {
                    $0 + simulatedRecurringAmountV2(for: $1, in: month)
                }
            return SavingsPotentialMonthDetail(
                month: month,
                recurringIncome: recurringIncome,
                recurringExpenses: recurringExpenses
            )
        }
    }

    private var monthlyRecurringAnnualAverage: Double {
        let details = monthlyRecurringSavingsDetails
        guard !details.isEmpty else { return 0 }
        return details.reduce(0.0) { $0 + $1.remaining } / Double(details.count)
    }

    private var savingsPotentialCard: some View {
        let average = monthlyRecurringAnnualAverage
        let annualPotential = max(average, 0) * 12

        return SavingsPotentialCard(
            hasRecurringData: !(managementRecurringV2ViewModel?.rows.filter { $0.status == "active" } ?? []).isEmpty,
            averageRemaining: average,
            annualPotential: annualPotential
        ) {
            showsSavingsPotentialDetails = true
        }
        .sheet(isPresented: $showsSavingsPotentialDetails) {
            savingsPotentialDetailsSheet
        }
    }

    private var savingsPotentialDetailsSheet: some View {
        let details = monthlyRecurringSavingsDetails
        let totalIncome = details.reduce(0.0) { $0 + $1.income }
        let totalExpenses = details.reduce(0.0) { $0 + $1.expenses }
        let totalRemaining = details.reduce(0.0) { $0 + $1.remaining }
        let average = details.isEmpty ? 0 : totalRemaining / Double(details.count)
        let annualPotential = max(average, 0) * 12

        return SavingsPotentialDetailsView(
            details: details,
            totalIncome: totalIncome,
            totalExpenses: totalExpenses,
            totalRemaining: totalRemaining,
            averageRemaining: average,
            annualPotential: annualPotential
        ) {
            showsSavingsPotentialDetails = false
        }
    }

    private func percentageText(_ amount: Double, total: Double) -> String {
        guard total > 0 else { return "0%" }
        return (amount / total).formatted(.percent.precision(.fractionLength(0)))
    }

    private var settingsToolbarButton: some View {
        TopToolbarIconButton(
            systemImage: "gearshape",
            accessibilityLabel: AppStrings.text(.settings)
        ) {
            settingsInitialTab = .budget
            showsSettings = true
        }
    }

    private var compactFilterButton: some View {
        TopToolbarIconButton(
            systemImage: "line.3.horizontal.decrease",
            badge: activeFilterCount > 0 ? "\(activeFilterCount)" : nil,
            accessibilityLabel: AppStrings.text(.filters)
        ) {
            showsFilters = true
        }
    }

    private var phoneBottomAddButton: some View {
        VStack(alignment: .trailing, spacing: 10) {
            if showsQuickActions {
                phoneVerticalQuickActions
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            PhoneBottomActionButton(
                systemImage: showsQuickActions ? "xmark" : "plus",
                accessibilityLabel: AppStrings.text(.add)
            ) {
                selectedPhoneTab = .currentAccount
                selectMainTab(.currentAccount)
                withAnimation(.snappy) {
                    showsQuickActions.toggle()
                }
            }

            PhoneBottomActionButton(
                systemImage: "line.3.horizontal.decrease",
                badge: activeFilterCount > 0 ? "\(activeFilterCount)" : nil,
                accessibilityLabel: AppStrings.text(.filters)
            ) {
                selectedPhoneTab = .currentAccount
                selectMainTab(.currentAccount)
                showsQuickActions = false
                showsFilters = true
            }
        }
    }

    private var phoneVerticalQuickActions: some View {
        VStack(alignment: .trailing, spacing: 10) {
            PhoneVerticalQuickActionButton(
                title: AppStrings.text(.expense),
                imageName: "QuickActionDespesa"
            ) {
                openV2NewTransaction(mode: .expense, date: selectedMonth)
                showsQuickActions = false
            }

            PhoneVerticalQuickActionButton(
                title: AppStrings.text(.income),
                imageName: "QuickActionReceita"
            ) {
                openV2NewTransaction(mode: .income, date: selectedMonth)
                showsQuickActions = false
            }

            if hasActiveSavings {
                PhoneVerticalQuickActionButton(
                    title: SavingsStrings.text(.saving),
                    imageName: "QuickActionPoupanca"
                ) {
                    openPresetExpense(title: AppStrings.text(.newSavingExpense), expenseName: savingExpenseName)
                }
            }

            if hasActiveCredits {
                PhoneVerticalQuickActionButton(
                    title: CreditStrings.text(.credit),
                    imageName: "QuickActionCredito"
                ) {
                    openCurrentAccountCreditMovement()
                }
            }

            PhoneVerticalQuickActionButton(
                title: AppStrings.text(.readReceipt),
                imageName: "QuickActionLerFatura"
            ) {
                openReceiptScanner()
            }
        }
    }

    private var compactQuickActionsButton: some View {
        Button {
            withAnimation(.snappy) {
                showsQuickActions.toggle()
            }
        } label: {
            Image(systemName: showsQuickActions ? "xmark" : "plus")
                .font(.title3.weight(.semibold))
                .foregroundStyle(AppPalette.background)
                .frame(width: 34, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(AppStrings.text(.add))
    }

    private func selectMainTab(_ tab: MainTab) {
        selectedTab = tab
        if tab == .currentAccount {
            reloadCurrentAccountV2()
        }
        if tab != .currentAccount {
            showsQuickActions = false
        }
        if tab != .management {
            showsRecurringQuickActions = false
        }
    }

    private func presentMonthRemainingBreakdown(
        _ calculation: MonthRemainingCalculation?
    ) {
        guard let calculation else { return }
        monthRemainingBreakdownRequest = MonthRemainingBreakdownRequest(
            month: selectedMonth,
            calculation: calculation
        )
    }

    private func openAccountsManagement() {
        selectedManagementSidebarTab = .accounts
        selectedPhoneTab = .management
        selectMainTab(.management)
        if !usesSidebarNavigation {
            showsPhoneAccountsManagement = true
        }
    }

    private func openV2TransactionEditor(_ transactionID: UUID) {
        guard let viewModel = currentAccountV2ViewModel else { return }
        do {
            v2TransactionEditorRequest = try viewModel.editorRequest(transactionID: transactionID)
        } catch {
            _ = error
        }
    }

    private func openV2CalendarDetail(_ transactionID: UUID) {
        v2CalendarDetailRow = currentAccountV2ViewModel?.presentation?.rows.first {
            $0.id == transactionID
        }
    }

    private func openV2PaymentEditor(_ transactionID: UUID) {
        guard let viewModel = currentAccountV2ViewModel,
              let accountID = viewModel.snapshot?.transactions.first(where: { $0.id == transactionID })?.accountID
                ?? viewModel.presentation?.accounts.first?.id else { return }
        do {
            v2PaymentEditorRequest = try viewModel.paymentRequest(
                transactionID: transactionID,
                accountID: accountID
            )
        } catch {
            _ = error
        }
    }

    private func reloadV2PresentationAfterRestore() {
        currentAccountV2ViewModel?.reload(
            periodKey: selectedMonthV2PeriodKey,
            kind: currentAccountV2KindFilter,
            status: currentAccountV2StatusFilter
        )
        managementAccountsV2ViewModel?.reload()
        managementCreditsV2ViewModel?.reload()
        managementSavingsV2ViewModel?.reload()
        managementPlanningV2ViewModel?.reload()
        managementRecurringV2ViewModel?.reload()
        analyticsV2ViewModel?.reload()

        do {
            v2AuditHistoryRows = try AuditHistoryV2Repository(context: modelContext)
                .rows(
                    startDate: analyticsHistoryDateBounds.start,
                    endDateExclusive: analyticsHistoryDateBounds.endExclusive
                )
        } catch {
            v2AuditHistoryRows = []
        }
    }

    private func deleteV2Transaction(_ transactionID: UUID) {
        _ = currentAccountV2ViewModel?.deleteTransaction(
            transactionID: transactionID,
            periodKey: selectedMonthV2PeriodKey
        )
    }

    private func excludeV2Transaction(_ transactionID: UUID) {
        _ = currentAccountV2ViewModel?.excludeRecurringTransaction(
            transactionID: transactionID,
            periodKey: selectedMonthV2PeriodKey,
            reason: "Excluído na conta corrente"
        )
    }

    @ViewBuilder
    private var summaryBar: some View {
        if let presentation = currentAccountV2ViewModel?.presentation {
            CurrentAccountV2SummaryBar(
                presentation: presentation,
                usesSidebarNavigation: usesSidebarNavigation,
                showsBalanceCard: showsCurrentAccountBalanceCard,
                showsPlanningCards: showsCurrentAccountPlanningCards,
                onOpenAccounts: openAccountsManagement,
                onOpenUnpaidExpenses: { showsUnpaidExpensesBreakdown = true },
                onOpenMonthRemaining: { calculation in
                    presentMonthRemainingBreakdown(calculation)
                }
            )
        } else {
            CurrentAccountV2SummaryBar(
                presentation: nil,
                usesSidebarNavigation: usesSidebarNavigation,
                showsBalanceCard: showsCurrentAccountBalanceCard,
                showsPlanningCards: showsCurrentAccountPlanningCards,
                onOpenAccounts: openAccountsManagement,
                onOpenUnpaidExpenses: { showsUnpaidExpensesBreakdown = true },
                onOpenMonthRemaining: { calculation in
                    presentMonthRemainingBreakdown(calculation)
                }
            )
        }
    }

    @ViewBuilder
    private var managementAccountsView: some View {
        AccountsSettingsView()
    }

    private var quickActionsBar: some View {
        PhoneQuickActionsBar(
            hasSavings: hasActiveSavings,
            hasCredits: hasActiveCredits,
            onSaving: {
                openPresetExpense(
                    title: AppStrings.text(.newSavingExpense),
                    expenseName: savingExpenseName
                )
            },
            onCredit: openCurrentAccountCreditMovement,
            onIncome: {
                openV2NewTransaction(mode: .income, date: selectedMonth)
                showsQuickActions = false
            },
            onExpense: {
                openV2NewTransaction(mode: .expense, date: selectedMonth)
                showsQuickActions = false
            },
            onReceipt: openReceiptScanner
        )
    }

    private var recurringQuickActionsBar: some View {
        RecurringQuickActionsBar(
            onExpense: {
                selectedManagementSidebarTab = .recurringExpenses
                openV2NewTransaction(mode: .monthlyExpense, date: Date().monthStart)
                showsRecurringQuickActions = false
            },
            onIncome: {
                selectedManagementSidebarTab = .recurringIncome
                openV2NewTransaction(mode: .salary, date: Date().monthStart)
                showsRecurringQuickActions = false
            }
        )
    }

    private var hasActiveSavings: Bool {
        savingAccounts.contains { $0.savingStatus == .active }
    }

    private var hasActiveCredits: Bool {
        creditAccounts.contains { $0.creditStatus == .active }
    }

    private var recurringSavingQuickActionButton: some View {
        PhoneVerticalQuickActionButton(
            title: SavingsStrings.text(.saving),
            imageName: "QuickActionPoupanca"
        ) {
            openPresetRecurringExpense(title: AppStrings.text(.newRecurringSavingExpense), expenseName: savingExpenseName)
        }
    }

    private var recurringCreditQuickActionButton: some View {
        PhoneVerticalQuickActionButton(
            title: CreditStrings.text(.credit),
            imageName: "QuickActionCredito"
        ) {
            openPresetRecurringExpense(title: AppStrings.text(.newRecurringCreditPaymentExpense), expenseName: creditPaymentExpenseName)
        }
    }

    private var savingExpenseName: String {
        ExpenseCategory.savingsAndDebt.names.first { name in
            let normalizedName = normalized(name)
            return normalizedName.contains("poup") || normalizedName.contains("saving")
        } ?? ""
    }

    private var creditPaymentExpenseName: String {
        ExpenseCategory.savingsAndDebt.names.first { name in
            let normalizedName = normalized(name)
            return normalizedName.contains("amort") || normalizedName.contains("divida") || normalizedName.contains("debt")
        } ?? ""
    }

    private func openPresetExpense(title: String, expenseName: String) {
        openV2NewTransaction(
            mode: .expense,
            title: title,
            category: expenseName,
            date: selectedMonth
        )
        showsQuickActions = false
    }

    private func openV2NewTransaction(
        mode: TransactionEditorMode,
        title: String = "",
        category: String? = nil,
        date: Date,
        accountID: UUID? = nil
    ) {
        let currencyCode = selectedCurrencyCode.isEmpty ? "EUR" : selectedCurrencyCode
        let period = V2PeriodKey(date: date, calendar: .current)
        let resolvedAccountID = accountID ?? currentAccountV2ViewModel?.presentation?.accounts.first?.id
        let kind: String = (mode == .income || mode == .salary) ? "income" : "expense"
        v2TransactionEditorRequest = V2TransactionEditorRequest(
            mode: mode,
            periodKey: period.rawValue,
            title: title,
            amountMinorUnits: 0,
            currencyCode: currencyCode,
            minorUnitScale: 2,
            kind: kind,
            category: category,
            scheduledDate: date,
            accountID: resolvedAccountID,
            frequency: mode == .salary || mode == .monthlyExpense ? "monthly" : "monthly"
        )
    }

    private func openCurrentAccountCreditMovement() {
        currentAccountCreditMovementRequest = CurrentAccountCreditMovementRequest(month: selectedMonth)
        showsQuickActions = false
    }

    private func openReceiptScanner() {
        selectMainTab(.currentAccount)
        showsQuickActions = false
        showsReceiptScanner = true
    }

    private func handleReceiptScanResult(_ result: ReceiptScanResult) {
        showsReceiptScanner = false
        let transactionDate = result.date ?? Date()
        let currencyCode = selectedCurrencyCode.isEmpty ? "EUR" : selectedCurrencyCode
        let amountMinorUnits = MoneyV2Value(
            legacyDouble: result.amount ?? 0,
            currencyCode: currencyCode,
            minorUnitScale: 2
        ).minorUnits
        let period = V2PeriodKey(date: transactionDate, calendar: .current)
        v2TransactionEditorRequest = V2TransactionEditorRequest(
            mode: .expense,
            periodKey: period.rawValue,
            title: result.title,
            amountMinorUnits: amountMinorUnits,
            currencyCode: currencyCode,
            minorUnitScale: 2,
            kind: "expense",
            category: result.expenseName,
            scheduledDate: transactionDate,
            accountID: currentAccountV2ViewModel?.presentation?.accounts.first?.id
        )

        if result.amount == nil {
            expenseNotice = ExpenseNotice(
                title: AppStrings.text(.receiptReadTitle),
                message: AppStrings.text(.receiptReadMissingTotalMessage)
            )
        }
    }

    private func handleReceiptScanFailure(_ message: String) {
        showsReceiptScanner = false
        expenseNotice = ExpenseNotice(
            title: AppStrings.text(.receiptReadFailureTitle),
            message: message
        )
    }

    private func openPresetRecurringExpense(title: String, expenseName: String) {
        selectedManagementSidebarTab = .recurringExpenses
        openV2NewTransaction(
            mode: .monthlyExpense,
            title: title,
            category: expenseName,
            date: Date().monthStart
        )
        showsRecurringQuickActions = false
    }

    @MainActor
    private func waitUntilOverdueNoticeIsDismissed() async {
        while (!didFinishStartupMaintenance || overdueExpenseNotice != nil), !Task.isCancelled {
            try? await Task.sleep(for: .milliseconds(150))
        }
    }

    @MainActor
    private func handleStartupMaintenance() async {
        guard !didRunStartupMaintenance else { return }
        didRunStartupMaintenance = true

        await Task.yield()
        try? await Task.sleep(nanoseconds: 350_000_000)
        handleAppear()
        didFinishStartupMaintenance = true
    }

    @MainActor
    private func refreshDueAutomaticMovements() async {
        await Task.yield()
        try? await Task.sleep(for: .milliseconds(150))
        await waitUntilOverdueNoticeIsDismissed()
        try? await Task.sleep(for: .milliseconds(1_200))
        guard !Task.isCancelled else { return }
        do {
            try RecurrenceGenerationServiceV2(context: modelContext)
                .ensureCurrentWindow(now: .now, persist: true)
            try AutomaticPaymentServiceV2(context: modelContext).settleDueTransactions(now: .now)
            checkOverdueExpensesV2(now: .now)
        } catch {
            saveNoticeCenter.show(.saved(error.localizedDescription))
        }
    }

    @MainActor
    private func checkOverdueExpensesV2(now: Date) {
        guard launchPaymentReminderEnabled, !didCheckOverdueExpenses else { return }
        didCheckOverdueExpenses = true

        let suppressedDate = Date(timeIntervalSinceReferenceDate: overdueExpenseNoticeSuppressedAt)
        guard overdueExpenseNoticeSuppressedAt == 0 || !Calendar.current.isDateInToday(suppressedDate) else {
            return
        }

        let calendar = Calendar.current
        let startOfToday = calendar.startOfDay(for: now)
        let descriptor = FetchDescriptor<MonthlyTransactionV2>(
            predicate: #Predicate {
                $0.kind == "expense"
                    && $0.scheduledDate < startOfToday
                    && !$0.isExcluded
                    && !$0.isCancelled
            },
            sortBy: [SortDescriptor(\.scheduledDate), SortDescriptor(\.occurrenceIdentity)]
        )
        let transactions = (try? modelContext.fetch(descriptor)) ?? []
        let unpaid = transactions.filter {
            $0.scheduledAmountMinorUnits > $0.paidOrReceivedAmountMinorUnits
        }
        guard !unpaid.isEmpty else { return }

        let currencyCode = selectedCurrencyCode.isEmpty ? "EUR" : selectedCurrencyCode
        let lines = unpaid.prefix(50).map { transaction in
            let remaining = MoneyV2Value(
                minorUnits: transaction.scheduledAmountMinorUnits - transaction.paidOrReceivedAmountMinorUnits,
                currencyCode: transaction.currencyCode.isEmpty ? currencyCode : transaction.currencyCode,
                minorUnitScale: 2
            ).decimalValue
            let amount = NSDecimalNumber(decimal: remaining).doubleValue.currencyText
            let title = transaction.descriptionText.trimmingCharacters(in: .whitespacesAndNewlines)
            return "\(title.isEmpty ? "Despesa" : title) - \(AppStrings.text(.day)) \(calendar.component(.day, from: transaction.scheduledDate)) - falta \(amount)"
        }

        overdueExpenseNotice = ExpenseNotice(
            title: AppStrings.text(.overdueExpensesTitle),
            message: ([AppStrings.text(.overdueExpensesMessagePrefix)] + lines).joined(separator: "\n")
        )
    }

    @MainActor
    private func monitorCalendarDayChanges() async {
        for await _ in NotificationCenter.default.notifications(named: .NSCalendarDayChanged) {
            guard !Task.isCancelled else { return }
            await refreshDueAutomaticMovements()
        }
    }

    private func handleAppear() {
        ensureV2PrimaryAccountIfNeeded()
        loadStoredCurrentAccountFilters()
    }

    private func ensureV2PrimaryAccountIfNeeded() {
        do {
            _ = try SpendAccountV2Service(context: modelContext).createInitialPrimaryAccountIfNeeded(
                name: AppStrings.text(.currentAccount),
                currencyCode: selectedCurrencyCode.isEmpty ? "EUR" : selectedCurrencyCode,
                minorUnitScale: 2,
                initialBalance: MoneyV2Value(
                    minorUnits: 0,
                    currencyCode: selectedCurrencyCode.isEmpty ? "EUR" : selectedCurrencyCode,
                    minorUnitScale: 2
                )
            )
            managementAccountsV2ViewModel?.reload()
        } catch {
            saveNoticeCenter.show(.saved(error.localizedDescription))
        }
    }

    private func migrateSpendAccountsIfNeeded() {
        var didChangeAccounts = false

        if spendAccounts.isEmpty {
            let primaryAccount = SpendAccount(
                name: AppStrings.text(.currentAccount),
                iconName: "wallet.pass.fill",
                colorName: SpendAccountColor.blue.rawValue,
                initialBalance: accountSummary.availableBalance,
                isPrimary: true
            )
            modelContext.insert(primaryAccount)
            transactions.forEach { $0.accountID = primaryAccount.id }
            paymentHistory.forEach { $0.accountID = primaryAccount.id }
            try? modelContext.save()
            return
        }

        let primaryAccounts = spendAccounts.filter(\.isPrimary)
        if primaryAccounts.isEmpty, let firstAccount = spendAccounts.first {
            firstAccount.isPrimary = true
            didChangeAccounts = true
        } else if let firstPrimary = primaryAccounts.first {
            spendAccounts
                .filter { $0.id != firstPrimary.id && $0.isPrimary }
                .forEach {
                    $0.isPrimary = false
                    didChangeAccounts = true
                }
        }

        guard let primaryAccount = spendAccounts.first(where: \.isPrimary) ?? spendAccounts.first else { return }
        let accountIDs = Set(spendAccounts.map(\.id))
        transactions
            .filter { $0.accountID.map { !accountIDs.contains($0) } ?? true }
            .forEach {
                $0.accountID = primaryAccount.id
                didChangeAccounts = true
            }
        paymentHistory
            .filter { $0.accountID.map { !accountIDs.contains($0) } ?? true }
            .forEach {
                $0.accountID = primaryAccount.id
                didChangeAccounts = true
            }

        if didChangeAccounts {
            try? modelContext.save()
        }
    }

    private func loadStoredCurrentAccountFilters() {
        guard !didLoadStoredFilters else { return }
        didLoadStoredFilters = true

        paymentFilter = CurrentAccountPaymentFilter(rawValue: storedPaymentFilter) ?? .all
        incomeFilter = CurrentAccountIncomeFilter(rawValue: storedIncomeFilter) ?? .all
        filteredCategories = Set(storedFilteredCategories
            .split(separator: ",")
            .compactMap { ExpenseCategory(rawValue: String($0)) })
        filteredExpenseType = storedFilteredExpenseType
        freeTextFilter = storedFreeTextFilter
        sortOrder = CurrentAccountSortOrder(rawValue: storedSortOrder) ?? .currentPaymentStatusOrder
    }

    private func persistCurrentAccountFilters() {
        storedPaymentFilter = paymentFilter.rawValue
        storedIncomeFilter = incomeFilter.rawValue
        storedFilteredCategories = filteredCategories
            .map(\.rawValue)
            .sorted()
            .joined(separator: ",")
        storedFilteredExpenseType = filteredExpenseType
        storedFreeTextFilter = freeTextFilter
        storedSortOrder = sortOrder.rawValue
    }

    private func refreshExpensePaymentNotifications() async {
        await waitUntilOverdueNoticeIsDismissed()
        try? await Task.sleep(for: .milliseconds(2_000))
        guard !Task.isCancelled else { return }

        let center = UNUserNotificationCenter.current()
        let pendingRequests = await center.pendingNotificationRequests()
        let existingReminderIDs = pendingRequests
            .map(\.identifier)
            .filter { $0.hasPrefix("spendwise-expense-due-") }
        center.removePendingNotificationRequests(withIdentifiers: existingReminderIDs)

        guard notificationsEnabled else { return }

        let reminders = upcomingV2ExpensePaymentReminders(now: Date())
        guard !reminders.isEmpty else { return }

        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            break
        case .notDetermined:
            do {
                let isAllowed = try await center.requestAuthorization(options: [.alert, .sound])
                guard isAllowed else { return }
            } catch {
                return
            }
        case .denied:
            return
        @unknown default:
            return
        }

        for reminder in reminders.prefix(60) {
            let content = UNMutableNotificationContent()
            content.title = reminder.title
            content.body = reminder.body
            content.sound = .default

            let components = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: reminder.fireDate)
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            let request = UNNotificationRequest(identifier: reminder.identifier, content: content, trigger: trigger)
            try? await center.add(request)
        }
    }

    private func upcomingV2ExpensePaymentReminders(now: Date) -> [ExpensePaymentReminder] {
        let calendar = Calendar.current
        guard let horizon = calendar.date(byAdding: .month, value: 4, to: now) else { return [] }
        let descriptor = FetchDescriptor<MonthlyTransactionV2>(
            predicate: #Predicate {
                $0.kind == "expense"
                    && $0.scheduledDate >= now
                    && $0.scheduledDate < horizon
                    && !$0.isExcluded
                    && !$0.isCancelled
            },
            sortBy: [SortDescriptor(\MonthlyTransactionV2.scheduledDate)]
        )
        let transactions = (try? modelContext.fetch(descriptor)) ?? []

        return transactions.compactMap { transaction in
            let remainingMinorUnits = transaction.scheduledAmountMinorUnits - transaction.paidOrReceivedAmountMinorUnits
            guard remainingMinorUnits > 0,
                  let dueDate = calendar.date(bySettingHour: 9, minute: 0, second: 0, of: transaction.scheduledDate),
                  let fireDate = calendar.date(byAdding: .day, value: -1, to: dueDate),
                  fireDate > now else {
                return nil
            }

            let title = transaction.descriptionText.trimmingCharacters(in: .whitespacesAndNewlines)
            return ExpensePaymentReminder(
                identifier: "spendwise-v2-expense-due-\(transaction.occurrenceIdentity)",
                title: AppStrings.text(.expenseDueTomorrowTitle),
                body: title,
                fireDate: fireDate
            )
        }
    }

    private func months(from startMonth: Date, through endMonth: Date) -> [Date] {
        MoneyCalculationService.months(from: startMonth, through: endMonth)
    }

    private func isPaid(_ transaction: MoneyTransaction, in month: Date) -> Bool {
        calculator.isPaid(transaction, in: month)
    }

    private func isPaid(_ transaction: MoneyTransaction, in month: Date, occurrenceDay: Int?) -> Bool {
        paidAmount(for: transaction, in: month, occurrenceDay: occurrenceDay) >= transaction.scheduledAmount(in: month, occurrenceDay: occurrenceDay)
    }

    private func paidAmount(for transaction: MoneyTransaction, in month: Date) -> Double {
        calculator.paidAmount(for: transaction, in: month)
    }

    private func paidAmount(for transaction: MoneyTransaction, in month: Date, occurrenceDay: Int?) -> Double {
        calculator.paidAmount(for: transaction, in: month, occurrenceDay: occurrenceDay)
    }

    private func paymentHistoryEntries(for transaction: MoneyTransaction, in month: Date, occurrenceDay: Int? = nil) -> [PaymentHistoryEntry] {
        paymentHistory
            .filter { paymentHistoryEntry($0, matches: transaction, in: month, occurrenceDay: occurrenceDay) }
            .sorted { $0.paidAt > $1.paidAt }
    }

    private func hasPaymentHistory(for transaction: MoneyTransaction, in month: Date, occurrenceDay: Int? = nil) -> Bool {
        paymentHistory.contains {
            paymentHistoryEntry($0, matches: transaction, in: month, occurrenceDay: occurrenceDay)
        }
    }

    @discardableResult
    private func recordCurrentAccountPaymentInV2IfAvailable(
        transaction: MoneyTransaction,
        amount: Double,
        accountID selectedAccountID: UUID?,
        paidAt: Date
    ) -> Bool {
        guard
            let viewModel = currentAccountV2ViewModel,
            let presentation = viewModel.presentation,
            presentation.rows.contains(where: { $0.id == transaction.id }),
            let accountID = selectedAccountID ?? transaction.accountID ?? presentation.accounts.first?.id
        else {
            return false
        }

        let scale = max(presentation.minorUnitScale, 0)
        let multiplier = (0..<scale).reduce(Int64(1)) { value, _ in value * 10 }
        let amountMinorUnits = Int64((amount * Double(multiplier)).rounded())
        guard amountMinorUnits > 0 else { return false }

        let operationID = "current-account-payment::\(transaction.id.uuidString)::\(paidAt.timeIntervalSince1970)::\(amountMinorUnits)"
        let effectID = "payment::\(operationID)"
        return viewModel.recordPayment(
            transactionID: transaction.id,
            accountID: accountID,
            amountMinorUnits: amountMinorUnits,
            operationID: operationID,
            effectID: effectID,
            occurredAt: paidAt
        )
    }

    private func addPaymentAmount(_ transaction: MoneyTransaction, in month: Date, occurrenceDay: Int? = nil, amount: Double, note: String? = nil, accountID selectedAccountID: UUID? = nil, paidAt: Date = Date()) {
        let paymentAmount = max(amount, 0)
        guard paymentAmount > 0 else { return }

        guard recordCurrentAccountPaymentInV2IfAvailable(
            transaction: transaction,
            amount: paymentAmount,
            accountID: selectedAccountID,
            paidAt: paidAt
        )
        else { return }

        SaveResultNoticeCenter.shared.show(.saved(
            AppStrings.currentLanguage == .portuguese
                ? "Pagamento de \(paymentAmount.currencyText) registado."
                : "Payment of \(paymentAmount.currencyText) recorded."
        ))
    }

    private func deletePaymentHistoryEntry(_ entry: PaymentHistoryEntry, for transaction: MoneyTransaction, in month: Date, occurrenceDay: Int? = nil) {
        guard entry.transactionID == transaction.id else { return }

        guard currentAccountV2ViewModel?.presentation?.rows.contains(where: { $0.id == transaction.id }) == true else {
            return
        }
        _ = currentAccountV2ViewModel?.reverseLatestPayment(
            transactionID: transaction.id,
            periodKey: v2PeriodKey(for: month)
        )
    }

    private func normalizedPaymentOccurrenceDay(for transaction: MoneyTransaction, occurrenceDay: Int?) -> Int? {
        transaction.recurrence == .weekly ? occurrenceDay : nil
    }

    private func paymentRecords(for transaction: MoneyTransaction, in month: Date, occurrenceDay: Int?) -> [ExpensePayment] {
        payments.filter { payment in
            payment.transactionID == transaction.id
                && Calendar.current.isDate(payment.monthStart, equalTo: month.monthStart, toGranularity: .month)
                && (transaction.recurrence != .weekly || payment.occurrenceDay == occurrenceDay)
        }
    }

    private func paymentHistoryEntry(_ entry: PaymentHistoryEntry, matches transaction: MoneyTransaction, in month: Date, occurrenceDay: Int?) -> Bool {
        entry.transactionID == transaction.id
            && Calendar.current.isDate(entry.monthStart, equalTo: month.monthStart, toGranularity: .month)
            && (transaction.recurrence != .weekly || entry.occurrenceDay == occurrenceDay)
    }

    private func syncLinkedCreditPayment(for transaction: MoneyTransaction, in month: Date, occurrenceDay: Int?, paidAmount: Double) {
        guard let linkedCreditID = transaction.linkedCreditID else { return }
        let monthStart = month.monthStart
        let movement = linkedCreditMovement(for: transaction, creditID: linkedCreditID, month: monthStart, occurrenceDay: occurrenceDay)

        if paidAmount <= 0 {
            if let movement {
                modelContext.delete(movement)
            }
            if !transaction.isRecurring {
                transaction.linkedCreditMovementID = nil
            }
            return
        }

        let movementDate = linkedMovementDate(for: transaction, in: monthStart, occurrenceDay: occurrenceDay)
        let note = linkedMovementNote(for: transaction)

        if let movement {
            movement.creditID = linkedCreditID
            movement.date = movementDate
            movement.type = CreditMovementKind.payment.rawValue
            movement.amount = paidAmount
            movement.note = note
            movement.linkedTransactionID = transaction.id
            movement.linkedTransactionMonthStart = monthStart
            movement.linkedTransactionOccurrenceDay = occurrenceDay
        } else {
            let movement = CreditMovement(
                creditID: linkedCreditID,
                date: movementDate,
                type: CreditMovementKind.payment.rawValue,
                amount: paidAmount,
                note: note,
                linkedTransactionID: transaction.id,
                linkedTransactionMonthStart: monthStart,
                linkedTransactionOccurrenceDay: occurrenceDay
            )
            modelContext.insert(movement)
            if !transaction.isRecurring {
                transaction.linkedCreditMovementID = movement.id
            }
        }
    }

    private func linkedCreditMovement(for transaction: MoneyTransaction, creditID: UUID, month: Date, occurrenceDay: Int?) -> CreditMovement? {
        if let movement = creditMovements.first(where: {
            $0.linkedTransactionID == transaction.id
                && Calendar.current.isDate($0.linkedTransactionMonthStart ?? .distantPast, equalTo: month.monthStart, toGranularity: .month)
                && $0.linkedTransactionOccurrenceDay == occurrenceDay
        }) {
            return movement
        }

        if !transaction.isRecurring,
           let linkedCreditMovementID = transaction.linkedCreditMovementID,
           let movement = creditMovements.first(where: { $0.id == linkedCreditMovementID }) {
            return movement
        }

        if let linkedCreditMovementID = transaction.linkedCreditMovementID,
           let movement = creditMovements.first(where: { $0.id == linkedCreditMovementID }),
           Calendar.current.isDate(movement.date, equalTo: linkedMovementDate(for: transaction, in: month, occurrenceDay: occurrenceDay), toGranularity: .day) {
            return movement
        }

        let movementDate = linkedMovementDate(for: transaction, in: month, occurrenceDay: occurrenceDay)
        let note = linkedMovementNote(for: transaction)
        return creditMovements.first {
            $0.creditID == creditID
                && $0.kind == .payment
                && Calendar.current.isDate($0.date, equalTo: movementDate, toGranularity: .day)
                && $0.note == note
        }
    }

    private func syncLinkedSavingDeposit(for transaction: MoneyTransaction, in month: Date, occurrenceDay: Int?, paidAmount: Double) {
        guard let linkedSavingID = transaction.linkedSavingID else { return }
        let monthStart = month.monthStart
        let movement = linkedSavingMovement(for: transaction, savingID: linkedSavingID, month: monthStart, occurrenceDay: occurrenceDay)

        if paidAmount <= 0 {
            if let movement {
                modelContext.delete(movement)
            }
            if !transaction.isRecurring {
                transaction.linkedSavingMovementID = nil
            }
            return
        }

        let movementDate = linkedMovementDate(for: transaction, in: monthStart, occurrenceDay: occurrenceDay)
        let note = linkedMovementNote(for: transaction)

        if let movement {
            movement.savingID = linkedSavingID
            movement.date = movementDate
            movement.type = SavingMovementKind.deposit.rawValue
            movement.amount = paidAmount
            movement.note = note
            movement.linkedTransactionID = transaction.id
            movement.linkedTransactionMonthStart = monthStart
            movement.linkedTransactionOccurrenceDay = occurrenceDay
        } else {
            let movement = SavingMovement(
                savingID: linkedSavingID,
                date: movementDate,
                type: SavingMovementKind.deposit.rawValue,
                amount: paidAmount,
                note: note,
                linkedTransactionID: transaction.id,
                linkedTransactionMonthStart: monthStart,
                linkedTransactionOccurrenceDay: occurrenceDay
            )
            modelContext.insert(movement)
            if !transaction.isRecurring {
                transaction.linkedSavingMovementID = movement.id
            }
        }
    }

    private func linkedSavingMovement(for transaction: MoneyTransaction, savingID: UUID, month: Date, occurrenceDay: Int?) -> SavingMovement? {
        if let movement = savingMovements.first(where: {
            $0.linkedTransactionID == transaction.id
                && Calendar.current.isDate($0.linkedTransactionMonthStart ?? .distantPast, equalTo: month.monthStart, toGranularity: .month)
                && $0.linkedTransactionOccurrenceDay == occurrenceDay
        }) {
            return movement
        }

        if !transaction.isRecurring,
           let linkedSavingMovementID = transaction.linkedSavingMovementID,
           let movement = savingMovements.first(where: { $0.id == linkedSavingMovementID }) {
            return movement
        }

        if let linkedSavingMovementID = transaction.linkedSavingMovementID,
           let movement = savingMovements.first(where: { $0.id == linkedSavingMovementID }),
           Calendar.current.isDate(movement.date, equalTo: linkedMovementDate(for: transaction, in: month, occurrenceDay: occurrenceDay), toGranularity: .day) {
            return movement
        }

        let movementDate = linkedMovementDate(for: transaction, in: month, occurrenceDay: occurrenceDay)
        let note = linkedMovementNote(for: transaction)
        return savingMovements.first {
            $0.savingID == savingID
                && $0.kind == .deposit
                && Calendar.current.isDate($0.date, equalTo: movementDate, toGranularity: .day)
                && $0.note == note
        }
    }

    private func linkedMovementDate(for transaction: MoneyTransaction, in month: Date, occurrenceDay: Int?) -> Date {
        month.monthStart.date(day: occurrenceDay ?? transaction.effectiveDay(in: month))
    }

    private func linkedMovementNote(for transaction: MoneyTransaction) -> String {
        let trimmedTitle = transaction.title.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmedTitle.isEmpty ? transaction.displayName : trimmedTitle
    }

    private func closeBudgetWithConsumedValue(
        _ transaction: MoneyTransaction,
        in month: Date,
        occurrenceDay: Int?,
        consumedValue: Double,
        additionalPaymentAmount: Double = 0,
        note: String? = nil,
        accountID: UUID? = nil
    ) {
        guard transaction.kind == TransactionKind.expense.rawValue else { return }
        let consumedAmount = max(consumedValue, 0)
        guard consumedAmount > 0 else { return }

        let monthStart = month.monthStart
        let normalizedOccurrenceDay = normalizedPaymentOccurrenceDay(for: transaction, occurrenceDay: occurrenceDay)
        let previousBudget = transaction.scheduledAmount(in: monthStart, occurrenceDay: normalizedOccurrenceDay)
        guard consumedAmount < previousBudget else { return }

        if transaction.isRecurring {
            closeRecurringBudgetWithConsumedValue(
                transaction,
                in: monthStart,
                occurrenceDay: normalizedOccurrenceDay,
                consumedAmount: consumedAmount,
                previousBudget: previousBudget,
                additionalPaymentAmount: additionalPaymentAmount,
                note: note,
                accountID: accountID
            )
        } else {
            if additionalPaymentAmount > 0 {
                addPaymentAmount(
                    transaction,
                    in: monthStart,
                    occurrenceDay: normalizedOccurrenceDay,
                    amount: additionalPaymentAmount,
                    note: note,
                    accountID: accountID
                )
            }
            transaction.amount = consumedAmount
            syncLinkedCreditPayment(for: transaction, in: monthStart, occurrenceDay: nil, paidAmount: consumedAmount)
            syncLinkedSavingDeposit(for: transaction, in: monthStart, occurrenceDay: nil, paidAmount: consumedAmount)
            insertBudgetClosedAuditLog(for: transaction, month: monthStart, previousBudget: previousBudget, consumedAmount: consumedAmount)
        }
        SaveResultNoticeCenter.shared.show(.saved(
            AppStrings.currentLanguage == .portuguese
                ? "Planeamento concluído com o valor utilizado."
                : "Planning completed with the used amount."
        ))
    }

    private func closeRecurringBudgetWithConsumedValue(
        _ transaction: MoneyTransaction,
        in month: Date,
        occurrenceDay: Int?,
        consumedAmount: Double,
        previousBudget: Double,
        additionalPaymentAmount: Double = 0,
        note: String? = nil,
        accountID: UUID? = nil
    ) {
        let closedTransaction = MoneyTransaction(
            title: transaction.title,
            day: occurrenceDay ?? transaction.effectiveDay(in: month),
            monthStart: month.monthStart,
            amount: consumedAmount,
            kind: TransactionKind.expense.rawValue,
            repeatsEveryMonth: false,
            expenseCategory: transaction.expenseCategory,
            expenseName: transaction.expenseName,
            linkedCreditID: transaction.linkedCreditID,
            linkedSavingID: transaction.linkedSavingID,
            accountID: transaction.accountID
        )
        modelContext.insert(closedTransaction)

        let paidBeforeAdditionalPayment = max(consumedAmount - additionalPaymentAmount, 0)
        let matchingPayments = paymentRecords(for: transaction, in: month, occurrenceDay: occurrenceDay)
        matchingPayments.forEach { payment in
            payment.transactionID = closedTransaction.id
            payment.monthStart = month.monthStart
            payment.amountPaid = paidBeforeAdditionalPayment
            payment.occurrenceDay = nil
        }
        matchingPayments.dropFirst().forEach(modelContext.delete)

        let matchingHistoryEntries = paymentHistory.filter {
            paymentHistoryEntry($0, matches: transaction, in: month, occurrenceDay: occurrenceDay)
        }
        let matchingHistoryIDs = Set(matchingHistoryEntries.map(\.id))
        matchingHistoryEntries.forEach { entry in
            entry.transactionID = closedTransaction.id
            entry.monthStart = month.monthStart
            entry.occurrenceDay = nil
        }
        accountMovements
            .filter { movement in
                guard let paymentHistoryID = movement.paymentHistoryID else { return false }
                return matchingHistoryIDs.contains(paymentHistoryID)
            }
            .forEach { $0.transactionID = closedTransaction.id }

        if let linkedCreditID = transaction.linkedCreditID,
           let movement = linkedCreditMovement(for: transaction, creditID: linkedCreditID, month: month, occurrenceDay: occurrenceDay) {
            movement.linkedTransactionID = closedTransaction.id
            movement.linkedTransactionMonthStart = month.monthStart
            movement.linkedTransactionOccurrenceDay = nil
            movement.amount = consumedAmount
            closedTransaction.linkedCreditMovementID = movement.id
        }
        if let linkedSavingID = transaction.linkedSavingID,
           let movement = linkedSavingMovement(for: transaction, savingID: linkedSavingID, month: month, occurrenceDay: occurrenceDay) {
            movement.linkedTransactionID = closedTransaction.id
            movement.linkedTransactionMonthStart = month.monthStart
            movement.linkedTransactionOccurrenceDay = nil
            movement.amount = consumedAmount
            closedTransaction.linkedSavingMovementID = movement.id
        }

        if additionalPaymentAmount > 0 {
            addPaymentAmount(
                closedTransaction,
                in: month,
                amount: additionalPaymentAmount,
                note: note,
                accountID: accountID
            )
        }

        addExclusion(for: transaction, in: month, occurrenceDay: occurrenceDay)
        insertBudgetClosedAuditLog(for: closedTransaction, month: month, previousBudget: previousBudget, consumedAmount: consumedAmount)
    }

    private func insertBudgetClosedAuditLog(for transaction: MoneyTransaction, month: Date, previousBudget: Double, consumedAmount: Double) {
        let isPortuguese = AppStrings.currentLanguage == .portuguese
        let details = isPortuguese
            ? "Orçamento fechado com o valor consumido: \(previousBudget.currencyText) -> \(consumedAmount.currencyText)"
            : "Budget closed with consumed value: \(previousBudget.currencyText) -> \(consumedAmount.currencyText)"
        insertAuditLog(
            action: .expenseUpdated,
            title: transaction.displayName,
            details: details,
            accountID: transaction.accountID,
            transactionID: transaction.id,
            date: Date()
        )
    }

    private func deleteTransaction(_ transaction: MoneyTransaction, in month: Date, occurrenceDay: Int? = nil) {
        guard currentAccountV2ViewModel?.presentation?.rows.contains(where: { $0.id == transaction.id }) == true else {
            return
        }
        _ = currentAccountV2ViewModel?.deleteTransaction(
            transactionID: transaction.id,
            periodKey: v2PeriodKey(for: month)
        )
    }

    private func addExclusion(for transaction: MoneyTransaction, in month: Date, occurrenceDay: Int? = nil) {
        guard currentAccountV2ViewModel?.presentation?.rows.contains(where: { $0.id == transaction.id }) == true else {
            return
        }
        _ = currentAccountV2ViewModel?.excludeRecurringTransaction(
            transactionID: transaction.id,
            periodKey: v2PeriodKey(for: month),
            reason: "Excluded from current account"
        )
    }
}

private struct SavingsHistorySheet: View {
    @Environment(\.dismiss) private var dismiss
    let month: Date
    let lines: [SavingsHistoryLine]
    let total: Double

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(month.monthTitle)
                            .font(.title2.bold())
                            .foregroundStyle(AppPalette.background)
                        Text(total.currencyText)
                            .font(.largeTitle.bold())
                            .foregroundStyle(AppPalette.savings)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
                    .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 20))

                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(lines) { line in
                            HStack(spacing: 12) {
                                Image(systemName: line.icon)
                                    .font(.caption.bold())
                                    .foregroundStyle(AppPalette.savings)
                                    .frame(width: 30, height: 30)
                                    .background(AppPalette.savings.opacity(0.14), in: Circle())

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(line.title)
                                        .font(.subheadline.bold())
                                        .foregroundStyle(AppPalette.background)
                                        .lineLimit(2)
                                    Text(line.subtitle)
                                        .font(.caption)
                                        .foregroundStyle(AppPalette.mutedText)
                                        .lineLimit(2)
                                }

                                Spacer(minLength: 8)

                                Text(line.amount.currencyText)
                                    .font(.subheadline.bold())
                                    .foregroundStyle(AppPalette.savings)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.75)
                            }
                            .padding(10)
                            .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 12))
                        }
                    }
                }
                .padding()
            }
            .background(AppPalette.appBackground.ignoresSafeArea())
            .navigationTitle(AppStrings.text(.savingsHistoryTitle))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(AppStrings.text(.ok)) { dismiss() }
                        .liquidGlassButtonStyle()
                }
            }
        }
    }
}

private struct CurrentAccountFilterView: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var paymentFilter: CurrentAccountPaymentFilter
    @Binding var incomeFilter: CurrentAccountIncomeFilter
    @Binding var filteredCategories: Set<ExpenseCategory>
    @Binding var filteredExpenseType: String
    @Binding var freeTextFilter: String
    @Binding var filtersAffectSummaryCards: Bool
    @Binding var sortOrder: CurrentAccountSortOrder

    let expenseTypeOptions: [ExpenseTypePoint]
    let onClear: () -> Void

    private var visibleExpenseTypeOptions: [ExpenseTypePoint] {
        expenseTypeOptions.filter { option in
            filteredCategories.isEmpty || filteredCategories.contains(option.category)
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section(AppStrings.text(.paymentStatus)) {
                    Picker(AppStrings.text(.paymentStatus), selection: $paymentFilter) {
                        ForEach(CurrentAccountPaymentFilter.allCases) { filter in
                            Text(filter.title).tag(filter)
                        }
                    }
                    .pickerStyle(.segmented)
                }
                .listRowBackground(AppPalette.surface)

                Section(AppStrings.text(.income)) {
                    Picker(AppStrings.text(.income), selection: $incomeFilter) {
                        ForEach(CurrentAccountIncomeFilter.allCases) { filter in
                            Text(filter.title).tag(filter)
                        }
                    }
                    .pickerStyle(.segmented)
                }
                .listRowBackground(AppPalette.surface)

                Section(AppStrings.text(.categories)) {
                    ForEach(ExpenseCategory.allCases) { category in
                        Toggle(category.title, isOn: Binding(
                            get: { filteredCategories.contains(category) },
                            set: { isOn in
                                if isOn {
                                    filteredCategories.insert(category)
                                } else {
                                    filteredCategories.remove(category)
                                }

                                let visibleTypes = visibleExpenseTypeOptions.map(\.title)
                                if !filteredExpenseType.isEmpty && !visibleTypes.contains(filteredExpenseType) {
                                    filteredExpenseType = ""
                                }
                            }
                        ))
                    }
                }
                .listRowBackground(AppPalette.surface)

                Section(AppStrings.text(.expenseTypeFilter)) {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            expenseTypeFilterButton(
                                title: AppStrings.text(.all),
                                systemImage: "square.grid.2x2.fill",
                                isSelected: filteredExpenseType.isEmpty
                            ) {
                                filteredExpenseType = ""
                            }

                            ForEach(visibleExpenseTypeOptions) { option in
                                expenseTypeFilterButton(
                                    title: option.title,
                                    systemImage: ExpenseTypeIcon.name(for: option.title),
                                    isSelected: filteredExpenseType == option.title
                                ) {
                                    filteredExpenseType = option.title
                                }
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
                .listRowBackground(AppPalette.surface)

                Section(AppStrings.text(.freeTextFilter)) {
                    TextField(AppStrings.text(.searchPlaceholder), text: $freeTextFilter)
                        .textInputAutocapitalization(.never)
                }
                .listRowBackground(AppPalette.surface)

                Section {
                    Button {
                        filtersAffectSummaryCards.toggle()
                    } label: {
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: filtersAffectSummaryCards ? "checkmark.square.fill" : "square")
                                .font(.title3.weight(.semibold))
                                .foregroundStyle(filtersAffectSummaryCards ? AppPalette.primary : AppPalette.mutedText)
                                .frame(width: 26, height: 26)

                            VStack(alignment: .leading, spacing: 4) {
                                Text(AppStrings.text(.applyFiltersToSummaryCards))
                                    .font(.body.weight(.semibold))
                                    .foregroundStyle(AppPalette.background)

                                Text(AppStrings.text(.applyFiltersToSummaryCardsDescription))
                                    .font(.footnote)
                                    .foregroundStyle(AppPalette.mutedText)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                    .buttonStyle(.plain)
                    .accessibilityValue(filtersAffectSummaryCards ? AppStrings.text(.yes) : AppStrings.text(.no))
                }
                .listRowBackground(AppPalette.surface)

                Section {
                    ForEach(CurrentAccountSortOrder.allCases) { order in
                        Button {
                            sortOrder = order
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: order.systemImage)
                                    .font(.body.weight(.semibold))
                                    .foregroundStyle(sortOrder == order ? AppPalette.primary : AppPalette.mutedText)
                                    .frame(width: 24)

                                Text(order.title)
                                    .foregroundStyle(AppPalette.background)

                                Spacer(minLength: 8)

                                if sortOrder == order {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(AppPalette.primary)
                                }
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }

                    if sortOrder != .currentPaymentStatusOrder {
                        Button {
                            sortOrder = .currentPaymentStatusOrder
                        } label: {
                            Label(
                                AppStrings.currentLanguage == .portuguese ? "Repor predefinição" : "Restore default",
                                systemImage: "arrow.counterclockwise"
                            )
                            .foregroundStyle(AppPalette.primary)
                        }
                        .buttonStyle(.plain)
                    }
                } header: {
                    Text(AppStrings.currentLanguage == .portuguese ? "Ordenação da lista" : "List ordering")
                        .font(.headline)
                        .foregroundStyle(AppPalette.background)
                        .textCase(nil)
                        .padding(.top, 16)
                } footer: {
                    Text(AppStrings.currentLanguage == .portuguese
                         ? "A ordenação só altera a apresentação da lista e não modifica os filtros nem os cálculos."
                         : "Ordering only changes how the list is displayed. It does not change filters or calculations.")
                }
                .listRowBackground(AppPalette.surface)
            }
            .scrollContentBackground(.hidden)
            .background(AppPalette.appBackground)
            .foregroundStyle(AppPalette.background)
            .tint(AppPalette.background)
            .navigationTitle(AppStrings.text(.filters))
            .toolbarBackground(AppPalette.appBackground, for: .navigationBar)
            .toolbarColorScheme(.light, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(AppStrings.text(.clearFilters), action: onClear)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(AppStrings.text(.ok)) { dismiss() }
                }
            }
        }
    }

    private func expenseTypeFilterButton(title: String, systemImage: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 5) {
                Image(systemName: systemImage)
                    .font(.system(size: 30, weight: .semibold))
                    .foregroundStyle(isSelected ? AppPalette.primary : AppPalette.mutedText)
                    .frame(width: 44, height: 44)

                Text(title)
                    .font(.caption2.weight(isSelected ? .bold : .semibold))
                    .foregroundStyle(isSelected ? AppPalette.background : AppPalette.mutedText)
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
                    .frame(width: 82)
                    .frame(minHeight: 28)
            }
            .frame(width: 92)
            .frame(minHeight: 78)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

}

private struct MonthRemainingBreakdownSheet: View {
    @Environment(\.dismiss) private var dismiss

    let month: Date
    let calculation: MonthRemainingCalculation

    var body: some View {
        NavigationStack {
            List {
                Section {
                    calculationRow(
                        title: AppStrings.text(.calculationBase),
                        symbol: nil,
                        value: calculation.base,
                        color: AppPalette.background
                    )
                    calculationRow(
                        title: AppStrings.text(.calculationExpectedIncome),
                        symbol: "+",
                        value: calculation.income,
                        color: AppPalette.positive
                    )
                    calculationRow(
                        title: AppStrings.text(.calculationUnpaidExpenses),
                        symbol: "−",
                        value: calculation.unpaidExpenses,
                        color: AppPalette.primary
                    )
                } header: {
                    Text(month.monthTitle)
                } footer: {
                    Text(AppStrings.text(.monthRemainingCalculationExplanation))
                        .font(.caption)
                        .foregroundStyle(AppPalette.mutedText)
                }

                Section {
                    calculationRow(
                        title: AppStrings.text(.calculationResult),
                        symbol: "=",
                        value: calculation.result,
                        color: calculation.result < 0 ? AppPalette.primary : AppPalette.positive,
                        isResult: true
                    )
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(AppPalette.appBackground)
            .navigationTitle(AppStrings.text(.monthRemainingCalculationTitle))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(AppStrings.text(.ok)) { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func calculationRow(
        title: String,
        symbol: String?,
        value: Double,
        color: Color,
        isResult: Bool = false
    ) -> some View {
        HStack(spacing: 10) {
            Text(symbol ?? "")
                .font(.headline.bold())
                .foregroundStyle(color)
                .frame(width: 18)

            Text(title)
                .font(isResult ? .headline : .subheadline)
                .foregroundStyle(AppPalette.background)

            Spacer(minLength: 8)

            Text(value.currencyText)
                .font(isResult ? .headline.bold() : .subheadline.bold())
                .foregroundStyle(color)
                .monospacedDigit()
        }
        .padding(.vertical, 4)
        .listRowBackground(AppPalette.surface)
    }
}

private struct UnpaidExpenseLine: Identifiable {
    let id = UUID()
    let title: String
    let subtitle: String
    let day: Int
    let scheduledAmount: Double
    let paidAmount: Double
    let remainingAmount: Double
    let isWeekly: Bool
}

private struct UnpaidExpensesBreakdownSheet: View {
    @Environment(\.dismiss) private var dismiss

    let month: Date
    let lines: [UnpaidExpenseLine]
    let total: Double

    var body: some View {
        NavigationStack {
            Group {
                if lines.isEmpty {
                    ContentUnavailableView(
                        "Sem despesas por pagar",
                        systemImage: "checkmark.circle",
                        description: Text(AppStrings.text(.noBreakdownRecords))
                    )
                    .foregroundStyle(AppPalette.background)
                } else {
                    List {
                        Section {
                            ForEach(lines) { line in
                                unpaidExpenseRow(line)
                            }
                        } footer: {
                            Text(String(format: AppStrings.text(.detailedTotal), total.currencyText))
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(AppPalette.background)
                        }
                    }
                    .listStyle(.insetGrouped)
                    .scrollContentBackground(.hidden)
                    .background(AppPalette.appBackground)
                }
            }
            .background(AppPalette.appBackground)
            .navigationTitle(AppStrings.text(.payable))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(AppStrings.text(.ok)) { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func unpaidExpenseRow(_ line: UnpaidExpenseLine) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(line.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppPalette.background)
                        .lineLimit(2)

                    Text(line.subtitle)
                        .font(.caption)
                        .foregroundStyle(AppPalette.mutedText)
                }

                Spacer(minLength: 8)

                Text(line.remainingAmount.currencyText)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(AppPalette.primary)
                    .monospacedDigit()
            }

            HStack(spacing: 8) {
                unpaidAmountChip(title: AppStrings.text(.expected), value: line.scheduledAmount)
                unpaidAmountChip(title: AppStrings.text(.paid), value: line.paidAmount)
                if line.isWeekly {
                    Text(AppStrings.text(.weeklyRecurrence))
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(AppPalette.background)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(AppPalette.separator.opacity(0.65), in: Capsule())
                }
            }
        }
        .padding(.vertical, 4)
        .listRowBackground(AppPalette.surface)
    }

    private func unpaidAmountChip(title: String, value: Double) -> some View {
        Text("\(title): \(value.currencyText)")
            .font(.caption2.weight(.semibold))
            .foregroundStyle(AppPalette.mutedText)
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(AppPalette.separator.opacity(0.65), in: Capsule())
    }
}

private extension Array where Element == String {
    func uniquedSorted() -> [String] {
        Array(Set(self)).sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
    }
}

#Preview {
    ContentView()
        .modelContainer(for: [
            MonthlyPeriodV2.self,
            RecurringTransactionV2.self,
            MonthlyTransactionV2.self,
            MonthlySummaryV2.self,
            SpendAccountV2.self,
            AccountMovementV2.self,
            CreditAccountV2.self,
            SavingAccountV2.self,
            PlanningV2.self,
            PlanningItemV2.self,
            PlanningMovementV2.self,
            CreditMovementV2.self,
            SavingMovementV2.self,
            RecurrenceGenerationMarkerV2.self,
            PaymentHistoryEntryV2.self,
            RecurrenceExclusionV2.self,
            AuditLogEntryV2.self
        ], inMemory: true)
}
