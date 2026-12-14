import SwiftData
import SwiftUI

struct OnboardingView: View {
    @Environment(\.modelContext) private var modelContext
    @AppStorage(AppPreferences.selectedCurrencyCodeKey) private var currencyCode = ""
    let onFinish: () -> Void

    @State private var page = 0
    @State private var balance = 0.0
    @State private var amountText = ""
    @State private var isSaving = false
    @State private var showsZeroBalanceConfirmation = false
    @State private var errorMessage: String?
    @FocusState private var amountFocused: Bool

    var body: some View {
        ZStack {
            AppPalette.appBackground.ignoresSafeArea()
            TabView(selection: $page) {
                WelcomePage {
                    withAnimation(.snappy) { page = 1 }
                }
                .tag(0)

                EssentialsPage {
                    withAnimation(.snappy) { page = 2 }
                }
                .tag(1)

                BalancePage(
                    amountText: $amountText,
                    amountFocused: $amountFocused,
                    currencySymbol: AppPreferences.selectedCurrencySymbol,
                    isSaving: isSaving,
                    isAmountFocused: amountFocused,
                    onAmountChanged: parseAmount,
                    onFinish: { requestCompletion(with: balance) },
                    onZero: { requestCompletion(with: 0) }
                )
                .tag(2)
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .safeAreaInset(edge: .bottom, spacing: 0) {
                PageIndicator(page: page)
                    .padding(.top, 12)
                    .padding(.bottom, 10)
            }
        }
        .preferredColorScheme(.light)
        .id(currencyCode)
        .alert(AppStrings.localized("Continuar com saldo zero?", "Continue with a zero balance?"), isPresented: $showsZeroBalanceConfirmation) {
            Button(AppStrings.text(.cancel), role: .cancel) {}
            Button(AppStrings.text(.ok)) { complete(with: 0) }
        } message: {
            Text(AppStrings.localized("Não foi introduzido um saldo inicial. Pretende entrar na SpendWise com saldo zero?", "You haven’t entered an initial balance. Would you like to start with a zero balance?"))
        }
        .alert(AppStrings.localized("Não foi possível concluir", "Couldn’t complete setup"), isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button(AppStrings.text(.ok)) { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private func parseAmount(_ text: String) {
        var normalized = text.replacingOccurrences(of: ",", with: ".")
        normalized = normalized.filter { $0.isNumber || $0 == "." }
        let parts = normalized.split(separator: ".", omittingEmptySubsequences: false)
        if parts.count > 2 { normalized = parts.prefix(2).joined(separator: ".") }
        balance = max(Double(normalized) ?? 0, 0)
    }

    private func requestCompletion(with initialBalance: Double) {
        guard initialBalance > 0 else {
            amountFocused = false
            showsZeroBalanceConfirmation = true
            return
        }

        complete(with: initialBalance)
    }

    @MainActor
    private func complete(with initialBalance: Double) {
        guard !isSaving else { return }
        amountFocused = false
        isSaving = true
        do {
            _ = try SpendAccountV2Service(context: modelContext)
                .createInitialPrimaryAccountIfNeeded(
                    name: AppStrings.text(.currentAccount),
                    currencyCode: currencyCode.isEmpty ? "EUR" : currencyCode,
                    minorUnitScale: 2,
                    initialBalance: MoneyV2Value(
                        legacyDouble: max(initialBalance, 0),
                        currencyCode: currencyCode.isEmpty ? "EUR" : currencyCode,
                        minorUnitScale: 2
                    )
                )
            onFinish()
        } catch {
            isSaving = false
            errorMessage = AppStrings.localized("Tente novamente. Os seus dados não foram alterados.", "Try again. Your data hasn’t changed.")
        }
    }
}

private struct WelcomePage: View {
    let onContinue: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 32)
            SpendWiseMark()
            Text("SpendWise")
                .font(.system(size: 24, weight: .semibold))
                .foregroundStyle(AppPalette.background)
                .padding(.top, 20)
            Text(AppStrings.localized("O seu dinheiro, mais simples.", "Your money, made simple."))
                .font(.system(size: 27, weight: .bold))
                .foregroundStyle(AppPalette.background)
                .multilineTextAlignment(.center)
                .padding(.top, 42)
            Text(AppStrings.localized("Organize as suas despesas, acompanhe as suas\npoupanças e planeie o seu futuro.", "Organise your expenses, track your savings and plan your future."))
                .font(.system(size: 18))
                .foregroundStyle(AppPalette.bodyText)
                .multilineTextAlignment(.center)
                .lineSpacing(4)
                .padding(.top, 22)
            VStack(alignment: .leading, spacing: 22) {
                BenefitRow(AppStrings.localized("Controle o seu orçamento", "Manage your budget"), image: "checkmark.circle")
                BenefitRow(AppStrings.localized("Crie objetivos financeiros", "Set financial goals"), image: "checkmark.circle")
                BenefitRow(AppStrings.localized("Os seus dados são privados", "Your data stays private"), image: "lock")
            }
            .padding(.top, 38)
            Spacer(minLength: 24)
            PrimaryButton(title: AppStrings.localized("Começar", "Get started"), action: onContinue)
        }
        .padding(.horizontal, 24)
    }
}

private struct EssentialsPage: View {
    let onContinue: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 18)
            ZStack {
                RoundedRectangle(cornerRadius: 22)
                    .fill(AppPalette.surface)
                    .frame(width: 112, height: 82)
                    .shadow(color: AppPalette.background.opacity(0.10), radius: 12, y: 6)
                Image(systemName: "calendar")
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundStyle(AppPalette.background)
                    .offset(x: -28, y: -14)
                Image(systemName: "arrow.triangle.2.circlepath")
                    .font(.system(size: 25, weight: .semibold))
                    .foregroundStyle(AppPalette.primary)
                    .offset(x: 28, y: -14)
                Image(systemName: "target")
                    .font(.system(size: 29, weight: .semibold))
                    .foregroundStyle(AppPalette.secondary)
                    .offset(y: 23)
            }
            .frame(height: 92)

