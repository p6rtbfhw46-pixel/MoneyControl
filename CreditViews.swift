//
//  CreditViews.swift
//  MoneyControl
//

import Charts
import SwiftData
import SwiftUI

extension Notification.Name {
    static let creditsDidChange = Notification.Name("SpendWiseCreditsDidChange")
}

private extension ManagementV2AssetRow {
    var creditStatus: CreditStatus { CreditStatus(rawValue: status) ?? .active }
    var type: CreditType { CreditType(rawValue: creditType ?? "") ?? .other }
    var displayName: String {
        let detail = details?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return detail.isEmpty ? name : "\(name) - \(detail)"
    }
    var creditLimit: Double? {
        limitOrTargetMinorUnits.map {
            NSDecimalNumber(decimal: MoneyV2Value(minorUnits: $0, currencyCode: currencyCode, minorUnitScale: 2).decimalValue).doubleValue
        }
    }
}

struct CreditsSettingsView: View {
    var initialAccountID: UUID? = nil
    @State private var openedInitialAccount = false
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.modelContext) private var modelContext
    private var creditAccounts: [ManagementV2AssetRow] { v2ViewModel?.rows ?? [] }
    @State private var editorRequest: CreditEditorRequest?
    @State private var selectedCredit: ManagementV2AssetRow?
    @State private var showsSettled = false
    @State private var v2ViewModel: CreditAccountsV2ViewModel?

    private var visibleCredits: [ManagementV2AssetRow] {
        creditAccounts
            .filter { showsSettled || $0.creditStatus == .active }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if horizontalSizeClass == .compact {
                    creditsHeroImage
                }

                if creditAccounts.contains(where: { $0.creditStatus == .settled }) {
                    Toggle(CreditStrings.text(.showSettled), isOn: $showsSettled)
                        .font(.subheadline.weight(.semibold))
                        .tint(AppPalette.primary)
                        .padding(.horizontal, 4)
                }

                if visibleCredits.isEmpty {
                    ContentUnavailableView(
                        CreditStrings.text(.emptyTitle),
                        systemImage: "creditcard",
                        description: Text(CreditStrings.text(.addCredit))
                    )
                    .foregroundStyle(AppPalette.background)
                    .frame(maxWidth: .infinity, minHeight: 240)
                } else {
                    ForEach(visibleCredits) { credit in
                        Button {
                            selectedCredit = credit
                        } label: {
                            CreditSummaryCard(
                                credit: credit,
                                variation: NSDecimalNumber(decimal: v2ViewModel?.variations[credit.id] ?? 0).doubleValue
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }

                Button {
                    editorRequest = CreditEditorRequest()
                } label: {
                    Label(CreditStrings.text(.addCredit), systemImage: "plus.circle.fill")
                        .font(.headline.weight(.semibold))
                        .foregroundStyle(AppPalette.surface)
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .background(AppPalette.background, in: RoundedRectangle(cornerRadius: 16))
                }
                .buttonStyle(.plain)
            }
            .padding()
        }
        .background(AppPalette.appBackground)
        .task {
            let viewModel = CreditAccountsV2ViewModel(context: modelContext)
            viewModel.reload(variationMonth: .now)
            v2ViewModel = viewModel
            if let initialAccountID, !openedInitialAccount {
                openedInitialAccount = true
                selectedCredit = visibleCredits.first { $0.id == initialAccountID }
            }
        }
        .sheet(item: $editorRequest, onDismiss: reload) { request in
            CreditEditor(request: request)
        }
        .sheet(item: $selectedCredit, onDismiss: reload) { credit in
            CreditAccountV2DetailView(accountID: credit.id)
        }
    }

    private func reload() {
        v2ViewModel?.reload(variationMonth: .now)
        NotificationCenter.default.post(name: .creditsDidChange, object: nil)
    }

    private var creditsHeroImage: some View {
        Image(AppStrings.currentLanguage == .portuguese ? "CreditHero" : "CreditHeroEnglish")
            .resizable()
            .scaledToFit()
            .frame(maxWidth: .infinity)
            .clipShape(RoundedRectangle(cornerRadius: 22))
            .shadow(color: AppPalette.background.opacity(0.10), radius: 12, y: 6)
    }
}

private struct CreditSummaryCard: View {
    let credit: ManagementV2AssetRow
    let variation: Double
    private var balance: Double { NSDecimalNumber(decimal: credit.balance.decimalValue).doubleValue }
    private var usedRatio: Double? {
        guard let limit = credit.creditLimit, limit > 0 else { return nil }
        return min(max(balance / limit, 0), 1)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: credit.type.iconName)
                    .font(.title2)
                    .foregroundStyle(AppPalette.background)
                    .frame(width: 46, height: 46)
                    .background(AppPalette.mintSurface, in: Circle())

                VStack(alignment: .leading, spacing: 4) {
                    Text(credit.displayName)
                        .font(.headline.bold())
                        .foregroundStyle(AppPalette.background)
                    Text(credit.type.title)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppPalette.mutedText)
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 4) {
                    Text(balance.currencyText)
                        .font(.title3.bold())
                        .foregroundStyle(AppPalette.background)
                    Text(CreditStrings.text(.debt))
                        .font(.caption)
                        .foregroundStyle(AppPalette.mutedText)
                }
            }

            HStack {
                Text(variation <= 0 ? "↓ \(abs(variation).currencyText)" : "↑ \(variation.currencyText)")
                    .font(.subheadline.bold())
                    .foregroundStyle(variation <= 0 ? AppPalette.positive : AppPalette.primary)
                Text(AppStrings.text(.month).lowercased())
                    .font(.caption)
                    .foregroundStyle(AppPalette.mutedText)
                Spacer()
                if credit.creditStatus == .settled {
                    Text(credit.creditStatus.title)
                        .font(.caption.bold())
                        .foregroundStyle(AppPalette.positive)
                }
            }

            if let limit = credit.creditLimit, let usedRatio {
                VStack(alignment: .leading, spacing: 6) {
                    ProgressView(value: usedRatio)
                        .tint(usedRatio >= 0.8 ? AppPalette.primary : AppPalette.secondary)
                    HStack {
                        Text("\(balance.currencyText) / \(limit.currencyText)")
                        Spacer()
                        Text(usedRatio.formatted(.percent.precision(.fractionLength(0))))
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppPalette.mutedText)
                }
            }
        }
        .padding(16)
        .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 22))
        .shadow(color: AppPalette.background.opacity(0.08), radius: 12, y: 6)
    }
}

struct CreditEditorRequest: Identifiable {
    let id = UUID()
    var accountID: UUID? = nil
}

