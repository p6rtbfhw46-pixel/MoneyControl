//
//  SettingsEditor.swift
//  MoneyControl
//

import CryptoKit
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct SettingsEditor: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @AppStorage("hasCompletedInitialSetup") private var hasCompletedInitialSetup = false
    @AppStorage(AppPreferences.selectedCurrencyCodeKey) private var selectedCurrencyCode = ""
    @AppStorage(AppColorPalette.storageKey) private var selectedColorPalette = AppColorPalette.original.rawValue
    @AppStorage(AppPreferences.appLockEnabledKey) private var appLockEnabled = false
    @AppStorage(AppPreferences.appLockBiometricsEnabledKey) private var appLockBiometricsEnabled = false
    @AppStorage(AppPreferences.notificationsEnabledKey) private var notificationsEnabled = true
    @AppStorage(AppPreferences.launchPaymentReminderEnabledKey) private var launchPaymentReminderEnabled = true
    @AppStorage(AppPreferences.showsCurrentAccountBalanceCardKey) private var showsCurrentAccountBalanceCard = true
    @AppStorage(AppPreferences.showsCurrentAccountPlanningCardsKey) private var showsCurrentAccountPlanningCards = true
    @State private var selectedTab: SettingsTab = .budget
    @State private var showsDeleteAllDataConfirmation = false
    @State private var isExportingBackup = false
    @State private var isImportingBackup = false
    @State private var backupDocument = SpendWiseBackupDocument(data: Data())
    @State private var pendingImportedBackup: Data?
    @State private var pendingEncryptedBackup: EncryptedSpendWiseBackup?
    @State private var backupNotice: BackupNotice?
    @State private var backupHelp: BackupNotice?
    @State private var showsExportPasswordPrompt = false
    @State private var showsImportPasswordPrompt = false
    @State private var exportPassword = ""
    @State private var exportPasswordConfirmation = ""
    @State private var importPassword = ""
    @State private var showsAppLockSetup = false
    @State private var showsDisableAppLockConfirmation = false

    private var onTutorial: (SpendWiseTutorialID) -> Void = { _ in }

    init(openingTab: SettingsTab = .budget, onTutorial: @escaping (SpendWiseTutorialID) -> Void = { _ in }) {
        self.onTutorial = onTutorial
        _selectedTab = State(initialValue: openingTab)
    }

    init(openingCredits: Bool) {
        _selectedTab = State(initialValue: openingCredits ? .credits : .budget)
    }

    private var backupFilename: String {
        "spendwise-backup-\(Date().backupFilenameDate).json"
    }

    private var currencyCodes: [String] {
        Locale.commonISOCurrencyCodes.sorted()
    }

    private var showsBackupHelp: Binding<Bool> {
        Binding(
            get: { backupHelp != nil },
            set: { if !$0 { backupHelp = nil } }
        )
    }

    private var hasPendingImportedBackup: Binding<Bool> {
        Binding(
            get: { pendingImportedBackup != nil },
            set: { if !$0 { pendingImportedBackup = nil } }
        )
    }

    private var showsBackupNotice: Binding<Bool> {
        Binding(
            get: { backupNotice != nil },
            set: { if !$0 { backupNotice = nil } }
        )
    }

    var body: some View {
        NavigationStack {
            appSettingsView
                .background(AppPalette.appBackground)
                .navigationTitle(AppStrings.text(.settings))
            .toolbarBackground(AppPalette.appBackground, for: .navigationBar)
            .toolbarColorScheme(.light, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(AppStrings.text(.ok)) { dismiss() }
                        .liquidGlassButtonStyle()
                }
            }
        }
    }

    private var appSettingsView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text(AppStrings.text(.applicationSection).uppercased())
                    .font(.caption.bold())
                    .foregroundStyle(AppPalette.background)
                    .padding(.horizontal, 4)

                VStack(spacing: 0) {
                    appSettingsNavigationRow(
                        title: AppStrings.text(.preferences),
                        subtitle: "",
                        systemImage: "gearshape",
                        destination: appPreferencesView
                    )

                    Divider().padding(.leading, 74)

                    appSettingsNavigationRow(
                        title: AppStrings.text(.dataPrivacy),
                        subtitle: AppStrings.text(.dataPrivacySubtitle),
                        systemImage: "lock.shield",
                        destination: appDataPrivacyView
                    )

                    Divider().padding(.leading, 74)

                    appSettingsNavigationRow(
                        title: AppStrings.currentLanguage == .portuguese ? "Tutoriais" : "Tutorials",
                        subtitle: AppStrings.currentLanguage == .portuguese
                            ? "Consulte ou repita as ajudas interativas da aplicação."
                            : "View or replay the app's interactive guides.",
                        systemImage: "graduationcap",
                        destination: TutorialsV2View { tutorial in
                            onTutorial(tutorial)
                            dismiss()
                        }
                    )

                    Divider().padding(.leading, 74)

                    appSettingsNavigationRow(
                        title: AppStrings.text(.aboutSpendWise),
                        subtitle: AppStrings.text(.aboutSpendWiseSubtitle),
                        systemImage: "info.circle",
                        destination: appAboutView
                    )

                }
                .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 22))
                .shadow(color: AppPalette.background.opacity(0.06), radius: 14, y: 8)
            }
            .padding()
        }
        .foregroundStyle(AppPalette.background)
        .tint(AppPalette.background)
        .background(AppPalette.appBackground)
    }

    private func appSettingsNavigationRow<Destination: View>(
        title: String,
        subtitle: String,
        systemImage: String,
        destination: Destination
    ) -> some View {
        NavigationLink(destination: destination) {
            HStack(spacing: 16) {
                Image(systemName: systemImage)
                    .font(.title2.weight(.medium))
                    .foregroundStyle(AppPalette.background)
                    .frame(width: 44, height: 44)

                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.headline.bold())
                        .foregroundStyle(AppPalette.background)
                    if !subtitle.isEmpty {
                        Text(subtitle)
                            .font(.subheadline)
                            .foregroundStyle(AppPalette.mutedText)
                            .multilineTextAlignment(.leading)
                    }
                }

                Spacer(minLength: 8)

                Image(systemName: "chevron.right")
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(AppPalette.mutedText)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var appPreferencesView: some View {
        Form {
            Section {
                Picker(selection: $selectedCurrencyCode) {
                    Text("\(AppStrings.text(.deviceRegionCurrency)) (\(AppPreferences.deviceCurrencyCode))")
                        .tag("")
                    ForEach(currencyCodes, id: \.self) { code in
                        Text(currencyOptionTitle(for: code))
                            .tag(code)
                    }
                } label: {
                    Label(AppStrings.text(.currency), systemImage: "coloncurrencysign.circle")
                }

                Text(AppStrings.text(.currencyFormatHelp))
                    .font(.caption)
                    .foregroundStyle(AppPalette.mutedText)
            }
            .listRowBackground(AppPalette.surface)

            Section {
                Toggle(isOn: $notificationsEnabled) {
                    Label(AppStrings.localized("Notificações", "Notifications"), systemImage: notificationsEnabled ? "bell.fill" : "bell.slash")
                        .font(.headline.bold())
                        .foregroundStyle(AppPalette.background)
                }
                .tint(AppPalette.primary)

                Text(AppStrings.localized("A app pode usar notificações para avisos importantes, como despesas por pagar e lembretes relacionados com o orçamento.", "SpendWise can send notifications about unpaid expenses and budget reminders."))
                    .font(.caption)
                    .foregroundStyle(AppPalette.mutedText)
                    .fixedSize(horizontal: false, vertical: true)

                Toggle(isOn: $launchPaymentReminderEnabled) {
                    Label(AppStrings.localized("Aviso ao abrir a app", "Reminder at launch"), systemImage: "exclamationmark.circle")
                        .font(.headline.bold())
                        .foregroundStyle(AppPalette.background)
                }
                .tint(AppPalette.primary)

                Text(AppStrings.localized("Mostra um aviso no início ao abrir a app quando existir algo a pagar.", "Show a reminder when you open the app if a payment is due."))
                    .font(.caption)
                    .foregroundStyle(AppPalette.mutedText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .listRowBackground(AppPalette.surface)

            Section {
                Toggle(isOn: $showsCurrentAccountBalanceCard) {
                    Label(
                        AppStrings.currentLanguage == .portuguese
                            ? "Mostrar saldo disponível"
                            : "Show available balance",
                        systemImage: "creditcard"
                    )
                    .font(.headline.bold())
                    .foregroundStyle(AppPalette.background)
                }
                .tint(AppPalette.primary)

                Text(
                    AppStrings.currentLanguage == .portuguese
                        ? "O cartão apresenta o saldo disponível nas contas. Desative esta opção para ocultá-lo da Conta Corrente."
                        : "This card shows the balance available in your accounts. Turn this option off to hide it from the Current Account."
                )
                .font(.caption)
                .foregroundStyle(AppPalette.mutedText)
                .fixedSize(horizontal: false, vertical: true)

                Toggle(isOn: $showsCurrentAccountPlanningCards) {
                    Label(
                        AppStrings.currentLanguage == .portuguese
                            ? "Mostrar cartões do mês"
                            : "Show monthly cards",
                        systemImage: "rectangle.grid.2x2"
                    )
                    .font(.headline.bold())
                    .foregroundStyle(AppPalette.background)
                }
                .tint(AppPalette.primary)

                Text(
                    AppStrings.currentLanguage == .portuguese
                        ? "Ainda por Pagar apresenta as despesas pendentes. Disponível no mês mostra quanto poderá ficar disponível depois das receitas e despesas previstas. Desative esta opção para ocultar os dois cartões."
                        : "Unpaid shows pending expenses. Available this month shows what may remain after expected income and expenses. Turn this option off to hide both cards."
                )
                .font(.caption)
                .foregroundStyle(AppPalette.mutedText)
                .fixedSize(horizontal: false, vertical: true)
            } header: {
                Text(
                    AppStrings.currentLanguage == .portuguese
                        ? "Conta Corrente"
                        : "Current Account"
                )
            }
            .listRowBackground(AppPalette.surface)

            Section(AppStrings.text(.appearance)) {
                Text(AppStrings.text(.colorPalette))
                    .font(.headline.bold())
                    .foregroundStyle(AppPalette.background)

                ForEach(AppColorPalette.allCases) { palette in
                    Button {
                        selectedColorPalette = palette.rawValue
                    } label: {
                        HStack(spacing: 12) {
                            HStack(spacing: 0) {
                                ForEach(palette.previewColors.indices, id: \.self) { index in
                                    palette.previewColors[index]
                                        .frame(width: 22, height: 34)
                                }
                            }
                            .clipShape(RoundedRectangle(cornerRadius: 8))

                            Text(palette.title)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(AppPalette.background)

                            Spacer()

                            Image(systemName: selectedColorPalette == palette.rawValue ? "checkmark.circle.fill" : "circle")
                                .font(.title3)
                                .foregroundStyle(
                                    selectedColorPalette == palette.rawValue
                                        ? AppPalette.primary
                                        : AppPalette.secondaryText
                                )
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }

                Text(AppStrings.text(.colorPaletteHelp))
                    .font(.caption)
                    .foregroundStyle(AppPalette.mutedText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .listRowBackground(AppPalette.surface)

        }
        .navigationTitle(AppStrings.text(.preferences))
        .navigationBarTitleDisplayMode(.inline)
        .scrollContentBackground(.hidden)
        .foregroundStyle(AppPalette.background)
        .tint(AppPalette.background)
        .background(AppPalette.appBackground)
    }

    private var appDataPrivacyView: some View {
        Form {
            Section {
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: "shield.checkered")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(AppPalette.savings)
                        .frame(width: 34, height: 34)
                        .background(AppPalette.mintSurface, in: Circle())

                    VStack(alignment: .leading, spacing: 6) {
                        Text(AppStrings.text(.appSecurityTitle))
                            .font(.headline.bold())
                            .foregroundStyle(AppPalette.background)

                        Text(AppStrings.text(.appSecurityMessage))
                            .font(.subheadline)
                            .foregroundStyle(AppPalette.mutedText)
                            .fixedSize(horizontal: false, vertical: true)

                    }
                }
                .padding(.vertical, 4)
            }
            .listRowBackground(AppPalette.surface)

            Section {
                Button {
                    if appLockEnabled {
                        showsDisableAppLockConfirmation = true
                    } else {
                        showsAppLockSetup = true
                    }
                } label: {
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: appLockEnabled ? "lock.fill" : "lock.open")
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(appLockEnabled ? AppPalette.background : AppPalette.mutedText)
                            .frame(width: 30, height: 30)

                        VStack(alignment: .leading, spacing: 6) {
                            Text(AppStrings.localized("Bloquear app com código", "Lock app with passcode"))
                                .font(.headline.bold())
                                .foregroundStyle(AppPalette.background)

                            Text(appLockEnabled ? AppStrings.localized("A SpendWise pede autenticação ao voltar à app.", "SpendWise asks you to authenticate when you return to the app.") : AppStrings.localized("Crie um código de 4 dígitos para proteger o acesso à app.", "Create a 4-digit passcode to protect access to the app."))
                                .font(.subheadline)
                                .foregroundStyle(AppPalette.mutedText)
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        Spacer()

                        Image(systemName: appLockEnabled ? "checkmark.circle.fill" : "circle")
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(appLockEnabled ? AppPalette.positive : AppPalette.secondaryText)
                    }
                    .padding(.vertical, 4)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                Button {
                    appLockBiometricsEnabled.toggle()
                } label: {
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: appLockBiometricsEnabled ? "checkmark.square.fill" : "square")
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(appLockBiometricsEnabled ? AppPalette.primary : AppPalette.mutedText)
                            .frame(width: 30, height: 30)

                        VStack(alignment: .leading, spacing: 6) {
                            Text(AppStrings.localized("Usar \(AppLockService.biometricTypeName)", "Use \(AppLockService.biometricTypeName)"))
                                .font(.headline.bold())
                                .foregroundStyle(AppPalette.background)

                            Text(AppStrings.localized("Permite desbloquear com biometria e manter o código como alternativa.", "Use biometrics to unlock the app and keep your passcode as a backup."))
                                .font(.subheadline)
                                .foregroundStyle(AppPalette.mutedText)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(.vertical, 4)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(!appLockEnabled || !AppLockService.biometricsAvailable)
                .opacity(appLockEnabled && AppLockService.biometricsAvailable ? 1 : 0.45)
            }
            .listRowBackground(AppPalette.surface)

            Section {
                Text(AppStrings.text(.appDataPrivacyNote))
                    .font(.subheadline)
                    .foregroundStyle(AppPalette.mutedText)

                BackupActionRow(
                    title: AppStrings.text(.exportBackup),
                    systemImage: "square.and.arrow.up",
                    helpMessage: AppStrings.text(.exportBackupHelp),
                    onHelp: { backupHelp = BackupNotice(title: AppStrings.text(.exportBackup), message: $0) },
                    action: {
                        exportPassword = ""
                        exportPasswordConfirmation = ""
                        showsExportPasswordPrompt = true
                    }
                )

                BackupActionRow(
                    title: AppStrings.text(.importBackup),
                    systemImage: "square.and.arrow.down",
                    helpMessage: AppStrings.text(.importBackupHelp),
                    onHelp: { backupHelp = BackupNotice(title: AppStrings.text(.importBackup), message: $0) },
                    action: { isImportingBackup = true }
                )

                BackupActionRow(
                    title: AppStrings.text(.deleteAllData),
                    systemImage: "trash",
                    helpMessage: AppStrings.text(.deleteAllDataMessage),
                    isDestructive: true,
                    onHelp: { backupHelp = BackupNotice(title: AppStrings.text(.deleteAllData), message: $0) },
                    action: { showsDeleteAllDataConfirmation = true }
                )
            }
            .listRowBackground(AppPalette.surface)
        }
        .navigationTitle(AppStrings.text(.dataPrivacy))
        .navigationBarTitleDisplayMode(.inline)
        .scrollContentBackground(.hidden)
        .foregroundStyle(AppPalette.background)
        .tint(AppPalette.background)
        .background(AppPalette.appBackground)
        .sheet(isPresented: $showsAppLockSetup) {
            AppLockView(mode: .setup, allowsBiometrics: false) {
                appLockEnabled = true
                appLockBiometricsEnabled = AppLockService.biometricsAvailable
                showsAppLockSetup = false
            }
        }
        .alert(AppStrings.localized("Remover bloqueio da app?", "Remove app lock?"), isPresented: $showsDisableAppLockConfirmation) {
            Button(AppStrings.text(.cancel), role: .cancel) {}
            Button(AppStrings.localized("Remover", "Remove"), role: .destructive) {
                AppLockService.deletePIN()
                appLockEnabled = false
                appLockBiometricsEnabled = false
            }
        } message: {
            Text(AppStrings.localized("A app deixará de pedir código ou biometria ao abrir.", "The app will no longer ask for a passcode or biometrics when you open it."))
        }
        .alert(AppStrings.text(.deleteAllDataTitle), isPresented: $showsDeleteAllDataConfirmation) {
            Button(AppStrings.text(.cancel), role: .cancel) {}
            Button(AppStrings.text(.delete), role: .destructive, action: deleteAllData)
        } message: {
            Text(AppStrings.text(.deleteAllDataMessage))
        }
        .alert(backupHelp?.title ?? "", isPresented: showsBackupHelp) {
            Button(AppStrings.text(.ok)) { backupHelp = nil }
        } message: {
            Text(backupHelp?.message ?? "")
        }
        .alert(AppStrings.localized("Encriptar backup", "Encrypt backup"), isPresented: $showsExportPasswordPrompt) {
            SecureField(AppStrings.localized("Palavra-passe", "Password"), text: $exportPassword)
            SecureField(AppStrings.localized("Confirmar palavra-passe", "Confirm password"), text: $exportPasswordConfirmation)
            Button(AppStrings.text(.cancel), role: .cancel) {
                exportPassword = ""
                exportPasswordConfirmation = ""
            }
            Button(AppStrings.text(.exportBackup)) {
                exportEncryptedBackup()
            }
        } message: {
            Text(AppStrings.localized("Defina uma palavra-passe para proteger o ficheiro. Vai precisar dela para importar este backup.", "Set a password to protect the file. You will need it to import this backup."))
        }
        .alert(AppStrings.text(.importBackupConfirmationTitle), isPresented: hasPendingImportedBackup) {
            Button(AppStrings.text(.cancel), role: .cancel) { pendingImportedBackup = nil }
            Button(AppStrings.text(.continueAction), role: .destructive, action: importPendingBackup)
        } message: {
            Text(AppStrings.text(.importBackupConfirmationMessage))
        }
        .alert(AppStrings.localized("Backup encriptado", "Encrypted backup"), isPresented: $showsImportPasswordPrompt) {
            SecureField(AppStrings.localized("Palavra-passe", "Password"), text: $importPassword)
            Button(AppStrings.text(.cancel), role: .cancel) {
                pendingEncryptedBackup = nil
                importPassword = ""
            }
            Button(AppStrings.text(.importBackup)) {
                decryptPendingBackup()
            }
        } message: {
            Text(AppStrings.localized("Introduza a palavra-passe usada ao exportar este backup.", "Enter the password used to export this backup."))
        }
        .alert(backupNotice?.title ?? "", isPresented: showsBackupNotice) {
            Button(AppStrings.text(.ok)) { backupNotice = nil }
        } message: {
            Text(backupNotice?.message ?? "")
        }
        .fileExporter(
            isPresented: $isExportingBackup,
            document: backupDocument,
            contentType: .json,
            defaultFilename: backupFilename
        ) { result in
            handleExportResult(result)
        }
        .fileImporter(isPresented: $isImportingBackup, allowedContentTypes: [.json]) { result in
            handleImportResult(result)
        }
    }

    private var appAboutView: some View {
        Form {
            Section {
                LabeledContent(AppStrings.text(.appName), value: AppStrings.text(.appName))
                LabeledContent(AppStrings.text(.appVersion), value: appVersionText)
            }
            .listRowBackground(AppPalette.surface)

            Section {
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: "chart.line.uptrend.xyaxis")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(AppPalette.background)
                        .frame(width: 34, height: 34)
                        .background(AppPalette.mintSurface, in: Circle())

                    VStack(alignment: .leading, spacing: 6) {
                        Text(AppStrings.text(.aboutSpendWisePurposeTitle))
                            .font(.headline.bold())
                            .foregroundStyle(AppPalette.background)

                        Text(AppStrings.text(.aboutSpendWisePurposeMessage))
                            .font(.subheadline)
                            .foregroundStyle(AppPalette.mutedText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.vertical, 4)
            }
            .listRowBackground(AppPalette.surface)
        }
        .navigationTitle(AppStrings.text(.aboutSpendWise))
        .navigationBarTitleDisplayMode(.inline)
        .scrollContentBackground(.hidden)
        .foregroundStyle(AppPalette.background)
        .tint(AppPalette.background)
        .background(AppPalette.appBackground)
    }

    private var appVersionText: String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""
        return build.isEmpty ? version : "\(version) (\(build))"
    }

    private func currencyOptionTitle(for code: String) -> String {
        if let currencyName = Locale.autoupdatingCurrent.localizedString(forCurrencyCode: code) {
            return "\(code) · \(currencyName)"
        }
        return code
    }

    private func exportEncryptedBackup() {
        do {
            guard !exportPassword.isEmpty else {
                throw BackupError.emptyPassword
            }
            guard exportPassword == exportPasswordConfirmation else {
                throw BackupError.passwordMismatch
            }

            let service = SpendWiseV2BackupService(context: modelContext)
            backupDocument = SpendWiseBackupDocument(data: try service.exportEncryptedData(password: exportPassword))
            exportPassword = ""
            exportPasswordConfirmation = ""
            isExportingBackup = true
        } catch {
            backupNotice = BackupNotice(
                title: AppStrings.text(.exportBackupFailureTitle),
                message: backupErrorMessage(error)
            )
        }
    }

    private func handleExportResult(_ result: Result<URL, Error>) {
        switch result {
        case .success:
            backupNotice = BackupNotice(
                title: AppStrings.text(.exportBackupSuccessTitle),
                message: AppStrings.text(.exportBackupSuccessMessage)
            )
        case .failure(let error):
            backupNotice = BackupNotice(
                title: AppStrings.text(.exportBackupFailureTitle),
                message: error.localizedDescription
            )
        }
    }

    private func handleImportResult(_ result: Result<URL, Error>) {
        switch result {
        case .success(let url):
            do {
                let canAccess = url.startAccessingSecurityScopedResource()
                defer {
                    if canAccess {
                        url.stopAccessingSecurityScopedResource()
                    }
                }

                let data = try Data(contentsOf: url)
                if let encryptedBackup = try? JSONDecoder().decode(EncryptedSpendWiseBackup.self, from: data) {
                    pendingEncryptedBackup = encryptedBackup
                    importPassword = ""
                    showsImportPasswordPrompt = true
                } else {
                    try SpendWiseV2BackupService(context: modelContext).validateBackup(data)
                    pendingImportedBackup = data
                }
            } catch {
                backupNotice = BackupNotice(
                    title: AppStrings.text(.importBackupFailureTitle),
                    message: backupErrorMessage(error)
                )
            }
        case .failure(let error):
            backupNotice = BackupNotice(
                title: AppStrings.text(.importBackupFailureTitle),
                message: error.localizedDescription
            )
        }
    }

    private func decryptPendingBackup() {
        do {
            guard let pendingEncryptedBackup else {
                throw BackupError.invalidBackup
            }
            guard !importPassword.isEmpty else {
                throw BackupError.emptyPassword
            }

            let backupData = try pendingEncryptedBackup.decrypt(password: importPassword)
            try SpendWiseV2BackupService(context: modelContext).validateBackup(backupData)
            pendingImportedBackup = backupData
            self.pendingEncryptedBackup = nil
            importPassword = ""
        } catch {
            backupNotice = BackupNotice(
                title: AppStrings.text(.importBackupFailureTitle),
                message: backupErrorMessage(error)
            )
        }
    }

    private func backupErrorMessage(_ error: Error) -> String {
        switch error {
        case BackupError.emptyPassword:
            return AppStrings.localized("Introduza uma palavra-passe para proteger o backup.", "Enter a password to protect the backup.")
        case BackupError.passwordMismatch:
            return AppStrings.localized("As palavras-passe não coincidem.", "The passwords do not match.")
        case BackupError.invalidBackup, SpendWiseV2BackupError.invalidFormat:
            return AppStrings.text(.importBackupFailureMessage)
        case BackupError.unsupportedVersion:
            return AppStrings.localized("Este backup pertence a uma versão com uma estrutura de dados diferente e não pode ser restaurado nesta versão da app.", "This backup uses a different data format and cannot be restored in this version of the app.")
        case BackupError.invalidPassword:
            return AppStrings.localized("Não foi possível desencriptar o backup. Confirme a palavra-passe.", "Could not decrypt the backup. Check your password.")
        default:
            return error.localizedDescription
        }
    }

    private func importPendingBackup() {
        guard let backup = pendingImportedBackup else { return }

        do {
            try SpendWiseV2BackupService(context: modelContext).importData(backup)
            pendingImportedBackup = nil
            NotificationCenter.default.post(name: .spendWiseStoreDidRestore, object: nil)
            backupNotice = BackupNotice(
                title: AppStrings.text(.importBackupSuccessTitle),
                message: AppStrings.text(.importBackupSuccessMessage)
            )
        } catch {
            modelContext.rollback()
            backupNotice = BackupNotice(
                title: AppStrings.text(.importBackupFailureTitle),
                message: backupErrorMessage(error)
            )
        }

    }

    private func deleteAllData() {
        do {
            try SpendWiseV2BackupService(context: modelContext).deleteAllData()
            hasCompletedInitialSetup = false
            NotificationCenter.default.post(name: .spendWiseStoreDidRestore, object: nil)
            backupNotice = BackupNotice(
                title: AppStrings.text(.deleteAllData),
                message: AppStrings.localized("Todos os dados foram apagados.", "All data has been deleted.")
            )
        } catch {
            backupNotice = BackupNotice(
                title: AppStrings.text(.importBackupFailureTitle),
                message: error.localizedDescription
            )
        }
    }
}

private struct RecurringSaveProgressCurtain: View {
    var body: some View {
        ZStack {
            Color.black.opacity(0.32)
                .ignoresSafeArea()

            VStack(spacing: 12) {
                ProgressView()
                    .controlSize(.large)
                    .tint(AppPalette.background)

                Text(AppStrings.localized("A atualizar recorrentes…", "Updating recurring transactions…"))
                    .font(.headline)
                    .foregroundStyle(AppPalette.background)

                Text(AppStrings.localized("A aplicar a alteração aos planeamentos futuros.", "Applying the change to future plans."))
                    .font(.subheadline)
                    .foregroundStyle(AppPalette.mutedText)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 20)
            .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 18))
            .shadow(color: .black.opacity(0.2), radius: 18, y: 8)
            .padding(.horizontal, 32)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isModal)
        .zIndex(4000)
    }
}

@MainActor
@Observable
private final class RecurringSavePresentation {
    var isProcessing = false
    var notice: SaveResultNotice?
    private var pendingNotice: SaveResultNotice?

    func begin(with notice: SaveResultNotice) {
        pendingNotice = notice
        isProcessing = true
    }

    func finish() {
        notice = pendingNotice
        pendingNotice = nil
        isProcessing = false

        guard let notice else { return }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(10))
            guard self.notice?.id == notice.id else { return }
            self.notice = nil
        }
    }

    func dismissNotice() {
        notice = nil
    }
}

