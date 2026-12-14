import SwiftUI

struct SettingsV2OnlyView: View {
    let onTutorial: (SpendWiseTutorialID) -> Void
    @AppStorage(AppPreferences.selectedCurrencyCodeKey) private var selectedCurrencyCode = ""
    @AppStorage(AppColorPalette.storageKey) private var selectedColorPalette = AppColorPalette.original.rawValue
    @AppStorage(AppPreferences.notificationsEnabledKey) private var notificationsEnabled = true
    @AppStorage(AppPreferences.launchPaymentReminderEnabledKey) private var launchPaymentReminderEnabled = true
    @AppStorage(AppPreferences.showsCurrentAccountBalanceCardKey) private var showsCurrentAccountBalanceCard = true
    @AppStorage(AppPreferences.showsCurrentAccountPlanningCardsKey) private var showsCurrentAccountPlanningCards = true
    @AppStorage(AppPreferences.appLockEnabledKey) private var appLockEnabled = false
    @AppStorage(AppPreferences.appLockBiometricsEnabledKey) private var appLockBiometricsEnabled = false
    @State private var showsAppLockSetup = false
    @State private var showsDisableAppLockConfirmation = false

    var body: some View {
        NavigationStack {
            List {
                Section("Preferências") {
                    Picker("Moeda", selection: $selectedCurrencyCode) {
                        Text("Automática").tag("")
                        ForEach(Locale.commonISOCurrencyCodes.sorted(), id: \.self) { code in
                            Text(code).tag(code)
                        }
                    }
                    Toggle("Mostrar saldo na conta corrente", isOn: $showsCurrentAccountBalanceCard)
                    Toggle("Mostrar cartões de planeamento", isOn: $showsCurrentAccountPlanningCards)
                    Toggle("Notificações", isOn: $notificationsEnabled)
                    Toggle("Lembrete de pagamentos", isOn: $launchPaymentReminderEnabled)
                }

                Section("Segurança e auditoria V2") {
                    Button {
                        if appLockEnabled {
                            showsDisableAppLockConfirmation = true
                        } else {
                            showsAppLockSetup = true
                        }
                    } label: {
                        Label(
                            appLockEnabled ? "Desativar bloqueio da app" : "Bloquear app com código",
                            systemImage: appLockEnabled ? "lock.fill" : "lock.open"
                        )
                    }
                    Button {
                        appLockBiometricsEnabled.toggle()
                    } label: {
                        Label("Usar \(AppLockService.biometricTypeName)", systemImage: appLockBiometricsEnabled ? "checkmark.square.fill" : "square")
                    }
                    .disabled(!appLockEnabled || !AppLockService.biometricsAvailable)
                    NavigationLink("Auditoria") {
                        AuditHistoryV2View()
                    }
                }

                Section("Dados V2") {
                    NavigationLink("Recorrências") {
                        RecurringTransactionsV2View()
                    }
                    NavigationLink("Backup e restore") {
                        V2BackupRestoreScreen()
                    }
                }

                Section("Ajuda") {
                    NavigationLink {
                        TutorialsV2View(onSelect: onTutorial)
                    } label: {
                        Label("Tutoriais", systemImage: "graduationcap")
                    }
                }

                Section {
                    Text("As instalações novas utilizam exclusivamente a base de dados V2. O restauro aceita apenas backups da SpendWise V2.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Definições")
            .sheet(isPresented: $showsAppLockSetup) {
                AppLockView(mode: .setup, allowsBiometrics: false) {
                    appLockEnabled = true
                    appLockBiometricsEnabled = AppLockService.biometricsAvailable
                    showsAppLockSetup = false
                }
            }
            .alert("Remover bloqueio da app?", isPresented: $showsDisableAppLockConfirmation) {
                Button("Cancelar", role: .cancel) {}
                Button("Remover", role: .destructive) {
                    AppLockService.deletePIN()
                    appLockEnabled = false
                    appLockBiometricsEnabled = false
                }
            }
        }
    }
}
