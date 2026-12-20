import SwiftUI

enum SpendWiseTutorialID: String, CaseIterable, Identifiable {
    var id: String { rawValue }
    case firstSteps
    case multipleAccounts
    case newExpense
    case automateMonth
    case financialInsights
    case growSavings
    case manageDebt
    case planFuture
    case firstPayment
    case monthYear
    case planningDetail
    case planningMovement
}

enum TutorialTargetID: String, Hashable {
    case currentAccountSummary
    case currentAccountCardsVisibility
    case sidebarAccounts
    case currentAccountAddButton
    case currentAccountMonth
    case currentAccountMovements
    case currentAccountFilters
    case newExpenseName
    case newExpenseAmount
    case newExpenseDate
    case newExpenseAccount
    case newExpensePaymentStatus
    case newExpenseClassification
    case recurringSummary
    case recurringListSwitcher
    case recurringAddButton
    case recurringExpenseAction
    case recurringIncomeAction
    case paymentQuickActions
    case paymentAmount
    case newSavingPurpose
    case newSavingBalance
    case newSavingTarget
    case newCreditType
    case newCreditDebt
    case newCreditLimit
    case analyticsMonthYearPeriod
    case analyticsMonthYearBreakdown
    case analyticsInsightsPotential
    case planningAddButton
    case planningItems
    case planningMovementDetails
    case planningMovementAffectMode
}

enum TutorialAdvanceMode: Equatable {
    case nextButton
    case targetTap
}

struct TutorialStep: Identifiable, Equatable {
    let id: String
    let target: TutorialTargetID
    let title: String
    let message: String
    let advanceMode: TutorialAdvanceMode
}

enum TutorialPreferences {
    static let firstStepsCompletedKey = "tutorial.firstSteps.completed"
    static let firstStepsReplayRequestKey = "tutorial.firstSteps.replayRequest"
    static let multipleAccountsCompletedKey = "tutorial.multipleAccounts.completed"
    static let multipleAccountsReplayRequestKey = "tutorial.multipleAccounts.replayRequest"
}

enum SavingEditorTutorialPreferences {
    static let completedKey = "tutorial.newSaving.completed"
    static let replayRequestKey = "tutorial.newSaving.replayRequest"
}

enum CreditEditorTutorialPreferences {
    static let completedKey = "tutorial.newCredit.completed"
    static let replayRequestKey = "tutorial.newCredit.replayRequest"
}

enum AnalyticsTutorialPreferences {
    static let monthYearCompletedKey = "tutorial.analyticsMonthYear.completed"
    static let insightsCompletedKey = "tutorial.analyticsInsights.completed"
    static let monthYearReplayRequestKey = "tutorial.analyticsMonthYear.replayRequest"
    static let insightsReplayRequestKey = "tutorial.analyticsInsights.replayRequest"
}

enum PlanningTutorialPreferences {
    static let overviewCompletedKey = "tutorial.planningOverview.completed"
    static let detailCompletedKey = "tutorial.planningDetail.completed"
    static let movementCompletedKey = "tutorial.planningMovement.completed"
    static let overviewReplayRequestKey = "tutorial.planningOverview.replayRequest"
    static let detailReplayRequestKey = "tutorial.planningDetail.replayRequest"
    static let movementReplayRequestKey = "tutorial.planningMovement.replayRequest"
}