struct CreditEditor: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @State private var currencyCode: String?

    let request: CreditEditorRequest
    var onDelete: (() -> Void)? = nil

    @State private var name = ""
    @State private var details = ""
    @State private var type: CreditType = .creditCard
    @State private var currentDebt = 0.0
    @State private var creditLimit = 0.0
    @State private var status: CreditStatus = .active
    @State private var validationMessage: String?
    @State private var showsDeleteConfirmation = false
    @State private var isCreditLimitExpanded = false
    @State private var saveNotice: SaveResultNotice?

    private var isEditing: Bool { request.accountID != nil }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    creditTypePicker
                    .tutorialField(.newCreditType)

                    if type == .other {
                        TextField(CreditStrings.text(.creditName), text: $name)
                            .foregroundStyle(AppPalette.background)
                            .tint(AppPalette.primary)
                    }

                    TextField(CreditStrings.text(.creditDescription), text: $details)
                        .foregroundStyle(AppPalette.background)
                        .tint(AppPalette.primary)

                    if isEditing {
                        Toggle(CreditStrings.text(.active), isOn: Binding(
                            get: { status == .active },
                            set: { status = $0 ? .active : .settled }
                        ))
                        .tint(AppPalette.primary)
                    }
                }
                .listRowBackground(AppPalette.surface)

                Section {
                    if !isEditing {
                        MoneyAmountPicker(title: CreditStrings.text(.currentDebt), amount: $currentDebt, maximumAmount: 1_000_000, onConfirm: save)
                        .tutorialField(.newCreditDebt)
                        MoneyAmountPicker(title: "\(CreditStrings.text(.creditLimit)) · \(CreditStrings.text(.optionalLimit))", amount: $creditLimit, maximumAmount: 1_000_000, onConfirm: save)
                        .tutorialField(.newCreditLimit)
                    } else {
                        creditLimitDisclosure
                    }
                }
                .listRowBackground(AppPalette.surface)

                if isEditing {
                    Section {
                        Button(role: .destructive) {
                            showsDeleteConfirmation = true
                        } label: {
                            Label(CreditStrings.text(.deleteCredit), systemImage: "trash")
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .background(AppPalette.destructive, in: RoundedRectangle(cornerRadius: 14))
                        }
                        .buttonStyle(.plain)
                    }
                    .listRowBackground(AppPalette.appBackground)
                }
            }
            .scrollContentBackground(.hidden)
            .background(AppPalette.appBackground)
            .tutorialForm(.manageDebt, eligible: !isEditing)
            .navigationTitle(isEditing ? CreditStrings.text(.editCredit) : CreditStrings.text(.newCredit))
            .toolbarBackground(AppPalette.appBackground, for: .navigationBar)
            .toolbarColorScheme(.light, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(AppStrings.text(.cancel)) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(AppStrings.text(.save), action: save)
                }
            }
            .onAppear(perform: loadInitialValues)
            .alert(CreditStrings.text(.deleteCreditTitle), isPresented: $showsDeleteConfirmation) {
                Button(AppStrings.text(.cancel), role: .cancel) {}
                Button(AppStrings.text(.delete), role: .destructive, action: deleteCredit)
            } message: {
                Text(CreditStrings.text(.deleteCreditMessage))
            }
            .validationToast($validationMessage)
            .saveResultAlert($saveNotice, onDismiss: dismiss.callAsFunction)
        }
    }

    private var creditTypePicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(CreditType.allCases) { creditType in
                    creditTypeCard(creditType)
                }
            }
            .padding(.horizontal, 2)
        }
    }

    private func creditTypeCard(_ creditType: CreditType) -> some View {
        let isSelected = type == creditType

        return Button {
            type = creditType
            if creditType != .other {
                name = creditType.title
            } else {
                name = ""
            }
        } label: {
            VStack(spacing: 8) {
                ZStack(alignment: .topTrailing) {
                    Image(systemName: creditType.iconName)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(isSelected ? AppPalette.positive : AppPalette.background)
                        .frame(width: 46, height: 46)
                        .background(isSelected ? AppPalette.positive.opacity(0.12) : AppPalette.appBackground, in: Circle())

                    if isSelected {
                        Image(systemName: "checkmark")
                            .font(.caption.bold())
                            .foregroundStyle(AppPalette.surface)
                            .frame(width: 22, height: 22)
                            .background(AppPalette.positive, in: Circle())
                            .offset(x: 8, y: -8)
                    }
                }

                Text(creditType.title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(isSelected ? AppPalette.positive : AppPalette.background)
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.75)
                    .frame(maxWidth: .infinity)
            }
            .padding(.vertical, 10)
            .padding(.horizontal, 6)
            .frame(width: 112)
            .frame(minHeight: 104)
            .background(isSelected ? AppPalette.positive.opacity(0.08) : AppPalette.appBackground, in: RoundedRectangle(cornerRadius: 14))
            .overlay {
                RoundedRectangle(cornerRadius: 14)
                    .stroke(isSelected ? AppPalette.positive.opacity(0.55) : AppPalette.separator, lineWidth: isSelected ? 1.5 : 1)
            }
        }
        .buttonStyle(.plain)
    }

    private func loadInitialValues() {
        guard let id = request.accountID, currencyCode == nil else { return }
        do {
            guard let credit = try CreditAccountV2Repository(context: modelContext).account(id: id) else {
                throw AssetAccountServiceV2Error.accountNotFound
            }
            name = credit.name
            details = credit.details ?? ""
            type = CreditType(rawValue: credit.creditType) ?? .other
            creditLimit = credit.creditLimitMinorUnits.map {
                NSDecimalNumber(decimal: MoneyV2Value(minorUnits: $0, currencyCode: credit.currencyCode, minorUnitScale: 2).decimalValue).doubleValue
            } ?? 0
            status = CreditStatus(rawValue: credit.status) ?? .active
            currencyCode = credit.currencyCode
        } catch { validationMessage = error.localizedDescription }
    }

    private var creditLimitDisclosure: some View {
        VStack(spacing: 10) {
            Button {
                withAnimation(.snappy) {
                    isCreditLimitExpanded.toggle()
                }
            } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(CreditStrings.text(.creditLimit))
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(AppPalette.background)
                        Text(creditLimit > 0 ? creditLimit.currencyText : CreditStrings.text(.optionalLimit))
                            .font(.caption)
                            .foregroundStyle(AppPalette.mutedText)
                    }

                    Spacer()

                    Image(systemName: "chevron.down")
                        .font(.caption.bold())
                        .foregroundStyle(AppPalette.mutedText)
                        .rotationEffect(.degrees(isCreditLimitExpanded ? 180 : 0))
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if isCreditLimitExpanded {
                MoneyAmountPicker(
                    title: "\(CreditStrings.text(.creditLimit)) · \(CreditStrings.text(.optionalLimit))",
                    amount: $creditLimit,
                    maximumAmount: 1_000_000,
                    onConfirm: save
                )
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
    }

    private func save() {
        validationMessage = nil
        let rawName = type == .other ? name : type.title
        let trimmedName = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedDetails = details.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !trimmedName.isEmpty else {
            validationMessage = CreditStrings.text(.fillCreditName)
            return
        }

        guard currentDebt > 0 || type == .creditCard || isEditing else {
            validationMessage = CreditStrings.text(.fillCreditValue)
            return
        }

        let currency = currencyCode ?? (AppPreferences.selectedCurrencyCode.isEmpty ? "EUR" : AppPreferences.selectedCurrencyCode)
        let limit = creditLimit > 0
            ? MoneyV2Value(legacyDouble: creditLimit, currencyCode: currency, minorUnitScale: 2).minorUnits : nil
        let service = AssetAccountServiceV2(context: modelContext)
        do {
            if let id = request.accountID {
                guard currencyCode != nil else { return }
                try service.updateCreditAccount(id: id, name: trimmedName, details: trimmedDetails.isEmpty ? nil : trimmedDetails,
                    creditType: type.rawValue, creditLimitMinorUnits: limit, status: status.rawValue,
                    operationID: "credit-editor-update::\(UUID().uuidString)")
            } else {
                let opening = MoneyV2Value(legacyDouble: currentDebt, currencyCode: currency, minorUnitScale: 2)
                _ = try service.createCreditAccount(name: trimmedName, initialDebtMinorUnits: opening.minorUnits,
                    currencyCode: currency, details: trimmedDetails.isEmpty ? nil : trimmedDetails,
                    creditType: type.rawValue, creditLimitMinorUnits: limit, status: status.rawValue)
            }
            SaveResultNoticeCenter.shared.show(.saved(String(
                format: AppStrings.text(isEditing ? .creditUpdatedMessage : .creditCreatedMessage), trimmedName)))
            dismiss()
        } catch {
            modelContext.rollback()
            validationMessage = error.localizedDescription
        }
    }

    private func deleteCredit() {
        guard let id = request.accountID else { return }
        do {
            try AssetAccountServiceV2(context: modelContext).deleteCreditAccount(id: id,
                operationID: "credit-editor-delete::\(UUID().uuidString)", confirmed: true)
            onDelete?()
            dismiss()
        } catch { validationMessage = error.localizedDescription }
    }
}

private extension CreditAccountV2Presentation {
    var creditStatus: CreditStatus { CreditStatus(rawValue: status) ?? .active }
    var type: CreditType { CreditType(rawValue: creditType) ?? .other }
    var creditLimit: Double? { creditLimitMinorUnits.map { amount($0) } }
    var displayName: String {
        let detail = details?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return detail.isEmpty ? name : "\(name) - \(detail)"
    }
}

private extension CreditMovementV2Presentation {
    var movementKind: CreditMovementKind {
        if kind == "expense" || kind == "purchase" { return .debtIncrease }
        return CreditMovementKind(rawValue: kind) ?? .adjustment
    }
    var balanceEffect: Double {
        NSDecimalNumber(decimal: MoneyV2Value(minorUnits: amountMinorUnits, currencyCode: currencyCode, minorUnitScale: 2).decimalValue).doubleValue
    }
    var signedAmountText: String { (amountMinorUnits > 0 ? "+" : "") + balanceEffect.currencyText }
}

