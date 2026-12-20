import SwiftUI

struct SidebarAnalyticsScreen<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 16) {
                AreaHeroImage(area: .analytics)

                content
            }
            .padding(16)
        }
        .background(AppPalette.appBackground)
    }
}

struct PhoneAnalyticsScreen<Content: View>: View {
    @Binding var selection: AnalyticsSidebarTab
    let tabs: [AnalyticsSidebarTab]
    let onAppear: () -> Void
    @ViewBuilder let content: Content

    var body: some View {
        GeometryReader { proxy in
            let horizontalPadding: CGFloat = 22
            let contentWidth = max(proxy.size.width - (horizontalPadding * 2), 0)

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    AreaHeroImage(area: .analytics)
                        .padding(.horizontal, 16 - horizontalPadding)
                        .frame(width: contentWidth)

                    AnalyticsPhoneTabPicker(selection: $selection, tabs: tabs)
                        .frame(width: contentWidth, alignment: .leading)

                    content
                        .frame(width: contentWidth, alignment: .leading)
                }
                .frame(width: contentWidth, alignment: .leading)
                .padding(.horizontal, horizontalPadding)
                .padding(.vertical, 16)
            }
            .background(AppPalette.appBackground)
        }
        .onAppear(perform: onAppear)
    }
}