private struct RecurringSavePresentationOverlay: View {
    let presentation: RecurringSavePresentation

    var body: some View {
        ZStack(alignment: .top) {
            if presentation.isProcessing {
                RecurringSaveProgressCurtain()
            } else if let notice = presentation.notice {
                SaveResultToast(notice: notice, onDismiss: presentation.dismissNotice)
                    .padding(.horizontal, 16)
                    .padding(.top, 12)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}

struct BudgetSettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var v2EditorRequest: V2TransactionEditorRequest?
    @State private var recurringV2ViewModel: RecurringTransactionsV2ViewModel?
    @State private var savePresentation = RecurringSavePresentation()
    @State private var selectedList = 0
    @State private var pendingAction: SettingsListAction?
    @State private var helpNotice: BackupNotice?
    @State private var showsRecurringActions = false
    @State private var isPreparingRecurringBudgetBreakdown = false
    @State private var pendingRecurringBudgetBreakdownRequest: RecurringBudgetBreakdownRequest?
    @State private var recurringBudgetBreakdownRequest: RecurringBudgetBreakdownRequest?
    private let showsListControls: Bool

    init(openingList: Int = 0, showsListControls: Bool = true) {
        _selectedList = State(initialValue: min(max(openingList, 0), 1))
        self.showsListControls = showsListControls
    }

    private var nextMonth: Date {
        Date().monthStart.nextMonthStart
    }

    private var selectedListTitle: String {
        selectedList == 0 ? AppStrings.text(.recurringExpenses) : AppStrings.text(.recurringIncome)
    }

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            VStack(spacing: 0) {
                ScrollView {
                    VStack(spacing: 12) {
                        AreaHeroImage(area: .recurring)

                        recurringBudgetSummaryCard
                        .tutorialField(.recurringSummary)

                        if showsListControls {
                            settingsListHeader
                            .tutorialField(.recurringListSwitcher)
                        }

                        VStack(alignment: .leading, spacing: 12) {
                            selectedSettingsList
                                .id(selectedList)
                                .transition(.opacity.combined(with: .move(edge: selectedList == 0 ? .leading : .trailing)))
                                .animation(.snappy, value: selectedList)
                                .frame(maxWidth: .infinity, minHeight: 360)
                        }
                        .padding(16)
                        .frame(maxWidth: .infinity)
                        .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 28))
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 128)
                }
            }