enum SpendWiseTutorials {
    static var firstSteps: [TutorialStep] {
        let pt = AppStrings.currentLanguage == .portuguese
        return [
            TutorialStep(
                id: "firstSteps.summary", target: .currentAccountSummary,
                title: pt ? "O seu mês num relance" : "Your month at a glance",
                message: pt
                    ? "Aqui vê o saldo atual e o que falta pagar. Para este mês e os dois seguintes, também pode ver quanto deverá sobrar. Toque num cartão para ver os detalhes."
                    : "See your current balance and what you still owe. For this month and the next two, you can also see how much you expect to have left. Tap a card for details.",
                advanceMode: .nextButton
            ),
            TutorialStep(
                id: "firstSteps.month", target: .currentAccountMonth,
                title: pt ? "Escolha o mês" : "Choose a month",
                message: pt
                    ? "Use as setas para consultar meses anteriores ou ver as receitas e despesas previstas para os próximos meses."
                    : "Use the arrows to review past months or see the income and expenses expected in the coming months.",
                advanceMode: .nextButton
            ),
            TutorialStep(
                id: "firstSteps.movements", target: .currentAccountMovements,
                title: pt ? "Os seus movimentos" : "Your transactions",
                message: pt
                    ? "Aqui aparecem as receitas e despesas do mês. O estado indica o que já recebeu ou pagou e o que continua pendente."
                    : "This list shows income and expenses for the month. Each status tells you what you have received or paid and what is still pending.",
                advanceMode: .nextButton
            ),
            TutorialStep(
                id: "firstSteps.filters", target: .currentAccountFilters,
                title: pt ? "Encontre o que procura" : "Find a transaction",
                message: pt
                    ? "Os filtros permitem ver, por exemplo, só as despesas por pagar ou os movimentos de uma categoria."
                    : "Use filters to see just unpaid expenses or transactions in a particular category.",
                advanceMode: .nextButton
            ),
            TutorialStep(
                id: "firstSteps.add", target: .currentAccountAddButton,
                title: pt ? "Atalhos do dia a dia" : "Everyday shortcuts",
                message: pt
                    ? "O botão + reúne as opções para registar movimentos, como uma compra ou uma receita pontual."
                    : "The + button opens shortcuts for recording transactions such as a purchase or a one-off payment you receive.",
                advanceMode: .nextButton
            )
        ]
    }

    static var sidebarAccounts: [TutorialStep] {
        let pt = AppStrings.currentLanguage == .portuguese
        return [
            TutorialStep(
                id: "multipleAccounts.sidebarBalance", target: .currentAccountSummary,
                title: pt ? "Saldo da conta principal" : "Primary account balance",
                message: pt
                    ? "O resumo mostra o saldo da conta principal. Os movimentos do mês podem pertencer a contas diferentes."
                    : "The summary shows your primary account balance. Transactions for the month can belong to different accounts.",
                advanceMode: .nextButton
            ),
            TutorialStep(
                id: "multipleAccounts.sidebarAccounts", target: .sidebarAccounts,
                title: pt ? "Consulte as suas contas" : "View your accounts",
                message: pt
                    ? "Toque em «Ver contas» para consultar os saldos individuais e escolher a conta principal."
                    : "Tap “View accounts” to see individual balances and choose your primary account.",
                advanceMode: .nextButton
            )
        ]
    }

    static var multipleAccounts: [TutorialStep] {
        let isPortuguese = AppStrings.currentLanguage == .portuguese
        return [
            TutorialStep(
                id: "multipleAccounts.balances",
                target: .currentAccountSummary,
                title: isPortuguese ? "As suas contas num só lugar" : "Your accounts in one place",
                message: isPortuguese
                    ? "Deslize horizontalmente no cartão do saldo para consultar cada conta. Depois dos saldos individuais encontra o total conjunto de todas as contas."
                    : "Swipe horizontally on the balance card to view each account. After the individual balances, you will find the combined total for all accounts.",
                advanceMode: .nextButton
            ),
            TutorialStep(
                id: "multipleAccounts.visibility",
                target: .currentAccountCardsVisibility,
                title: isPortuguese ? "Escolha o que quer ver" : "Choose what you want to see",
                message: isPortuguese
                    ? "Use o ícone do olho para ocultar ou voltar a mostrar os cartões da Conta Corrente sempre que precisar de mais espaço para a lista."
                    : "Use the eye icon to hide or show the Current Account cards whenever you need more room for the list.",
                advanceMode: .nextButton
            )
        ]
    }

