import SwiftUI
import SwiftData

struct AnalyticsSavingsAccountList: View {
    let accounts: [ManagementV2AssetRow]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if accounts.isEmpty {
                AnalyticsAccountEmptyState()
            } else {
                ForEach(accounts) { saving in
                    NavigationLink {
                        SavingAnalyticsV2DetailView(accountID: saving.id)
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

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if accounts.isEmpty {
                AnalyticsAccountEmptyState()
            } else {
                ForEach(accounts) { credit in
                    NavigationLink {
                        CreditAnalyticsV2DetailView(accountID: credit.id)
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

private struct SavingAnalyticsV2DetailView: View {
    @Environment(\.modelContext) private var modelContext
    let accountID: UUID
    @State private var viewModel: SavingDetailV2ViewModel?

    var body: some View {
        List {
            if let presentation = viewModel?.presentation {
                Section {
                    LabeledContent("Saldo", value: moneyText(MoneyV2Value(
                        minorUnits: presentation.balanceMinorUnits,
                        currencyCode: presentation.currencyCode,
                        minorUnitScale: 2
                    )))
                }

                Section("Movimentos") {
                    ForEach(presentation.movements) { movement in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(movement.kind)
                            Text(movement.occurredAt.formatted(date: .abbreviated, time: .omitted))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .onAppear { viewModel?.loadMore(after: movement.id) }
                            Text(moneyText(MoneyV2Value(
                                minorUnits: movement.amountMinorUnits,
                                currencyCode: movement.currencyCode,
                                minorUnitScale: 2
                            )))
                            .fontWeight(.semibold)
                        }
                    }
                }
            } else {
                ProgressView()
            }
        }
        .navigationTitle(viewModel?.presentation?.name ?? SavingsStrings.text(.settingsTitle))
        .task {
            let detail = SavingDetailV2ViewModel(context: modelContext, accountID: accountID)
            detail.reload()
            viewModel = detail
        }
    }
}

private struct CreditAnalyticsV2DetailView: View {
    @Environment(\.modelContext) private var modelContext
    let accountID: UUID
    @State private var viewModel: CreditDetailV2ViewModel?

    var body: some View {
        List {
            if let presentation = viewModel?.presentation {
                Section {
                    LabeledContent("Saldo", value: moneyText(MoneyV2Value(
                        minorUnits: presentation.balanceMinorUnits,
                        currencyCode: presentation.currencyCode,
                        minorUnitScale: 2
                    )))
                }

                Section("Movimentos") {
                    ForEach(presentation.movements) { movement in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(movement.kind)
                            Text(movement.occurredAt.formatted(date: .abbreviated, time: .omitted))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .onAppear { viewModel?.loadMore(after: movement.id) }
                            Text(moneyText(MoneyV2Value(
                                minorUnits: movement.amountMinorUnits,
                                currencyCode: movement.currencyCode,
                                minorUnitScale: 2
                            )))
                            .fontWeight(.semibold)
                        }
                    }
                }
            } else {
                ProgressView()
            }
        }
        .navigationTitle(viewModel?.presentation?.name ?? CreditStrings.text(.settingsTitle))
        .task {
            let detail = CreditDetailV2ViewModel(context: modelContext, accountID: accountID)
            detail.reload()
            viewModel = detail
        }
    }
}