            if showsListControls && showsRecurringActions {
                Rectangle()
                    .fill(.ultraThinMaterial)
                    .opacity(0.82)
                    .ignoresSafeArea()
                    .contentShape(Rectangle())
                    .onTapGesture {
                        withAnimation(.snappy) {
                            showsRecurringActions = false
                        }
                    }
                    .transition(.opacity)
            }

            if showsListControls {
                VStack(alignment: .trailing, spacing: 10) {
                    if showsRecurringActions {
                        recurringActionsBar
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                    }

                    recurringAddButton
                    .tutorialField(.recurringAddButton)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 8)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .animation(.snappy, value: showsRecurringActions)
            }
        }
        .foregroundStyle(AppPalette.background)
        .tint(AppPalette.background)
        .background(AppPalette.appBackground)
        .tutorialForm(.automateMonth, eligible: showsListControls,
                      activated: showsRecurringActions ? .recurringAddButton : nil)
        .navigationTitle(AppStrings.text(.budgetSettings))
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $v2EditorRequest) { request in
            TransactionEditorV2(request: request) { notice in
                recurringV2ViewModel?.reload(includeInactive: true)
                NotificationCenter.default.post(name: .recurringPlansDidChange, object: nil)
                presentSaveNoticeAfterEditorCloses(notice)
            }
        }
        .task {
            let viewModel = RecurringTransactionsV2ViewModel(context: modelContext)
            viewModel.reload(includeInactive: true)
            recurringV2ViewModel = viewModel
        }
        .overlay {
            RecurringSavePresentationOverlay(presentation: savePresentation)
        }
        .sheet(item: $recurringBudgetBreakdownRequest) { request in
            RecurringBudgetBreakdownView(months: request.months)
        }
        .fullScreenCover(isPresented: $isPreparingRecurringBudgetBreakdown, onDismiss: {
            recurringBudgetBreakdownRequest = pendingRecurringBudgetBreakdownRequest
            pendingRecurringBudgetBreakdownRequest = nil
        }) {
            ZStack {
                Color.black.opacity(0.24)
                    .ignoresSafeArea()

                HStack(spacing: 10) {
                    ProgressView()
                    Text(AppStrings.text(.updatingAnalysis))
                        .font(.subheadline.weight(.semibold))
                }
                .foregroundStyle(AppPalette.background)
                .padding(.horizontal, 18)
                .padding(.vertical, 14)
                .background(AppPalette.surface, in: Capsule())
                .shadow(color: .black.opacity(0.18), radius: 18, y: 8)
            }
            .presentationBackground(.clear)
            .interactiveDismissDisabled()
        }
        .alert(
            pendingAction?.title ?? "",
            isPresented: Binding(
                get: { pendingAction != nil },
                set: { if !$0 { pendingAction = nil } }
            ),
            presenting: pendingAction
        ) { action in
            Button(AppStrings.text(.cancel), role: .cancel) {}
            Button(action.confirmationButtonTitle, role: action.isDestructive ? .destructive : nil) {
                perform(action)
            }
        } message: { action in
            Text(action.message)
        }
        .alert(helpNotice?.title ?? "", isPresented: Binding(
            get: { helpNotice != nil },
            set: { if !$0 { helpNotice = nil } }
        )) {
            Button(AppStrings.text(.ok)) { helpNotice = nil }
        } message: {
            Text(helpNotice?.message ?? "")
        }
    }

    private func presentSaveNoticeAfterEditorCloses(_ notice: SaveResultNotice) {
        savePresentation.begin(with: notice)

        Task { @MainActor in
            // Keep the progress curtain mounted while SwiftData publishes the
            // recurring changes and the settings list rebuilds its projections.
            try? await Task.sleep(for: .milliseconds(80))
            v2EditorRequest = nil
            try? await Task.sleep(for: .milliseconds(120))
            savePresentation.finish()
        }
    }

    private var recurringBudgetSummaryCard: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(AppStrings.localized("Total mensal de despesas recorrentes", "Monthly recurring expenses"))
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(AppPalette.mutedText)

                    Text(AppStrings.localized("Soma das despesas recorrentes mensais", "Total expenses that repeat every month"))
                        .font(.caption)
                        .foregroundStyle(AppPalette.secondaryText)
                }

                Button {
                    prepareRecurringBudgetBreakdown()
                } label: {
                    Image(systemName: "info.circle")
                        .font(.headline.weight(.semibold))
                        .foregroundStyle(AppPalette.background)
                        .frame(width: 32, height: 32)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(AppStrings.localized("Detalhe do orçamento por mês", "Monthly budget details"))

                Spacer(minLength: 6)

                Text(recurringBudgetedTotal.currencyText)
                    .font(.title3.weight(.bold))
                    .foregroundStyle(AppPalette.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }

            recurringSummaryRow(
                title: AppStrings.localized("Rendimentos recorrentes mensais", "Monthly recurring income"),
                value: recurringIncomeTotal.currencyText,
                color: AppPalette.income
            )

            recurringSummaryRow(
                title: AppStrings.localized("Margem mensal disponível", "Available each month"),
                value: recurringRemainingAvailable.currencyText,
                color: recurringRemainingAvailable >= 0 ? AppPalette.background : AppPalette.primary
            )
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 18)
        .frame(maxWidth: .infinity)
        .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 18))
        .shadow(color: AppPalette.background.opacity(0.06), radius: 14, y: 6)
    }

    private func recurringSummaryRow(title: String, value: String, color: Color) -> some View {
        HStack {
            Text(title)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(AppPalette.mutedText)
                .lineLimit(2)
                .minimumScaleFactor(0.82)

            Spacer(minLength: 10)

            Text(value)
                .font(.title3.weight(.bold))
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
    }

    private var recurringBudgetedTotal: Double { monthlyTotal(kind: "expense") }
    private var recurringIncomeTotal: Double { monthlyTotal(kind: "income") }

    private func monthlyTotal(kind: String) -> Double {
        let amount = (recurringV2ViewModel?.rows ?? []).filter {
            $0.status == "active" && $0.kind == kind && $0.frequency == "monthly"
        }.reduce(Decimal.zero) { total, row in
            total + MoneyV2Value(minorUnits: row.amountMinorUnits, currencyCode: row.currencyCode,
                                 minorUnitScale: row.minorUnitScale).decimalValue
        }
        return NSDecimalNumber(decimal: amount).doubleValue
    }

    private func prepareRecurringBudgetBreakdown() {
        guard !isPreparingRecurringBudgetBreakdown else { return }
        isPreparingRecurringBudgetBreakdown = true

        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(250))
            do {
                pendingRecurringBudgetBreakdownRequest = try RecurringBudgetBreakdownRequest(months: Self.recurringBudgetMonths(context: modelContext))
            } catch {
                helpNotice = BackupNotice(title: AppStrings.text(.budgetSettings), message: error.localizedDescription)
            }
            isPreparingRecurringBudgetBreakdown = false
        }
    }

    private var recurringRemainingAvailable: Double {
        recurringIncomeTotal - recurringBudgetedTotal
    }

    static func recurringBudgetMonths(context modelContext: ModelContext) throws -> [RecurringBudgetMonthBreakdown] {
        let start = V2PeriodKey(date: .now, calendar: .current)
        let first = start.rawValue
        let last = start.addingMonths(11).rawValue
        let definitions = try modelContext.fetch(FetchDescriptor<RecurringTransactionV2>())
        let byID = Dictionary(uniqueKeysWithValues: definitions.map { ($0.id, $0) })
        let rows = try modelContext.fetch(FetchDescriptor<MonthlyTransactionV2>(predicate: #Predicate {
            $0.recurringTransactionID != nil && !$0.isExcluded && !$0.isCancelled &&
            (($0.periodKey >= first && $0.periodKey <= last) ||
             (($0.budgetPeriodKey ?? 0) >= first && ($0.budgetPeriodKey ?? 0) <= last))
        }))
        var totals: [Int: [String: Decimal]] = [:]
        for row in rows {
            guard let id = row.recurringTransactionID, let definition = byID[id] else { continue }
            let isIncome = row.kind == "income"
            let key = isIncome ? row.budgetPeriodKey ?? row.periodKey : row.periodKey
            let bucket = isIncome ? "income" : (definition.recurrence?.rawValue ?? definition.frequency)
            let amount = MoneyV2Value(minorUnits: row.scheduledAmountMinorUnits, currencyCode: row.currencyCode,
                                      minorUnitScale: definition.minorUnitScale).decimalValue
            totals[key, default: [:]][bucket, default: 0] += amount
        }
        return (0..<12).map { offset in
            let key = start.addingMonths(offset)
            let values = totals[key.rawValue] ?? [:]
            func total(_ frequency: String) -> Double { NSDecimalNumber(decimal: values[frequency] ?? 0).doubleValue }
            return RecurringBudgetMonthBreakdown(month: Calendar.current.date(byAdding: .month, value: offset, to: Date().monthStart) ?? Date().monthStart,
                income: total("income"), weeklyExpenses: total("weekly"), monthlyExpenses: total("monthly"),
                quarterlyExpenses: total("quarterly"), semiannualExpenses: total("semiannual"),
                annualExpenses: total("annual") + total("yearlyMonth") + total("yearly"))
        }
    }

    @ViewBuilder
    private var selectedSettingsList: some View {
        RecurringList(emptyTitle: selectedListTitle,
            transactions: (recurringV2ViewModel?.rows ?? []).filter {
                $0.kind == (selectedList == 0 ? "expense" : "income")
                    && ($0.endsAt.map { $0 >= nextMonth } ?? true)
            },
            onEdit: editRecurringTransaction,
            onSetEnabled: { pendingAction = SettingsListAction(kind: $1 ? .activate : .deactivate, transaction: $0) },
            onDelete: { pendingAction = SettingsListAction(kind: .delete, transaction: $0) })
    }

    private func recurringEditorRequest(for row: RecurringTransactionV2, effectiveFrom: Date? = nil) -> V2TransactionEditorRequest {
        V2TransactionEditorRequest(
            recurringTransactionID: row.id,
            seriesEditStart: effectiveFrom ?? nextMonth,
            mode: row.kind == TransactionKind.income.rawValue ? .salary : .monthlyExpense,
            periodKey: V2PeriodKey(date: row.startsAt, calendar: .current).rawValue,
            title: row.descriptionText,
            amountMinorUnits: row.amountMinorUnits,
            budgetPeriodKey: row.budgetPeriodRule == "nextMonth" ? V2PeriodKey(date: row.startsAt, calendar: .current).addingMonths(1).rawValue : nil,
            currencyCode: row.currencyCode,
            minorUnitScale: row.minorUnitScale,
            kind: row.kind,
            category: row.category,
            expenseName: row.expenseName,
            incomeDescription: row.incomeDescription,
            linkedCreditID: row.linkedCreditID,
            linkedSavingID: row.linkedSavingID,
            autoMarkPaidOnDay: row.autoMarkPaidOnDay,
            customIconBrandName: row.customIconBrandName,
            customIconBrandDomain: row.customIconBrandDomain,
            customIconURL: row.customIconURL,
            scheduledDate: row.startsAt,
            accountID: row.accountID,
            frequency: row.frequency,
            occurrenceDay: row.occurrenceDay,
            occurrenceWeekday: row.occurrenceWeekday,
            endsAt: row.endsAt
        )
    }

    private var settingsListHeader: some View {
        HStack(spacing: 10) {
            recurringNavigatorButton(
                title: AppStrings.text(.recurringExpenses),
                systemImage: "arrow.triangle.2.circlepath",
                index: 0
            )

            recurringNavigatorButton(
                title: AppStrings.text(.recurringIncome),
                systemImage: "banknote",
                index: 1
            )
        }
    }

    private func selectSettingsList(_ index: Int) {
        guard index != selectedList else { return }
        withAnimation(.snappy) {
            selectedList = min(max(index, 0), 1)
        }
    }

    private func editRecurringTransaction(_ series: RecurringTransactionV2) {
        do {
            let id = series.id
            let key = V2PeriodKey(date: .now, calendar: .current).rawValue
            let occurrences = try modelContext.fetch(FetchDescriptor<MonthlyTransactionV2>(predicate: #Predicate {
                $0.recurringTransactionID == id && $0.periodKey == key && !$0.isExcluded && !$0.isCancelled
            }))
            if series.kind == "expense" && !occurrences.isEmpty {
                let received = occurrences.reduce(Int64.zero) { $0 + $1.paidOrReceivedAmountMinorUnits }
                let scheduled = occurrences.reduce(Int64.zero) { $0 + $1.scheduledAmountMinorUnits }
                if received < scheduled {
                    pendingAction = SettingsListAction(kind: .edit, transaction: series,
                        editStartMonth: received == 0 ? Date().monthStart : nextMonth)
                    return
                }
            }
            v2EditorRequest = recurringEditorRequest(for: series)
        } catch { helpNotice = BackupNotice(title: selectedListTitle, message: error.localizedDescription) }
    }

    private func recurringNavigatorButton(title: String, systemImage: String, index: Int) -> some View {
        Button {
            selectSettingsList(index)
        } label: {
            Label(title, systemImage: systemImage)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(selectedList == index ? .white : AppPalette.bodyText)
                .lineLimit(1)
                .minimumScaleFactor(0.82)
                .frame(maxWidth: .infinity, minHeight: 42)
        }
        .tint(selectedList == index ? AppPalette.background : AppPalette.bodyText)
        .liquidGlassButtonStyle(prominent: selectedList == index)
    }

    private var recurringAddButton: some View {
        Button {
            withAnimation(.snappy) {
                showsRecurringActions.toggle()
            }
        } label: {
            Image(systemName: showsRecurringActions ? "xmark" : "plus")
                .font(.title2)
                .frame(width: 52, height: 52)
                .foregroundStyle(AppPalette.background)
                .background(AppPalette.secondary, in: Circle())
                .shadow(color: AppPalette.background.opacity(0.16), radius: 14, y: 8)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("recurring.add")
    }

    private var recurringActionsBar: some View {
        VStack(alignment: .trailing, spacing: 10) {
            recurringExpenseActionButton
            .tutorialField(.recurringExpenseAction)
            recurringIncomeActionButton
            .tutorialField(.recurringIncomeAction)
        }
    }

    private var recurringIncomeActionButton: some View {
        recurringActionButton(
            title: AppStrings.text(.recurringIncome),
            imageName: "QuickActionReceita"
        ) {
            selectSettingsList(1)
            openNewSeries(income: true)
            showsRecurringActions = false
        }
    }

    private var recurringExpenseActionButton: some View {
        recurringActionButton(
            title: AppStrings.text(.recurringExpenses),
            imageName: "QuickActionDespesa"
        ) {
            selectSettingsList(0)
            openNewSeries(income: false)
            showsRecurringActions = false
        }
    }

    private func recurringActionButton(title: String, imageName: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Text(title)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(AppPalette.background)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                    .frame(width: 124, height: 34)
                    .background(AppPalette.surface.opacity(0.98), in: Capsule())
                    .shadow(color: AppPalette.background.opacity(0.12), radius: 8, y: 4)

                Image(imageName)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 58, height: 58)
                    .shadow(color: AppPalette.background.opacity(0.18), radius: 12, y: 7)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityIdentifier("recurring.action." + imageName)
    }

    private func openNewSeries(income: Bool) {
        let currency = AppPreferences.selectedCurrencyCode
        v2EditorRequest = V2TransactionEditorRequest(mode: income ? .salary : .monthlyExpense,
            periodKey: V2PeriodKey(date: .now, calendar: .current).rawValue, title: "", amountMinorUnits: 0,
            currencyCode: currency.isEmpty ? "EUR" : currency, minorUnitScale: 2, kind: income ? "income" : "expense",
            scheduledDate: Date().monthStart, frequency: "monthly")
    }

    private func perform(_ action: SettingsListAction) {
        let service = RecurringTransactionServiceV2(context: modelContext)
        do {
            switch action.kind {
            case .edit:
                v2EditorRequest = recurringEditorRequest(for: action.transaction, effectiveFrom: action.editStartMonth)
                pendingAction = nil
                return
            case .activate: try service.activate(id: action.transaction.id)
            case .deactivate: try service.deactivate(id: action.transaction.id)
            case .delete: try service.deleteFuture(id: action.transaction.id)
            }
            recurringV2ViewModel?.reload(includeInactive: true)
            NotificationCenter.default.post(name: .recurringPlansDidChange, object: nil)
        } catch { helpNotice = BackupNotice(title: action.title, message: error.localizedDescription) }
        pendingAction = nil
    }
}