    static var newSaving: [TutorialStep] {
        let isPortuguese = AppStrings.currentLanguage == .portuguese
        return [
            TutorialStep(
                id: "newSaving.purpose",
                target: .newSavingPurpose,
                title: isPortuguese ? "Para que quer poupar?" : "What are you saving for?",
                message: isPortuguese
                    ? "Escolha a finalidade: fundo de emergência, conta poupança, investimento, viagem, casa, automóvel, filhos, reforma ou compra. Em Outro pode dar-lhe um nome próprio."
                    : "Choose the purpose: emergency fund, savings account, investment, travel, home, car, children, retirement or purchase. Other lets you give it your own name.",
                advanceMode: .nextButton
            ),
            TutorialStep(
                id: "newSaving.balance",
                target: .newSavingBalance,
                title: isPortuguese ? "Valor já poupado" : "Amount already saved",
                message: isPortuguese
                    ? "Indique quanto já existe nesta poupança. Depois poderá reforçá-la, retirar dinheiro ou corrigir o saldo através dos movimentos."
                    : "Enter how much is already in this saving. Later you can add money, withdraw it or correct the balance through movements.",
                advanceMode: .nextButton
            ),
            TutorialStep(
                id: "newSaving.target",
                target: .newSavingTarget,
                title: isPortuguese ? "Defina uma meta" : "Set a goal",
                message: isPortuguese
                    ? "A meta é opcional. Ao defini-la, a SpendWise mostra o progresso e quanto falta para atingir o objetivo."
                    : "The goal is optional. When you set one, SpendWise shows your progress and how much is left to reach it.",
                advanceMode: .nextButton
            )
        ]
    }

    static var newCredit: [TutorialStep] {
        let isPortuguese = AppStrings.currentLanguage == .portuguese
        return [
            TutorialStep(
                id: "newCredit.type",
                target: .newCreditType,
                title: isPortuguese ? "Que tipo de crédito é?" : "What type of credit is it?",
                message: isPortuguese
                    ? "Escolha entre cartão de crédito, empréstimo, compra a prestações ou Outro. Isto permite separar e acompanhar cada dívida corretamente."
                    : "Choose credit card, loan, instalment purchase or Other. This keeps each debt separate and easy to track.",
                advanceMode: .nextButton
            ),
            TutorialStep(
                id: "newCredit.debt",
                target: .newCreditDebt,
                title: isPortuguese ? "Dívida atual" : "Current debt",
                message: isPortuguese
                    ? "Indique o total que ainda deve. Depois poderá registar pagamentos parciais, aumentos de dívida, encargos e ajustes."
                    : "Enter the total still owed. Later you can record partial payments, debt increases, fees and adjustments.",
                advanceMode: .nextButton
            ),
            TutorialStep(
                id: "newCredit.limit",
                target: .newCreditLimit,
                title: isPortuguese ? "Limite disponível" : "Available limit",
                message: isPortuguese
                    ? "O limite é opcional e é especialmente útil nos cartões de crédito para acompanhar quanto ainda pode utilizar."
                    : "The limit is optional and is especially useful for credit cards to track how much is still available.",
                advanceMode: .nextButton
            )
        ]
    }

    static var analyticsMonthYear: [TutorialStep] {
        let isPortuguese = AppStrings.currentLanguage == .portuguese
        return [
            TutorialStep(
                id: "analyticsMonthYear.period",
                target: .analyticsMonthYearPeriod,
                title: isPortuguese ? "Analise um mês ou o ano" : "Analyse a month or the year",
                message: isPortuguese
                    ? "Alterne entre Mês e Ano. No modo mensal, use as setas para comparar diferentes meses; no modo anual, os valores representam o ano completo."
                    : "Switch between Month and Year. In monthly mode, use the arrows to compare different months; yearly mode represents the full year.",
                advanceMode: .nextButton
            ),
            TutorialStep(
                id: "analyticsMonthYear.breakdown",
                target: .analyticsMonthYearBreakdown,
                title: isPortuguese ? "Perceba para onde vai o dinheiro" : "Understand where your money goes",
                message: isPortuguese
                    ? "Em Onde gastou vê o detalhe por tipo de despesa e pode tocar num valor para o explorar. Em 50/30/20 compara a distribuição real com a regra recomendada. Mais abaixo encontra a evolução ao longo do tempo."
                    : "Where you spent shows the breakdown by expense type, and you can tap an amount to explore it. 50/30/20 compares your actual distribution with the recommended rule. Scroll down to see the evolution over time.",
                advanceMode: .nextButton
            )
        ]
    }