            Text(AppStrings.localized("Comece pelo essencial", "Start with the essentials"))
                .font(.system(size: 27, weight: .bold))
                .foregroundStyle(AppPalette.background)
                .multilineTextAlignment(.center)
                .padding(.top, 20)

            Text(AppStrings.localized("A SpendWise ajuda-o a organizar o presente e a preparar o futuro.", "SpendWise helps you manage your money today and plan for the future."))
                .font(.system(size: 17))
                .foregroundStyle(AppPalette.bodyText)
                .multilineTextAlignment(.center)
                .lineSpacing(3)
                .padding(.top, 14)

            VStack(spacing: 12) {
                essentialsRow(AppStrings.localized("Organize o mês", "Plan your month"), AppStrings.localized("Registe despesas, rendimentos e pagamentos.", "Record expenses, income and payments."), "calendar")
                essentialsRow(AppStrings.localized("Automatize as rotinas", "Automate regular transactions"), AppStrings.localized("Configure o ordenado, subscrições e recorrências.", "Set up your salary, subscriptions and other recurring transactions."), "arrow.triangle.2.circlepath")
                essentialsRow(AppStrings.localized("Acompanhe os seus objetivos", "Track your goals"), AppStrings.localized("Controle poupanças, créditos e planeamentos.", "Track savings, credit and plans."), "target")
            }
            .padding(.top, 22)

            Text(AppStrings.localized("Não precisa de configurar tudo agora. Pode voltar a cada área quando precisar.", "You can set things up as you go. Return to any section whenever you need it."))
                .font(.system(size: 14))
                .foregroundStyle(AppPalette.mutedText)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 12)
                .padding(.top, 18)

            Spacer(minLength: 18)
            PrimaryButton(title: AppStrings.text(.continueAction), action: onContinue)
        }
        .padding(.horizontal, 24)
    }

    private func essentialsRow(_ title: String, _ message: String, _ image: String) -> some View {
        HStack(alignment: .top, spacing: 13) {
            Image(systemName: image)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(AppPalette.background)
                .frame(width: 38, height: 38)
                .background(AppPalette.secondary.opacity(0.28), in: Circle())
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(AppPalette.background)
                Text(message)
                    .font(.system(size: 14))
                    .foregroundStyle(AppPalette.bodyText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 16))
    }
}

