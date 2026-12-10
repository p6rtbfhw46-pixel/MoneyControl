import Foundation
import SwiftData
import SwiftUI

struct SpendAccountBalanceMetric: Identifiable, Equatable {
    let id: UUID
    let name: String
    let balance: Double
}

struct CurrentAccountSummaryMetrics: Equatable {
    let inAccount: Double
    let accountBalances: [SpendAccountBalanceMetric]
    let monthUnpaidExpenses: Double
    let isMonthUnpaidLoading: Bool
    let monthRemainingCalculation: MonthRemainingCalculation?
    let monthRemainingFootnote: String
    let balanceHelpText: String
    let balanceFootnote: String
    let balanceHelpTitle: String?

    var monthRemaining: Double? { monthRemainingCalculation?.result }
}

struct MonthRemainingCalculation: Equatable, Sendable {
    let base: Double
    let income: Double
    let unpaidExpenses: Double

    var result: Double { base + income - unpaidExpenses }
}

struct MonthRemainingBreakdownRequest: Identifiable {
    let id = UUID()
    let month: Date
    let calculation: MonthRemainingCalculation
}

struct AccountBalanceSummaryTile: View {
    let accounts: [SpendAccountBalanceMetric]
    let footnote: String
    let onTap: () -> Void

    @State private var selectedAccountID: UUID?

    private var selectedIndex: Int {
        guard let selectedAccountID,
              let index = accounts.firstIndex(where: { $0.id == selectedAccountID })
        else {
            return 0
        }
        return index
    }

    var body: some View {
        let account = accounts[selectedIndex]

        SummaryTile(
            title: "\(AppStrings.text(.balanceThisMonth)) - \(account.name)",
            value: account.balance,
            helpText: AppStrings.text(.balanceThisMonthHelp),
            iconImageName: "SaldoDisponivelIcon",
            footnote: footnote,
            isCompact: true,
            onTap: onTap
        )
        .simultaneousGesture(
            DragGesture(minimumDistance: 20)
                .onEnded { value in
                    rotateAccount(for: value.translation)
                }
        )
        .onChange(of: accounts.map(\.id)) { _, accountIDs in
            if let selectedAccountID, !accountIDs.contains(selectedAccountID) {
                self.selectedAccountID = accountIDs.first
            }
        }
    }

    private func rotateAccount(for translation: CGSize) {
        guard accounts.count > 1,
              abs(translation.width) > 40,
              abs(translation.width) > abs(translation.height)
        else {
            return
        }

        let offset = translation.width < 0 ? 1 : -1
        let nextIndex = (selectedIndex + offset + accounts.count) % accounts.count

        withAnimation(.easeInOut(duration: 0.2)) {
            selectedAccountID = accounts[nextIndex].id
        }
    }
}



struct CurrentAccountMonthRemainingCard: View {
    let usesSidebarNavigation: Bool
    let calculation: MonthRemainingCalculation?
    let isLoading: Bool
    let onTap: (MonthRemainingCalculation) -> Void

    var body: some View {
        let value = calculation?.result ?? 0
        SummaryTile(
            title: value < 0
                ? AppStrings.text(.monthBudgetExceeded)
                : AppStrings.text(.monthRemaining),
            value: value,
            helpText: AppStrings.text(.monthRemainingHelp),
            iconImageName: "PodeGastarIcon",
            boldHelpNote: AppStrings.text(.monthRemainingHelpNote),
            isCompact: !usesSidebarNavigation,
            isLoading: isLoading,
            titleLineLimit: 1,
            fixedHeight: usesSidebarNavigation ? nil : 82,
            onTap: {
                if let calculation {
                    onTap(calculation)
                }
            }
        )
    }
}

struct CurrentAccountLiveSummaryBar: View {
    let month: Date
    let usesSidebarNavigation: Bool
    let showsBalanceCard: Bool
    let showsPlanningCards: Bool
    let onOpenAccounts: () -> Void
    let onOpenUnpaidExpenses: () -> Void
    let onOpenMonthRemaining: (MonthRemainingCalculation) -> Void

    @Environment(\.modelContext) private var context

