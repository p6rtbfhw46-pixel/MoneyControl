import SwiftData
import SwiftUI

/// V2 equivalent of the original PaymentAmountPicker. The presentation is
/// intentionally kept rich; only the commands and read data come from V2.
struct PaymentEditorV2: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query private var accounts: [SpendAccountV2]
    @Query private var paymentHistory: [PaymentHistoryEntryV2]

    let request: V2PaymentEditorRequest
    var onSaved: (SaveResultNotice) -> Void = { _ in }

    @State private var selectedAmount: Double
    @State private var paidAmount: Double
    @State private var paymentNote = ""
    @State private var selectedAccountID: UUID?
    @State private var showingAccounts = false
    @State private var showingQuickPayment = false
    @State private var closesPlanningOnSave = false
    @State private var validationMessage: String?
    @State private var pendingHistoryEffectID: String?
    @State private var showingFuturePaymentConfirmation = false
    @State private var confirmedFuturePayment = false
    @State private var showingCloseBudgetConfirmation = false

    init(
        request: V2PaymentEditorRequest,
        onSaved: @escaping (SaveResultNotice) -> Void = { _ in }
    ) {
        let id = request.transactionID
        _paymentHistory = Query(filter: #Predicate<PaymentHistoryEntryV2> { $0.transactionID == id }, sort: \.paidAt, order: .reverse)
        self.request = request
        self.onSaved = onSaved
        _selectedAmount = State(initialValue: 0)
        _paidAmount = State(initialValue: Self.doubleAmount(request.paidAmountMinorUnits, scale: request.minorUnitScale))
        _selectedAccountID = State(initialValue: request.accountID)
    }

    private var totalAmount: Double {
        paidAmount + Self.doubleAmount(request.remainingAmountMinorUnits, scale: request.minorUnitScale)
    }

    private var remainingAfterEntry: Double {
        let entry = MoneyV2Value(legacyDouble: selectedAmount, currencyCode: request.currencyCode,
                                 minorUnitScale: request.minorUnitScale)
        return Self.doubleAmount(max(0, request.remainingAmountMinorUnits - entry.minorUnits),
                                 scale: request.minorUnitScale)
    }

    private var remainingAmount: Double {
        max(totalAmount - paidAmount, 0)
    }

    private var progress: Double {
        guard totalAmount > 0 else { return 0 }
        return min(max(paidAmount / totalAmount, 0), 1)
    }

    private var isHistoryOnly: Bool {
        remainingAmount <= 0
    }

    private var visibleHistory: [PaymentHistoryEntryV2] {
        paymentHistory
    }

    private var selectedAccountName: String {
        accounts.first { $0.id == (selectedAccountID ?? request.accountID) }?.name ?? AppStrings.text(.account)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    summaryCard

                    if remainingAmount > 0 {
                        accountSection
                        quickPaymentSection

                        paymentCard {
                            MoneyAmountPicker(
                                title: AppStrings.text(.amountToPay),
                                amount: $selectedAmount,
                                maximumAmount: 1_000_000,
                                footerAmount: remainingAfterEntry,
                                onConfirm: save
                            )
                        }

                        paymentCard(title: AppStrings.text(.paymentNote)) {
                            TextField(
                                AppStrings.text(.paymentNotePlaceholder),
                                text: $paymentNote,
                                axis: .vertical
                            )
                            .textFieldStyle(.plain)
                            .lineLimit(2...4)
                            .padding(12)
                            .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 12))
                            .overlay {
                                RoundedRectangle(cornerRadius: 12)
                                    .stroke(AppPalette.separator, lineWidth: 1)
                            }
                        }
                    }

                    Text("\(AppStrings.text(.total)): \((paidAmount + selectedAmount).currencyText)")
                        .font(.headline)
                        .foregroundStyle(AppPalette.background)

                    historySection

                }
                .padding()
            }
            .background(AppPalette.appBackground.ignoresSafeArea())
            .navigationTitle(isHistoryOnly ? AppStrings.text(.paymentHistory) : AppStrings.text(.pay))
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(AppPalette.appBackground, for: .navigationBar)
            .tint(AppPalette.primary)
            .validationToast($validationMessage)
            .toolbar {
                if isHistoryOnly {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(AppStrings.text(.back)) { dismiss() }
                    }
                } else {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(AppStrings.text(.cancel)) { dismiss() }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button(AppStrings.text(.save), action: save)
                    }
                }
            }
            .confirmationDialog(
                Self.localized("Apagar pagamento?", "Delete payment?"),
                isPresented: Binding(
                    get: { pendingHistoryEffectID != nil },
                    set: { if !$0 { pendingHistoryEffectID = nil } }
                ),
                titleVisibility: .visible
            ) {
                Button(AppStrings.text(.delete), role: .destructive) {
                    reverseHistoryEntry()
                }
                Button(AppStrings.text(.cancel), role: .cancel) { pendingHistoryEffectID = nil }
            }
            .confirmationDialog(
                Self.localized("Pagamento futuro", "Future payment"),
                isPresented: $showingFuturePaymentConfirmation,
                titleVisibility: .visible
            ) {
                Button(Self.localized("Continuar", "Continue")) {
                    confirmedFuturePayment = true
                    save()
                }
                Button(AppStrings.text(.cancel), role: .cancel) {}
            } message: {
                Text(Self.localized(
                    "Está a registar um pagamento para \(request.scheduledDate.formatted(date: .long, time: .omitted)).",
                    "You are recording a payment for \(request.scheduledDate.formatted(date: .long, time: .omitted))."
                ))
            }
            .confirmationDialog(
                Self.localized("Fechar orçamento?", "Close budget?"),
                isPresented: $showingCloseBudgetConfirmation,
                titleVisibility: .visible
            ) {
                Button(AppStrings.text(.closeBudgetWithConsumedValue)) {
                    closeBudgetWithConsumedValue()
                }
                Button(AppStrings.text(.cancel), role: .cancel) {}
            } message: {
                Text(Self.localized(
                    "O valor orçamentado será ajustado ao total já pago neste movimento.",
                    "The budgeted amount will be adjusted to the total already paid for this transaction."
                ))
            }
        }
    }

    private var summaryCard: some View {
        HStack(spacing: 14) {
            TransactionBrandIconView(
                brandIconURL: request.brandIconURL,
                brandDomain: request.brandDomain,
                fallbackSystemName: ExpenseTypeIcon.name(for: request.expenseName ?? request.title),
                color: AppPalette.primary,
                background: AppPalette.primary.opacity(0.10),
                size: 30
            )
            .frame(width: 76, height: 76)
            .background(AppPalette.primary.opacity(0.10), in: RoundedRectangle(cornerRadius: 14))

            VStack(alignment: .leading, spacing: 8) {
                Text(request.title)
                    .font(.title3.weight(.bold))
                    .foregroundStyle(AppPalette.background)
                    .lineLimit(2)
                if let destination = request.savingDestinationName {
                    Text(destination)
                        .font(.subheadline)
                        .foregroundStyle(AppPalette.mutedText)
                }
                if let description = request.incomeDescription, !description.isEmpty {
                    Text(description)
                        .font(.subheadline)
                        .foregroundStyle(AppPalette.mutedText)
                }
                Text("\(AppStrings.text(.paid)): \(paidAmount.currencyText) \(AppStrings.text(.ofAmount)) \(totalAmount.currencyText)")
                    .font(.subheadline)
                    .foregroundStyle(AppPalette.mutedText)
                ProgressView(value: progress).tint(AppPalette.background)
                HStack {
                    Text(paidAmount.currencyText)
                    Spacer()
                    Text(totalAmount.currencyText)
                }
                .font(.caption.weight(.medium))
                .foregroundStyle(AppPalette.mutedText)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 16))
        .shadow(color: AppPalette.background.opacity(0.05), radius: 10, y: 5)
    }

    private var accountSection: some View {
        CollapsiblePaymentCard(title: "\(AppStrings.text(.account)) - \(selectedAccountName)", isExpanded: $showingAccounts) {
            if accounts.isEmpty {
                Text(Self.localized("Não existem contas disponíveis.", "No accounts are available."))
                    .foregroundStyle(AppPalette.mutedText)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(accounts.sorted { $0.name < $1.name }) { account in
                            Button {
                                selectedAccountID = account.id
                            } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    Label {
                                        Text(account.name)
                                    } icon: {
                                        TransactionBrandIconView(brandIconURL: account.brand.url, brandDomain: account.brand.domain,
                                            fallbackSystemName: account.iconName, color: .primary, background: .clear, size: 24)
                                    }
                                        .font(.subheadline.weight(.semibold))
                                        .lineLimit(1)
                                    Text(Self.displayAmount(account.currentBalanceMinorUnits, scale: account.minorUnitScale))
                                        .font(.caption)
                                }
                                .foregroundStyle(selectedAccountID == account.id ? AppPalette.surface : AppPalette.background)
                                .frame(width: 174, height: 64, alignment: .leading)
                                .padding(.horizontal, 12)
                                .background(selectedAccountID == account.id ? AppPalette.background : AppPalette.surface, in: RoundedRectangle(cornerRadius: 14))
                                .overlay { RoundedRectangle(cornerRadius: 14).stroke(AppPalette.separator) }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }

    private var quickPaymentSection: some View {
        CollapsiblePaymentCard(title: AppStrings.text(.quickPayment), isExpanded: $showingQuickPayment) {
            VStack(spacing: 12) {
                HStack(spacing: 12) {
                    Button {
                        selectedAmount = remainingAmount
                        save()
                    } label: {
                        Label(AppStrings.text(.payFullAmount), systemImage: "checkmark.circle.fill")
                            .font(.headline)
                            .foregroundStyle(AppPalette.surface)
                            .frame(maxWidth: .infinity, minHeight: 74)
                            .background(AppPalette.background, in: RoundedRectangle(cornerRadius: 12))
                    }
                    .buttonStyle(.plain)

                    if paidAmount > 0, paidAmount < totalAmount {
                        Button {
                            showingCloseBudgetConfirmation = true
                        } label: {
                            Label(AppStrings.text(.closeBudgetWithConsumedValue), systemImage: "checkmark.seal.fill")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(AppPalette.background)
                                .lineLimit(2)
                                .minimumScaleFactor(0.8)
                                .frame(maxWidth: .infinity, minHeight: 74)
                                .padding(.horizontal, 12)
                                .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 12))
                                .overlay {
                                    RoundedRectangle(cornerRadius: 12)
                                        .stroke(AppPalette.mediumBlue.opacity(0.35), lineWidth: 1)
                                }
                        }
                        .buttonStyle(.plain)
                    }
                }

                Divider()

                ClosePlanningOnSaveRowV2(isSelected: $closesPlanningOnSave)
            }
        }
    }

    private var historySection: some View {
        Group {
            if !visibleHistory.isEmpty {
                paymentCard(title: AppStrings.text(.paymentHistory)) {
                    ForEach(visibleHistory) { entry in
                        HStack {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(Self.displayAmount(entry.amountMinorUnits, scale: request.minorUnitScale))
                                    .font(.subheadline.bold())
                                Text(entry.paidAt.formatted(date: .abbreviated, time: .omitted))
                                    .font(.caption)
                                    .foregroundStyle(AppPalette.mutedText)
                                if let note = entry.note, !note.isEmpty {
                                    Text(note).font(.caption).foregroundStyle(AppPalette.mutedText)
                                }
                            }
                            Spacer()
                            Button(role: .destructive) {
                                pendingHistoryEffectID = entry.effectID
                            } label: {
                                Image(systemName: "trash")
                            }
                            .accessibilityLabel(AppStrings.text(.delete))
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
        }
    }

    private func paymentCard<Content: View>(title: String? = nil, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            if let title {
                Text(title).font(.subheadline.bold()).foregroundStyle(AppPalette.background)
            }
            content()
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 16))
        .shadow(color: AppPalette.background.opacity(0.04), radius: 8, y: 4)
    }

    private func save() {
        guard selectedAmount > 0 else {
            validationMessage = AppStrings.text(.fillValue)
            return
        }
        if Calendar.current.startOfDay(for: request.scheduledDate) > Calendar.current.startOfDay(for: .now) && !confirmedFuturePayment {
            showingFuturePaymentConfirmation = true
            return
        }
        let money = MoneyV2Value(legacyDouble: selectedAmount, currencyCode: request.currencyCode, minorUnitScale: request.minorUnitScale)
        guard money.minorUnits <= request.remainingAmountMinorUnits else {
            validationMessage = Self.localized(
                "O valor excede o montante em falta.",
                "The amount exceeds the remaining balance."
            )
            return
        }
        let accountID = selectedAccountID ?? request.accountID

        do {
            try PaymentServiceV2(context: modelContext).recordPayment(
                transactionID: request.transactionID,
                accountID: accountID,
                amountMinorUnits: money.minorUnits,
                operationID: request.operationID,
                effectID: request.effectID,
                note: paymentNote.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : paymentNote
            )

            let totalPaidAfterSaving = request.paidAmountMinorUnits + money.minorUnits
            let plannedAmount = request.paidAmountMinorUnits + request.remainingAmountMinorUnits
            if closesPlanningOnSave, totalPaidAfterSaving < plannedAmount {
                try MonthlyTransactionServiceV2(context: modelContext).closeBudgetWithConsumedValue(
                    transactionID: request.transactionID,
                    consumedAmountMinorUnits: totalPaidAfterSaving,
                    operationID: "close-budget-on-save::\(request.operationID)"
                )
            }

            onSaved(.saved(AppStrings.text(.savedTitle)))
            dismiss()
        } catch {
            validationMessage = error.localizedDescription
        }
    }

    private func reverseHistoryEntry() {
        guard let effectID = pendingHistoryEffectID else { return }
        do {
            try MonthlyTransactionServiceV2(context: modelContext).reversePayment(effectID: effectID)
            pendingHistoryEffectID = nil
            onSaved(.saved(Self.localized("Pagamento revertido.", "Payment reversed.")))
        } catch {
            validationMessage = error.localizedDescription
        }
    }

    private func closeBudgetWithConsumedValue() {
        let consumed = MoneyV2Value(
            legacyDouble: paidAmount,
            currencyCode: request.currencyCode,
            minorUnitScale: request.minorUnitScale
        )
        guard consumed.minorUnits > 0, consumed.minorUnits < request.remainingAmountMinorUnits + request.paidAmountMinorUnits else {
            return
        }

        do {
            try MonthlyTransactionServiceV2(context: modelContext).closeBudgetWithConsumedValue(
                transactionID: request.transactionID,
                consumedAmountMinorUnits: consumed.minorUnits,
                operationID: "close-budget::\(request.operationID)"
            )
            onSaved(.saved(AppStrings.text(.savedTitle)))
            dismiss()
        } catch {
            validationMessage = error.localizedDescription
        }
    }

    private static func localized(_ portuguese: String, _ english: String) -> String {
        AppStrings.currentLanguage == .portuguese ? portuguese : english
    }

    private static func doubleAmount(_ minorUnits: Int64, scale: Int) -> Double {
        NSDecimalNumber(decimal: Decimal(minorUnits) / Decimal((0..<max(0, scale)).reduce(Int64(1)) { value, _ in value * 10 })).doubleValue
    }

    private static func displayAmount(_ minorUnits: Int64, scale: Int) -> String {
        doubleAmount(minorUnits, scale: scale).currencyText
    }
}