struct RecurringBudgetMonthBreakdown: Identifiable {
    let month: Date
    let income: Double
    let weeklyExpenses: Double
    let monthlyExpenses: Double
    let quarterlyExpenses: Double
    let semiannualExpenses: Double
    let annualExpenses: Double

    var id: Date { month }

    var totalExpenses: Double {
        weeklyExpenses + monthlyExpenses + quarterlyExpenses + semiannualExpenses + annualExpenses
    }

    var balance: Double {
        income - totalExpenses
    }
}

private struct RecurringBudgetBreakdownRequest: Identifiable {
    let id = UUID()
    let months: [RecurringBudgetMonthBreakdown]
}

private struct RecurringBudgetBreakdownView: View {
    @Environment(\.dismiss) private var dismiss
    let months: [RecurringBudgetMonthBreakdown]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    budgetBreakdownIntroCard

                    ForEach(months) { month in
                        monthCard(month)
                    }
                }
                .padding()
            }
            .background(AppPalette.appBackground)
            .navigationTitle(AppStrings.localized("Orçamento por mês", "Monthly budget"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(AppStrings.text(.ok)) { dismiss() }
                        .liquidGlassButtonStyle()
                }
            }
        }
        .foregroundStyle(AppPalette.background)
        .tint(AppPalette.background)
    }

    private var budgetBreakdownIntroCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(AppStrings.localized("Valores calculados com base nos recorrentes registados.", "Based on your recurring transactions."))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AppPalette.background)

            Text(AppStrings.localized("A lista abaixo mostra a previsão por mês considerando apenas despesas e rendimentos recorrentes configurados na Gestão. Movimentos adicionados diretamente na Conta Corrente não estão refletidos nestes valores.", "The monthly forecast includes only recurring expenses and income set up in Management. Transactions added directly to the Current Account are excluded."))
                .font(.footnote)
                .foregroundStyle(AppPalette.mutedText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 18))
        .shadow(color: AppPalette.background.opacity(0.06), radius: 12, y: 6)
    }

    private func monthCard(_ month: RecurringBudgetMonthBreakdown) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(month.month.monthTitle)
                    .font(.headline.bold())
                    .foregroundStyle(AppPalette.background)

                Spacer()

                Text(month.totalExpenses.currencyText)
                    .font(.headline.bold())
                    .foregroundStyle(AppPalette.primary)
            }

            Divider()

            recurringBudgetRow(AppStrings.localized("Rendimentos", "Income"), value: month.income, color: AppPalette.income)
            recurringBudgetRow(AppStrings.localized("Despesas semanais", "Weekly expenses"), value: month.weeklyExpenses, color: AppPalette.primary)
            recurringBudgetRow(AppStrings.localized("Despesas mensais", "Monthly expenses"), value: month.monthlyExpenses, color: AppPalette.primary)
            recurringBudgetRow(AppStrings.localized("Despesas trimestrais", "Quarterly expenses"), value: month.quarterlyExpenses, color: AppPalette.primary)
            recurringBudgetRow(AppStrings.localized("Despesas semestrais", "Half-yearly expenses"), value: month.semiannualExpenses, color: AppPalette.primary)
            recurringBudgetRow(AppStrings.localized("Despesas anuais", "Annual expenses"), value: month.annualExpenses, color: AppPalette.primary)

            Divider()

            recurringBudgetRow(
                AppStrings.localized("Disponível", "Available"),
                value: month.balance,
                color: month.balance >= 0 ? AppPalette.background : AppPalette.primary,
                isStrong: true
            )
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 18))
        .shadow(color: AppPalette.background.opacity(0.06), radius: 12, y: 6)
    }

    private func recurringBudgetRow(_ title: String, value: Double, color: Color, isStrong: Bool = false) -> some View {
        HStack(spacing: 10) {
            Text(title)
                .font(isStrong ? .subheadline.bold() : .subheadline)
                .foregroundStyle(isStrong ? AppPalette.background : AppPalette.mutedText)

            Spacer()

            Text(value.currencyText)
                .font(isStrong ? .subheadline.bold() : .subheadline.weight(.semibold))
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
    }
}

