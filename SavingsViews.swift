//
//  SavingsViews.swift
//  MoneyControl
//

import Charts
import SwiftData
import SwiftUI

extension Notification.Name {
    static let savingsDidChange = Notification.Name("SpendWiseSavingsDidChange")
}

private extension ManagementV2AssetRow {
    var savingStatus: SavingStatus { SavingStatus(rawValue: status) ?? .active }
    var purposeIconName: String { savingPurposeIcon(for: name) }
    var displayName: String {
        let detail = details?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return detail.isEmpty ? name : "\(name) - \(detail)"
    }
    var targetAmount: Double? {
        limitOrTargetMinorUnits.map {
            NSDecimalNumber(decimal: MoneyV2Value(minorUnits: $0, currencyCode: currencyCode, minorUnitScale: 2).decimalValue).doubleValue
        }
    }
}

struct SavingsSettingsView: View {
    var initialAccountID: UUID? = nil
    @State private var openedInitialAccount = false
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.modelContext) private var modelContext
    @State private var model: SavingAccountsV2ViewModel?
    private var savingAccounts: [ManagementV2AssetRow] { model?.rows ?? [] }
    @State private var showsEditor = false
    @State private var selectedSaving: ManagementV2AssetRow?
    @State private var showsClosed = false

    private var visibleSavings: [ManagementV2AssetRow] {
        savingAccounts
            .filter { showsClosed || $0.savingStatus == .active }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if horizontalSizeClass == .compact {
                    savingsHeroImage
                }

                if savingAccounts.contains(where: { $0.savingStatus == .closed }) {
                    Toggle(SavingsStrings.text(.showClosed), isOn: $showsClosed)
                        .font(.subheadline.weight(.semibold))
                        .tint(AppPalette.primary)
                        .padding(.horizontal, 4)
                }

                if visibleSavings.isEmpty {
                    ContentUnavailableView(
                        SavingsStrings.text(.emptyTitle),
                        systemImage: "leaf.circle",
                        description: Text(SavingsStrings.text(.addSaving))
                    )
                    .foregroundStyle(AppPalette.background)
                    .frame(maxWidth: .infinity, minHeight: 240)
                } else {
                    ForEach(visibleSavings) { saving in
                        Button {
                            selectedSaving = saving
                        } label: {
                            SavingSummaryCard(
                                saving: saving,
                                variation: NSDecimalNumber(decimal: model?.variations[saving.id] ?? 0).doubleValue
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }

                Button {
                    showsEditor = true
                } label: {
                    Label(SavingsStrings.text(.addSaving), systemImage: "plus.circle.fill")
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
            let loaded = SavingAccountsV2ViewModel(context: modelContext)
            loaded.reload(variationMonth: .now)
            model = loaded
            if let initialAccountID, !openedInitialAccount {
                openedInitialAccount = true
                selectedSaving = visibleSavings.first { $0.id == initialAccountID }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .savingsDidChange)) { _ in
            model?.reload(variationMonth: .now)
        }
        .sheet(isPresented: $showsEditor, onDismiss: { model?.reload(variationMonth: .now) }) {
            SavingEditor(request: SavingEditorRequest())
        }
        .sheet(item: $selectedSaving, onDismiss: { model?.reload(variationMonth: .now) }) { saving in
            SavingAccountV2DetailView(accountID: saving.id)
        }
    }

    private var savingsHeroImage: some View {
        Image(AppStrings.currentLanguage == .portuguese ? "SavingsHero" : "SavingsHeroEnglish")
            .resizable()
            .scaledToFit()
            .frame(maxWidth: .infinity)
            .clipShape(RoundedRectangle(cornerRadius: 22))
            .shadow(color: AppPalette.background.opacity(0.10), radius: 12, y: 6)
    }
}

private struct SavingSummaryCard: View {
    let saving: ManagementV2AssetRow
    let variation: Double

    private var balance: Double { NSDecimalNumber(decimal: saving.balance.decimalValue).doubleValue }
    private var targetRatio: Double? {
        guard let target = saving.targetAmount, target > 0 else { return nil }
        return min(max(balance / target, 0), 1)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: saving.purposeIconName)
                    .font(.title2)
                    .foregroundStyle(AppPalette.positive)
                    .frame(width: 46, height: 46)
                    .background(AppPalette.mintSurface, in: Circle())

                VStack(alignment: .leading, spacing: 4) {
                    Text(saving.displayName)
                        .font(.headline.bold())
                        .foregroundStyle(AppPalette.background)
                    Text(SavingsStrings.text(.saved))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppPalette.mutedText)
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 4) {
                    Text(balance.currencyText)
                        .font(.title3.bold())
                        .foregroundStyle(AppPalette.background)
                    if saving.savingStatus == .closed {
                        Text(saving.savingStatus.title)
                            .font(.caption.bold())
                            .foregroundStyle(AppPalette.positive)
                    }
                }
            }

            HStack {
                Text(variation >= 0 ? "↑ \(variation.currencyText)" : "↓ \(abs(variation).currencyText)")
                    .font(.subheadline.bold())
                    .foregroundStyle(variation >= 0 ? AppPalette.positive : AppPalette.primary)
                Text(AppStrings.text(.month).lowercased())
                    .font(.caption)
                    .foregroundStyle(AppPalette.mutedText)
                Spacer()
            }

            if let target = saving.targetAmount, let targetRatio {
                VStack(alignment: .leading, spacing: 6) {
                    ProgressView(value: targetRatio)
                        .tint(AppPalette.positive)
                    HStack {
                        Text("\(balance.currencyText) / \(target.currencyText)")
                        Spacer()
                        Text(targetRatio.formatted(.percent.precision(.fractionLength(0))))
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

struct SavingEditorRequest: Identifiable {
    let id = UUID()
    let savingID: UUID?
    init(savingID: UUID? = nil) { self.savingID = savingID }
}

private enum SavingPurpose: CaseIterable, Identifiable {
    case emergencyFund
    case savingsAccount
    case investment
    case travel
    case house
    case car
    case children
    case retirement
    case purchase
    case other

    var id: Self { self }

    var title: String {
        switch self {
        case .emergencyFund:
            "Fundo de Emergência"
        case .savingsAccount:
            "Conta Poupança"
        case .investment:
            "Investimento"
        case .travel:
            "Viagem"
        case .house:
            "Casa"
        case .car:
            "Automóvel"
        case .children:
            "Filhos"
        case .retirement:
            "Reforma"
        case .purchase:
            "Compra"
        case .other:
            "Outro"
        }
    }

    var iconName: String {
        switch self {
        case .emergencyFund:
            "cross.case.fill"
        case .savingsAccount:
            "building.columns.fill"
        case .investment:
            "chart.line.uptrend.xyaxis"
        case .travel:
            "airplane"
        case .house:
            "house.fill"
        case .car:
            "car.fill"
        case .children:
            "figure.2.and.child.holdinghands"
        case .retirement:
            "sun.horizon.fill"
        case .purchase:
            "cart.fill"
        case .other:
            "ellipsis.circle.fill"
        }
    }

    static func matching(_ title: String) -> SavingPurpose? {
        allCases.first { $0.title.compare(title, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame }
    }
}

struct SavingEditor: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @State private var currencyCode = AppPreferences.selectedCurrencyCode
    @State private var loaded = false
    @State private var operationID = UUID().uuidString
    let request: SavingEditorRequest
    var onDelete: (() -> Void)? = nil

    @State private var name = ""
    @State private var details = ""
    @State private var selectedPurpose: SavingPurpose = .emergencyFund
    @State private var currentSaved = 0.0
    @State private var targetAmount = 0.0
    @State private var status: SavingStatus = .active
    @State private var validationMessage: String?
    @State private var showsDeleteConfirmation = false
    @State private var isTargetExpanded = false
    @State private var saveNotice: SaveResultNotice?

    private var isEditing: Bool { request.savingID != nil }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    savingPurposePicker
                    .tutorialField(.newSavingPurpose)

                    if selectedPurpose == .other {
                        TextField(SavingsStrings.text(.savingName), text: $name)
                            .foregroundStyle(AppPalette.background)
                            .tint(AppPalette.primary)
                    }

                    TextField(SavingsStrings.text(.savingDescription), text: $details)
                        .foregroundStyle(AppPalette.background)
                        .tint(AppPalette.primary)

                    if isEditing {
                        Toggle(SavingsStrings.text(.active), isOn: Binding(
                            get: { status == .active },
                            set: { status = $0 ? .active : .closed }
                        ))
                        .tint(AppPalette.primary)
                    }
                }
                .listRowBackground(AppPalette.surface)

                Section {
                    if !isEditing {
                        MoneyAmountPicker(title: SavingsStrings.text(.currentSaved), amount: $currentSaved, maximumAmount: 1_000_000, onConfirm: save)
                        .tutorialField(.newSavingBalance)
                    }
                    targetDisclosure
                    .tutorialField(.newSavingTarget)
                }
                .listRowBackground(AppPalette.surface)

                if isEditing {
                    Section {
                        Button(role: .destructive) {
                            showsDeleteConfirmation = true
                        } label: {
                            Label(SavingsStrings.text(.deleteSaving), systemImage: "trash")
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
            .tutorialForm(.growSavings, eligible: !isEditing)
            .navigationTitle(isEditing ? SavingsStrings.text(.editSaving) : SavingsStrings.text(.newSaving))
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
            .alert(SavingsStrings.text(.deleteSavingTitle), isPresented: $showsDeleteConfirmation) {
                Button(AppStrings.text(.cancel), role: .cancel) {}
                Button(AppStrings.text(.delete), role: .destructive, action: deleteSaving)
            } message: {
                Text(SavingsStrings.text(.deleteSavingMessage))
            }
            .validationToast($validationMessage)
            .saveResultAlert($saveNotice, onDismiss: dismiss.callAsFunction)
        }
    }

    private var targetDisclosure: some View {
        VStack(spacing: 10) {
            Button {
                withAnimation(.snappy) {
                    isTargetExpanded.toggle()
                }
            } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(SavingsStrings.text(.targetAmount))
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(AppPalette.background)
                        Text(targetAmount > 0 ? targetAmount.currencyText : SavingsStrings.text(.optionalTarget))
                            .font(.caption)
                            .foregroundStyle(AppPalette.mutedText)
                    }

                    Spacer()

                    Image(systemName: "chevron.down")
                        .font(.caption.bold())
                        .foregroundStyle(AppPalette.mutedText)
                        .rotationEffect(.degrees(isTargetExpanded ? 180 : 0))
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if isTargetExpanded {
                MoneyAmountPicker(
                    title: "\(SavingsStrings.text(.targetAmount)) · \(SavingsStrings.text(.optionalTarget))",
                    amount: $targetAmount,
                    maximumAmount: 1_000_000,
                    onConfirm: save
                )
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
    }

    private var savingPurposePicker: some View {
        VStack(alignment: .leading, spacing: 10) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(SavingPurpose.allCases) { purpose in
                        savingPurposeCard(purpose)
                    }
                }
                .padding(.horizontal, 2)
            }
        }
    }

    private func savingPurposeCard(_ purpose: SavingPurpose) -> some View {
        let isSelected = selectedPurpose == purpose

        return Button {
            selectedPurpose = purpose
            if purpose != .other {
                name = purpose.title
            } else {
                name = ""
            }
        } label: {
            VStack(spacing: 8) {
                ZStack(alignment: .topTrailing) {
                    Image(systemName: purpose.iconName)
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

                Text(purpose.title)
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
        guard !loaded, let id = request.savingID else { return }
        do {
            guard let saving = try SavingAccountV2Repository(context: modelContext).account(id: id)
            else { throw AssetAccountServiceV2Error.accountNotFound }
            currencyCode = saving.currencyCode
            details = saving.details ?? ""
            updatePurposeSelection(for: saving.name)
            targetAmount = saving.targetAmountMinorUnits.map {
                NSDecimalNumber(decimal: MoneyV2Value(minorUnits: $0, currencyCode: currencyCode, minorUnitScale: 2).decimalValue).doubleValue
            } ?? 0
            status = SavingStatus(rawValue: saving.status) ?? .active
            loaded = true
        } catch { validationMessage = error.localizedDescription }
    }

    private func save() {
        validationMessage = nil
        let rawName = selectedPurpose == .other ? name : selectedPurpose.title
        let trimmedName = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedDetails = details.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !trimmedName.isEmpty else {
            validationMessage = SavingsStrings.text(.fillSavingName)
            return
        }

        guard currentSaved > 0 || isEditing else {
            validationMessage = SavingsStrings.text(.fillSavingValue)
            return
        }

        let currency = currencyCode.isEmpty ? "EUR" : currencyCode
        let target = targetAmount > 0 ? MoneyV2Value(legacyDouble: targetAmount, currencyCode: currency, minorUnitScale: 2).minorUnits : nil
        let detail = trimmedDetails.isEmpty ? nil : trimmedDetails
        let service = AssetAccountServiceV2(context: modelContext)
        do {
            if let id = request.savingID {
                guard loaded else { return }
                try service.updateSavingAccount(id: id, name: trimmedName, details: detail,
                    targetAmountMinorUnits: target, status: status.rawValue, operationID: operationID)
            } else {
                let opening = MoneyV2Value(legacyDouble: currentSaved, currencyCode: currency, minorUnitScale: 2)
                _ = try service.createSavingAccount(name: trimmedName, initialBalanceMinorUnits: opening.minorUnits,
                    currencyCode: currency, details: detail, targetAmountMinorUnits: target, status: status.rawValue)
            }
            NotificationCenter.default.post(name: .savingsDidChange, object: nil)
            let message = AppStrings.text(isEditing ? .savingUpdatedMessage : .savingCreatedMessage)
            SaveResultNoticeCenter.shared.show(.saved(String(format: message, detail.map { "\(trimmedName) - \($0)" } ?? trimmedName)))
            dismiss()
        } catch {
            modelContext.rollback()
            validationMessage = error.localizedDescription
        }
    }

    private func updatePurposeSelection(for value: String) {
        if let matchingPurpose = SavingPurpose.matching(value) {
            selectedPurpose = matchingPurpose
            name = matchingPurpose.title
        } else {
            selectedPurpose = .other
            name = value
        }
    }

    private func deleteSaving() {
        guard let id = request.savingID else { return }
        do {
            try AssetAccountServiceV2(context: modelContext).deleteSavingAccount(id: id,
                operationID: operationID, confirmed: true)
            NotificationCenter.default.post(name: .savingsDidChange, object: nil)
            onDelete?()
            dismiss()
        } catch {
            modelContext.rollback()
            validationMessage = error.localizedDescription
        }
    }
}

private extension SavingAccountV2Presentation {
    var displayName: String {
        let detail = details?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return detail.isEmpty ? name : "\(name) - \(detail)"
    }
    var targetAmount: Double? { targetAmountMinorUnits.map(amount) }
    var savingStatus: SavingStatus { SavingStatus(rawValue: status) ?? .active }
}

private extension SavingMovementV2Presentation {
    var movementKind: SavingMovementKind { SavingMovementKind(rawValue: kind) ?? .adjustment }
    var balanceEffect: Double {
        NSDecimalNumber(decimal: MoneyV2Value(minorUnits: amountMinorUnits, currencyCode: currencyCode, minorUnitScale: 2).decimalValue).doubleValue
    }
    var signedAmountText: String { (balanceEffect > 0 ? "+" : "") + balanceEffect.currencyText }
}

struct SavingDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    let saving: SavingAccountV2Presentation
    let viewModel: SavingDetailV2ViewModel
    @State private var savingEditorRequest: SavingEditorRequest?
    @State private var movementEditorRequest: SavingMovementEditorRequest?

    private var balance: Double { saving.amount(saving.balanceMinorUnits) }
    private var monthDeposits: Double { saving.amount(saving.summary.deposits) }
    private var monthWithdrawals: Double { saving.amount(saving.summary.withdrawals) }
    private var monthVariation: Double { saving.amount(saving.summary.variation) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    savingsHeader
                    if saving.targetAmount != nil { targetCard }
                    monthSummaryCard
                    if !balancePoints.isEmpty { evolutionCard }
                    targetSuggestion
                    addMovementButton
                    movementsSection
                }
                .padding()
            }
            .background(AppPalette.appBackground)
            .navigationTitle(saving.displayName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(AppPalette.appBackground, for: .navigationBar)
            .toolbarColorScheme(.light, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(AppStrings.text(.ok)) { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Button(SavingsStrings.text(.addMovement), systemImage: "plus") {
                            movementEditorRequest = SavingMovementEditorRequest(saving: saving)
                        }
                        Button(SavingsStrings.text(.editSaving), systemImage: "pencil") {
                            savingEditorRequest = SavingEditorRequest(savingID: saving.id)
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }
            }
            .sheet(item: $savingEditorRequest, onDismiss: { viewModel.reload() }) { request in
                SavingEditor(request: request) {
                    dismiss()
                }
            }
            .sheet(item: $movementEditorRequest, onDismiss: { viewModel.reload() }) { request in
                SavingMovementEditor(request: request)
            }
        }
        .saveResultToastPresenter()
    }

    private var savingsHeader: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(saving.displayName)
                .font(.title2.bold())
                .foregroundStyle(AppPalette.background)
            Text(balance.currencyText)
                .font(.system(size: 44, weight: .bold))
                .foregroundStyle(AppPalette.background)
                .lineLimit(1)
                .minimumScaleFactor(0.65)
            Text(SavingsStrings.text(.saved))
                .font(.headline)
                .foregroundStyle(AppPalette.mutedText)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 24))
    }

    private var targetCard: some View {
        let target = saving.targetAmount ?? 0
        let remaining = max(target - balance, 0)
        let ratio = target > 0 ? min(max(balance / target, 0), 1) : 0

        return VStack(alignment: .leading, spacing: 10) {
            ProgressView(value: ratio)
                .tint(AppPalette.positive)
            infoRow(SavingsStrings.text(.target), target.currencyText)
            infoRow(SavingsStrings.text(.saved), balance.currencyText)
            infoRow(SavingsStrings.text(.remainingToTarget), remaining.currencyText)
            infoRow(SavingsStrings.text(.targetProgress), ratio.formatted(.percent.precision(.fractionLength(0))))
        }
        .padding(16)
        .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 20))
    }

    private var monthSummaryCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(SavingsStrings.text(.monthSummary))
                .font(.headline.bold())
                .foregroundStyle(AppPalette.background)
            summaryRow(SavingsStrings.text(.currentSaved), balance.currencyText, AppPalette.background)
            summaryRow(SavingsStrings.text(.savedThisMonth), "+\(monthDeposits.currencyText)", AppPalette.positive)
            summaryRow(SavingsStrings.text(.withdrawnThisMonth), "-\(monthWithdrawals.currencyText)", AppPalette.primary)
            summaryRow(
                SavingsStrings.text(.monthVariation),
                monthVariation >= 0 ? "↑ \(monthVariation.currencyText)" : "↓ \(abs(monthVariation).currencyText)",
                monthVariation >= 0 ? AppPalette.positive : AppPalette.primary
            )
        }
        .padding(16)
        .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 20))
    }

    private var evolutionCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(SavingsStrings.text(.savingEvolution))
                .font(.headline.bold())
                .foregroundStyle(AppPalette.background)

            Chart(balancePoints) { point in
                LineMark(
                    x: .value(AppStrings.text(.month), point.monthLabel),
                    y: .value(SavingsStrings.text(.saved), point.balance)
                )
                .foregroundStyle(AppPalette.positive)

                PointMark(
                    x: .value(AppStrings.text(.month), point.monthLabel),
                    y: .value(SavingsStrings.text(.saved), point.balance)
                )
                .foregroundStyle(AppPalette.background)
            }
            .frame(height: 180)
        }
        .padding(16)
        .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 20))
    }

    @ViewBuilder
    private var targetSuggestion: some View {
        if let target = saving.targetAmount, target > 0, balance >= target, saving.savingStatus == .active {
            VStack(alignment: .leading, spacing: 10) {
                Text(SavingsStrings.text(.markClosedPrompt))
                    .font(.subheadline.bold())
                    .foregroundStyle(AppPalette.background)
                Button(SavingsStrings.text(.markAsClosed)) {
                    do {
                        try AssetAccountServiceV2(context: modelContext).updateSavingAccount(id: saving.id,
                            name: saving.name, details: saving.details, targetAmountMinorUnits: saving.targetAmountMinorUnits,
                            status: SavingStatus.closed.rawValue, operationID: UUID().uuidString)
                        refresh()
                    } catch {
                        modelContext.rollback()
                        SaveResultNoticeCenter.shared.show(.failure(error.localizedDescription))
                    }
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
            movementEditorRequest = SavingMovementEditorRequest(saving: saving)
        } label: {
            Label(SavingsStrings.text(.movements), systemImage: "plus.circle.fill")
                .font(.headline.weight(.semibold))
                .foregroundStyle(AppPalette.surface)
                .frame(maxWidth: .infinity, minHeight: 52)
                .background(AppPalette.background, in: RoundedRectangle(cornerRadius: 16))
        }
        .buttonStyle(.plain)
    }

    private var movementsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(SavingsStrings.text(.movements))
                .font(.headline.bold())
                .foregroundStyle(AppPalette.background)

            if movementGroups.isEmpty {
                ContentUnavailableView(SavingsStrings.text(.noMovements), systemImage: "list.bullet.rectangle")
                    .foregroundStyle(AppPalette.background)
                    .frame(maxWidth: .infinity, minHeight: 150)
            } else {
                ForEach(movementGroups) { group in
                    LazyVStack(alignment: .leading, spacing: 8) {
                        Text(group.month.monthTitle)
                            .font(.subheadline.bold())
                            .foregroundStyle(AppPalette.mutedText)
                        ForEach(group.movements) { movement in
                            SavingMovementRow(
                                movement: movement,
                                onEdit: { movementEditorRequest = SavingMovementEditorRequest(saving: saving, movement: movement) },
                                onDelete: { deleteMovement(movement) }
                            )
                            .onAppear { viewModel.loadMore(after: movement.id) }
                        }
                    }
                }
            }
        }
        .padding(16)
        .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 20))
    }

    private var movementGroups: [SavingMovementGroup] {
        Dictionary(grouping: saving.movements, by: { $0.occurredAt.monthStart })
            .map { SavingMovementGroup(month: $0.key, movements: $0.value) }
            .sorted { $0.month > $1.month }
    }

    private var balancePoints: [SavingBalancePoint] {
        saving.summary.closingBalances.map { SavingBalancePoint(month: $0.key, balance: saving.amount($0.value)) }
            .sorted { $0.month < $1.month }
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

    private func refresh() {
        viewModel.reload()
        NotificationCenter.default.post(name: .savingsDidChange, object: nil)
    }

    private func deleteMovement(_ movement: SavingMovementV2Presentation) {
        do {
            try AssetMovementServiceV2(context: modelContext).deleteSavingMovement(effectID: movement.id,
                operationID: UUID().uuidString)
            refresh()
        } catch {
            modelContext.rollback()
            SaveResultNoticeCenter.shared.show(.failure(error.localizedDescription))
        }
    }
}

