import SwiftUI

struct AreaHeroImage: View {
    enum Area: String {
        case currentAccount, analytics, management, accounts, savings, credits, recurring, planning

        var asset: String {
            switch self {
            case .currentAccount: "CurrentAccountHero"
            case .analytics: "AnalyticsHero"
            case .management: "ManagementHero"
            case .accounts: "AccountsHero"
            case .savings: "SavingsHero"
            case .credits: "CreditHero"
            case .recurring: "RecurringCombinedHero"
            case .planning: "ManagementPlaneamentosHero"
            }
        }

        var title: String {
            switch self {
            case .currentAccount: AppStrings.text(.currentAccount)
            case .analytics: AppStrings.text(.analyticsHeroTitle)
            case .management: AppStrings.text(.management)
            case .accounts: AppStrings.text(.accounts)
            case .savings: SavingsStrings.text(.settingsTitle)
            case .credits: CreditStrings.text(.settingsTitle)
            case .recurring: AppStrings.localized("Despesas e Receitas Recorrentes", "Recurring Expenses and Income")
            case .planning: AppStrings.text(.planningBannerTitle)
            }
        }
    }

    let area: Area
    var cornerRadius: CGFloat = 22

    private var subtitle: String {
        switch area {
        case .currentAccount: AppStrings.text(.currentAccountHeroSubtitle)
        case .planning: AppStrings.text(.planningDescription)
        case .analytics: AppStrings.text(.analyticsHeroSubtitle)
        case .accounts: AppStrings.localized("Organize o seu dinheiro por contas, carteiras ou outros saldos.",
                                            "Organize your money across accounts, wallets or other balances.")
        case .savings: AppStrings.localized("Defina objetivos e acompanhe o progresso das suas poupanças.",
                                           "Set goals and track the progress of your savings.")
        case .credits: AppStrings.localized("Controle os limites, as dívidas e os pagamentos dos seus créditos.",
                                           "Track your credit limits, debts and payments.")
        case .recurring: AppStrings.localized("Consulte e organize os seus movimentos regulares.",
                                             "Manage your recurring expenses and income in one place.")
        default: ""
        }
    }