private struct ClosePlanningOnSaveRowV2: View {
    @Binding var isSelected: Bool

    var body: some View {
        Button {
            isSelected.toggle()
        } label: {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: isSelected ? "checkmark.square.fill" : "square")
                    .font(.title3)
                    .foregroundStyle(isSelected ? AppPalette.positive : AppPalette.mutedText)

                VStack(alignment: .leading, spacing: 4) {
                    Text(AppStrings.text(.closePlanningOnSave))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppPalette.background)

                    Text(AppStrings.text(.closePlanningOnSaveDescription))
                        .font(.caption)
                        .foregroundStyle(AppPalette.mutedText)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

private struct CollapsiblePaymentCard<Content: View>: View {
    let title: String
    @Binding var isExpanded: Bool
    let content: Content

    init(title: String, isExpanded: Binding<Bool>, @ViewBuilder content: () -> Content) {
        self.title = title
        self._isExpanded = isExpanded
        self.content = content()
    }

    var body: some View {
        DisclosureGroup(isExpanded: $isExpanded) {
            content.padding(.top, 10)
        } label: {
            Text(title)
                .font(.subheadline.bold())
                .foregroundStyle(AppPalette.background)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .tint(AppPalette.background)
        .padding(12)
        .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 16))
        .shadow(color: AppPalette.background.opacity(0.04), radius: 8, y: 4)
    }
}