enum SettingsTab {
    case app
    case budget
    case credits
    case savings
}

private struct SettingsListAction: Identifiable {
    enum Kind {
        case edit
        case delete
        case deactivate
        case activate
    }

    let id = UUID()
    let kind: Kind
    let transaction: RecurringTransactionV2
    var editStartMonth: Date? = nil

    private var editsCurrentMonth: Bool {
        guard let editStartMonth else { return false }
        return Calendar.current.isDate(editStartMonth, equalTo: Date().monthStart, toGranularity: .month)
    }

    var title: String {
        switch kind {
        case .edit:
            editsCurrentMonth ? AppStrings.text(.currentAndFutureEditTitle) : AppStrings.text(.futureEditTitle)
        case .delete:
            AppStrings.text(.futureDeleteTitle)
        case .deactivate:
            AppStrings.currentLanguage == .portuguese ? "Desativar recorrente?" : "Deactivate recurring item?"
        case .activate:
            AppStrings.currentLanguage == .portuguese ? "Ativar recorrente?" : "Activate recurring item?"
        }
    }

    var message: String {
        switch kind {
        case .edit:
            editsCurrentMonth ? AppStrings.text(.currentAndFutureEditMessage) : AppStrings.text(.futureEditMessage)
        case .delete:
            AppStrings.text(.futureDeleteMessage)
        case .deactivate:
            AppStrings.currentLanguage == .portuguese
                ? "Os planeamentos a partir do próximo mês deixarão de aparecer. O mês atual, o histórico e a configuração serão mantidos, para que possa voltar a ativar este recorrente mais tarde."
                : "Plans from next month onward will no longer appear. The current month, history, and configuration will be kept so you can activate this recurring item again later."
        case .activate:
            AppStrings.currentLanguage == .portuguese
                ? "Os planeamentos futuros voltarão a ser criados com base nesta configuração e na data de fim definida, caso exista."
                : "Future plans will be created again from this configuration and its end date, if one is set."
        }
    }

