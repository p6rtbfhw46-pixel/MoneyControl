import SwiftUI

/// Original summary-card chrome backed by the V2 presentation state.
struct CurrentAccountV2SummaryBar: View {
    let presentation: CurrentAccountV2DisplayState?
    let usesSidebarNavigation: Bool
    let showsBalanceCard: Bool
    let showsPlanningCards: Bool
    let onOpenAccounts: () -> Void
    let onOpenUnpaidExpenses: () -> Void
    let onOpenMonthRemaining: (MonthRemainingCalculation) -> Void

    private var balanceAccounts: [SpendAccountBalanceMetric] {
        presentation?.accounts.map {
            SpendAccountBalanceMetric(
                id: $0.id,
                name: $0.name,
                balance: NSDecimalNumber(decimal: $0.balance).doubleValue
            )
        } ?? []
    }

    private var summary: CurrentAccountV2DisplaySummary? {
        presentation?.summary
    }

    private var unpaidExpenses: Double {
        NSDecimalNumber(decimal: summary?.unpaidExpenses ?? 0).doubleValue
    }

    private var monthRemaining: MonthRemainingCalculation? {
        guard let summary else { return nil }
        return MonthRemainingCalculation(
            base: NSDecimalNumber(decimal: summary.openingBalance).doubleValue,
            income: NSDecimalNumber(decimal: summary.projectedIncome).doubleValue,
            unpaidExpenses: NSDecimalNumber(decimal: summary.unpaidExpenses).doubleValue
        )
    }

    var body: some View {
        VStack(spacing: 8) {
            if showsBalanceCard {
                if balanceAccounts.count > 1 {
                    AccountBalanceSummaryTile(
                        accounts: balanceAccounts,
                        footnote: "",
                        onTap: onOpenAccounts
                    )
                } else {
                    SummaryTile(
                        title: AppStrings.text(.balanceThisMonth),
                        value: balanceAccounts.first?.balance ?? 0,
                        helpText: AppStrings.text(.balanceThisMonthHelp),
                        iconImageName: "SaldoDisponivelIcon",
                        isCompact: !usesSidebarNavigation,
                        isLoading: presentation == nil,
                        onTap: onOpenAccounts
                    )
                }
            }

            if showsPlanningCards {
                HStack(spacing: 8) {
                    SummaryTile(
                        title: AppStrings.text(.monthUnpaid),
                        value: unpaidExpenses,
                        helpText: AppStrings.text(.monthUnpaidHelp),
                        iconImageName: "FaltaPagarIcon",
                        helpArrowEdge: .bottom,
                        isCompact: !usesSidebarNavigation,
                        isLoading: presentation == nil,
                        titleLineLimit: 1,
                        fixedHeight: usesSidebarNavigation ? nil : 82,
                        onTap: onOpenUnpaidExpenses
                    )

                    CurrentAccountMonthRemainingCard(
                        usesSidebarNavigation: usesSidebarNavigation,
                        calculation: monthRemaining,
                        isLoading: presentation == nil,
                        onTap: onOpenMonthRemaining
                    )
                }
            }
        }
        .padding(.horizontal, usesSidebarNavigation ? 16 : 12)
        .padding(.top, usesSidebarNavigation ? 4 : 0)
        .padding(.bottom, usesSidebarNavigation ? 12 : 4)
        .background(AppPalette.appBackground)
    }
}
