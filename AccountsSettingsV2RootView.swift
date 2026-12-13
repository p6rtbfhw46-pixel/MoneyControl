import SwiftData
import SwiftUI

struct AccountsSettingsV2RootView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var viewModel: AccountsV2ViewModel?
    @State private var showsAccountEditor = false
    @State private var showsTransferEditor = false

    private var rows: [ManagementV2AccountRow] {
        viewModel?.rows ?? []
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(AppStrings.text(.accounts))
                    .font(.title2.bold())
                    .foregroundStyle(AppPalette.background)

                Text(totalBalanceText)
                    .font(.largeTitle.bold())
                    .foregroundStyle(AppPalette.background)

                Button {
                    showsTransferEditor = true
                } label: {
                    Label(AppStrings.text(.moveMoney), systemImage: "arrow.left.arrow.right")
                        .font(.headline)
                        .foregroundStyle(AppPalette.surface)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(AppPalette.background, in: RoundedRectangle(cornerRadius: 16))
                }
                .buttonStyle(.plain)
                .disabled(rows.count < 2)
                .opacity(rows.count < 2 ? 0.45 : 1)

                ForEach(rows) { row in
                    NavigationLink {
                        SpendAccountV2DetailView(accountID: row.id)
                    } label: {
                        HStack(spacing: 12) {
                            TransactionBrandIconView(
                                brandIconURL: row.brand.url, brandDomain: row.brand.domain,
                                fallbackSystemName: row.iconName,
                                color: AppPalette.primary,
                                background: AppPalette.primary.opacity(0.12),
                                size: 42
                            )
                            VStack(alignment: .leading, spacing: 3) {
                                Text(row.name)
                                    .foregroundStyle(AppPalette.background)
                                if row.isPrimary {
                                    Text(AppStrings.text(.primaryAccountBadge))
                                        .font(.caption)
                                        .foregroundStyle(AppPalette.primary)
                                }
                            }
                            Spacer()
                            Text(row.balance.decimalValue.formatted(.currency(code: row.currencyCode)))
                                .foregroundStyle(AppPalette.background)
                        }
                        .padding(14)
                        .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 16))
                    }
                    .buttonStyle(.plain)
                }

                Button {
                    showsAccountEditor = true
                } label: {
                    Label(AppStrings.text(.addAccount), systemImage: "plus")
                        .font(.headline)
                        .foregroundStyle(AppPalette.primary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 16))
                }
                .buttonStyle(.plain)
            }
            .padding()
        }
        .background(AppPalette.appBackground)
        .navigationTitle(AppStrings.text(.accounts))
        .task {
            reload()
        }
        .sheet(isPresented: $showsAccountEditor) {
            AccountEditorV2View()
                .onDisappear { reload() }
        }
        .sheet(isPresented: $showsTransferEditor) {
            AccountTransferV2EditorView()
                .onDisappear { reload() }
        }
    }

    private var totalBalanceText: String {
        guard let first = rows.first else { return "0" }
        let value = MoneyV2Value(
            minorUnits: viewModel?.totalBalanceMinorUnits ?? 0,
            currencyCode: first.currencyCode,
            minorUnitScale: first.minorUnitScale
        )
        return value.decimalValue.formatted(.currency(code: first.currencyCode))
    }

    private func reload() {
        let model = AccountsV2ViewModel(context: modelContext)
        model.reload()
        viewModel = model
    }
}