struct CreditDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    let credit: CreditAccountV2Presentation
    let viewModel: CreditDetailV2ViewModel

    @State private var filteredMovements: [CreditMovementV2Presentation] = []
    @State private var positiveMovementTotal: Double = 0
    @State private var negativeMovementTotal: Double = 0
    @State private var nextOffset = 0
    @State private var hasMore = true
    @State private var creditEditorRequest: CreditEditorRequest?
    @State private var movementEditorRequest: CreditMovementEditorRequest?
    @State private var isEvolutionExpanded = false
    @State private var isPaymentEstimateExpanded = false
    @State private var selectedMovementYear = Calendar.current.component(.year, from: Date())
    @State private var selectedMovementMonth: Int? = Calendar.current.component(.month, from: Date())
    @State private var selectedCreditUsageID: String?
    private var balance: Double { credit.amount(credit.balanceMinorUnits) }
    private var monthStart: Date { Date().monthStart }
    private var monthIncrease: Double { credit.amount(credit.monthIncreaseMinorUnits) }
    private var monthPaid: Double { credit.amount(credit.monthPaidMinorUnits) }
    private var monthVariation: Double { credit.amount(credit.monthVariationMinorUnits) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    debtHeader
                    if credit.creditLimit != nil { limitCard }
                    monthSummaryCard
                    if !balancePoints.isEmpty { evolutionCard }
                    if !paymentEstimatePoints.isEmpty { paymentEstimateCard }
                    settledSuggestion
                    addMovementButton
                    movementsSection
                }
                .padding()
            }
            .background(AppPalette.appBackground)
            .navigationTitle(credit.displayName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(AppPalette.appBackground, for: .navigationBar)
            .toolbarColorScheme(.light, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(AppStrings.text(.ok)) { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Button(CreditStrings.text(.addMovement), systemImage: "plus") {
                            movementEditorRequest = CreditMovementEditorRequest(credit: credit)
                        }
                        Button(CreditStrings.text(.editCredit), systemImage: "pencil") {
                            creditEditorRequest = CreditEditorRequest(accountID: credit.id)
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                    .accessibilityIdentifier("credit.detail.actions")
                }
            }
            .task { reloadRows() }
            .onChange(of: selectedMovementYear) { _, _ in reloadRows() }
            .onChange(of: selectedMovementMonth) { _, _ in reloadRows() }
            .onChange(of: selectedCreditUsageID) { _, _ in reloadRows() }
            .sheet(item: $creditEditorRequest, onDismiss: reload) { request in
                CreditEditor(request: request) {
                    dismiss()
                }
            }
            .sheet(item: $movementEditorRequest, onDismiss: reload) { request in
                CreditMovementEditor(request: request)
            }
        }
    }

    private var debtHeader: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(credit.displayName)
                .font(.title2.bold())
                .foregroundStyle(AppPalette.background)
            Text(balance.currencyText)
                .font(.system(size: 44, weight: .bold))
                .foregroundStyle(AppPalette.background)
                .lineLimit(1)
                .minimumScaleFactor(0.65)
            Text(CreditStrings.text(.debt))
                .font(.headline)
                .foregroundStyle(AppPalette.mutedText)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 24))
    }

    private var limitCard: some View {
        let limit = credit.creditLimit ?? 0
        let available = max(limit - balance, 0)
        let ratio = limit > 0 ? min(max(balance / limit, 0), 1) : 0

        return VStack(alignment: .leading, spacing: 10) {
            ProgressView(value: ratio)
                .tint(ratio >= 0.8 ? AppPalette.primary : AppPalette.secondary)
            infoRow(CreditStrings.text(.totalLimit), limit.currencyText)
            infoRow(CreditStrings.text(.usedValue), balance.currencyText)
            infoRow(CreditStrings.text(.availableValue), available.currencyText)
            infoRow(CreditStrings.text(.usedPercentage), ratio.formatted(.percent.precision(.fractionLength(0))))
        }
        .padding(16)
        .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 20))
    }

    private var monthSummaryCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(CreditStrings.text(.monthSummary))
                .font(.headline.bold())
                .foregroundStyle(AppPalette.background)
            summaryRow(CreditStrings.text(.currentDebt), balance.currencyText, AppPalette.background)
            summaryRow(CreditStrings.text(.newDebtThisMonth), "+\(monthIncrease.currencyText)", AppPalette.primary)
            summaryRow(CreditStrings.text(.paidThisMonth), "-\(monthPaid.currencyText)", AppPalette.positive)
            summaryRow(
                CreditStrings.text(.monthVariation),
                monthVariation <= 0 ? "↓ \(abs(monthVariation).currencyText)" : "↑ \(monthVariation.currencyText)",
                monthVariation <= 0 ? AppPalette.positive : AppPalette.primary
            )
        }
        .padding(16)
        .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 20))
    }

    private var evolutionCard: some View {
        collapsibleChartCard(
            title: CreditStrings.text(.debtEvolution),
            value: balance.currencyText,
            isExpanded: $isEvolutionExpanded
        ) {
            Chart(balancePoints) { point in
                LineMark(
                    x: .value(AppStrings.text(.month), point.monthLabel),
                    y: .value(CreditStrings.text(.debt), point.balance)
                )
                .foregroundStyle(AppPalette.background)

                PointMark(
                    x: .value(AppStrings.text(.month), point.monthLabel),
                    y: .value(CreditStrings.text(.debt), point.balance)
                )
                .foregroundStyle(AppPalette.primary)
            }
            .frame(height: 180)
        }
    }

    private var paymentEstimateCard: some View {
        collapsibleChartCard(
            title: CreditStrings.text(.paymentEstimateTrajectory),
            value: projectedBalanceAfterOneYear.currencyText,
            subtitle: "\(CreditStrings.text(.averageLastThreeMonths)): \(averageMonthlyPaymentLastThreeMonths.currencyText)",
            isExpanded: $isPaymentEstimateExpanded
        ) {
            Chart(paymentEstimatePoints) { point in
                LineMark(
                    x: .value(AppStrings.text(.month), point.monthLabel),
                    y: .value(CreditStrings.text(.debt), point.balance)
                )
                .foregroundStyle(AppPalette.positive)

                PointMark(
                    x: .value(AppStrings.text(.month), point.monthLabel),
                    y: .value(CreditStrings.text(.debt), point.balance)
                )
                .foregroundStyle(AppPalette.primary)
            }
            .frame(height: 180)
        }
    }

    @ViewBuilder
    private var settledSuggestion: some View {
        if balance <= 0.01 && credit.creditStatus == .active {
            VStack(alignment: .leading, spacing: 10) {
                Text(CreditStrings.text(.markSettledPrompt))
                    .font(.subheadline.bold())
                    .foregroundStyle(AppPalette.background)
                Button(CreditStrings.text(.markAsSettled)) {
                    settle()
                }
                .liquidGlassButtonStyle(prominent: true)
                .tint(AppPalette.positive)
            }
            .padding(16)
            .background(AppPalette.mintSurface, in: RoundedRectangle(cornerRadius: 18))
        }
    }

    private var addMovementButton: some View {
        Button {
            movementEditorRequest = CreditMovementEditorRequest(credit: credit)
        } label: {
            Label(CreditStrings.text(.movements), systemImage: "plus.circle.fill")
                .font(.headline.weight(.semibold))
                .foregroundStyle(AppPalette.surface)
                .frame(maxWidth: .infinity, minHeight: 52)
                .background(AppPalette.background, in: RoundedRectangle(cornerRadius: 16))
        }
        .buttonStyle(.plain)
    }

    private var movementsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(CreditStrings.text(.movements))
                .font(.headline.bold())
                .foregroundStyle(AppPalette.background)

            movementFilters
            movementKindFilter
            movementTotals

            if movementGroups.isEmpty {
                ContentUnavailableView(CreditStrings.text(.noMovements), systemImage: "list.bullet.rectangle")
                    .foregroundStyle(AppPalette.background)
                    .frame(maxWidth: .infinity, minHeight: 150)
            } else {
                ForEach(movementGroups) { group in
                    LazyVStack(alignment: .leading, spacing: 8) {
                        Text(group.month.monthTitle)
                            .font(.subheadline.bold())
                            .foregroundStyle(AppPalette.mutedText)
                        ForEach(group.movements) { movement in
                            CreditMovementRow(
                                movement: movement,
                                onEdit: { movementEditorRequest = CreditMovementEditorRequest(credit: credit, movement: movement) },
                                onDelete: { deleteMovement(movement) }
                            )
                            .onAppear { if movement.id == filteredMovements.last?.id { loadPage() } }
                        }
                    }
                }
            }
        }
        .padding(16)
        .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 20))
    }

    private var movementFilters: some View {
        HStack(spacing: 8) {
            movementFilterPicker(title: AppStrings.text(.year)) {
                Picker(AppStrings.text(.year), selection: $selectedMovementYear) {
                    ForEach(availableMovementYears, id: \.self) { year in
                        Text(year.formatted(.number.grouping(.never))).tag(year)
                    }
                }
            }

            movementFilterPicker(title: AppStrings.text(.month)) {
                Picker(AppStrings.text(.month), selection: $selectedMovementMonth) {
                    Text(AppStrings.text(.allMonths)).tag(Optional<Int>.none)
                    ForEach(1...12, id: \.self) { month in
                        Text(Date.monthName(forMonthNumber: month)).tag(Optional(month))
                    }
                }
            }
        }
    }

    private var movementKindFilter: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(CreditStrings.text(.movementUsageFilter))
                .font(.caption.weight(.semibold))
                .foregroundStyle(AppPalette.mutedText)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    movementKindButton(
                        title: AppStrings.text(.all),
                        iconName: "square.grid.2x2.fill",
                        color: AppPalette.background,
                        usageID: nil
                    )

                    ForEach(CreditAccountExpenseTypeOption.creditUsageOptions) { option in
                        movementKindButton(
                            title: option.name,
                            iconName: ExpenseTypeIcon.name(for: option.name),
                            color: option.category.color,
                            usageID: option.id
                        )
                    }
                }
            }
        }
    }

    private func movementKindButton(
        title: String,
        iconName: String,
        color: Color,
        usageID: String?
    ) -> some View {
        let isSelected = selectedCreditUsageID == usageID

        return Button {
            selectedCreditUsageID = usageID
        } label: {
            HStack(spacing: 6) {
                Image(systemName: iconName)
                    .foregroundStyle(isSelected ? AppPalette.surface : color)
                Text(title)
                    .foregroundStyle(isSelected ? AppPalette.surface : AppPalette.background)
            }
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 11)
                .padding(.vertical, 9)
                .background(
                    isSelected ? AppPalette.background : AppPalette.appBackground,
                    in: Capsule()
                )
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var movementTotals: some View {
        HStack(spacing: 8) {
            movementTotalCard(
                symbol: "+",
                value: positiveMovementTotal,
                color: AppPalette.primary
            )
            movementTotalCard(
                symbol: "−",
                value: negativeMovementTotal,
                color: AppPalette.positive
            )
        }
    }

    private func movementTotalCard(symbol: String, value: Double, color: Color) -> some View {
        HStack(spacing: 8) {
            Text(symbol)
                .font(.headline.bold())
                .foregroundStyle(color)
                .frame(width: 28, height: 28)
                .background(color.opacity(0.12), in: Circle())

            Text(value.currencyText)
                .font(.subheadline.bold())
                .foregroundStyle(AppPalette.background)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppPalette.appBackground, in: RoundedRectangle(cornerRadius: 12))
    }

    private func movementFilterPicker<Content: View>(
        title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(AppPalette.mutedText)
                .lineLimit(1)

            content()
                .pickerStyle(.menu)
                .labelsHidden()
                .tint(AppPalette.background)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppPalette.appBackground, in: RoundedRectangle(cornerRadius: 12))
    }

    private var availableMovementYears: [Int] { credit.summary.years }

    private func movementQuery() -> FetchDescriptor<CreditMovementV2> {
        let calendar = Calendar.current
        let date = calendar.date(from: DateComponents(year: selectedMovementYear, month: selectedMovementMonth ?? 1, day: 1)) ?? monthStart
        let range = calendar.dateInterval(of: selectedMovementMonth == nil ? .year : .month, for: date)!
        let start = range.start
        let end = range.end
        let id = credit.id
        return FetchDescriptor<CreditMovementV2>(predicate: #Predicate {
            $0.creditAccountID == id && $0.occurredAt >= start && $0.occurredAt < end && $0.kind != "openingBalance"
        }, sortBy: [SortDescriptor(\.occurredAt, order: .reverse), SortDescriptor(\.effectID)])
    }

    private func matches(_ row: CreditMovementV2) -> Bool {
        guard let selectedCreditUsageID else { return true }
        let name = row.expenseName ?? ""
        let usage = CreditAccountExpenseTypeOption.creditUsageOptions.first {
            $0.name.caseInsensitiveCompare(name) == .orderedSame
        } ?? .other
        return usage.id == selectedCreditUsageID
    }

    private func reloadRows() {
        filteredMovements = []
        nextOffset = 0
        hasMore = true
        do {
            var query = movementQuery()
            query.sortBy = []
            query.propertiesToFetch = [\.amountMinorUnits, \.expenseName]
            var positive: Int64 = 0
            var negative: Int64 = 0
            try modelContext.enumerate(query, batchSize: 200) { row in
                guard matches(row) else { return }
                if row.amountMinorUnits > 0 { positive += row.amountMinorUnits }
                else { negative -= row.amountMinorUnits }
            }
            positiveMovementTotal = credit.amount(positive)
            negativeMovementTotal = credit.amount(negative)
            loadPage()
        } catch { SaveResultNoticeCenter.shared.show(.failure(error.localizedDescription)) }
    }

    private func loadPage() {
        guard hasMore else { return }
        var query = movementQuery()
        query.fetchLimit = 100
        do {
            repeat {
                query.fetchOffset = nextOffset
                let page = try modelContext.fetch(query)
                nextOffset += page.count
                hasMore = page.count == 100
                let matched = page.filter { matches($0) }
                if !matched.isEmpty {
                    filteredMovements += matched.map {
                        CreditMovementV2Presentation(id: $0.effectID, amountMinorUnits: $0.amountMinorUnits,
                            currencyCode: $0.currencyCode, kind: $0.kind, note: $0.note, occurredAt: $0.occurredAt,
                            isInCurrentMonth: Calendar.current.isDate($0.occurredAt, equalTo: .now, toGranularity: .month),
                            expenseCategory: $0.expenseCategory, expenseName: $0.expenseName)
                    }
                    break
                }
            } while hasMore
        } catch { SaveResultNoticeCenter.shared.show(.failure(error.localizedDescription)) }
    }

    private var movementGroups: [CreditMovementGroup] {
        Dictionary(grouping: filteredMovements, by: { $0.occurredAt.monthStart })
            .map { CreditMovementGroup(month: $0.key, movements: $0.value) }
            .sorted { $0.month > $1.month }
    }

    private func reload() {
        viewModel.reload()
        reloadRows()
        NotificationCenter.default.post(name: .creditsDidChange, object: nil)
    }

    private func settle() {
        do {
            try AssetAccountServiceV2(context: modelContext).updateCreditAccount(id: credit.id, name: credit.name,
                details: credit.details, creditType: credit.creditType, creditLimitMinorUnits: credit.creditLimitMinorUnits,
                status: CreditStatus.settled.rawValue, operationID: UUID().uuidString)
            reload()
        } catch { modelContext.rollback(); SaveResultNoticeCenter.shared.show(.failure(error.localizedDescription)) }
    }

    private func deleteMovement(_ movement: CreditMovementV2Presentation) {
        do {
            try AssetMovementServiceV2(context: modelContext).deleteCreditMovement(effectID: movement.id, operationID: UUID().uuidString)
            reload()
        } catch { modelContext.rollback(); SaveResultNoticeCenter.shared.show(.failure(error.localizedDescription)) }
    }

    private var balancePoints: [CreditBalancePoint] {
        credit.summary.closingBalances.map { CreditBalancePoint(month: $0.key, balance: credit.amount($0.value)) }
            .sorted { $0.month < $1.month }
    }

    private var paymentEstimatePoints: [CreditBalancePoint] {
        guard balance > 0, averageMonthlyPaymentLastThreeMonths > 0 else { return [] }

        return (1...12).map { offset in
            let month = monthAdding(offset, to: monthStart)
            let projectedBalance = max(balance - (averageMonthlyPaymentLastThreeMonths * Double(offset)), 0)
            return CreditBalancePoint(month: month, balance: projectedBalance)
        }
    }

    private var averageMonthlyPaymentLastThreeMonths: Double {
        credit.amount(credit.summary.paidLastThreeMonths) / 3
    }

    private var projectedBalanceAfterOneYear: Double {
        paymentEstimatePoints.last?.balance ?? balance
    }

    private func collapsibleChartCard<Content: View>(
        title: String,
        value: String,
        subtitle: String? = nil,
        isExpanded: Binding<Bool>,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Button {
                isExpanded.wrappedValue.toggle()
            } label: {
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(title)
                            .font(.headline.bold())
                            .foregroundStyle(AppPalette.background)
                            .lineLimit(2)

                        if let subtitle {
                            Text(subtitle)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(AppPalette.mutedText)
                                .lineLimit(2)
                        }
                    }

                    Spacer()

                    Text(value)
                        .font(.subheadline.bold())
                        .foregroundStyle(AppPalette.background)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)

                    Image(systemName: "chevron.down")
                        .font(.caption.bold())
                        .foregroundStyle(AppPalette.mutedText)
                        .rotationEffect(.degrees(isExpanded.wrappedValue ? 180 : 0))
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if isExpanded.wrappedValue {
                content()
            }
        }
        .padding(16)
        .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 20))
    }

    private func monthAdding(_ value: Int, to month: Date) -> Date {
        Calendar.current.date(byAdding: .month, value: value, to: month.monthStart) ?? month.monthStart
    }

    private func infoRow(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(value).fontWeight(.bold)
        }
        .font(.subheadline)
        .foregroundStyle(AppPalette.background)
    }

    private func summaryRow(_ title: String, _ value: String, _ color: Color) -> some View {
        HStack {
            Text(title)
                .foregroundStyle(AppPalette.mutedText)
            Spacer()
            Text(value)
                .fontWeight(.bold)
                .foregroundStyle(color)
        }
        .font(.subheadline)
    }

    private func months(from start: Date, through end: Date) -> [Date] {
        var result: [Date] = []
        var cursor = start.monthStart
        while cursor <= end.monthStart {
            result.append(cursor)
            cursor = cursor.nextMonthStart
        }
        return result
    }
}