    static var analyticsInsights: [TutorialStep] {
        let isPortuguese = AppStrings.currentLanguage == .portuguese
        return [
            TutorialStep(
                id: "analyticsInsights.potential",
                target: .analyticsInsightsPotential,
                title: isPortuguese ? "Descubra o seu potencial" : "Discover your potential",
                message: isPortuguese
                    ? "A SpendWise usa os rendimentos e despesas recorrentes configurados para estimar quanto poderá sobrar por mês e qual poderá ser o potencial anual de poupança."
                    : "SpendWise uses your configured recurring income and expenses to estimate how much may remain each month and your potential yearly savings.",
                advanceMode: .nextButton
            ),
            TutorialStep(
                id: "analyticsInsights.explore",
                target: .analyticsInsightsPotential,
                title: isPortuguese ? "Insights que evoluem consigo" : "Insights that evolve with you",
                message: isPortuguese
                    ? "Deslize para baixo para consultar recomendações baseadas nos seus dados e rever o peso das subscrições. Quanto mais movimentos e recorrências registar, mais úteis serão os insights."
                    : "Scroll down for recommendations based on your data and to review the impact of subscriptions. The more movements and recurring items you record, the more useful the insights become.",
                advanceMode: .nextButton
            )
        ]
    }

    static var planningOverview: [TutorialStep] {
        let isPortuguese = AppStrings.currentLanguage == .portuguese
        return [
            TutorialStep(
                id: "planningOverview.add",
                target: .planningAddButton,
                title: isPortuguese ? "Crie um planeamento" : "Create a plan",
                message: isPortuguese
                    ? "Toque no + para preparar um objetivo como uma viagem, casamento, obras ou outro projeto. Um planeamento permite definir um orçamento, dividi-lo por itens e acompanhar o valor previsto e o valor realmente utilizado, sem misturar tudo na Conta Corrente."
                    : "Tap + to prepare a goal such as a trip, wedding, home renovation or another project. A plan lets you set a budget, divide it into items, and track planned versus actual spending without mixing everything into the Current Account.",
                advanceMode: .nextButton
            )
        ]
    }

    static var planningDetail: [TutorialStep] {
        let isPortuguese = AppStrings.currentLanguage == .portuguese
        return [
            TutorialStep(
                id: "planningDetail.items",
                target: .planningItems,
                title: isPortuguese ? "Comece com uma estrutura pronta" : "Start with a ready-made structure",
                message: isPortuguese
                    ? "A SpendWise cria alguns itens sugeridos de acordo com o tipo de planeamento. São apenas um ponto de partida: pode alterar o nome, o ícone e o orçamento de cada item."
                    : "SpendWise creates suggested items based on the type of plan. You can change each item's name, icon and budget.",
                advanceMode: .nextButton
            ),
            TutorialStep(
                id: "planningDetail.manageItems",
                target: .planningItems,
                title: isPortuguese ? "Adapte o planeamento" : "Customise your plan",
                message: isPortuguese
                    ? "Toque num item para abrir as ações de editar e eliminar. Use o + desta área para criar novos itens e arraste-os para ajustar a ordem. A soma dos orçamentos dos itens não pode ultrapassar o orçamento total."
                    : "Tap an item to reveal the edit and delete actions. Use the + in this area to create new items and drag them to change their order. The combined item budgets cannot exceed the plan’s total budget.",
                advanceMode: .nextButton
            )
        ]
    }

