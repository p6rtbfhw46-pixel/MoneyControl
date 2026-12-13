import SwiftData
import SwiftUI

struct SavingV2SummaryCard: View {
    let row: ManagementV2AssetRow

    private var balance: Decimal {
        MoneyV2Value(minorUnits: row.balanceMinorUnits, currencyCode: row.currencyCode, minorUnitScale: 2).decimalValue
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "leaf.circle.fill")
                    .font(.title2)
                    .foregroundStyle(AppPalette.positive)
                    .frame(width: 46, height: 46)
                    .background(AppPalette.mintSurface, in: Circle())
                VStack(alignment: .leading, spacing: 4) {
                    Text(row.name).font(.headline.bold()).foregroundStyle(AppPalette.background)
                    Text(SavingsStrings.text(.saved)).font(.caption.weight(.semibold)).foregroundStyle(AppPalette.mutedText)
                }
                Spacer()
                Text(balance.formatted(.currency(code: row.currencyCode))).font(.title3.bold()).foregroundStyle(AppPalette.background)
            }
            if let target = row.limitOrTargetMinorUnits, target > 0 {
                let targetValue = MoneyV2Value(minorUnits: target, currencyCode: row.currencyCode, minorUnitScale: 2).decimalValue
                let ratio = min(max(NSDecimalNumber(decimal: balance).dividing(by: NSDecimalNumber(decimal: targetValue)).doubleValue, 0), 1)
                ProgressView(value: ratio).tint(AppPalette.positive)
                HStack {
                    Text("\(balance.formatted(.currency(code: row.currencyCode))) / \(targetValue.formatted(.currency(code: row.currencyCode)))")
                    Spacer()
                    Text(ratio.formatted(.percent.precision(.fractionLength(0))))
                }
                .font(.caption.weight(.semibold)).foregroundStyle(AppPalette.mutedText)
            }
        }
        .padding(16)
        .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 22))
        .shadow(color: AppPalette.background.opacity(0.08), radius: 12, y: 6)
    }
}

struct SavingAccountV2DetailView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var viewModel: SavingDetailV2ViewModel?
    let accountID: UUID

    var body: some View {
        Group {
            if let viewModel, let saving = viewModel.presentation {
                SavingDetailView(saving: saving, viewModel: viewModel)
            } else if let viewModel, !viewModel.isLoading {
                ContentUnavailableView(SavingsStrings.text(.emptyTitle), systemImage: "leaf.circle")
            } else {
                ProgressView()
            }
        }
        .task(id: accountID) {
            let model = SavingDetailV2ViewModel(context: modelContext, accountID: accountID)
            model.reload()
            viewModel = model
        }
    }
}
