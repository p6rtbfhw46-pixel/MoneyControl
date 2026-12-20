import SwiftUI

/// Original summary-card chrome backed by the V2 presentation state.
struct CurrentAccountV2SummaryBar: View {
    let presentation: CurrentAccountV2DisplayState?
    let monthRemaining: MonthRemainingCalculation?
    var filteredUnpaidExpenses: Double? = nil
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
                balance: NSDecimalNumber(decimal: $0.balance).doubleValue,
                currencyCode: $0.currencyCode
            )
        } ?? []
    }

    private var summary: CurrentAccountV2DisplaySummary? {
        presentation?.summary
    }

    private var unpaidExpenses: Double {
        filteredUnpaidExpenses ?? NSDecimalNumber(decimal: summary?.unpaidExpenses ?? 0).doubleValue
    }

    private var balanceTitle: String {
        guard let accountName = balanceAccounts.first?.name,
              !accountName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        else {
            return AppStrings.text(.balanceThisMonth)
        }
        return "\(AppStrings.text(.balanceThisMonth)) - \(accountName)"
    }

    private var balanceFootnote: String {
        guard balanceAccounts.count > 1 else { return "" }
        let groups = Dictionary(grouping: presentation?.accounts ?? [], by: \.currencyCode)
        let amounts = groups.keys.sorted().map { code in
            let sum = groups[code, default: []].reduce(Decimal.zero) { $0 + $1.balance }
            return groups.count > 1 ? sum.formatted(.currency(code: code)) : NSDecimalNumber(decimal: sum).doubleValue.currencyText
        }
        return String(format: AppStrings.text(.totalAllAccountsSummary), amounts.joined(separator: " · "))
    }

    var body: some View {
        VStack(spacing: 8) {
            if showsBalanceCard {
                if balanceAccounts.count > 1 {
                    AccountBalanceSummaryTile(
                        accounts: balanceAccounts,
                        footnote: balanceFootnote,
                        onTap: onOpenAccounts
                    )
                } else {
                    SummaryTile(
                        title: balanceTitle,
                        value: balanceAccounts.first?.balance ?? 0,
                        helpText: AppStrings.text(.balanceThisMonthHelp),
                        iconImageName: "SaldoDisponivelIcon",
                        footnote: balanceFootnote,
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
                        currencyCode: Set(balanceAccounts.compactMap(\.currencyCode)).count > 1 ? balanceAccounts.first?.currencyCode : nil,
                        helpText: AppStrings.text(.monthUnpaidHelp),
                        iconImageName: "FaltaPagarIcon",
                        helpArrowEdge: .bottom,
                        isCompact: !usesSidebarNavigation,
                        isLoading: presentation == nil,
                        titleLineLimit: 1,
                        fixedHeight: usesSidebarNavigation ? nil : 82,
                        onTap: onOpenUnpaidExpenses
                    )

                    if let monthRemaining {
                        CurrentAccountMonthRemainingCard(
                            usesSidebarNavigation: usesSidebarNavigation,
                            calculation: monthRemaining,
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
    }
}
