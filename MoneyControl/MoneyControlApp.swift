//
//  MoneyControlApp.swift
//  MoneyControl
//
//  Created by Paulo Gaio on 29/07/2026.
//

import SwiftUI
import SwiftData

#if os(iOS)
final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication, supportedInterfaceOrientationsFor window: UIWindow?) -> UIInterfaceOrientationMask {
        .portrait
    }
}
#endif

private enum ModelContainerLoadState {
    case loaded(ModelContainer)
    case failed(String)
}

@main
struct MoneyControlApp: App {
#if os(iOS)
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
#endif

    // Launch arguments override writes to UserDefaults. Give the first-run UI
    // test a writable, isolated preferences domain for the two setup flags.
    private static let setupPreferences: UserDefaults = {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-SpendWiseIsolatedStore"),
           let key = ProcessInfo.processInfo.environment["SPENDWISE_SETUP_SUITE"],
           let id = UUID(uuidString: key),
           let suite = UserDefaults(suiteName: "SpendWise.SetupTest." + id.uuidString) {
            return suite
        }
        #endif
        return .standard
    }()

    @AppStorage("hasSeenOnboarding", store: MoneyControlApp.setupPreferences) private var hasSeenOnboarding = false
    @AppStorage("hasCompletedInitialSetup", store: MoneyControlApp.setupPreferences) private var hasCompletedInitialSetup = false
    @AppStorage(AppPreferences.appLockEnabledKey) private var appLockEnabled = false
    @Environment(\.scenePhase) private var scenePhase
    @State private var isShowingLaunchLoading = true
    @State private var isAppUnlocked = false
    @State private var appInactiveSince: Date?

    private let appLockGracePeriod: TimeInterval = 30

    @State private var modelContainerState = MoneyControlApp.makeV2ModelContainerState()

    private var shouldRequireUnlock: Bool {
        hasSeenOnboarding && hasCompletedInitialSetup && appLockEnabled && AppLockService.hasPIN && !isAppUnlocked
    }

    private static func makeV2ModelContainerState() -> ModelContainerLoadState {
        do {
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-SpendWiseIsolatedStore"),
               let value = ProcessInfo.processInfo.environment["SPENDWISE_UI_FIXTURE"],
               let count = Int(value), [1000, 10000, 50000, 100000, 500000].contains(count) {
                let url = URL.cachesDirectory.appendingPathComponent("SpendWiseUITest-\(count)/fixture.sqlite")
                guard FileManager.default.fileExists(atPath: url.path) else { return .failed("Missing test fixture") }
                return .loaded(try SpendWiseV2PreviewContainer.makePersistent(at: url))
            }
            if NSClassFromString("XCTestCase") != nil || ProcessInfo.processInfo.arguments.contains("-SpendWiseIsolatedStore") {
                let container = try SpendWiseV2PreviewContainer.makeInMemory()
                if ProcessInfo.processInfo.arguments.contains("-SpendWiseIsolatedStore"),
                   let file = ProcessInfo.processInfo.environment["SPENDWISE_UI_BACKUP"] {
                    try SpendWiseV2BackupService(context: container.mainContext).importData(Data(file.utf8))
                }
                return .loaded(container)
            }
            #endif
            let container = try SpendWiseV2ProductionContainer.makePersistent()
            return .loaded(container)
        } catch {
            return .failed(String(describing: error))
        }
    }

    static func makeV2Schema() -> Schema {
        Schema(versionedSchema: SpendWiseSchemaV2.self)
    }

    var body: some Scene {
        WindowGroup {
            switch modelContainerState {
            case .loaded(let container):
                appRoot
                    .modelContainer(container)
            case .failed(let errorMessage):
                ModelContainerErrorView(errorMessage: errorMessage) {
                    modelContainerState = MoneyControlApp.makeV2ModelContainerState()
                }
                .tint(AppPalette.primary)
                .preferredColorScheme(.light)
            }
        }
    }

    private var appRoot: some View {
        ZStack {
            Group {
                if hasSeenOnboarding && hasCompletedInitialSetup {
                    authenticatedAppContent
                } else {
                    OnboardingView {
                        hasSeenOnboarding = true
                        hasCompletedInitialSetup = true
                    }
                    .transition(.opacity)
                    .onAppear(perform: markLaunchContentReady)
                }
            }

            if isShowingLaunchLoading && !shouldRequireUnlock {
                SpendWiseLoadingView()
                    .transition(.opacity)
                    .zIndex(2)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: isShowingLaunchLoading)
        .animation(.easeInOut(duration: 0.2), value: isAppUnlocked)
        .onChange(of: scenePhase) { _, newPhase in
            guard hasCompletedInitialSetup, appLockEnabled else {
                appInactiveSince = nil
                return
            }

            if newPhase == .active {
                if let appInactiveSince,
                   Date().timeIntervalSince(appInactiveSince) >= appLockGracePeriod {
                    isAppUnlocked = false
                }
                appInactiveSince = nil
            } else if appInactiveSince == nil {
                appInactiveSince = Date()
            }
        }
        .tint(AppPalette.primary)
        .preferredColorScheme(.light)
    }

    private var authenticatedAppContent: some View {
        ZStack {
            if shouldRequireUnlock {
                AppLockView(mode: .unlock) {
                    isShowingLaunchLoading = false
                    isAppUnlocked = true
                }
                .transition(.opacity)
                .onAppear(perform: markLaunchContentReady)
                .zIndex(1)
            } else {
                ContentView()
                    .onAppear(perform: markLaunchContentReady)
            }
        }
    }

    private func markLaunchContentReady() {
        guard isShowingLaunchLoading else { return }
        Task { @MainActor in
            await Task.yield()
            isShowingLaunchLoading = false
        }
    }
}

private struct ModelContainerErrorView: View {
    let errorMessage: String
    let retry: () -> Void

    var body: some View {
        ZStack {
            AppPalette.appBackground
                .ignoresSafeArea()

            VStack(spacing: 18) {
                Image(systemName: "externaldrive.badge.exclamationmark")
                    .font(.system(size: 46, weight: .semibold))
                    .foregroundStyle(AppPalette.primary)
                    .frame(width: 86, height: 86)
                    .background(AppPalette.paleOrange, in: Circle())

                VStack(spacing: 8) {
                    Text(AppStrings.text(.dataStoreErrorTitle))
                        .font(.title2.bold())
                        .foregroundStyle(AppPalette.background)
                        .multilineTextAlignment(.center)

                    Text(AppStrings.text(.dataStoreErrorMessage))
                        .font(.body)
                        .foregroundStyle(AppPalette.secondaryText)
                        .multilineTextAlignment(.center)
                }

                ScrollView {
                    Text(errorMessage)
                        .font(.caption.monospaced())
                        .foregroundStyle(AppPalette.secondaryText)
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(14)
                }
                .frame(maxHeight: 160)
                .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                Button(action: retry) {
                    Label(AppStrings.text(.tryAgain), systemImage: "arrow.clockwise")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
            }
            .padding(24)
        }
    }
}

private struct SpendWiseLoadingView: View {
    var body: some View {
        ZStack {
            AppPalette.appBackground
                .ignoresSafeArea()

            VStack(spacing: 18) {
                Image("SpendWiseIcon")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 86, height: 86)
                    .shadow(color: AppPalette.background.opacity(0.14), radius: 18, y: 10)

                Text(AppStrings.text(.appName))
                    .font(.largeTitle.bold())
                    .foregroundStyle(AppPalette.background)

                ProgressView()
                    .tint(AppPalette.primary)
                    .padding(.top, 4)
            }
        }
    }
}
