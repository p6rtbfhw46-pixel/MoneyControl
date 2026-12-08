import SwiftData
import SwiftUI

/// V2-only payment editor. It writes one atomic payment effect and never
/// creates legacy ExpensePayment or PaymentHistoryEntry entities.
struct PaymentEditorV2: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    let request: V2PaymentEditorRequest
    var onSaved: (SaveResultNotice) -> Void = { _ in }

    @State private var amountText: String
    @State private var validationMessage: String?

    init(
        request: V2PaymentEditorRequest,
        onSaved: @escaping (SaveResultNotice) -> Void = { _ in }
    ) {
        self.request = request
        self.onSaved = onSaved
        _amountText = State(initialValue: Self.displayAmount(
            minorUnits: request.initialAmountMinorUnits,
            scale: request.minorUnitScale
        ))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text(request.title)
                        .font(.headline)
                    TextField("Valor", text: $amountText)
                        .keyboardType(.decimalPad)
                }

                Text(
                    "Disponível: " + Self.displayAmount(
                        minorUnits: request.remainingAmountMinorUnits,
                        scale: request.minorUnitScale
                    )
                )
                .foregroundStyle(.secondary)

                if request.latestEffectID != nil {
                    Section {
                        Button("Reverter último pagamento", role: .destructive) {
                            reverseLatestPayment()
                        }
                    }
                }

                if let validationMessage {
                    Text(validationMessage)
                        .foregroundStyle(.red)
                }
            }
            .navigationTitle("Pagamento")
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
        guard let value = Decimal(string: amountText.replacingOccurrences(of: ",", with: ".")),
              value > 0 else {
            validationMessage = AppStrings.text(.fillValue)
            return
        }

        let money = MoneyV2Value(
            decimalValue: value,
            currencyCode: request.currencyCode,
            minorUnitScale: request.minorUnitScale
        )
        guard money.minorUnits <= request.remainingAmountMinorUnits else {
            validationMessage = "O valor excede o montante em falta."
            return
        }

        do {
            try PaymentServiceV2(context: modelContext).recordPayment(
                transactionID: request.transactionID,
                accountID: request.accountID,
                amountMinorUnits: money.minorUnits,
                operationID: request.operationID,
                effectID: request.effectID
            )
            onSaved(.saved(AppStrings.text(.savedTitle)))
            dismiss()
        } catch {
            validationMessage = error.localizedDescription
        }
    }

    private func reverseLatestPayment() {
        guard let effectID = request.latestEffectID else { return }
        do {
            try MonthlyTransactionServiceV2(context: modelContext).reversePayment(effectID: effectID)
            onSaved(.saved("Pagamento revertido."))
            dismiss()
        } catch {
            validationMessage = error.localizedDescription
        }
    }

    private static func displayAmount(minorUnits: Int64, scale: Int) -> String {
        NSDecimalNumber(
            decimal: Decimal(minorUnits) / Decimal((0..<max(0, scale)).reduce(Int64(1)) { value, _ in value * 10 })
        ).stringValue
    }
}
