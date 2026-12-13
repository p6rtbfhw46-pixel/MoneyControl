import SwiftData
import SwiftUI

struct V2TransactionEditorDraft {
    let title: String
    let value: Double
    let kind: String
    let category: String?
    let expenseName: String?
    let incomeDescription: String?
    let linkedCreditID: UUID?
    let linkedSavingID: UUID?
    let autoMarkPaidOnDay: Bool
    let customIconBrandName: String?
    let customIconBrandDomain: String?
    let customIconURL: String?
    let scheduledDate: Date
    let accountID: UUID?
    let frequency: String
    let occurrenceDay: Int?
    let occurrenceWeekday: Int?
    let endsAt: Date?
    let budgetPeriodKey: Int?
    let budgetPeriodRule: String?
    let wholeMonthExpense: Bool
    let markAsPaid: Bool
}

extension V2TransactionEditorDraft {
    @MainActor
    func save(in modelContext: ModelContext, currencyCode: String, scale: Int,
              transactionID: UUID?, recurringID: UUID?, isRecurring: Bool, seriesEditStart: Date? = nil) throws {
        let draft = self
        let money = MoneyV2Value(
            legacyDouble: draft.value,
            currencyCode: currencyCode,
            minorUnitScale: scale
        )

        do {
            if transactionID == nil, let recurringTransactionID = recurringID {
                try RecurringTransactionServiceV2(context: modelContext).update(
                    id: recurringTransactionID,
                    effectiveFrom: seriesEditStart,
                    startsAt: (RecurrenceType(rawValue: draft.frequency)?.intervalInMonths ?? 1) > 1
                        ? draft.scheduledDate : nil,
                    description: draft.title,
                    amountMinorUnits: money.minorUnits,
                    frequency: draft.frequency,
                    occurrenceDay: draft.occurrenceDay,
                    occurrenceWeekday: draft.occurrenceWeekday,
                    endsAt: draft.endsAt,
                    kind: draft.kind,
                    category: draft.category,
                    expenseName: draft.expenseName,
                    incomeDescription: draft.incomeDescription,
                    linkedCreditID: draft.linkedCreditID,
                    linkedSavingID: draft.linkedSavingID,
                    autoMarkPaidOnDay: draft.autoMarkPaidOnDay,
                    customIconBrandName: draft.customIconBrandName,
                    customIconBrandDomain: draft.customIconBrandDomain,
                    customIconURL: draft.customIconURL,
                    accountID: draft.accountID,
                    budgetPeriodRule: draft.budgetPeriodRule
                )
            } else if let transactionID = transactionID {
                try MonthlyTransactionServiceV2(context: modelContext).update(
                    transactionID: transactionID,
                    description: draft.title,
                    amountMinorUnits: money.minorUnits,
                    kind: draft.kind,
                    category: draft.category,
                    expenseName: draft.expenseName,
                    incomeDescription: draft.incomeDescription,
                    linkedCreditID: draft.linkedCreditID,
                    linkedSavingID: draft.linkedSavingID,
                    autoMarkPaidOnDay: draft.autoMarkPaidOnDay,
                    customIconBrandName: draft.customIconBrandName,
                    customIconBrandDomain: draft.customIconBrandDomain,
                    customIconURL: draft.customIconURL,
                    scheduledDate: draft.scheduledDate,
                    accountID: draft.accountID,
                    budgetPeriodKey: draft.budgetPeriodKey,
                    wholeMonthExpense: draft.wholeMonthExpense
                )
            } else if isRecurring {
                _ = try RecurringTransactionServiceV2(context: modelContext).create(
                    startsAt: draft.scheduledDate,
                    endsAt: draft.endsAt,
                    frequency: draft.frequency,
                    occurrenceDay: draft.occurrenceDay,
                    occurrenceWeekday: draft.occurrenceWeekday,
                    description: draft.title,
                    amountMinorUnits: money.minorUnits,
                    currencyCode: currencyCode,
                    kind: draft.kind,
                    category: draft.category,
                    expenseName: draft.expenseName,
                    incomeDescription: draft.incomeDescription,
                    linkedCreditID: draft.linkedCreditID,
                    linkedSavingID: draft.linkedSavingID,
                    autoMarkPaidOnDay: draft.autoMarkPaidOnDay,
                    customIconBrandName: draft.customIconBrandName,
                    customIconBrandDomain: draft.customIconBrandDomain,
                    customIconURL: draft.customIconURL,
                    accountID: draft.accountID,
                    budgetPeriodRule: draft.budgetPeriodRule
                )
            } else {
                let period = V2PeriodKey(date: draft.scheduledDate, calendar: .current)
                let periodModel = try MonthlyPeriodV2Repository(context: modelContext)
                    .periodOrCreate(periodKey: period.rawValue, year: period.year, month: period.month)
                let identity = "ui::v2-original-editor::\(UUID().uuidString.lowercased())"
                _ = try MonthlyTransactionServiceV2(context: modelContext).create(
                    occurrenceIdentity: identity,
                    periodKey: period.rawValue,
                    periodID: periodModel.id,
                    occurrenceKey: identity,
                    scheduledDate: draft.scheduledDate,
                    description: draft.title,
                    amountMinorUnits: money.minorUnits,
                    currencyCode: currencyCode,
                    kind: draft.kind,
                    category: draft.category,
                    expenseName: draft.expenseName,
                    incomeDescription: draft.incomeDescription,
                    linkedCreditID: draft.linkedCreditID,
                    linkedSavingID: draft.linkedSavingID,
                    autoMarkPaidOnDay: draft.autoMarkPaidOnDay,
                    customIconBrandName: draft.customIconBrandName,
                    customIconBrandDomain: draft.customIconBrandDomain,
                    customIconURL: draft.customIconURL,
                    accountID: draft.accountID,
                    budgetPeriodKey: draft.budgetPeriodKey,
                    wholeMonthExpense: draft.wholeMonthExpense,
                    markAsPaid: draft.markAsPaid
                )

            }
        } catch {
            modelContext.rollback()
            throw error
        }
    }

}

struct TransactionEditorV2: View {
    @Environment(\.modelContext) private var modelContext
    let request: V2TransactionEditorRequest
    var onSaved: (SaveResultNotice) -> Void = { _ in }

    var body: some View {
        TransactionEditor(request: request, onSaved: onSaved) { draft in
            try draft.save(in: modelContext, currencyCode: request.currencyCode, scale: request.minorUnitScale,
                           transactionID: request.transactionID, recurringID: request.recurringTransactionID,
                           isRecurring: [.monthlyExpense, .periodicExpense, .salary].contains(request.mode),
                           seriesEditStart: request.seriesEditStart)
        }
    }
}