private struct SavingMovementGroup: Identifiable {
    let month: Date
    let movements: [SavingMovementV2Presentation]

    var id: Date { month }
}

private struct SavingMovementRow: View {
    let movement: SavingMovementV2Presentation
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
                if let note = movement.note, !note.isEmpty {
                    Text(note)
                        .font(.caption)
                        .foregroundStyle(AppPalette.mutedText)
                }
            }

            Spacer()

            Text(movement.signedAmountText)
                .font(.subheadline.bold())
                .foregroundStyle(movement.balanceEffect >= 0 ? AppPalette.positive : AppPalette.primary)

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

struct SavingMovementEditorRequest: Identifiable {
    let id = UUID()
    let saving: SavingAccountV2Presentation
    let movement: SavingMovementV2Presentation?

    init(saving: SavingAccountV2Presentation, movement: SavingMovementV2Presentation? = nil) {
        self.saving = saving
        self.movement = movement
    }
}

private struct SavingMovementEditor: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @State private var spendAccounts: [ManagementV2AccountRow] = []

    let request: SavingMovementEditorRequest

    @State private var kind: SavingMovementKind = .deposit
    @State private var note = ""
    @State private var amount = 0.0
    @State private var date = Date()
    @State private var transferToIncome = false
    @State private var selectedAccountID: UUID?
    @State private var validationMessage: String?
    @State private var saveNotice: SaveResultNotice?

    private var isEditing: Bool { request.movement != nil }

    private var availableBalanceForWithdrawal: Double {
        currentSavingBalance - (request.movement?.balanceEffect ?? 0)
    }

    private var currentSavingBalance: Double {
        request.saving.amount(request.saving.balanceMinorUnits)
    }

    private var savingBalanceDifference: Double {
        let previousEffect = request.movement?.balanceEffect ?? 0
        return kind.balanceEffect(for: amount) - previousEffect
    }

    private var resultingSavingBalance: Double {
        currentSavingBalance + savingBalanceDifference
    }

    private var primarySpendAccountID: UUID? {
        spendAccounts.first(where: \.isPrimary)?.id ?? spendAccounts.first?.id
    }

    private var orderedSpendAccounts: [ManagementV2AccountRow] {
        spendAccounts.sorted {
            $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker(SavingsStrings.text(.movementType), selection: $kind) {
                        ForEach(SavingMovementKind.allCases) { kind in
                            Label(kind.title, systemImage: kind.iconName).tag(kind)
                        }
                    }
                    .tint(AppPalette.background)

                    if kind == .withdrawal {
                        HStack(spacing: 10) {
                            Toggle(transferToIncome ? SavingsStrings.text(.transferToIncome) : SavingsStrings.text(.doNotTransferToIncome), isOn: $transferToIncome)
                                .font(.subheadline.weight(.semibold))
                                .tint(AppPalette.primary)
                            HelpIconButton(
                                title: SavingsStrings.text(.transferToIncome),
                                message: SavingsStrings.text(.transferToIncomeHelp)
                            )
                        }

                        if transferToIncome {
                            accountSelectionStrip
                        }
                    }

                    DatePicker(SavingsStrings.text(.movementDate), selection: $date, displayedComponents: .date)
                        .tint(AppPalette.primary)

                    TextField(SavingsStrings.text(.movementNote), text: $note)
                        .foregroundStyle(AppPalette.background)
                        .tint(AppPalette.primary)
                }
                .listRowBackground(AppPalette.surface)

                Section {
                    savingBalancePreview
                }
                .listRowBackground(AppPalette.surface)

                Section {
                    MoneyAmountPicker(title: AppStrings.text(.value), amount: $amount, maximumAmount: 1_000_000, onConfirm: save)
                }
                .listRowBackground(AppPalette.surface)
            }
            .scrollContentBackground(.hidden)
            .background(AppPalette.appBackground)
            .navigationTitle(isEditing ? SavingsStrings.text(.editMovement) : SavingsStrings.text(.addMovement))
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
            .validationToast($validationMessage)
            .saveResultAlert($saveNotice, onDismiss: dismiss.callAsFunction)
        }
    }

    private var savingBalancePreview: some View {
        VStack(spacing: 12) {
            balancePreviewRow(
                title: savingsMovementText("Total atual da poupança", "Current saving total"),
                value: currentSavingBalance.currencyText,
                color: AppPalette.background
            )

            Divider()

            balancePreviewRow(
                title: savingsMovementText("Diferença", "Difference"),
                value: signedCurrencyText(savingBalanceDifference),
                color: savingBalanceDifference < 0 ? AppPalette.warning : AppPalette.mediumGreen
            )

            Divider()

            balancePreviewRow(
                title: savingsMovementText("Total após o movimento", "Total after movement"),
                value: resultingSavingBalance.currencyText,
                color: AppPalette.savings
            )
        }
        .accessibilityIdentifier("savingMovement.balancePreview")
    }

    private func balancePreviewRow(title: String, value: String, color: Color) -> some View {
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
        let sign = value < 0 ? "−" : "+"
        return "\(sign) \(abs(value).currencyText)"
    }

    private func savingsMovementText(_ portuguese: String, _ english: String) -> String {
        AppStrings.currentLanguage == .portuguese ? portuguese : english
    }

    private func loadInitialValues() {
        let accounts = AccountsV2ViewModel(context: modelContext)
        accounts.reload()
        spendAccounts = accounts.rows.filter { $0.currencyCode == request.saving.currencyCode }
        selectedAccountID = primarySpendAccountID
        guard let movement = request.movement else { return }
        kind = movement.movementKind == .adjustment ? .deposit : movement.movementKind
        note = movement.note ?? ""
        amount = abs(movement.balanceEffect)
        date = movement.occurredAt
        do {
            if let linked = try AssetMovementServiceV2(context: modelContext).withdrawalIncome(effectID: movement.id) {
                transferToIncome = true
                selectedAccountID = linked.accountID ?? primarySpendAccountID
            }
        } catch { validationMessage = error.localizedDescription }
    }

    private var accountSelectionStrip: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(AppStrings.text(.account))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AppPalette.background)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(orderedSpendAccounts) { account in
                        accountSelectionButton(account)
                    }
                }
                .padding(.horizontal, 2)
            }
        }
    }

    private func accountSelectionButton(_ account: ManagementV2AccountRow) -> some View {
        let isSelected = (selectedAccountID ?? primarySpendAccountID) == account.id
        let balance = NSDecimalNumber(decimal: account.balance.decimalValue).doubleValue

        return Button {
            selectedAccountID = account.id
        } label: {
            HStack(spacing: 8) {
                TransactionBrandIconView(brandIconURL: account.brand.url, brandDomain: account.brand.domain,
                    fallbackSystemName: account.iconName, color: isSelected ? AppPalette.surface : account.tint,
                    background: .clear, size: 38)

                VStack(alignment: .leading, spacing: 2) {
                    Text(account.name)
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                    Text(balance.currencyText)
                        .font(.caption.weight(.medium))
                        .lineLimit(1)
                }
            }
            .foregroundStyle(isSelected ? AppPalette.surface : AppPalette.background)
            .frame(width: 174, height: 72, alignment: .leading)
            .padding(.horizontal, 12)
            .background(isSelected ? AppPalette.background : AppPalette.surface, in: RoundedRectangle(cornerRadius: 14))
            .overlay {
                RoundedRectangle(cornerRadius: 14)
                    .stroke(isSelected ? AppPalette.background : AppPalette.separator, lineWidth: 1)
            }
        }
        .buttonStyle(.plain)
    }

    private func save() {
        validationMessage = nil
        guard amount > 0 else {
            validationMessage = SavingsStrings.text(.fillMovementValue)
            return
        }
        guard kind != .withdrawal || amount <= availableBalanceForWithdrawal else {
            validationMessage = SavingsStrings.text(.withdrawalAboveBalance)
            return
        }

        let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)

        let transfer = kind == .withdrawal && transferToIncome
        let destination = selectedAccountID ?? primarySpendAccountID
        guard !transfer || destination != nil else {
            validationMessage = AppStrings.text(.account)
            return
        }
        let value = MoneyV2Value(legacyDouble: amount, currencyCode: request.saving.currencyCode, minorUnitScale: 2)
        do {
            try AssetMovementServiceV2(context: modelContext).saveSavingEntry(savingID: request.saving.id,
                effectID: request.movement?.id ?? "saving-effect::\(request.id.uuidString)",
                operationID: "saving-movement::\(request.id.uuidString)", amountMinorUnits: value.minorUnits,
                kind: kind, note: trimmedNote.isEmpty ? nil : trimmedNote, date: date,
                incomeAccountID: transfer ? destination : nil, editing: isEditing)
            NotificationCenter.default.post(name: .savingsDidChange, object: nil)
            SaveResultNoticeCenter.shared.show(.saved(String(format: AppStrings.text(.savingMovementSavedMessage), kind.title)))
            dismiss()
        } catch { validationMessage = error.localizedDescription }
    }
}