private struct CreditMovementGroup: Identifiable {
    let month: Date
    let movements: [CreditMovementV2Presentation]

    var id: Date { month }
}

private struct CreditMovementRow: View {
    let movement: CreditMovementV2Presentation
    let onEdit: () -> Void
    let onDelete: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: movement.movementKind.iconName)
                .foregroundStyle(movement.movementKind.tint)
                .frame(width: 34, height: 34)
                .background(movement.movementKind.tint.opacity(0.12), in: Circle())

            VStack(alignment: .leading, spacing: 2) {
                Text(movement.movementKind.title)
                    .font(.subheadline.bold())
                    .foregroundStyle(AppPalette.background)
                Text(movement.occurredAt.formatted(date: .abbreviated, time: .shortened))
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(AppPalette.mutedText)
                if movement.movementKind == .debtIncrease, let expenseName = movement.expenseName, !expenseName.isEmpty {
                    Text(expenseName)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppPalette.primary)
                }

                if let note = movement.note, !note.isEmpty {
                    Text(note)
                        .font(.caption)
                        .foregroundStyle(AppPalette.mutedText)
                }
            }

            Spacer()

            Text(movement.signedAmountText)
                .font(.subheadline.bold())
                .foregroundStyle(movement.balanceEffect <= 0 ? AppPalette.positive : AppPalette.primary)

            Menu {
                Button(AppStrings.text(.editPrefix), systemImage: "pencil", action: onEdit)
                Button(AppStrings.text(.delete), systemImage: "trash", role: .destructive, action: onDelete)
            } label: {
                Image(systemName: "ellipsis")
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(AppPalette.mutedText)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(12)
        .background(AppPalette.appBackground, in: RoundedRectangle(cornerRadius: 14))
    }
}