private struct BalancePage: View {
    @Binding var amountText: String
    let amountFocused: FocusState<Bool>.Binding
    let currencySymbol: String
    let isSaving: Bool
    let isAmountFocused: Bool
    let onAmountChanged: (String) -> Void
    let onFinish: () -> Void
    let onZero: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 20)
            WalletMark().frame(height: 108)
            Text(AppStrings.localized("Qual é o seu saldo inicial?", "What’s your initial balance?"))
                .font(.system(size: 27, weight: .bold))
                .foregroundStyle(AppPalette.background)
                .multilineTextAlignment(.center)
                .padding(.top, 24)
            Text(AppStrings.localized("Introduza o valor que tem atualmente disponível na\nsua conta principal.", "Enter the amount currently available in your main account."))
                .font(.system(size: 18))
                .foregroundStyle(AppPalette.bodyText)
                .multilineTextAlignment(.center)
                .lineSpacing(4)
                .padding(.top, 18)
            VStack(spacing: 18) {
                Text(AppStrings.text(.initialBalance))
                    .font(.system(size: 18))
                    .foregroundStyle(AppPalette.bodyText)
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    TextField(AppStrings.localized("0,00", "0.00"), text: $amountText)
                        .font(.system(size: 34, weight: .bold))
                        .foregroundStyle(AppPalette.background)
                        .multilineTextAlignment(.trailing)
                        .keyboardType(.decimalPad)
                        .focused(amountFocused)
                        .fixedSize(horizontal: true, vertical: false)
                        .onChange(of: amountText) { _, value in onAmountChanged(value) }
                    Text(currencySymbol)
                        .font(.system(size: 30, weight: .bold))
                        .foregroundStyle(AppPalette.background)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 138)
            .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 20))
            .padding(.top, 24)
            Label {
                Text(AppStrings.localized("Poderá adicionar outras contas e movimentos mais tarde.", "You can add other accounts and transactions later."))
                    .font(.system(size: 16))
                    .foregroundStyle(AppPalette.bodyText)
            } icon: {
                Image(systemName: "info.circle").foregroundStyle(AppPalette.background)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 20)
            Spacer(minLength: 20)
            PrimaryButton(title: AppStrings.localized("Entrar na SpendWise", "Open SpendWise"), isLoading: isSaving, action: onFinish)
                .disabled(isSaving || isAmountFocused)
            Button(AppStrings.localized("Começar com saldo zero", "Start with a zero balance"), action: onZero)
                .font(.system(size: 16))
                .foregroundStyle(AppPalette.bodyText)
                .disabled(isSaving)
                .padding(.top, 18)
        }
        .padding(.horizontal, 24)
        .toolbar {
            if amountFocused.wrappedValue {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button(AppStrings.text(.ok)) { amountFocused.wrappedValue = false }
                }
            }
        }
    }
}

private struct SpendWiseMark: View {
    var body: some View {
        HStack(alignment: .bottom, spacing: 12) {
            bar(AppPalette.background, width: 30, height: 42)
            bar(AppPalette.primary, width: 30, height: 66)
            bar(AppPalette.secondary, width: 30, height: 92)
        }
    }

    private func bar(_ color: Color, width: CGFloat, height: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: 11).fill(color).frame(width: width, height: height)
    }
}

private struct WalletMark: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 9).fill(AppPalette.background)
                .frame(width: 92, height: 54).rotationEffect(.degrees(-12)).offset(y: -12)
            RoundedRectangle(cornerRadius: 15).fill(AppPalette.secondary).frame(width: 124, height: 72)
            RoundedRectangle(cornerRadius: 14).fill(AppPalette.mediumGreen)
                .frame(width: 124, height: 60).offset(y: 8)
            RoundedRectangle(cornerRadius: 9).fill(AppPalette.secondary)
                .frame(width: 42, height: 26)
                .overlay { Circle().fill(AppPalette.background).frame(width: 9, height: 9) }
                .offset(x: 56, y: 8)
            Text("€").font(.system(size: 26, weight: .medium)).foregroundStyle(AppPalette.surface)
                .frame(width: 46, height: 46)
                .background(Color(red: 0.95, green: 0.67, blue: 0.22), in: Circle())
                .overlay { Circle().stroke(Color(red: 1, green: 0.76, blue: 0.34), lineWidth: 4) }
                .offset(x: -42, y: 32)
        }
    }
}

private struct BenefitRow: View {
    let title: String
    let image: String
    init(_ title: String, image: String) { self.title = title; self.image = image }
    var body: some View {
        Label(title, systemImage: image)
            .font(.system(size: 17))
            .foregroundStyle(AppPalette.background)
    }
}

private struct PrimaryButton: View {
    let title: String
    var isLoading = false
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Group {
                if isLoading { ProgressView().tint(AppPalette.surface) }
                else { Text(title).font(.system(size: 19, weight: .semibold)) }
            }
            .foregroundStyle(AppPalette.surface)
            .frame(maxWidth: .infinity, minHeight: 62)
            .background(AppPalette.background, in: RoundedRectangle(cornerRadius: 17))
        }
        .buttonStyle(.plain)
    }
}

private struct PageIndicator: View {
    let page: Int
    var body: some View {
        HStack(spacing: 8) {
            ForEach(0..<3, id: \.self) { index in
                Circle().fill(index == page ? AppPalette.bodyText : Color.clear)
                    .frame(width: 10, height: 10)
                    .overlay { Circle().stroke(AppPalette.bodyText, lineWidth: 1.5) }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(AppStrings.localized("Página \(page + 1) de 3", "Page \(page + 1) of 3"))
    }
}

#Preview { OnboardingView {} }