    var confirmationButtonTitle: String {
        switch kind {
        case .activate, .deactivate:
            return AppStrings.text(.ok)
        case .edit, .delete:
            return AppStrings.text(.continueAction)
        }
    }

    var isDestructive: Bool {
        kind == .delete || kind == .deactivate
    }
}

private struct BackupActionRow: View {
    let title: String
    let systemImage: String
    let helpMessage: String
    var isDestructive = false
    let onHelp: (String) -> Void
    let action: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Button(action: action) {
                Label(title, systemImage: systemImage)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(isDestructive ? AppPalette.surface : AppPalette.background)
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            }
            .tint(isDestructive ? AppPalette.primary : AppPalette.secondary)
            .liquidGlassButtonStyle(prominent: isDestructive)

            Button {
                onHelp(helpMessage)
            } label: {
                Image(systemName: "info.circle")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(AppPalette.background)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(AppStrings.text(.backupInfoTitle))
        }
    }
}

private struct BudgetAddActionRow: View {
    let title: String
    let systemImage: String
    let helpMessage: String
    let action: () -> Void
    let onHelp: (String) -> Void

    @State private var showsHelp = false

    var body: some View {
        HStack(spacing: 10) {
            Button(action: action) {
                Label(title, systemImage: systemImage)
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity, minHeight: 40, alignment: .leading)
            }
            .liquidGlassButtonStyle()

            Button {
                showsHelp = true
            } label: {
                Image(systemName: "info.circle")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(AppPalette.background)
                    .frame(width: 34, height: 34)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(title)
            .popover(isPresented: $showsHelp, attachmentAnchor: .point(.center), arrowEdge: .trailing) {
                InformationBubble(title: title, message: helpMessage)
            }
        }
    }
}