struct CreditMovementEditorRequest: Identifiable {
    let id = UUID()
    let credit: CreditAccountV2Presentation
    let movement: CreditMovementV2Presentation?

    init(credit: CreditAccountV2Presentation, movement: CreditMovementV2Presentation? = nil) {
        self.credit = credit
        self.movement = movement
    }
}

private struct CreditMovementEditor: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @State private var spendAccounts: [ManagementV2AccountRow] = []

    let request: CreditMovementEditorRequest

    @State private var kind: CreditMovementKind = .debtIncrease
    @State private var note = ""
    @State private var amount = 0.0
    @State private var date = Date()
    @State private var adjustmentIsPositive = true
    @State private var markAsPaid = false
    @State private var selectedCurrentAccountExpenseCategory: ExpenseCategory = .needs
    @State private var selectedCurrentAccountExpenseName = ""
    @State private var selectedDestinationAccountID: UUID?
    @State private var validationMessage: String?
    @State private var saveNotice: SaveResultNotice?

    private var isEditing: Bool { request.movement != nil }
    private var currentCreditBalance: Double { request.credit.amount(request.credit.balanceMinorUnits) }

    private var proposedCreditMovementEffect: Double {
        if kind == .payment && request.movement == nil && !markAsPaid {
            return 0
        }
        let storedAmount = kind == .adjustment && !adjustmentIsPositive ? -amount : amount
        return kind.balanceEffect(for: storedAmount)
    }

    private var resultingCreditBalance: Double {
        let previousEffect = request.movement?.balanceEffect ?? 0
        return max(currentCreditBalance - previousEffect + proposedCreditMovementEffect, 0)
    }

    private var creditBalanceDifference: Double {
        resultingCreditBalance - currentCreditBalance
    }

    private var primarySpendAccountID: UUID? {
        spendAccounts.first(where: \.isPrimary)?.id ?? spendAccounts.first?.id
    }
    private var sortedSpendAccounts: [ManagementV2AccountRow] {
        spendAccounts.sorted { first, second in
            if first.isPrimary != second.isPrimary {
                return first.isPrimary
            }
            return first.name.localizedCaseInsensitiveCompare(second.name) == .orderedAscending
        }
    }
    private var resolvedDestinationAccountID: UUID? {
        guard let selectedDestinationAccountID,
              spendAccounts.contains(where: { $0.id == selectedDestinationAccountID }) else {
            return primarySpendAccountID
        }
        return selectedDestinationAccountID
    }
    private var normalizedDestinationAccountID: Binding<UUID?> {
        Binding(
            get: { resolvedDestinationAccountID },
            set: { selectedDestinationAccountID = $0 }
        )
    }

    private var debtAmortizationExpenseName: String {
        ExpenseCategory.savingsAndDebt.names.first { isDebtAmortizationExpense($0) } ?? "Amortização de dívida"
    }

    private var currentAccountDebtIncreaseOptions: [CreditAccountExpenseTypeOption] {
        CreditAccountExpenseTypeOption.creditUsageOptions
    }
    private var selectedDebtIncreaseCreatesAccountEntry: Bool {
        CreditExpenseUsage.isAdvance(selectedCurrentAccountExpenseName)
    }
    private var shouldCreateDebtIncreaseAccountEntry: Bool {
        !isEditing && kind == .debtIncrease && selectedDebtIncreaseCreatesAccountEntry
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    affectedCreditCard
                }
                .listRowBackground(AppPalette.surface)

                Section {
                    creditBalancePreview
                }
                .listRowBackground(AppPalette.surface)

                Section {
                    MoneyAmountPicker(title: AppStrings.text(.value), amount: $amount, maximumAmount: 1_000_000, onConfirm: save)
                }
                .listRowBackground(AppPalette.surface)

                Section {
                    DatePicker(CreditStrings.text(.movementDate), selection: $date, displayedComponents: .date)
                        .tint(AppPalette.primary)
                }
                .listRowBackground(AppPalette.surface)

                Section {
                    movementKindHorizontalPicker

                    if kind == .adjustment {
                        Picker(CreditStrings.text(.adjustment), selection: $adjustmentIsPositive) {
                            Text("+").tag(true)
                            Text("-").tag(false)
                        }
                        .pickerStyle(.segmented)
                    }
                }
                .listRowBackground(AppPalette.surface)

                if kind == .debtIncrease || kind == .payment {
                    Section {
                        currentAccountImpactCard
                    }
                    .listRowBackground(AppPalette.surface)
                }

                Section {
                    TextField(CreditStrings.text(.movementNote), text: $note)
                        .foregroundStyle(AppPalette.background)
                        .tint(AppPalette.primary)
                }
                .listRowBackground(AppPalette.surface)
            }
            .scrollContentBackground(.hidden)
            .background(AppPalette.appBackground)
            .navigationTitle(isEditing ? CreditStrings.text(.editMovement) : CreditStrings.text(.addMovement))
            .toolbarBackground(AppPalette.appBackground, for: .navigationBar)
            .toolbarColorScheme(.light, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(AppStrings.text(.cancel)) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(AppStrings.text(.save), action: save)
                }
            }
            .onAppear {
                let accounts = AccountsV2ViewModel(context: modelContext)
                accounts.reload()
                spendAccounts = accounts.rows.filter { $0.currencyCode == request.credit.currencyCode }
                loadInitialValues()
                selectedDestinationAccountID = resolvedDestinationAccountID
                prepareCurrentAccountSelection(for: kind)
            }
            .onChange(of: kind) { _, newKind in
                prepareCurrentAccountSelection(for: newKind)
            }
            .validationToast($validationMessage)
            .saveResultAlert($saveNotice, onDismiss: dismiss.callAsFunction)
        }
    }

    private var creditBalancePreview: some View {
        VStack(spacing: 12) {
            creditBalancePreviewRow(
                title: CreditStrings.text(.currentDebt),
                value: currentCreditBalance.currencyText,
                color: AppPalette.background
            )

            Divider()

            creditBalancePreviewRow(
                title: CreditStrings.text(.movementDifference),
                value: signedCurrencyText(creditBalanceDifference),
                color: creditBalanceDifference < 0 ? AppPalette.mediumGreen : (creditBalanceDifference > 0 ? AppPalette.primary : AppPalette.mutedText)
            )

            Divider()

            creditBalancePreviewRow(
                title: CreditStrings.text(.debtAfterMovement),
                value: resultingCreditBalance.currencyText,
                color: AppPalette.primary
            )
        }
        .accessibilityIdentifier("creditMovement.balancePreview")
    }

    private func creditBalancePreviewRow(title: String, value: String, color: Color) -> some View {
        HStack {
            Text(title)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(AppPalette.mutedText)
            Spacer()
            Text(value)
                .font(.headline.monospacedDigit())
                .foregroundStyle(color)
        }
    }

    private func signedCurrencyText(_ value: Double) -> String {
        guard abs(value) >= 0.005 else { return value.currencyText }
        let sign = value < 0 ? "−" : "+"
        return "\(sign) \(abs(value).currencyText)"
    }

    private var affectedCreditCard: some View {
        HStack(spacing: 14) {
            Image(systemName: request.credit.type.iconName)
                .font(.title3.weight(.semibold))
                .foregroundStyle(AppPalette.primary)
                .frame(width: 44, height: 44)
                .background(AppPalette.primary.opacity(0.12), in: Circle())

            VStack(alignment: .leading, spacing: 4) {
                Text(CreditStrings.text(.affectedCredit))
                    .font(.headline)
                    .foregroundStyle(AppPalette.background)
                Text(request.credit.displayName)
                    .font(.subheadline)
                    .foregroundStyle(AppPalette.mutedText)
                    .lineLimit(2)
            }
        }
        .padding(.vertical, 6)
    }

    private var movementKindHorizontalPicker: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(CreditStrings.text(.movementType))
                .font(.headline)
                .foregroundStyle(AppPalette.background)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(CreditMovementKind.allCases) { movementKind in
                        movementKindCard(movementKind)
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }

    private func movementKindCard(_ movementKind: CreditMovementKind) -> some View {
        let title = movementKind == .debtIncrease ? "Aumentar\ndívida" : movementKind.title

        return Button {
            kind = movementKind
        } label: {
            VStack(spacing: 10) {
                Image(systemName: movementKind.iconName)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(kind == movementKind ? movementKind.tint : AppPalette.background)
                    .frame(width: 44, height: 44)
                    .background(movementKind.tint.opacity(kind == movementKind ? 0.18 : 0.08), in: Circle())

                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(kind == movementKind ? movementKind.tint : AppPalette.background)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
            }
            .frame(width: 118, height: 118)
            .background(kind == movementKind ? movementKind.tint.opacity(0.10) : AppPalette.appBackground)
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(kind == movementKind ? movementKind.tint.opacity(0.55) : AppPalette.mutedText.opacity(0.16), lineWidth: 1.2)
            )
            .clipShape(RoundedRectangle(cornerRadius: 16))
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var currentAccountImpactCard: some View {
        if kind == .debtIncrease {
            VStack(alignment: .leading, spacing: 14) {
                Label(CreditStrings.text(.creditUsageQuestion), systemImage: "tag.fill")
                    .font(.headline)
                    .foregroundStyle(AppPalette.background)

                Text(selectedDebtIncreaseCreatesAccountEntry && !isEditing
                    ? CreditStrings.text(.debtIncreaseAccountEntryMessage)
                    : CreditStrings.text(.debtIncreaseCreditOnlyMessage))
                    .font(.footnote)
                    .foregroundStyle(AppPalette.mutedText)

                accountExpenseTypePicker(options: currentAccountDebtIncreaseOptions)

                if selectedDebtIncreaseCreatesAccountEntry {
                    Divider()

                    Label(CreditStrings.text(.currentAccountEntry), systemImage: "wallet.pass.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppPalette.background)

                    Text(isEditing
                        ? CreditStrings.text(.accountEntryEditMessage)
                        : CreditStrings.text(.accountEntryCreateMessage))
                        .font(.footnote)
                        .foregroundStyle(AppPalette.mutedText)

                    if !isEditing {
                        if sortedSpendAccounts.isEmpty {
                            Text(CreditStrings.text(.createAccountToReceiveValue))
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(AppPalette.primary)
                        } else {
                            SpendAccountSelectionStrip(
                                accounts: sortedSpendAccounts,
                                selectedAccountID: normalizedDestinationAccountID,
                                defaultAccountID: primarySpendAccountID
                            )
                        }
                    }
                }
            }
            .padding(.vertical, 6)
        } else if kind == .payment {
            VStack(alignment: .leading, spacing: 14) {
                Label(CreditStrings.text(.paymentAccount), systemImage: "wallet.pass.fill")
                    .font(.headline)
                    .foregroundStyle(AppPalette.background)

                Text(isEditing
                    ? CreditStrings.text(.paymentEditCurrentAccountExpenseMessage)
                    : CreditStrings.text(.paymentCreatesCurrentAccountExpenseMessage))
                    .font(.footnote)
                    .foregroundStyle(AppPalette.mutedText)

                if !isEditing {
                    if sortedSpendAccounts.isEmpty {
                        Text(CreditStrings.text(.createAccountToPayValue))
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(AppPalette.primary)
                    } else {
                        SpendAccountSelectionStrip(
                            accounts: sortedSpendAccounts,
                            selectedAccountID: normalizedDestinationAccountID,
                            defaultAccountID: primarySpendAccountID
                        )
                    }

                    Toggle(isOn: $markAsPaid) {
                        Text(markAsPaid ? AppStrings.text(.paidExpense) : AppStrings.text(.unpaidExpense))
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(AppPalette.background)
                    }
                    .toggleStyle(.switch)
                    .tint(AppPalette.primary)
                }
            }
            .padding(.vertical, 6)
        }
    }

    private func accountExpenseTypePicker(options: [CreditAccountExpenseTypeOption]) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                ForEach(options) { option in
                    accountExpenseTypeCard(option)
                }
            }
            .padding(.vertical, 2)
        }
    }

    private func accountExpenseTypeCard(_ option: CreditAccountExpenseTypeOption) -> some View {
        let isSelected = selectedCurrentAccountExpenseCategory == option.category && selectedCurrentAccountExpenseName == option.name

        return Button {
            selectedCurrentAccountExpenseCategory = option.category
            selectedCurrentAccountExpenseName = option.name
        } label: {
            VStack(spacing: 10) {
                Image(systemName: ExpenseTypeIcon.name(for: option.name))
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(isSelected ? option.category.color : AppPalette.background)
                    .frame(width: 44, height: 44)
                    .background(option.category.color.opacity(isSelected ? 0.18 : 0.08), in: Circle())

                Text(option.name)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(isSelected ? option.category.color : AppPalette.background)
                    .multilineTextAlignment(.center)
                    .lineLimit(3)
                    .minimumScaleFactor(0.75)
            }
            .frame(width: 132, height: 122)
            .background(isSelected ? option.category.color.opacity(0.10) : AppPalette.appBackground)
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(isSelected ? option.category.color.opacity(0.55) : AppPalette.mutedText.opacity(0.16), lineWidth: 1.2)
            )
            .clipShape(RoundedRectangle(cornerRadius: 16))
        }
        .buttonStyle(.plain)
    }

    private func loadInitialValues() {
        guard let movement = request.movement else { return }
        kind = movement.movementKind
        note = movement.note ?? ""
        amount = abs(movement.balanceEffect)
        date = movement.occurredAt
        adjustmentIsPositive = movement.balanceEffect >= 0
        if movement.movementKind == .debtIncrease,
           let expenseCategory = ExpenseCategory(rawValue: movement.expenseCategory ?? ""),
           let expenseName = movement.expenseName,
           !expenseName.isEmpty {
            selectedCurrentAccountExpenseCategory = expenseCategory
            selectedCurrentAccountExpenseName = expenseName
        }
    }

    private func prepareCurrentAccountSelection(for movementKind: CreditMovementKind) {
        if movementKind == .payment {
            selectedCurrentAccountExpenseCategory = .savingsAndDebt
            selectedCurrentAccountExpenseName = debtAmortizationExpenseName
        } else if selectedCurrentAccountExpenseName.isEmpty || isDebtAmortizationExpense(selectedCurrentAccountExpenseName) {
            guard let firstOption = currentAccountDebtIncreaseOptions.first else { return }
            selectedCurrentAccountExpenseCategory = firstOption.category
            selectedCurrentAccountExpenseName = firstOption.name
        }
    }

    private func isDebtAmortizationExpense(_ name: String) -> Bool {
        let normalizedName = normalized(name)
        return normalizedName.contains("amort") || normalizedName.contains("divida") || normalizedName.contains("debt")
    }

    private func normalized(_ text: String) -> String {
        text
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
            .lowercased()
    }

    private func save() {
        validationMessage = nil
        guard amount > 0 else {
            validationMessage = CreditStrings.text(.fillMovementValue)
            return
        }
        if shouldCreateDebtIncreaseAccountEntry && resolvedDestinationAccountID == nil {
            validationMessage = CreditStrings.text(.selectReceivingAccount)
            return
        }
        if kind == .payment && request.movement == nil && resolvedDestinationAccountID == nil {
            validationMessage = CreditStrings.text(.selectPaymentAccount)
            return
        }

        let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
        let credit = request.credit
        let signed = kind.balanceEffect(for: kind == .adjustment && !adjustmentIsPositive ? -amount : amount)
        let units = MoneyV2Value(legacyDouble: signed, currencyCode: credit.currencyCode, minorUnitScale: 2).minorUnits
        let service = AssetMovementServiceV2(context: modelContext)
        let operation = request.id.uuidString
        do {
            if let movement = request.movement {
                try service.updateCreditMovement(effectID: movement.id, amountMinorUnits: units, kind: kind.rawValue,
                    operationID: operation, note: trimmedNote, occurredAt: date,
                    expenseCategory: selectedCurrentAccountExpenseCategory.rawValue, expenseName: selectedCurrentAccountExpenseName)
            } else if kind == .payment || kind == .debtIncrease {
                let title = kind == .payment ? AppStrings.text(.newCreditPaymentExpense) : kind.title
                try service.createCreditEntry(creditID: credit.id, amount: abs(units), kind: kind, date: date,
                    note: trimmedNote.isEmpty ? title : trimmedNote, category: selectedCurrentAccountExpenseCategory.rawValue,
                    expenseName: selectedCurrentAccountExpenseName,
                    accountID: kind == .payment || shouldCreateDebtIncreaseAccountEntry ? resolvedDestinationAccountID : nil,
                    paid: markAsPaid, operationID: operation)
            } else {
                try service.recordCreditMovement(accountID: credit.id, amountMinorUnits: units, kind: kind.rawValue,
                    operationID: operation, effectID: "credit-effect::" + operation, note: trimmedNote, occurredAt: date)
            }
            let message = kind == .payment && !isEditing ? AppStrings.text(.creditPaymentSavedMessage)
                : String(format: AppStrings.text(.creditMovementSavedMessage), kind.title)
            SaveResultNoticeCenter.shared.show(.saved(message))
            dismiss()
        } catch {
            modelContext.rollback()
            validationMessage = error.localizedDescription
        }
    }
}