    var body: some View {
        let name = area.asset + (AppStrings.currentLanguage == .portuguese ? "" : "English")
        Color.clear
            .aspectRatio(4.4, contentMode: .fit)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(subtitle.isEmpty ? area.title : area.title + ". " + subtitle)
            .accessibilityIdentifier("banner." + area.rawValue)
            .background {
                if let layout = artworkLayout {
                    illustratedHeader(layout)
                } else {
                    Image(name)
                        .resizable()
                        .interpolation(.high)
                        .scaledToFill()
                        .scaleEffect(1.015)
                        .accessibilityHidden(true)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
    }

    private struct ArtworkLayout {
        let leading: Bool
        let imageFraction: CGFloat
        let textFraction: CGFloat
        let top: Color
        let bottom: Color
    }

    // Fractions select the illustration only, leaving the original baked-in
    // lettering outside the visible frame. The image retains its aspect ratio.
    private var artworkLayout: ArtworkLayout? {
        switch area {
        case .currentAccount:
            ArtworkLayout(leading: false, imageFraction: 0.56, textFraction: 0.42,
                          top: Color(red: 0.40, green: 0.68, blue: 0.91),
                          bottom: Color(red: 0.19, green: 0.48, blue: 0.77))
        case .planning:
            ArtworkLayout(leading: true, imageFraction: 0.405, textFraction: 0.53,
                          top: Color(red: 0.97, green: 0.56, blue: 0.39),
                          bottom: Color(red: 0.95, green: 0.42, blue: 0.30))
        case .analytics:
            ArtworkLayout(leading: false, imageFraction: 0.39, textFraction: 0.38,
                          top: Color(red: 0.25, green: 0.70, blue: 0.62),
                          bottom: Color(red: 0.09, green: 0.53, blue: 0.47))
        case .accounts:
            ArtworkLayout(leading: false, imageFraction: 0.37, textFraction: 0.54,
                          top: Color(red: 0.30, green: 0.61, blue: 0.94),
                          bottom: Color(red: 0.08, green: 0.39, blue: 0.80))
        case .savings:
            ArtworkLayout(leading: true, imageFraction: 0.37, textFraction: 0.55,
                          top: Color(red: 0.14, green: 0.69, blue: 0.52),
                          bottom: Color(red: 0.00, green: 0.55, blue: 0.40))
        case .credits:
            ArtworkLayout(leading: true, imageFraction: 0.40, textFraction: 0.53,
                          top: Color(red: 0.31, green: 0.56, blue: 0.92),
                          bottom: Color(red: 0.11, green: 0.40, blue: 0.80))
        case .recurring:
            ArtworkLayout(leading: true, imageFraction: 0.47, textFraction: 0.48,
                          top: Color(red: 0.51, green: 0.46, blue: 0.83),
                          bottom: Color(red: 0.34, green: 0.28, blue: 0.65))
        default: nil
        }
    }

    private func illustratedHeader(_ layout: ArtworkLayout) -> some View {
        let alignment: Alignment = layout.leading ? .leading : .trailing
        let start: UnitPoint = layout.leading ? .leading : .trailing
        let end: UnitPoint = layout.leading ? .trailing : .leading
        let recurring = area == .recurring
        let localizedArtwork = (area == .accounts || area == .currentAccount) && AppStrings.currentLanguage == .english
        return GeometryReader { proxy in
            let width = proxy.size.width
            let height = proxy.size.height
            let scale = width / 360
            LinearGradient(colors: [layout.top, layout.bottom], startPoint: .top, endPoint: .bottom)
                .overlay(alignment: alignment) {
                    if area == .planning {
                        // Keep the calendar and foliage on opposite sides of the original lettering.
                        Image(area.asset)
                            .resizable()
                            .interpolation(.high)
                            .scaledToFill()
                            .frame(width: width, height: height)
                            .scaleEffect(1.07)
                            .mask {
                                LinearGradient(stops: [
                                    .init(color: .white, location: 0.38),
                                    .init(color: .clear, location: layout.imageFraction),
                                    .init(color: .clear, location: 0.80),
                                    .init(color: .white, location: 0.88)
                                ], startPoint: .leading, endPoint: .trailing)
                            }
                    } else {
                        Image(area.asset + (localizedArtwork ? "English" : ""))
                            .resizable()
                            .interpolation(.high)
                            .scaledToFill()
                            .frame(width: width * layout.imageFraction, height: height, alignment: alignment)
                            .scaleEffect(recurring ? 1 : 1.025)
                            .mask {
                                LinearGradient(stops: [.init(color: .white, location: area == .analytics ? 0.982 : 0.94),
                                                       .init(color: .clear, location: 1)],
                                               startPoint: start, endPoint: end)
                            }
                    }
                }
                .overlay {
                    LinearGradient(colors: [.black.opacity(recurring ? 0.05 : 0.26), .clear],
                                   startPoint: end, endPoint: .center)
                }
                .overlay {
                    if area == .analytics {
                        AnalyticsBannerRing()
                            .frame(width: height * 0.72, height: height * 0.72)
                            .position(x: width * 0.525, y: height * 0.50)
                    }
                }
                .overlay(alignment: layout.leading ? .trailing : .leading) {
                    VStack(alignment: .leading, spacing: 4 * scale) {
                        Text(area.title)
                            .font(.system(size: (recurring ? 15 : 17) * scale, weight: .bold))
                            .lineLimit(recurring ? 2 : 1)
                        Text(subtitle)
                            .font(.system(size: 10.5 * scale))
                            .lineLimit(2)
                    }
                    .minimumScaleFactor(0.82)
                    .foregroundStyle(.white)
                    .frame(width: width * layout.textFraction, alignment: .leading)
                    .padding(layout.leading ? .trailing : .leading, width * (recurring ? 0.03 : 0.04))
                }
        }
        .accessibilityHidden(true)
    }
}

private struct AnalyticsBannerRing: View {
    var body: some View {
        GeometryReader { proxy in
            let thickness = proxy.size.width * 0.27
            Circle()
                .strokeBorder(AngularGradient(stops: [
                    .init(color: Color(red: 0.70, green: 0.48, blue: 0.97), location: 0),
                    .init(color: Color(red: 0.52, green: 0.32, blue: 0.82), location: 0.23),
                    .init(color: .orange, location: 0.23),
                    .init(color: Color(red: 1, green: 0.72, blue: 0.18), location: 0.32),
                    .init(color: Color(red: 0.31, green: 0.75, blue: 0.47), location: 0.32),
                    .init(color: Color(red: 0.48, green: 0.86, blue: 0.59), location: 0.59),
                    .init(color: Color(red: 0.05, green: 0.67, blue: 0.73), location: 0.59),
                    .init(color: Color(red: 0.29, green: 0.81, blue: 0.86), location: 1)
                ], center: .center, angle: .degrees(-50)), lineWidth: thickness)
                .shadow(color: .black.opacity(0.18), radius: thickness * 0.12, y: thickness * 0.13)
        }
    }
}