struct BackupNotice: Identifiable {
    let id = UUID()
    let title: String
    let message: String
}

enum BackupError: Error {
    case unsupportedVersion
    case invalidBackup
    case emptyPassword
    case passwordMismatch
    case invalidPassword
}

private struct SpendWiseBackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }

    var data: Data

    init(data: Data) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else {
            throw CocoaError(.fileReadCorruptFile)
        }
        self.data = data
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

struct EncryptedSpendWiseBackup: Codable, Sendable {
    static let currentVersion = 2
    private static let envelopeFormat = "spendwise.encrypted-backup"
    private static let keyInfo = Data("SpendWiseBackupEncryptionV1".utf8)
    private static let passwordIterations = 100_000

    let format: String
    let version: Int
    let algorithm: String
    let iterations: Int?
    let salt: String
    let sealedData: String

    init(backupData: Data, password: String) throws {
        let saltData = Self.randomData(byteCount: 32)
        let key = Self.passwordDerivedKey(
            password: password,
            salt: saltData,
            iterations: Self.passwordIterations
        )
        let sealedBox = try AES.GCM.seal(backupData, using: key)

        guard let combinedData = sealedBox.combined else {
            throw BackupError.invalidBackup
        }

        format = Self.envelopeFormat
        version = Self.currentVersion
        algorithm = "AES.GCM.PBKDF2.HMAC.SHA256"
        iterations = Self.passwordIterations
        salt = saltData.base64EncodedString()
        sealedData = combinedData.base64EncodedString()
    }

