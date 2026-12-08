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
                .tag(1)
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
        }
        .preferredColorScheme(.light)
        .id(currencyCode)
        .alert("Continuar com saldo zero?", isPresented: $showsZeroBalanceConfirmation) {
            Button("Cancelar", role: .cancel) {}
            Button("OK") { complete(with: 0) }
        } message: {
            Text("Não foi introduzido um saldo inicial. Pretende entrar na SpendWise com saldo zero?")
        }
        .alert("Não foi possível concluir", isPresented: Binding(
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
            try SpendAccountV2Service(context: modelContext)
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
            errorMessage = "Tente novamente. Os seus dados não foram alterados."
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
            Text("O seu dinheiro, mais simples.")
                .font(.system(size: 27, weight: .bold))
                .foregroundStyle(AppPalette.background)
                .multilineTextAlignment(.center)
                .padding(.top, 42)
            Text("Organize as suas despesas, acompanhe as suas\npoupanças e planeie o seu futuro.")
                .font(.system(size: 18))
                .foregroundStyle(AppPalette.bodyText)
                .multilineTextAlignment(.center)
                .lineSpacing(4)
                .padding(.top, 22)
            VStack(alignment: .leading, spacing: 22) {
                BenefitRow("Controle o seu orçamento", image: "checkmark.circle")
                BenefitRow("Crie objetivos financeiros", image: "checkmark.circle")
                BenefitRow("Os seus dados são privados", image: "lock")
            }
            .padding(.top, 38)
            Spacer(minLength: 24)
            PrimaryButton(title: "Começar", action: onContinue)
            PageIndicator(page: 0).padding(.top, 22).padding(.bottom, 10)
        }
        .padding(.horizontal, 24)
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
            Text("Qual é o seu saldo inicial?")
                .font(.system(size: 27, weight: .bold))
                .foregroundStyle(AppPalette.background)
                .multilineTextAlignment(.center)
                .padding(.top, 24)
            Text("Introduza o valor que tem atualmente disponível na\nsua conta principal.")
                .font(.system(size: 18))
                .foregroundStyle(AppPalette.bodyText)
                .multilineTextAlignment(.center)
                .lineSpacing(4)
                .padding(.top, 18)
            VStack(spacing: 18) {
                Text("Saldo inicial")
                    .font(.system(size: 18))
                    .foregroundStyle(AppPalette.bodyText)
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    TextField("0,00", text: $amountText)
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
                Text("Poderá adicionar outras contas e movimentos mais tarde.")
                    .font(.system(size: 16))
                    .foregroundStyle(AppPalette.bodyText)
            } icon: {
                Image(systemName: "info.circle").foregroundStyle(AppPalette.background)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 20)
            Spacer(minLength: 20)
            PrimaryButton(title: "Entrar na SpendWise", isLoading: isSaving, action: onFinish)
                .disabled(isSaving || isAmountFocused)
            Button("Começar com saldo zero", action: onZero)
                .font(.system(size: 16))
                .foregroundStyle(AppPalette.bodyText)
                .disabled(isSaving)
                .padding(.top, 18)
            PageIndicator(page: 1).padding(.top, 22).padding(.bottom, 10)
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
            ForEach(0..<2, id: \.self) { index in
                Circle().fill(index == page ? AppPalette.bodyText : Color.clear)
                    .frame(width: 10, height: 10)
                    .overlay { Circle().stroke(AppPalette.bodyText, lineWidth: 1.5) }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Página \(page + 1) de 2")
    }
}

#Preview { OnboardingView {} }