    init(month: Date, usesSidebarNavigation: Bool, showsBalanceCard: Bool, showsPlanningCards: Bool,
         onOpenAccounts: @escaping () -> Void, onOpenUnpaidExpenses: @escaping () -> Void,
         onOpenMonthRemaining: @escaping (MonthRemainingCalculation) -> Void, legacy: Bool) {
        self.month = month
        self.usesSidebarNavigation = usesSidebarNavigation
        self.showsBalanceCard = showsBalanceCard
        self.showsPlanningCards = showsPlanningCards
        self.onOpenAccounts = onOpenAccounts
        self.onOpenUnpaidExpenses = onOpenUnpaidExpenses
        self.onOpenMonthRemaining = onOpenMonthRemaining
        let start = min(month.monthStart, Date().monthStart)
        let end = max(month.nextMonthStart, Date().nextMonthStart)
        let income = TransactionKind.income.rawValue
        let receipt = AccountMovementKind.income.rawValue
        if !legacy {
            _transactions = Query(filter: #Predicate<MoneyTransaction> {
                $0.kind == income || ($0.monthStart < end &&
                    ($0.monthStart >= start || $0.repeatsEveryMonth || $0.recurrenceType != nil))
            })
            _payments = Query(filter: #Predicate<ExpensePayment> {
                $0.monthStart >= start && $0.monthStart < end
            })
            _accountMovements = Query(filter: #Predicate<AccountMovement> { $0.type == receipt })
        }
    }

    private func liveBalance(_ account: SpendAccount) -> Double {
        let id = account.id
        return account.currentBalance(with: (try? context.fetch(FetchDescriptor<AccountMovement>(
            predicate: #Predicate { $0.accountID == id }
        ))) ?? accountMovements)
    }

    @Query private var transactions: [MoneyTransaction]
    @Query private var payments: [ExpensePayment]
    @Query private var exclusions: [RecurrenceExclusion]
    @Query private var spendAccounts: [SpendAccount]
    @Query private var accountMovements: [AccountMovement]

    @State private var accountBalances: [SpendAccountBalanceMetric] = []
    @State private var inAccount = 0.0
    @State private var balanceFootnote = ""
    @State private var monthUnpaidExpenses = 0.0
    @State private var isMonthUnpaidLoading = true
    @State private var monthRemainingCalculation: MonthRemainingCalculation?

    var body: some View {
        VStack(spacing: 8) {
            if showsBalanceCard {
                if accountBalances.count > 1 {
                    AccountBalanceSummaryTile(
                        accounts: accountBalances,
                        footnote: balanceFootnote,
                        onTap: onOpenAccounts
                    )
                } else {
                    SummaryTile(
                        title: AppStrings.text(.balanceThisMonth),
                        value: inAccount,
                        helpText: AppStrings.text(.balanceThisMonthHelp),
                        iconImageName: "SaldoDisponivelIcon",
                        footnote: balanceFootnote,
                        isCompact: !usesSidebarNavigation,
                        onTap: onOpenAccounts
                    )
                }
            }

            if showsPlanningCards {
                HStack(spacing: 8) {
                    SummaryTile(
                        title: AppStrings.text(.monthUnpaid),
                        value: monthUnpaidExpenses,
                        helpText: AppStrings.text(.monthUnpaidHelp),
                        iconImageName: "FaltaPagarIcon",
                        helpArrowEdge: .bottom,
                        isCompact: !usesSidebarNavigation,
                        isLoading: isMonthUnpaidLoading,
                        titleLineLimit: 1,
                        fixedHeight: usesSidebarNavigation ? nil : 82,
                        onTap: onOpenUnpaidExpenses
                    )

                    CurrentAccountMonthRemainingCard(
                        usesSidebarNavigation: usesSidebarNavigation,
                        calculation: monthRemainingCalculation,
                        isLoading: isMonthUnpaidLoading,
                        onTap: onOpenMonthRemaining
                    )
                }
            }
        }
        .padding(.horizontal, usesSidebarNavigation ? 16 : 12)
        .padding(.top, usesSidebarNavigation ? 4 : 0)
        .padding(.bottom, usesSidebarNavigation ? 12 : 4)
        .background(AppPalette.appBackground)
        .task(id: showsBalanceCard ? balanceRefreshSignature : 0) {
            guard showsBalanceCard else { return }
            try? await Task.sleep(for: .milliseconds(120))
            guard !Task.isCancelled else { return }
            refreshBalance()
        }
        .task(id: showsPlanningCards ? planningRefreshSignature : 0) {
            guard showsPlanningCards else { return }
            isMonthUnpaidLoading = true
            monthRemainingCalculation = nil
            try? await Task.sleep(for: .milliseconds(200))
            guard !Task.isCancelled else { return }
            let snapshot = makePlanningSnapshot()
            let result = await Task.detached(priority: .userInitiated) {
                CurrentAccountCardCalculator.calculate(snapshot)
            }.value
            guard !Task.isCancelled else { return }
            monthUnpaidExpenses = result.monthUnpaidExpenses
            monthRemainingCalculation = result.monthRemainingCalculation
            isMonthUnpaidLoading = false
        }
    }


    private var balanceRefreshSignature: Int {
        var hasher = Hasher()
        spendAccounts.forEach { account in
            hasher.combine(account.id)
            hasher.combine(account.name)
            hasher.combine(account.initialBalance)
            hasher.combine(account.persistedBalance)
            hasher.combine(account.isPrimary)
        }
        accountMovements.forEach { movement in
            hasher.combine(movement.id)
            hasher.combine(movement.accountID)
            hasher.combine(movement.amount)
            hasher.combine(movement.date)
            hasher.combine(movement.kind)
        }
        return hasher.finalize()
    }

    private var planningRefreshSignature: Int {
        var hasher = Hasher()
        let monthStart = month.monthStart
        hasher.combine(monthStart)

        transactions.forEach { transaction in
            hasher.combine(transaction.id)
            hasher.combine(transaction.amount)
            hasher.combine(transaction.day)
            hasher.combine(transaction.monthStart)
            hasher.combine(transaction.kind)
            hasher.combine(transaction.recurrenceType)
            hasher.combine(transaction.recurrenceMonth)
            hasher.combine(transaction.recurrenceEndMonthStart)
            hasher.combine(transaction.recurrenceDisabledFromMonthStart)
            hasher.combine(transaction.budgetAllocationType)
            hasher.combine(transaction.budgetMonthStart)
        }
        payments
            .forEach { payment in
                hasher.combine(payment.transactionID)
                hasher.combine(payment.amountPaid)
                hasher.combine(payment.occurrenceDay)
            }
        exclusions
            .forEach { exclusion in
                hasher.combine(exclusion.transactionID)
                hasher.combine(exclusion.occurrenceDay)
            }

        spendAccounts.forEach { account in
            hasher.combine(account.id)
            hasher.combine(account.initialBalance)
            hasher.combine(account.persistedBalance)
        }
        accountMovements.forEach { movement in
            hasher.combine(movement.id)
            hasher.combine(movement.accountID)
            hasher.combine(movement.amount)
            hasher.combine(movement.date)
            hasher.combine(movement.kind)
            hasher.combine(movement.transactionID)
        }
        return hasher.finalize()
    }

    private func refreshBalance() {
        let orderedAccounts = spendAccounts.sorted { first, second in
            if first.isPrimary != second.isPrimary {
                return first.isPrimary
            }
            return first.createdAt < second.createdAt
        }
        let balances = orderedAccounts.map { account in
            SpendAccountBalanceMetric(
                id: account.id,
                name: account.name,
                balance: liveBalance(account)
            )
        }
        let totalBalance = balances.reduce(0) { $0 + $1.balance }

        accountBalances = balances
        inAccount = balances.first?.balance ?? totalBalance
        balanceFootnote = balances.count > 1
            ? String(format: AppStrings.text(.totalAllAccountsSummary), totalBalance.currencyText)
            : ""
    }

    private func makePlanningSnapshot() -> CurrentAccountCardSnapshot {
        CurrentAccountCardSnapshot(
            selectedMonth: month.monthStart,
            now: Date(),
            transactions: transactions.map {
                CurrentAccountCardSnapshot.Transaction(
                    id: $0.id, day: $0.day, monthStart: $0.monthStart, amount: $0.amount,
                    kind: $0.kind, recurrence: $0.recurrence?.rawValue,
                    recurrenceMonth: $0.recurrenceMonth,
                    recurrenceEndMonthStart: $0.recurrenceEndMonthStart,
                    recurrenceDisabledFromMonthStart: $0.recurrenceDisabledFromMonthStart,
                    budgetAllocation: $0.budgetAllocation.rawValue,
                    budgetMonthStart: $0.budgetMonthStart
                )
            },
            payments: payments.map {
                CurrentAccountCardSnapshot.Payment(
                    transactionID: $0.transactionID, monthStart: $0.monthStart,
                    amountPaid: $0.amountPaid, occurrenceDay: $0.occurrenceDay
                )
            },
            exclusions: exclusions.map {
                CurrentAccountCardSnapshot.Exclusion(
                    transactionID: $0.transactionID, monthStart: $0.monthStart,
                    occurrenceDay: $0.occurrenceDay
                )
            },
            accounts: spendAccounts.map {
                CurrentAccountCardSnapshot.Account(id: $0.id, initialBalance: $0.initialBalance)
            },
            movements: accountMovements.map {
                CurrentAccountCardSnapshot.Movement(
                    accountID: $0.accountID, amount: $0.amount, date: $0.date,
                    kind: $0.kind.rawValue, transactionID: $0.transactionID
                )
            },
            reconciledTotal: spendAccounts.isEmpty ? nil : spendAccounts.reduce(0) { $0 + liveBalance($1) }
        )
    }
}

