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
    let markAsPaid: Bool
}

extension V2TransactionEditorDraft {
    @MainActor
    func save(in modelContext: ModelContext, currencyCode: String, scale: Int,
              transactionID: UUID?, recurringID: UUID?, isRecurring: Bool) throws {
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
                    budgetPeriodKey: draft.budgetPeriodKey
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
        OriginalTransactionEditorV2(request: request, onSaved: onSaved) { draft in
            try draft.save(in: modelContext, currencyCode: request.currencyCode, scale: request.minorUnitScale,
                           transactionID: request.transactionID, recurringID: request.recurringTransactionID,
                           isRecurring: [.monthlyExpense, .periodicExpense, .salary].contains(request.mode))
        }
    }
}

private struct OriginalTransactionEditorV2: View {
    let request: V2TransactionEditorRequest
    let onSaved: (SaveResultNotice) -> Void
    let onV2Save: (V2TransactionEditorDraft) throws -> Void

    private var originalRequest: TransactionEditorRequest {
        let expenseCategory = ExpenseCategory(rawValue: request.category ?? "")
        // V2 records created before expenseName was persisted only contain the
        // category. Keep the original editor usable by selecting a valid name
        // from that category instead of opening with an empty classification.
        let expenseName = request.expenseName
            ?? ExpenseCategory(rawValue: request.category ?? "")?.names.first
        let amount = Double(request.amountMinorUnits) / pow(10.0, Double(request.minorUnitScale))
        let monthStart = request.scheduledDate.monthStart
        let initialDate = request.scheduledDate == monthStart ? nil : request.scheduledDate

        return TransactionEditorRequest(
            mode: request.mode,
            month: request.scheduledDate.monthStart,
            transaction: transientTransaction,
            titleOverride: request.transactionID != nil || request.recurringTransactionID != nil
                ? request.mode.navigationTitle(isEditing: true)
                : nil,
            initialExpenseCategory: expenseCategory,
            initialExpenseName: expenseName,
            initialTitle: request.title.isEmpty ? nil : request.title,
            initialAmount: amount > 0 ? amount : nil,
            initialDate: initialDate,
            initialPaidAmountForEditing: Double(request.paidAmountMinorUnits) / pow(10.0, Double(request.minorUnitScale)),
            initialAccountID: request.accountID,
            initialIncomeDescription: request.incomeDescription,
            initialLinkedCreditID: request.linkedCreditID,
            initialLinkedSavingID: request.linkedSavingID,
            initialAutoMarkPaidOnDay: request.autoMarkPaidOnDay,
            initialCustomIconBrandName: request.customIconBrandName,
            initialCustomIconBrandDomain: request.customIconBrandDomain,
            initialCustomIconURL: request.customIconURL
        )
    }

    /// The original editor uses the presence of a transaction to select its
    /// edit layout. This object is only an in-memory UI adapter: the V2 save
    /// closure handles persistence and the object is never inserted in a
    /// ModelContext.
    private var transientTransaction: MoneyTransaction? {
        guard request.transactionID != nil || request.recurringTransactionID != nil else {
            return nil
        }

        let calendar = Calendar.current
        let day = calendar.component(.day, from: request.scheduledDate)
        let recurrenceType = request.transactionID == nil && request.recurringTransactionID != nil ? request.frequency : nil
        return MoneyTransaction(
            title: request.title,
            day: day,
            monthStart: request.scheduledDate.monthStart,
            amount: Double(request.amountMinorUnits) / pow(10.0, Double(request.minorUnitScale)),
            kind: request.kind,
            repeatsEveryMonth: recurrenceType == "monthly",
            expenseCategory: request.category,
            expenseName: request.expenseName,
            incomeDescription: request.incomeDescription,
            recurrenceType: recurrenceType,
            recurrenceMonth: request.occurrenceDay ?? 0,
            recurrenceEndMonthStart: request.endsAt,
            budgetAllocationType: request.budgetPeriodKey.map { $0 == request.periodKey ? "currentMonth" : $0 == V2PeriodKey(rawValue: request.periodKey).addingMonths(1).rawValue ? "nextMonth" : "custom" },
            budgetMonthStart: request.budgetPeriodKey.flatMap { V2PeriodKey(rawValue: $0).startDate },
            linkedCreditID: request.linkedCreditID,
            linkedSavingID: request.linkedSavingID,
            autoMarkPaidOnDay: request.autoMarkPaidOnDay,
            accountID: request.accountID,
            customIconBrandName: request.customIconBrandName,
            customIconBrandDomain: request.customIconBrandDomain,
            customIconURL: request.customIconURL
        )
    }

    var body: some View {
        TransactionEditor(
            request: originalRequest,
            onSaved: onSaved,
            onV2Save: onV2Save
        )
    }
}
