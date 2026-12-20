import Foundation
import SwiftData
import SwiftUI

struct SpendAccountBalanceMetric: Identifiable, Equatable {
    let id: UUID
    let name: String
    let balance: Double
    var currencyCode: String? = nil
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
    var currencyCode: String? = nil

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
            currencyCode: accounts.contains(where: { $0.currencyCode != account.currencyCode }) ? account.currencyCode : nil,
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
    let calculation: MonthRemainingCalculation
    let onTap: (MonthRemainingCalculation) -> Void

    var body: some View {
        let value = calculation.result
        SummaryTile(
            title: value < 0
                ? AppStrings.text(.monthBudgetExceeded)
                : AppStrings.text(.monthRemaining),
            value: value,
            currencyCode: calculation.currencyCode,
            helpText: AppStrings.text(.monthRemainingHelp),
            iconImageName: "PodeGastarIcon",
            boldHelpNote: AppStrings.text(.monthRemainingHelpNote),
            isCompact: !usesSidebarNavigation,
            titleLineLimit: 1,
            fixedHeight: usesSidebarNavigation ? nil : 82,
            onTap: { onTap(calculation) }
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
