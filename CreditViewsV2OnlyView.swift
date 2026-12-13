import SwiftData
import SwiftUI

struct CreditV2SummaryCard: View {
    let row: ManagementV2AssetRow
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "creditcard.fill").font(.title2).foregroundStyle(AppPalette.background).frame(width: 46, height: 46).background(AppPalette.mintSurface, in: Circle())
                VStack(alignment: .leading, spacing: 4) {
                    Text(row.name).font(.headline.bold()).foregroundStyle(AppPalette.background)
                    Text(row.details ?? CreditStrings.text(.creditCard)).font(.caption.weight(.semibold)).foregroundStyle(AppPalette.mutedText)
                }
                Spacer()
                Text(MoneyV2Value(minorUnits: row.balanceMinorUnits, currencyCode: row.currencyCode, minorUnitScale: 2).decimalValue.formatted(.currency(code: row.currencyCode))).font(.title3.bold()).foregroundStyle(AppPalette.background)
            }
            if let limit = row.limitOrTargetMinorUnits, limit > 0 {
                let balance = Double(row.balanceMinorUnits) / 100
                let target = Double(limit) / 100
                ProgressView(value: min(max(balance / target, 0), 1)).tint(AppPalette.primary)
            }
        }
        .padding(16).background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 22)).shadow(color: AppPalette.background.opacity(0.08), radius: 12, y: 6)
    }
}

struct CreditAccountV2DetailView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var viewModel: CreditDetailV2ViewModel?
    let accountID: UUID

    var body: some View {
        Group {
            if let viewModel, let credit = viewModel.presentation {
                CreditDetailView(credit: credit, viewModel: viewModel)
            } else if let viewModel, !viewModel.isLoading {
                ContentUnavailableView(CreditStrings.text(.emptyTitle), systemImage: "creditcard")
            } else {
                ProgressView()
            }
        }
        .task(id: accountID) {
            let model = CreditDetailV2ViewModel(context: modelContext, accountID: accountID)
            model.reload()
            viewModel = model
        }
    }
}
