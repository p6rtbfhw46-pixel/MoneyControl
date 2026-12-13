import SwiftUI

struct AnalyticsSavingsAccountList: View {
    let accounts: [ManagementV2AssetRow]
    let openAccount: (UUID) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if accounts.isEmpty {
                AnalyticsAccountEmptyState()
            } else {
                ForEach(accounts) { saving in
                    Button {
                        openAccount(saving.id)
                    } label: {
                        AnalyticsRow(
                            icon: "banknote.fill",
                            title: saving.name,
                            subtitle: saving.details ?? SavingsStrings.text(.settingsTitle),
                            value: moneyText(saving.balance),
                            tint: AppPalette.savings
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

struct AnalyticsCreditAccountList: View {
    let accounts: [ManagementV2AssetRow]
    let openAccount: (UUID) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if accounts.isEmpty {
                AnalyticsAccountEmptyState()
            } else {
                ForEach(accounts) { credit in
                    Button {
                        openAccount(credit.id)
                    } label: {
                        AnalyticsRow(
                            icon: "creditcard.fill",
                            title: credit.name,
                            subtitle: credit.details ?? CreditStrings.text(.settingsTitle),
                            value: moneyText(credit.balance),
                            tint: AppPalette.primary
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

private struct AnalyticsAccountEmptyState: View {
    var body: some View {
        ContentUnavailableView(
            AppStrings.text(.noListData),
            systemImage: "list.bullet.rectangle"
        )
        .foregroundStyle(AppPalette.background)
        .frame(maxWidth: .infinity, minHeight: 180)
    }
}

private func moneyText(_ value: MoneyV2Value) -> String {
    NSDecimalNumber(decimal: value.decimalValue).doubleValue.currencyText
}
