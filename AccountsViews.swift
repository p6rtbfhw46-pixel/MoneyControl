//
//  AccountsViews.swift
//  MoneyControl
//

import SwiftData
import SwiftUI

struct AccountsSettingsView: View {
    @Environment(\.modelContext) private var modelContext

    @State private var showsAccountEditor = false
    @State private var v2ViewModel: AccountsV2ViewModel?

    private var displayedAccountCount: Int { v2ViewModel?.rows.count ?? 0 }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                AreaHeroImage(area: .accounts)
                summaryCard

                MoveMoneyButton(fromSavings: false)

                VStack(alignment: .leading, spacing: 10) {
                    Text(AppStrings.text(.accounts))
                        .font(.headline.bold())
                        .foregroundStyle(AppPalette.background)

                    if displayedAccountCount > 0 {
                        ForEach(v2ViewModel?.rows ?? []) { row in
                            accountListV2Row(row)
                        }
                    } else {
                        ContentUnavailableView(AppStrings.text(.noAccounts), systemImage: "wallet.pass")
                            .foregroundStyle(AppPalette.background)
                            .frame(maxWidth: .infinity, minHeight: 180)
                    }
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
                        .overlay {
                            RoundedRectangle(cornerRadius: 16)
                                .stroke(AppPalette.separator, lineWidth: 1)
                        }
                }
                .buttonStyle(.plain)

                if displayedAccountCount == 1 {
                    Text(AppStrings.text(.accountsMigrationHint))
                        .font(.caption)
                        .foregroundStyle(AppPalette.mutedText)
                        .padding(.horizontal, 4)
                }
            }
            .padding(16)
        }
        .background(AppPalette.appBackground)
        .task {
            let viewModel = AccountsV2ViewModel(context: modelContext)
            viewModel.reload()
            v2ViewModel = viewModel
        }
        .onReceive(NotificationCenter.default.publisher(for: .accountsDidChange)) { _ in v2ViewModel?.reload() }
        .navigationTitle(AppStrings.text(.accounts))
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showsAccountEditor, onDismiss: { v2ViewModel?.reload() }) {
            AccountEditorV2View()
        }
    }


    private var summaryCard: some View {
        HStack(spacing: 14) {
            SpendWiseIcon(systemName: "wallet.pass.fill", color: AppPalette.mediumBlue, background: AppPalette.mediumBlue.opacity(0.12), size: 50)

            VStack(alignment: .leading, spacing: 4) {
                Text(AppStrings.text(.totalInAccounts))
                    .font(.subheadline)
                    .foregroundStyle(AppPalette.mutedText)

                Text(v2ViewModel?.balances.text ?? Double.zero.currencyText)
                    .font(.title.bold())
                    .foregroundStyle(AppPalette.background)
                    .lineLimit((v2ViewModel?.balances.totals.count ?? 0) > 1 ? nil : 1)
                    .minimumScaleFactor(0.7)

                Text(AppStrings.text(.totalInAccountsDescription))
                    .font(.caption)
                    .foregroundStyle(AppPalette.mutedText)
                    .lineLimit(2)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 22))
        .shadow(color: AppPalette.background.opacity(0.08), radius: 12, y: 6)
    }

    private func accountListV2Row(_ row: ManagementV2AccountRow) -> some View {
        HStack(spacing: 14) {
            NavigationLink {
                SpendAccountV2DetailView(accountID: row.id)
            } label: {
                HStack(spacing: 14) {
                    TransactionBrandIconView(
                        brandIconURL: row.brand.url, brandDomain: row.brand.domain,
                        fallbackSystemName: row.iconName,
                        color: row.tint,
                        background: row.tint.opacity(0.12),
                        size: 50
                    )
                    VStack(alignment: .leading, spacing: 5) {
                        HStack(spacing: 6) {
                            Text(row.name)
                                .font(.headline.bold())
                                .foregroundStyle(AppPalette.background)
                            if row.isPrimary {
                                Text("⭐ \(AppStrings.text(.primaryAccountBadge))")
                                    .font(.caption.bold())
                                    .foregroundStyle(AppPalette.primary)
                            }
                        }
                        Text(row.balance.decimalValue.formatted(.currency(code: row.currencyCode)) )
                            .font(.title3.bold())
                            .foregroundStyle(AppPalette.background)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .foregroundStyle(AppPalette.mutedText)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Button {
                setPrimaryV2(row)
            } label: {
                Image(systemName: row.isPrimary ? "star.fill" : "star")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(row.isPrimary ? AppPalette.savings : AppPalette.mutedText)
                    .frame(width: 44, height: 44)
                    .background(
                        (row.isPrimary ? AppPalette.savings : AppPalette.mutedText).opacity(0.12),
                        in: Circle()
                    )
            }
            .buttonStyle(.plain)
            .accessibilityLabel(AppStrings.text(.setPrimaryAccount))
        }
        .padding(16)
        .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 18))
        .shadow(color: AppPalette.background.opacity(0.06), radius: 9, y: 4)
    }

    private func setPrimaryV2(_ row: ManagementV2AccountRow) {
        do {
            try SpendAccountV2Service(context: modelContext).updateAccount(
                id: row.id,
                name: row.name,
                iconName: row.iconName,
                colorName: row.colorName,
                isPrimary: true,
                operationID: "account-primary::\(row.id.uuidString)"
            )
            v2ViewModel?.reload()
        } catch {
            SaveResultNoticeCenter.shared.show(.failure(error.localizedDescription))
        }
    }

}

struct AccountMovementV2Row: View {
    let movement: AccountMovementV2Presentation
    let accountNames: [UUID: String]

    private var relatedAccountName: String? {
        guard let relatedAccountID = movement.relatedAccountID else { return nil }
        return accountNames[relatedAccountID]
    }

    private var kind: AccountMovementKind? {
        switch movement.kind {
        case "incomeReceived": .income
        case "expensePaid": .expensePayment
        default: AccountMovementKind(rawValue: movement.kind)
        }
    }

    private var title: String {
        if let relatedAccountName, movement.kind == AccountMovementKind.transferIn.rawValue {
            return String(format: AppStrings.text(.transferInAccountTitle), relatedAccountName)
        }
        if let relatedAccountName, movement.kind == AccountMovementKind.transferOut.rawValue {
            return String(format: AppStrings.text(.transferOutAccountTitle), relatedAccountName)
        }
        return kind?.title ?? movement.kind
    }

    var body: some View {
        HStack(spacing: 12) {
            SpendWiseIcon(
                systemName: kind?.iconName ?? "arrow.left.arrow.right",
                color: kind?.tint ?? AppPalette.primary,
                background: (kind?.tint ?? AppPalette.primary).opacity(0.12),
                size: 42
            )

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.subheadline.bold())
                    .foregroundStyle(AppPalette.background)
                Text(movement.occurredAt.formatted(date: .abbreviated, time: .shortened))
                    .font(.caption)
                    .foregroundStyle(AppPalette.mutedText)
                if let note = movement.note, !note.isEmpty {
                    Text(note)
                        .font(.caption2)
                        .foregroundStyle(AppPalette.mutedText)
                }
            }

            Spacer()

            Text(MoneyV2Value(
                minorUnits: movement.amountMinorUnits,
                currencyCode: movement.currencyCode,
                minorUnitScale: 2
            ).decimalValue.formatted(.currency(code: movement.currencyCode)))
                .font(.subheadline.bold())
                .foregroundStyle(movement.amountMinorUnits >= 0 ? AppPalette.positive : AppPalette.primary)
        }
        .padding(12)
        .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 16))
    }
}
