import SwiftData
import SwiftUI

struct PlanningEditorV2View: View {
    @Environment(\.modelContext) private var modelContext
    @AppStorage(AppPreferences.selectedCurrencyCodeKey) private var currencyCode = ""

    var body: some View {
        PlanningEditorView(request: PlanningEditorRequest()) { draft in
            let currency = currencyCode.isEmpty ? "EUR" : currencyCode
            let budget = MoneyV2Value(legacyDouble: draft.totalBudget, currencyCode: currency, minorUnitScale: 2)
            do {
                _ = try PlanningServiceV2(context: modelContext).createPlanning(
                    name: draft.name, currencyCode: currency, targetAmountMinorUnits: budget.minorUnits,
                    type: draft.type.rawValue, startDate: draft.startDate, endDate: draft.endDate, status: draft.status.rawValue)
                SaveResultNoticeCenter.shared.show(.saved(String(format: AppStrings.text(.planningCreatedMessage), draft.name)))
            } catch {
                SaveResultNoticeCenter.shared.show(.failure(error.localizedDescription))
            }
        }
    }
}