    static var planningMovement: [TutorialStep] {
        let isPortuguese = AppStrings.currentLanguage == .portuguese
        return [
            TutorialStep(
                id: "planningMovement.details",
                target: .planningMovementDetails,
                title: isPortuguese ? "Registe o que aconteceu" : "Record what happened",
                message: isPortuguese
                    ? "Indique o valor, a data e uma descrição. Este movimento atualiza o valor realizado e o progresso do item do planeamento."
                    : "Enter the amount, date and a description. This movement updates the actual amount and progress of the planning item.",
                advanceMode: .nextButton
            ),
            TutorialStep(
                id: "planningMovement.affectMode",
                target: .planningMovementAffectMode,
                title: isPortuguese ? "Escolha o impacto do movimento" : "Choose the movement's impact",
                message: isPortuguese
                    ? "Só planeamento atualiza apenas este objetivo, sem alterar saldos. Conta cria uma saída real na conta escolhida. Poupança regista uma retirada na poupança selecionada. Quando escolher Conta ou Poupança, verá um resumo para confirmar antes de alterar o saldo."
                    : "Planning only updates this goal without changing balances. Account creates a real outgoing movement in the selected account. Saving records a withdrawal from the selected saving. When choosing Account or Saving, a summary is shown for confirmation before the balance changes.",
                advanceMode: .nextButton
            ),
            TutorialStep(
                id: "planningMovement.warning",
                target: .planningMovementAffectMode,
                title: isPortuguese ? "Evite registos duplicados" : "Avoid duplicate records",
                message: isPortuguese
                    ? "Use Só planeamento quando a despesa já foi registada noutro local ou quando está apenas a simular custos. Escolha Conta ou Poupança apenas quando pretende que este formulário crie também o movimento financeiro real."
                    : "Use Planning only when the expense was already recorded elsewhere or when you are only simulating costs. Choose Account or Saving only when you want this form to also create the real financial movement.",
                advanceMode: .nextButton
            )
        ]
    }
}

private struct TutorialTargetPreferenceKey: PreferenceKey {
    static var defaultValue: [TutorialTargetID: Anchor<CGRect>] = [:]

    static func reduce(
        value: inout [TutorialTargetID: Anchor<CGRect>],
        nextValue: () -> [TutorialTargetID: Anchor<CGRect>]
    ) {
        value.merge(nextValue(), uniquingKeysWith: { _, newValue in newValue })
    }
}

extension View {
    func tutorialTarget(_ target: TutorialTargetID) -> some View {
        anchorPreference(key: TutorialTargetPreferenceKey.self, value: .bounds) { anchor in
            [target: anchor]
        }
    }

    func tutorialOverlay(
        step: TutorialStep?,
        stepNumber: Int,
        totalSteps: Int,
        onPresent: @escaping () -> Void,
        onNext: @escaping () -> Void,
        onSkip: @escaping () -> Void
    ) -> some View {
        overlayPreferenceValue(TutorialTargetPreferenceKey.self) { targets in
            GeometryReader { proxy in
                if let step, let anchor = targets[step.target] {
                    let targetFrame = proxy[anchor]
                    let visibleBounds = CGRect(origin: .zero, size: proxy.size)
                    if targetFrame.intersects(visibleBounds),
                       targetFrame.width > 0,
                       targetFrame.height > 0 {
                        TutorialOverlay(
                            step: step,
                            stepNumber: stepNumber,
                            totalSteps: totalSteps,
                            targetFrame: targetFrame,
                            containerSize: proxy.size,
                            onNext: onNext,
                            onSkip: onSkip,
                            dimInsets: proxy.safeAreaInsets
                        )
                        .onAppear(perform: onPresent)
                    }
                }
            }
        }
    }