    func decrypt(password: String) throws -> Data {
        guard format == Self.envelopeFormat, [1, Self.currentVersion].contains(version),
              let saltData = Data(base64Encoded: salt),
              let combinedData = Data(base64Encoded: sealedData) else {
            throw BackupError.invalidBackup
        }

        do {
            let key: SymmetricKey
            switch version {
            case 1 where algorithm == "AES.GCM.HKDF.SHA256":
                key = Self.legacyEncryptionKey(password: password, salt: saltData)
            case Self.currentVersion where algorithm == "AES.GCM.PBKDF2.HMAC.SHA256":
                guard let iterations,
                      iterations >= Self.passwordIterations,
                      iterations <= 1_000_000 else {
                    throw BackupError.invalidBackup
                }
                key = Self.passwordDerivedKey(password: password, salt: saltData, iterations: iterations)
            default:
                throw BackupError.invalidBackup
            }
            let sealedBox = try AES.GCM.SealedBox(combined: combinedData)
            return try AES.GCM.open(sealedBox, using: key)
        } catch {
            throw BackupError.invalidPassword
        }
    }

    private static func legacyEncryptionKey(password: String, salt: Data) -> SymmetricKey {
        let passwordKey = SymmetricKey(data: Data(password.utf8))
        return HKDF<SHA256>.deriveKey(
            inputKeyMaterial: passwordKey,
            salt: salt,
            info: keyInfo,
            outputByteCount: 32
        )
    }

    private static func passwordDerivedKey(password: String, salt: Data, iterations: Int) -> SymmetricKey {
        let passwordKey = SymmetricKey(data: Data(password.utf8))
        var blockIndex = UInt32(1).bigEndian
        var initialInput = salt
        withUnsafeBytes(of: &blockIndex) { initialInput.append(contentsOf: $0) }

        var previous = Array(HMAC<SHA256>.authenticationCode(for: initialInput, using: passwordKey))
        var derived = previous

        if iterations > 1 {
            for _ in 1..<iterations {
                previous = Array(HMAC<SHA256>.authenticationCode(for: Data(previous), using: passwordKey))
                for index in derived.indices {
                    derived[index] ^= previous[index]
                }
            }
        }

        return SymmetricKey(data: Data(derived))
    }

    private static func randomData(byteCount: Int) -> Data {
        var generator = SystemRandomNumberGenerator()
        return Data((0..<byteCount).map { _ in UInt8.random(in: .min ... .max, using: &generator) })
    }
}

private extension Date {
    var backupFilenameDate: String {
        formatted(.dateTime.year().month(.twoDigits).day(.twoDigits).hour(.twoDigits(amPM: .omitted)).minute(.twoDigits))
            .replacingOccurrences(of: "/", with: "-")
            .replacingOccurrences(of: ":", with: "-")
            .replacingOccurrences(of: ",", with: "")
            .replacingOccurrences(of: " ", with: "-")
    }
}
