import SwiftData
import SwiftUI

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
                    category: category.isEmpty ? nil : category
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
                _ = try MonthlyTransactionServiceV2(context: modelContext).create(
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
            }

            onSaved(.saved(AppStrings.text(.savedTitle)))
            dismiss()
        } catch {
            validationMessage = error.localizedDescription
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