    /// Presents a tutorial for controls that live outside the content view's
    /// preference hierarchy, such as navigation-bar toolbar items.
    func tutorialOverlay(
        step: TutorialStep?,
        stepNumber: Int,
        totalSteps: Int,
        globalTargetFrame: CGRect,
        onPresent: @escaping () -> Void,
        onNext: @escaping () -> Void,
        onSkip: @escaping () -> Void
    ) -> some View {
        overlay {
            GeometryReader { proxy in
                if let step,
                   globalTargetFrame.width > 0,
                   globalTargetFrame.height > 0 {
                    let containerFrame = proxy.frame(in: .global)
                    let topExtension = max(containerFrame.minY, 0)
                    let overlayHeight = proxy.size.height + topExtension
                    let targetFrame = globalTargetFrame.offsetBy(
                        dx: -containerFrame.minX,
                        dy: 0
                    )

                    TutorialOverlay(
                        step: step,
                        stepNumber: stepNumber,
                        totalSteps: totalSteps,
                        targetFrame: targetFrame,
                        containerSize: CGSize(width: proxy.size.width, height: overlayHeight),
                        onNext: onNext,
                        onSkip: onSkip
                    )
                    .frame(width: proxy.size.width, height: overlayHeight)
                    .offset(y: -topExtension)
                    .onAppear(perform: onPresent)
                }
            }
        }
    }
}

private struct TutorialOverlay: View {
    let step: TutorialStep
    let stepNumber: Int
    let totalSteps: Int
    let targetFrame: CGRect
    let containerSize: CGSize
    let onNext: () -> Void
    let onSkip: () -> Void

    var dimInsets = EdgeInsets()

    @State private var calloutSize: CGSize = .zero

    private var highlightedFrame: CGRect {
        targetFrame
            .insetBy(dx: -8, dy: -8)
            .intersection(CGRect(origin: .zero, size: containerSize))
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            TutorialDimLayer(hole: highlightedFrame, insets: dimInsets)
                .fill(Color.black.opacity(0.62), style: FillStyle(eoFill: true))
                .allowsHitTesting(false)

            RoundedRectangle(cornerRadius: 18)
                .stroke(AppPalette.secondary, lineWidth: 4)
                .frame(width: highlightedFrame.width, height: highlightedFrame.height)
                .position(x: highlightedFrame.midX, y: highlightedFrame.midY)
                .shadow(color: AppPalette.secondary.opacity(0.75), radius: 8)
                .allowsHitTesting(false)

            TutorialInteractionShield(
                targetFrame: highlightedFrame,
                containerSize: containerSize,
                allowsTargetInteraction: step.advanceMode == .targetTap
            )

            TutorialCallout(
                step: step,
                stepNumber: stepNumber,
                totalSteps: totalSteps,
                targetFrame: highlightedFrame,
                containerSize: containerSize,
                measuredSize: calloutSize,
                onNext: onNext,
                onSkip: onSkip
            )
        }
        .onPreferenceChange(TutorialCalloutSizePreferenceKey.self) { newSize in
            guard newSize.width > 0, newSize.height > 0 else { return }
            calloutSize = newSize
        }
        .transaction { transaction in
            transaction.animation = nil
        }
        .accessibilityAddTraits(.isModal)
    }
}

private struct TutorialCalloutSizePreferenceKey: PreferenceKey {
    static var defaultValue: CGSize = .zero

    static func reduce(value: inout CGSize, nextValue: () -> CGSize) {
        let nextSize = nextValue()
        if nextSize.width > 0, nextSize.height > 0 {
            value = nextSize
        }
    }
}

private struct TutorialDimLayer: Shape {
    let hole: CGRect
    let insets: EdgeInsets

    func path(in rect: CGRect) -> Path {
        var path = Path()
        // Extend only the shade. Keep the instructions inside the safe area.
        path.addRect(CGRect(x: rect.minX, y: rect.minY - insets.top, width: rect.width,
                            height: rect.height + insets.top + insets.bottom))
        path.addRoundedRect(in: hole, cornerSize: CGSize(width: 18, height: 18))
        return path
    }
}

private struct TutorialInteractionShield: View {
    let targetFrame: CGRect
    let containerSize: CGSize
    let allowsTargetInteraction: Bool

