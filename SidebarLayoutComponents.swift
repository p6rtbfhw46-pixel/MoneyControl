import SwiftUI

struct SidebarNavigationLayout<Sidebar: View, Detail: View>: View {
    @ViewBuilder let sidebar: Sidebar
    @ViewBuilder let detail: Detail

    var body: some View {
        NavigationSplitView {
            sidebar
        } detail: {
            NavigationStack {
                detail
            }
        }
        .navigationSplitViewStyle(.balanced)
    }
}

struct SidebarMainContent<Content: View, Trailing: View>: View {
    let title: String
    @Binding var selectedSaving: UUID?
    @Binding var selectedCredit: UUID?
    @ViewBuilder let content: Content
    @ViewBuilder let trailing: Trailing

    var body: some View {
        content
            .background {
                AppPalette.appBackground
                    .ignoresSafeArea()
                    .backgroundExtensionEffectIfAvailable()
            }
            .toolbarBackground(AppPalette.appBackground, for: .navigationBar)
            .toolbarColorScheme(.light, for: .navigationBar)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(item: $selectedSaving) { saving in
                SavingAccountV2DetailView(accountID: saving)
            }
            .navigationDestination(item: $selectedCredit) { credit in
                CreditAccountV2DetailView(accountID: credit)
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    AppIconView()
                }
                ToolbarItem(placement: .topBarTrailing) {
                    trailing
                }
            }
    }
}
