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
    let markAsPaid: Bool
}

/// DTO-only transaction editor for the V2 container.
/// It deliberately does not import or query any legacy model.
struct TransactionEditorV2: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    let request: V2TransactionEditorRequest
    var onSaved: (SaveResultNotice) -> Void = { _ in }

    @State private var title: String
    @State private var amountText: String
    @State private var category: String
    @State private var scheduledDate: Date
    @State private var frequency: String
    @State private var occurrenceDayText: String
    @State private var occurrenceWeekdayText: String
    @State private var hasEndDate: Bool
    @State private var endsAt: Date
    @State private var validationMessage: String?

    init(
        request: V2TransactionEditorRequest,
        onSaved: @escaping (SaveResultNotice) -> Void = { _ in }
    ) {
        self.request = request
        self.onSaved = onSaved
        _title = State(initialValue: request.title)
        _amountText = State(initialValue: NSDecimalNumber(
            decimal: Decimal(request.amountMinorUnits) / Decimal(Self.pow10(request.minorUnitScale))
        ).stringValue)
        _category = State(initialValue: request.category ?? "")
        _scheduledDate = State(initialValue: request.scheduledDate)
        _frequency = State(initialValue: request.frequency)
        _occurrenceDayText = State(initialValue: request.occurrenceDay.map(String.init) ?? "")
        _occurrenceWeekdayText = State(initialValue: request.occurrenceWeekday.map(String.init) ?? "")
        _hasEndDate = State(initialValue: request.endsAt != nil)
        _endsAt = State(initialValue: request.endsAt ?? request.scheduledDate)
    }

    var body: some View {
        OriginalTransactionEditorV2(
            request: request,
            onSaved: onSaved,
            onV2Save: saveDraft
        )
    }

    /// Existing V2 records still use the DTO editor until their edit state is
    /// projected into the original editor. New records use the original
    /// production layout below, so all of its selectors and validation rules
    /// remain available while writes stay V2-only.
    private var v2EditingForm: some View {
        NavigationStack {
            Form {
                Section {
                    TextField(AppStrings.text(.name), text: $title)
                    TextField(AppStrings.text(.value), text: $amountText)
                        .keyboardType(.decimalPad)
                    DatePicker(
                        "Data",
                        selection: $scheduledDate,
                        displayedComponents: [.date]
                    )
                    TextField("Categoria", text: $category)
                }

                if isRecurringMode {
                    Section("Recorrência") {
                        TextField("Frequência (monthly, weekly, annual)", text: $frequency)
                        if frequency.lowercased() != "weekly" {
                            TextField("Dia do mês", text: $occurrenceDayText)
                                .keyboardType(.numberPad)
                        } else {
                            TextField("Dia da semana (1-7)", text: $occurrenceWeekdayText)
                                .keyboardType(.numberPad)
                        }
                        Toggle("Tem data final", isOn: $hasEndDate)
                        if hasEndDate {
                            DatePicker("Termina em", selection: $endsAt, displayedComponents: [.date])
                        }
                    }
                }

                if let validationMessage {
                    Section {
                        Text(validationMessage)
                            .foregroundStyle(.red)
                    }
                }
            }
            .navigationTitle(request.mode.navigationTitle(isEditing: request.transactionID != nil || request.recurringTransactionID != nil))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(AppStrings.text(.cancel)) {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(AppStrings.text(.save)) {
                        save()
                    }
                }
            }
        }
    }

    private func save() {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedTitle.isEmpty else {
            validationMessage = AppStrings.text(.fillName)
            return
        }

        guard let value = Decimal(string: amountText.replacingOccurrences(of: ",", with: ".")),
              value > 0 else {
            validationMessage = AppStrings.text(.fillValue)
            return
        }

        guard supportedFrequencies.contains(normalizedFrequency) else {
            validationMessage = "Frequência inválida. Use weekly, monthly, quarterly, semiannual ou annual."
            return
        }

        if normalizedFrequency == "weekly" {
            guard let weekday = parsedOccurrenceWeekday, (1...7).contains(weekday) else {
                validationMessage = "Indique um dia da semana entre 1 e 7."
                return
            }
        } else if let day = parsedOccurrenceDay, !(1...31).contains(day) {
            validationMessage = "Indique um dia do mês entre 1 e 31."
            return
        }

        if hasEndDate && endsAt < scheduledDate {
            validationMessage = "A data final não pode anteceder a data de início."
            return
        }

        let money = MoneyV2Value(
            decimalValue: value,
            currencyCode: request.currencyCode,
            minorUnitScale: request.minorUnitScale
        )

        do {
            if let recurringTransactionID = request.recurringTransactionID {
                try RecurringTransactionServiceV2(context: modelContext).update(
                    id: recurringTransactionID,
                    description: trimmedTitle,
                    amountMinorUnits: money.minorUnits,
                    frequency: normalizedFrequency,
                    occurrenceDay: parsedOccurrenceDay,
                    occurrenceWeekday: parsedOccurrenceWeekday,
                    endsAt: hasEndDate ? endsAt : nil,
                    kind: request.kind,
                    category: category.isEmpty ? nil : category,
                    expenseName: request.expenseName
                )
            } else if isRecurringMode {
                _ = try RecurringTransactionServiceV2(context: modelContext).create(
                    startsAt: scheduledDate,
                    endsAt: hasEndDate ? endsAt : nil,
                    frequency: normalizedFrequency,
                    occurrenceDay: parsedOccurrenceDay,
                    occurrenceWeekday: parsedOccurrenceWeekday,
                    description: trimmedTitle,
                    amountMinorUnits: money.minorUnits,
                    currencyCode: request.currencyCode,
                    kind: request.kind,
                    category: category.isEmpty ? nil : category,
                    expenseName: request.expenseName,
                    accountID: request.accountID,
                    budgetPeriodRule: nil
                )
            } else if let transactionID = request.transactionID {
                try MonthlyTransactionServiceV2(context: modelContext).update(
                    transactionID: transactionID,
                    description: trimmedTitle,
                    amountMinorUnits: money.minorUnits,
                    kind: request.kind,
                    category: category.isEmpty ? nil : category,
                    scheduledDate: scheduledDate,
                    accountID: request.accountID
                )
            } else {
                let period = V2PeriodKey(date: scheduledDate, calendar: .current)
                let periodModel = try MonthlyPeriodV2Repository(context: modelContext)
                    .periodOrCreate(
                        periodKey: period.rawValue,
                        year: period.year,
                        month: period.month
                    )
                let identity = "ui::v2-editor::\(UUID().uuidString.lowercased())"
                let transaction = try MonthlyTransactionServiceV2(context: modelContext).create(
                    occurrenceIdentity: identity,
                    periodKey: period.rawValue,
                    periodID: periodModel.id,
                    occurrenceKey: identity,
                    scheduledDate: scheduledDate,
                    description: trimmedTitle,
                    amountMinorUnits: money.minorUnits,
                    currencyCode: request.currencyCode,
                    kind: request.kind,
                    category: category.isEmpty ? nil : category,
                    accountID: request.accountID
                )
                if request.kind.lowercased() == TransactionKind.income.rawValue,
                   scheduledDate <= .now,
                   let accountID = request.accountID {
                    try PaymentServiceV2(context: modelContext).recordPayment(
                        transactionID: transaction.id,
                        accountID: accountID,
                        amountMinorUnits: transaction.scheduledAmountMinorUnits,
                        operationID: "income-ui::\(transaction.id.uuidString)",
                        effectID: "income-ui-effect::\(transaction.id.uuidString)",
                        occurredAt: scheduledDate
                    )
                }
            }

            onSaved(.saved(AppStrings.text(.savedTitle)))
            dismiss()
        } catch {
            validationMessage = error.localizedDescription
        }
    }

    private func saveDraft(_ draft: V2TransactionEditorDraft) -> Bool {
        let money = MoneyV2Value(
            legacyDouble: draft.value,
            currencyCode: request.currencyCode,
            minorUnitScale: request.minorUnitScale
        )

        do {
            if let recurringTransactionID = request.recurringTransactionID {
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
                    customIconURL: draft.customIconURL
                )
            } else if let transactionID = request.transactionID {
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
                    accountID: draft.accountID
                )
            } else if isRecurringMode {
                _ = try RecurringTransactionServiceV2(context: modelContext).create(
                    startsAt: draft.scheduledDate,
                    endsAt: draft.endsAt,
                    frequency: draft.frequency,
                    occurrenceDay: draft.occurrenceDay,
                    occurrenceWeekday: draft.occurrenceWeekday,
                    description: draft.title,
                    amountMinorUnits: money.minorUnits,
                    currencyCode: request.currencyCode,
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
                    budgetPeriodRule: nil
                )
            } else {
                let period = V2PeriodKey(date: draft.scheduledDate, calendar: .current)
                let periodModel = try MonthlyPeriodV2Repository(context: modelContext)
                    .periodOrCreate(periodKey: period.rawValue, year: period.year, month: period.month)
                let identity = "ui::v2-original-editor::\(UUID().uuidString.lowercased())"
                let transaction = try MonthlyTransactionServiceV2(context: modelContext).create(
                    occurrenceIdentity: identity,
                    periodKey: period.rawValue,
                    periodID: periodModel.id,
                    occurrenceKey: identity,
                    scheduledDate: draft.scheduledDate,
                    description: draft.title,
                    amountMinorUnits: money.minorUnits,
                    currencyCode: request.currencyCode,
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
                    accountID: draft.accountID
                )
                if draft.markAsPaid, let accountID = draft.accountID {
                    try PaymentServiceV2(context: modelContext).recordPayment(
                        transactionID: transaction.id,
                        accountID: accountID,
                        amountMinorUnits: transaction.scheduledAmountMinorUnits,
                        operationID: "expense-ui::\(transaction.id.uuidString)",
                        effectID: "expense-ui-effect::\(transaction.id.uuidString)",
                        occurredAt: draft.scheduledDate
                    )
                }
                if draft.kind.lowercased() == TransactionKind.income.rawValue,
                   draft.scheduledDate <= .now,
                   let accountID = draft.accountID {
                    try PaymentServiceV2(context: modelContext).recordPayment(
                        transactionID: transaction.id,
                        accountID: accountID,
                        amountMinorUnits: transaction.scheduledAmountMinorUnits,
                        operationID: "income-original-ui::\(transaction.id.uuidString)",
                        effectID: "income-original-ui-effect::\(transaction.id.uuidString)",
                        occurredAt: draft.scheduledDate
                    )
                }
            }
            return true
        } catch {
            return false
        }
    }

    private static func pow10(_ scale: Int) -> Int64 {
        (0..<max(0, scale)).reduce(Int64(1)) { value, _ in value * 10 }
    }

    private var isRecurringMode: Bool {
        request.mode == .monthlyExpense || request.mode == .periodicExpense || request.mode == .salary
    }

    private var normalizedFrequency: String {
        let value = frequency.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return value.isEmpty ? "monthly" : value
    }

    private var parsedOccurrenceDay: Int? {
        guard normalizedFrequency != "weekly" else { return nil }
        return Int(occurrenceDayText.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    private var parsedOccurrenceWeekday: Int? {
        guard normalizedFrequency == "weekly" else { return nil }
        return Int(occurrenceWeekdayText.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    private let supportedFrequencies = ["weekly", "monthly", "quarterly", "semiannual", "annual"]
}

private struct OriginalTransactionEditorV2: View {
    let request: V2TransactionEditorRequest
    let onSaved: (SaveResultNotice) -> Void
    let onV2Save: (V2TransactionEditorDraft) -> Bool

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
        let recurrenceType = request.recurringTransactionID == nil ? nil : request.frequency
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