    var body: some View {
        if allowsTargetInteraction {
            ZStack(alignment: .topLeading) {
                blocker(x: 0, y: 0, width: containerSize.width, height: max(targetFrame.minY, 0))
                blocker(
                    x: 0,
                    y: targetFrame.maxY,
                    width: containerSize.width,
                    height: max(containerSize.height - targetFrame.maxY, 0)
                )
                blocker(x: 0, y: targetFrame.minY, width: max(targetFrame.minX, 0), height: targetFrame.height)
                blocker(
                    x: targetFrame.maxX,
                    y: targetFrame.minY,
                    width: max(containerSize.width - targetFrame.maxX, 0),
                    height: targetFrame.height
                )
            }
        } else {
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture {}
        }
    }

    private func blocker(x: CGFloat, y: CGFloat, width: CGFloat, height: CGFloat) -> some View {
        Color.clear
            .contentShape(Rectangle())
            .frame(width: width, height: height)
            .position(x: x + width / 2, y: y + height / 2)
            .onTapGesture {}
    }
}

private struct TutorialCallout: View {
    let step: TutorialStep
    let stepNumber: Int
    let totalSteps: Int
    let targetFrame: CGRect
    let containerSize: CGSize
    let measuredSize: CGSize
    let onNext: () -> Void
    let onSkip: () -> Void

    private let horizontalMargin: CGFloat = 18
    private let verticalMargin: CGFloat = 12
    private let targetSpacing: CGFloat = 20
    private let fallbackHeight: CGFloat = 178

    private var isPortuguese: Bool {
        AppStrings.currentLanguage == .portuguese
    }

    private var cardWidth: CGFloat {
        max(0, min(containerSize.width - horizontalMargin * 2, 330))
    }

    private var cardHeight: CGFloat {
        measuredSize.height > 0 ? measuredSize.height : fallbackHeight
    }

    private var availableAbove: CGFloat {
        targetFrame.minY - verticalMargin - targetSpacing
    }

    private var availableBelow: CGFloat {
        containerSize.height - targetFrame.maxY - verticalMargin - targetSpacing
    }

    private var showsAboveTarget: Bool {
        if availableAbove >= cardHeight {
            return true
        }
        if availableBelow >= cardHeight {
            return false
        }
        return availableAbove > availableBelow
    }

    private var cardCenterX: CGFloat {
        let halfWidth = cardWidth / 2
        let minimum = horizontalMargin + halfWidth
        let maximum = containerSize.width - horizontalMargin - halfWidth
        return min(max(targetFrame.midX, minimum), maximum)
    }

    private var cardCenterY: CGFloat {
        let halfHeight = cardHeight / 2
        let proposed = showsAboveTarget
            ? targetFrame.minY - targetSpacing - halfHeight
            : targetFrame.maxY + targetSpacing + halfHeight
        let minimum = verticalMargin + halfHeight
        let maximum = containerSize.height - verticalMargin - halfHeight
        return min(max(proposed, minimum), maximum)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(
                isPortuguese
                    ? "Passo \(stepNumber) de \(totalSteps)"
                    : "Step \(stepNumber) of \(totalSteps)"
            )
                .font(.caption)
                .accessibilityIdentifier("tutorial.step")
                .foregroundStyle(AppPalette.secondaryText)

            Text(step.title)
                .font(.headline.bold())
                .foregroundStyle(AppPalette.background)

            Text(step.message)
                .font(.subheadline)
                .foregroundStyle(AppPalette.bodyText)
                .fixedSize(horizontal: false, vertical: true)

            HStack {
                Text(isPortuguese ? "Saltar tutorial" : "Skip tutorial")
                    .font(.subheadline)
                    .foregroundStyle(AppPalette.secondaryText)
                    .contentShape(Rectangle())
                    .onTapGesture(perform: onSkip)
                    .accessibilityAddTraits(.isButton)

                Spacer()

                if step.advanceMode == .nextButton {
                    Text(stepNumber == totalSteps
                         ? (isPortuguese ? "Concluir" : "Finish")
                         : (isPortuguese ? "Seguinte" : "Next"))
                        .font(.subheadline.bold())
                        .foregroundStyle(AppPalette.primary)
                        .contentShape(Rectangle())
                        .accessibilityIdentifier("tutorial.next")
                        .onTapGesture(perform: onNext)
                        .accessibilityAddTraits(.isButton)
                } else {
                    Label(isPortuguese ? "Toque no destaque" : "Tap the highlight", systemImage: "hand.tap")
                        .font(.caption.bold())
                        .foregroundStyle(AppPalette.primary)
                }
            }
        }
        .padding(16)
        .frame(width: cardWidth, alignment: .leading)
        .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 16))
        .shadow(color: Color.black.opacity(0.24), radius: 18, y: 8)
        .background {
            GeometryReader { proxy in
                Color.clear.preference(
                    key: TutorialCalloutSizePreferenceKey.self,
                    value: proxy.size
                )
            }
        }
        .position(x: cardCenterX, y: cardCenterY)
    }
}