private struct CreditAccountExpenseTypeOption: Identifiable, Hashable {
    let category: ExpenseCategory
    let name: String

    var id: String { "\(category.rawValue)-\(name)" }

    static let creditUsageOptions: [CreditAccountExpenseTypeOption] = [
        CreditAccountExpenseTypeOption(category: .wants, name: "Refeições / Restaurantes"),
        CreditAccountExpenseTypeOption(category: .savingsAndDebt, name: "Cash Advance / Levantamento"),
        CreditAccountExpenseTypeOption(category: .needs, name: "Supermercado"),
        CreditAccountExpenseTypeOption(category: .wants, name: "Roupa e Acessórios"),
        CreditAccountExpenseTypeOption(category: .needs, name: "Transportes"),
        CreditAccountExpenseTypeOption(category: .wants, name: "Viagens"),
        CreditAccountExpenseTypeOption(category: .needs, name: "Casa / Habitação"),
        CreditAccountExpenseTypeOption(category: .needs, name: "Saúde"),
        CreditAccountExpenseTypeOption(category: .wants, name: "Lazer"),
        CreditAccountExpenseTypeOption(category: .wants, name: "Compras gerais"),
        CreditAccountExpenseTypeOption(category: .savingsAndDebt, name: "Transferência de saldo"),
        CreditAccountExpenseTypeOption(category: .wants, name: "Outro")
    ]