struct CurrentAccountSummaryBar: View, Equatable {
    let metrics: CurrentAccountSummaryMetrics?
    let summarySignature: Int
    let showsMonthRemainingCard: Bool
    let showsMonthUnpaidCard: Bool
    let usesSidebarNavigation: Bool
    let onOpenAccounts: () -> Void
    let onOpenUnpaidExpenses: () -> Void
    let onOpenMonthRemaining: () -> Void
    let onRefresh: (Int) async -> Void

    static func == (lhs: CurrentAccountSummaryBar, rhs: CurrentAccountSummaryBar) -> Bool {
        lhs.metrics == rhs.metrics
            && lhs.summarySignature == rhs.summarySignature
            && lhs.showsMonthRemainingCard == rhs.showsMonthRemainingCard
            && lhs.showsMonthUnpaidCard == rhs.showsMonthUnpaidCard
            && lhs.usesSidebarNavigation == rhs.usesSidebarNavigation
    }

    var body: some View {
        VStack(spacing: 8) {
            if let metrics, metrics.accountBalances.count > 1 {
                AccountBalanceSummaryTile(
                    accounts: metrics.accountBalances,
                    footnote: metrics.balanceFootnote,
                    onTap: onOpenAccounts
                )
            } else {
                SummaryTile(
                    title: AppStrings.text(.balanceThisMonth),
                    value: metrics?.inAccount ?? 0,
                    helpText: metrics?.balanceHelpText ?? AppStrings.text(.balanceThisMonthHelp),
                    iconImageName: "SaldoDisponivelIcon",
                    footnote: metrics?.balanceFootnote ?? "",
                    helpTitle: metrics?.balanceHelpTitle,
                    isCompact: !usesSidebarNavigation,
                    isLoading: metrics == nil,
                    onTap: onOpenAccounts
                )
            }

            if showsMonthUnpaidCard || showsMonthRemainingCard {
                HStack(spacing: 8) {
                    if showsMonthUnpaidCard {
                        SummaryTile(
                            title: AppStrings.text(.monthUnpaid),
                            value: metrics?.monthUnpaidExpenses ?? 0,
                            helpText: AppStrings.text(.monthUnpaidHelp),
                            iconImageName: "FaltaPagarIcon",
                            helpArrowEdge: .bottom,
                            isCompact: !usesSidebarNavigation,
                            isLoading: metrics == nil || metrics?.isMonthUnpaidLoading == true,
                            titleLineLimit: 1,
                            fixedHeight: usesSidebarNavigation ? nil : 82,
                            onTap: onOpenUnpaidExpenses
                        )
                    }

                    if showsMonthRemainingCard {
                        let remaining = metrics?.monthRemaining ?? 0
                        SummaryTile(
                            title: remaining < 0 ? AppStrings.text(.monthBudgetExceeded) : AppStrings.text(.monthRemaining),
                            value: remaining,
                            helpText: AppStrings.text(.monthRemainingHelp),
                            iconImageName: "PodeGastarIcon",
                            boldHelpNote: AppStrings.text(.monthRemainingHelpNote),
                            isCompact: !usesSidebarNavigation,
                            isLoading: metrics == nil,
                            titleLineLimit: 1,
                            fixedHeight: usesSidebarNavigation ? nil : 82,
                            onTap: onOpenMonthRemaining
                        )
                    }
                }
            }
        }
        .padding(.horizontal, usesSidebarNavigation ? 16 : 12)
        .padding(.top, usesSidebarNavigation ? 4 : 0)
        .padding(.bottom, usesSidebarNavigation ? 12 : 4)
        .background(AppPalette.appBackground)
        .task(id: summarySignature) {
            await onRefresh(summarySignature)
        }
    }
}