// A replay is always available, even after the automatic introduction was skipped.
@MainActor
@Observable
final class TutorialSession {
    let tutorial: SpendWiseTutorialID
    let steps: [TutorialStep]
    private(set) var index = 0

    init(_ tutorial: SpendWiseTutorialID) {
        self.tutorial = tutorial
        self.steps = tutorial == .multipleAccounts && UIDevice.current.userInterfaceIdiom == .pad
            ? SpendWiseTutorials.sidebarAccounts : tutorial.steps
    }

    static func automatic(_ tutorial: SpendWiseTutorialID) -> TutorialSession? {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-DisableAutomaticTutorials") { return nil }
        #endif
        let preferences = MoneyControlApp.setupPreferences
        guard !preferences.bool(forKey: tutorial.completedKey),
              !preferences.bool(forKey: tutorial.presentedKey) else { return nil }
        return TutorialSession(tutorial)
    }

    func presented() {
        MoneyControlApp.setupPreferences.set(true, forKey: tutorial.presentedKey)
    }

    var step: TutorialStep? { steps.indices.contains(index) ? steps[index] : nil }

    func tapped(_ target: TutorialTargetID) {
        guard step?.target == target, step?.advanceMode == .targetTap else { return }
        advance()
    }

    func advance() {
        guard step != nil else { return }
        index += 1
        if step == nil { MoneyControlApp.setupPreferences.set(true, forKey: tutorial.completedKey) }
    }

    func skip() { index = steps.count }
}

extension EnvironmentValues {
    @Entry var tutorialSession: TutorialSession? = nil
}

extension View {
    func tutorialField(_ target: TutorialTargetID) -> some View {
        id(target).tutorialTarget(target)
    }

    @MainActor
    func guidedTutorial(_ session: TutorialSession?, onFinish: @escaping () -> Void = {}) -> some View {
        tutorialOverlay(
            step: session?.step, stepNumber: (session?.index ?? 0) + 1,
            totalSteps: session?.steps.count ?? 0,
            onPresent: { session?.presented() },
            onNext: {
                guard let session, session.step != nil else { return }
                session.advance()
                if session.step == nil { onFinish() }
            },
            onSkip: { session?.skip() }
        )
    }

    func tutorialForm(_ tutorial: SpendWiseTutorialID, eligible: Bool = true,
                      activated: TutorialTargetID? = nil) -> some View {
        modifier(TutorialFormModifier(tutorial: tutorial, eligible: eligible, activated: activated))
    }
}

private struct TutorialFormModifier: ViewModifier {
    @Environment(\.tutorialSession) private var replay
    @State private var automatic: TutorialSession?
    let tutorial: SpendWiseTutorialID
    let eligible: Bool
    let activated: TutorialTargetID?

    func body(content: Content) -> some View {
        let session = replay?.tutorial == tutorial ? replay : automatic
        ScrollViewReader { proxy in
            content
                .guidedTutorial(session)
                .onAppear {
                    if eligible, session == nil { automatic = TutorialSession.automatic(tutorial) }
                }
                .onChange(of: activated) { _, target in
                    if let target { session?.tapped(target) }
                }
                .task(id: session?.step?.target) {
                    guard let target = session?.step?.target else { return }
                    await Task.yield()
                    guard !Task.isCancelled else { return }
                    proxy.scrollTo(target, anchor: .center)
                }
        }
    }
}