    static let other = CreditAccountExpenseTypeOption(category: .wants, name: "Outro")
}

struct CurrentAccountCreditMovementRequest: Identifiable {
    let id = UUID()
    let month: Date
}

struct CurrentAccountCreditMovementEditor: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @State private var creditAccounts: [ManagementV2AssetRow] = []
    @State private var spendAccounts: [ManagementV2AccountRow] = []
    @State private var operationID = UUID().uuidString

    let request: CurrentAccountCreditMovementRequest

    @State private var selectedCreditID: UUID?
    @State private var kind: CreditMovementKind = .payment
    @State private var note = ""
    @State private var amount = 0.0
    @State private var date = Date()
    @State private var markAsPaid = false
    @State private var selectedExpenseCategory: ExpenseCategory = .needs
    @State private var selectedExpenseName = ""
    @State private var selectedDestinationAccountID: UUID?
    @State private var validationMessage: String?
    @State private var saveNotice: SaveResultNotice?

    private var activeCreditAccounts: [ManagementV2AssetRow] {
        creditAccounts
            .filter { $0.creditStatus == .active }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    private var selectedCredit: ManagementV2AssetRow? {
        guard let selectedCreditID else { return activeCreditAccounts.first }
        return activeCreditAccounts.first { $0.id == selectedCreditID }
    }
    private var primarySpendAccountID: UUID? {
        spendAccounts.first(where: \.isPrimary)?.id ?? spendAccounts.first?.id
    }
    private var sortedSpendAccounts: [ManagementV2AccountRow] {
        spendAccounts.sorted { first, second in
            if first.isPrimary != second.isPrimary {
                return first.isPrimary
            }
            return first.name.localizedCaseInsensitiveCompare(second.name) == .orderedAscending
        }
    }
    private var resolvedDestinationAccountID: UUID? {
        guard let selectedDestinationAccountID,
              spendAccounts.contains(where: { $0.id == selectedDestinationAccountID }) else {
            return primarySpendAccountID
        }
        return selectedDestinationAccountID
    }
    private var normalizedDestinationAccountID: Binding<UUID?> {
        Binding(
            get: { resolvedDestinationAccountID },
            set: { selectedDestinationAccountID = $0 }
        )
    }

    private var movementKinds: [CreditMovementKind] { [.debtIncrease, .payment] }
    private var debtAmortizationExpenseName: String {
        ExpenseCategory.savingsAndDebt.names.first { name in
            let normalizedName = normalized(name)
            return normalizedName.contains("amort") || normalizedName.contains("divida") || normalizedName.contains("debt")
        } ?? "Amortização de dívida"
    }

    private var currentAccountDebtIncreaseOptions: [CreditAccountExpenseTypeOption] {
        CreditAccountExpenseTypeOption.creditUsageOptions
    }
    private var selectedDebtIncreaseCreatesAccountEntry: Bool {
        CreditExpenseUsage.isAdvance(selectedExpenseName)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    creditSelectionArea
                }
                .listRowBackground(AppPalette.surface)

                Section {
                    movementTypeArea
                }
                .listRowBackground(AppPalette.surface)

                Section {
                    MoneyAmountPicker(title: AppStrings.text(.value), amount: $amount, maximumAmount: 1_000_000, onConfirm: save)
                }
                .listRowBackground(AppPalette.surface)

                Section {
                    DatePicker(CreditStrings.text(.movementDate), selection: $date, displayedComponents: .date)
                        .tint(AppPalette.primary)
                }
                .listRowBackground(AppPalette.surface)

                Section {
                    TextField(CreditStrings.text(.movementNote), text: $note)
                        .foregroundStyle(AppPalette.background)
                        .tint(AppPalette.primary)
                }
                .listRowBackground(AppPalette.surface)

                Section {
                    if kind == .payment {
                        currentAccountImpactInfo
                    } else {
                        debtIncreaseExpenseTypeArea
                    }
                }
                .listRowBackground(AppPalette.surface)
            }
            .scrollContentBackground(.hidden)
            .background(AppPalette.appBackground)
            .navigationTitle(CreditStrings.text(.credit))
            .toolbarBackground(AppPalette.appBackground, for: .navigationBar)
            .toolbarColorScheme(.light, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(AppStrings.text(.cancel)) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(AppStrings.text(.save), action: save)
                }
            }
            .onAppear {
                let credits = CreditAccountsV2ViewModel(context: modelContext)
                credits.reload()
                creditAccounts = credits.rows
                let accounts = AccountsV2ViewModel(context: modelContext)
                accounts.reload()
                spendAccounts = accounts.rows
                validationMessage = (credits.lastError ?? accounts.lastError)?.localizedDescription
                date = defaultMovementDate()
                selectedCreditID = selectedCredit?.id
                selectedDestinationAccountID = resolvedDestinationAccountID
                prepareExpenseTypeSelection()
            }
            .onChange(of: kind) { _, newKind in
                if newKind == .debtIncrease {
                    prepareExpenseTypeSelection()
                }
            }
            .validationToast($validationMessage)
            .saveResultAlert($saveNotice, onDismiss: dismiss.callAsFunction)
        }
    }

    @ViewBuilder
    private var creditSelectionArea: some View {
        if activeCreditAccounts.isEmpty {
            Text(CreditStrings.text(.emptyTitle))
                .font(.subheadline)
                .foregroundStyle(AppPalette.mutedText)
        } else {
            VStack(alignment: .leading, spacing: 12) {
                Text(CreditStrings.text(.selectCredit))
                    .font(.headline)
                    .foregroundStyle(AppPalette.background)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(activeCreditAccounts) { credit in
                            creditCard(credit)
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
        }
    }

    private var movementTypeArea: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(CreditStrings.text(.movementType))
                .font(.headline)
                .foregroundStyle(AppPalette.background)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(movementKinds) { movementKind in
                        movementKindCard(movementKind)
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }

    private var currentAccountImpactInfo: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(CreditStrings.text(.affectCurrentAccount), systemImage: "checkmark.circle.fill")
                .font(.headline)
                .foregroundStyle(AppPalette.background)

            Text(CreditStrings.text(.paymentCreatesCurrentAccountExpenseMessage))
                .font(.footnote)
                .foregroundStyle(AppPalette.mutedText)

            if sortedSpendAccounts.isEmpty {
                Text(CreditStrings.text(.createAccountToReceiveValue))
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(AppPalette.primary)
            } else {
                destinationAccountHorizontalPicker
            }

            Toggle(isOn: $markAsPaid) {
                Text(markAsPaid ? AppStrings.text(.paidExpense) : AppStrings.text(.unpaidExpense))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppPalette.background)
            }
            .toggleStyle(.switch)
            .tint(AppPalette.primary)
        }
        .padding(.vertical, 6)
    }

    private var debtIncreaseExpenseTypeArea: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(CreditStrings.text(.creditUsageQuestion), systemImage: "tag.fill")
                .font(.headline)
                .foregroundStyle(AppPalette.background)

            Text(CreditStrings.text(.debtIncreaseCreditOnlyMessage))
                .font(.footnote)
                .foregroundStyle(AppPalette.mutedText)

            accountExpenseTypePicker(options: currentAccountDebtIncreaseOptions)

            if selectedDebtIncreaseCreatesAccountEntry {
                Divider()

                Label(CreditStrings.text(.currentAccountEntry), systemImage: "wallet.pass.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppPalette.background)

                Text(CreditStrings.text(.accountEntryCreateMessage))
                    .font(.footnote)
                    .foregroundStyle(AppPalette.mutedText)

                if sortedSpendAccounts.isEmpty {
                    Text(CreditStrings.text(.createAccountToReceiveValue))
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(AppPalette.primary)
                } else {
                    destinationAccountHorizontalPicker
                }
            }
        }
        .padding(.vertical, 6)
    }

    private var destinationAccountHorizontalPicker: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(AppStrings.text(.account))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AppPalette.background)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(sortedSpendAccounts) { account in
                        destinationAccountCard(account)
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }

    private func destinationAccountCard(_ account: ManagementV2AccountRow) -> some View {
        let isSelected = resolvedDestinationAccountID == account.id
        let balance = NSDecimalNumber(decimal: account.balance.decimalValue).doubleValue

        return Button {
            selectedDestinationAccountID = account.id
        } label: {
            HStack(spacing: 10) {
                TransactionBrandIconView(brandIconURL: account.brand.url, brandDomain: account.brand.domain,
                    fallbackSystemName: account.iconName, color: isSelected ? AppPalette.surface : account.tint,
                    background: .clear, size: 36)

                VStack(alignment: .leading, spacing: 2) {
                    Text(account.name)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(isSelected ? AppPalette.surface : AppPalette.background)
                        .lineLimit(1)
                    Text(balance.currencyText)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(isSelected ? AppPalette.surface.opacity(0.86) : AppPalette.mutedText)
                        .lineLimit(1)
                }
            }
            .frame(width: 178, height: 70, alignment: .leading)
            .padding(.horizontal, 12)
            .background(isSelected ? AppPalette.background : AppPalette.appBackground, in: RoundedRectangle(cornerRadius: 14))
            .overlay {
                RoundedRectangle(cornerRadius: 14)
                    .stroke(isSelected ? AppPalette.background : AppPalette.separator, lineWidth: 1)
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func creditCard(_ credit: ManagementV2AssetRow) -> some View {
        let isSelected = selectedCredit?.id == credit.id

        return Button {
            selectedCreditID = credit.id
        } label: {
            VStack(spacing: 10) {
                Image(systemName: credit.type.iconName)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(isSelected ? AppPalette.primary : AppPalette.background)
                    .frame(width: 44, height: 44)
                    .background(AppPalette.primary.opacity(isSelected ? 0.18 : 0.08), in: Circle())

                Text(credit.displayName)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(isSelected ? AppPalette.primary : AppPalette.background)
                    .multilineTextAlignment(.center)
                    .lineLimit(3)
                    .minimumScaleFactor(0.75)
            }
            .frame(width: 140, height: 124)
            .background(isSelected ? AppPalette.primary.opacity(0.10) : AppPalette.appBackground)
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(isSelected ? AppPalette.primary.opacity(0.55) : AppPalette.mutedText.opacity(0.16), lineWidth: 1.2)
            )
            .clipShape(RoundedRectangle(cornerRadius: 16))
        }
        .buttonStyle(.plain)
    }

    private func movementKindCard(_ movementKind: CreditMovementKind) -> some View {
        let isSelected = kind == movementKind
        let title = movementKind == .debtIncrease ? "Aumentar\ndívida" : movementKind.title

        return Button {
            kind = movementKind
        } label: {
            VStack(spacing: 10) {
                Image(systemName: movementKind.iconName)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(isSelected ? movementKind.tint : AppPalette.background)
                    .frame(width: 44, height: 44)
                    .background(movementKind.tint.opacity(isSelected ? 0.18 : 0.08), in: Circle())

                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(isSelected ? movementKind.tint : AppPalette.background)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
            }
            .frame(width: 132, height: 118)
            .background(isSelected ? movementKind.tint.opacity(0.10) : AppPalette.appBackground)
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(isSelected ? movementKind.tint.opacity(0.55) : AppPalette.mutedText.opacity(0.16), lineWidth: 1.2)
            )
            .clipShape(RoundedRectangle(cornerRadius: 16))
        }
        .buttonStyle(.plain)
    }

    private func accountExpenseTypePicker(options: [CreditAccountExpenseTypeOption]) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                ForEach(options) { option in
                    accountExpenseTypeCard(option)
                }
            }
            .padding(.vertical, 2)
        }
    }

    private func accountExpenseTypeCard(_ option: CreditAccountExpenseTypeOption) -> some View {
        let isSelected = selectedExpenseCategory == option.category && selectedExpenseName == option.name

        return Button {
            selectedExpenseCategory = option.category
            selectedExpenseName = option.name
        } label: {
            VStack(spacing: 10) {
                Image(systemName: ExpenseTypeIcon.name(for: option.name))
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(isSelected ? option.category.color : AppPalette.background)
                    .frame(width: 44, height: 44)
                    .background(option.category.color.opacity(isSelected ? 0.18 : 0.08), in: Circle())

                Text(option.name)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(isSelected ? option.category.color : AppPalette.background)
                    .multilineTextAlignment(.center)
                    .lineLimit(3)
                    .minimumScaleFactor(0.75)
            }
            .frame(width: 132, height: 122)
            .background(isSelected ? option.category.color.opacity(0.10) : AppPalette.appBackground)
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(isSelected ? option.category.color.opacity(0.55) : AppPalette.mutedText.opacity(0.16), lineWidth: 1.2)
            )
            .clipShape(RoundedRectangle(cornerRadius: 16))
        }
        .buttonStyle(.plain)
    }

    private func defaultMovementDate(now: Date = Date()) -> Date {
        let calendar = Calendar.current
        let day = min(calendar.component(.day, from: now), request.month.daysInMonth)
        let baseDate = request.month.date(day: day)
        let timeComponents = calendar.dateComponents([.hour, .minute, .second, .nanosecond], from: now)
        return calendar.date(bySettingHour: timeComponents.hour ?? 0, minute: timeComponents.minute ?? 0, second: timeComponents.second ?? 0, of: baseDate) ?? baseDate
    }

    private func save() {
        validationMessage = nil

        guard let credit = selectedCredit else {
            validationMessage = CreditStrings.text(.selectCredit)
            return
        }

        guard amount > 0 else {
            validationMessage = CreditStrings.text(.fillMovementValue)
            return
        }
        if kind == .payment && resolvedDestinationAccountID == nil {
            validationMessage = CreditStrings.text(.selectReceivingAccount)
            return
        }
        if kind == .debtIncrease && selectedDebtIncreaseCreatesAccountEntry && resolvedDestinationAccountID == nil {
            validationMessage = CreditStrings.text(.selectReceivingAccount)
            return
        }

        if kind == .debtIncrease { prepareExpenseTypeSelection() }
        let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
        let payment = kind == .payment
        let title = payment ? AppStrings.text(.newCreditPaymentExpense) : CreditMovementKind.debtIncrease.title
        let value = MoneyV2Value(legacyDouble: amount, currencyCode: credit.currencyCode, minorUnitScale: 2)
        do {
            try AssetMovementServiceV2(context: modelContext).createCreditEntry(creditID: credit.id,
                amount: value.minorUnits, kind: kind, date: date, note: trimmedNote.isEmpty ? title : trimmedNote,
                category: payment ? ExpenseCategory.savingsAndDebt.rawValue : selectedExpenseCategory.rawValue,
                expenseName: payment ? debtAmortizationExpenseName : selectedExpenseName,
                accountID: payment || selectedDebtIncreaseCreatesAccountEntry ? resolvedDestinationAccountID : nil,
                paid: payment && markAsPaid, operationID: operationID)
            NotificationCenter.default.post(name: .creditsDidChange, object: nil)
            SaveResultNoticeCenter.shared.show(.saved(String(format: AppStrings.text(.creditMovementSavedMessage), kind.title)))
            dismiss()
        } catch { validationMessage = error.localizedDescription }
    }

    private func prepareExpenseTypeSelection() {
        if selectedExpenseName.isEmpty || normalized(selectedExpenseName).contains("amort") || normalized(selectedExpenseName).contains("divida") || normalized(selectedExpenseName).contains("debt") {
            guard let firstOption = currentAccountDebtIncreaseOptions.first else { return }
            selectedExpenseCategory = firstOption.category
            selectedExpenseName = firstOption.name
        }
    }

    private func normalized(_ text: String) -> String {
        text
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
            .lowercased()
    }
}
