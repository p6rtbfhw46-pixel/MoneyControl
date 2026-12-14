import SwiftData
import SwiftUI

struct TutorialsV2View: View {
    let onSelect: (SpendWiseTutorialID) -> Void

    var body: some View {
        List {
            Section {
                tutorialReplayRow(
                    title: localizedTutorialText("Primeiros passos", "First Steps"),
                    description: localizedTutorialText(
                        "Conheça a Conta Corrente e saiba como configurar as recorrências.",
                        "Explore Current Account and learn how to set up recurring transactions."
                    ),
                    systemImage: "questionmark.circle",
                    tutorial: .firstSteps
                )

                tutorialReplayRow(
                    title: localizedTutorialText("Várias contas", "Multiple Accounts"),
                    description: localizedTutorialText(
                        "Consulte os saldos individuais, o total das contas e controle a visibilidade dos cartões.",
                        "View individual balances, the combined account total, and control card visibility."
                    ),
                    systemImage: "rectangle.stack",
                    tutorial: .multipleAccounts
                )

                tutorialReplayRow(
                    title: localizedTutorialText("Agendar nova despesa", "Schedule New Expense"),
                    description: localizedTutorialText(
                        "Classificação, tipo de despesa e restantes áreas do agendamento.",
                        "Classification, expense type, and the remaining scheduling fields."
                    ),
                    systemImage: "calendar.badge.plus",
                    tutorial: .newExpense
                )

                tutorialReplayRow(
                    title: localizedTutorialText("Automatizar o mês", "Automate Your Month"),
                    description: localizedTutorialText(
                        "Rendimentos e despesas recorrentes e a sua utilidade no dia a dia.",
                        "Recurring income and expenses and how they help day to day."
                    ),
                    systemImage: "arrow.triangle.2.circlepath",
                    tutorial: .automateMonth
                )

                tutorialReplayRow(
                    title: localizedTutorialText("Pagar uma despesa", "Pay an Expense"),
                    description: localizedTutorialText(
                        "Ações rápidas, pagamentos totais e pagamentos parciais.",
                        "Quick actions, full payments, and partial payments."
                    ),
                    systemImage: "eurosign.circle",
                    tutorial: .firstPayment
                )
            } header: {
                Text(localizedTutorialText("Conta Corrente", "Current Account"))
            }
            .listRowBackground(AppPalette.surface)

            Section {
                tutorialReplayRow(
                    title: localizedTutorialText("Adicionar poupança", "Add Saving"),
                    description: localizedTutorialText(
                        "Tipos de poupança e as possibilidades de cada opção.",
                        "Saving types and what each option offers."
                    ),
                    systemImage: "banknote",
                    tutorial: .growSavings
                )

                tutorialReplayRow(
                    title: localizedTutorialText("Adicionar crédito", "Add Credit"),
                    description: localizedTutorialText(
                        "Tipos de crédito e as possibilidades de cada opção.",
                        "Credit types and what each option offers."
                    ),
                    systemImage: "creditcard",
                    tutorial: .manageDebt
                )
            } header: {
                Text(localizedTutorialText("Contas", "Accounts"))
            }
            .listRowBackground(AppPalette.surface)

            Section {
                tutorialReplayRow(
                    title: localizedTutorialText("Análise Mês e Ano", "Month and Year Analysis"),
                    description: localizedTutorialText(
                        "Leitura dos resultados mensais e anuais.",
                        "How to read monthly and yearly results."
                    ),
                    systemImage: "chart.bar.xaxis",
                    tutorial: .monthYear
                )

                tutorialReplayRow(
                    title: localizedTutorialText("Insights", "Insights"),
                    description: localizedTutorialText(
                        "Recomendações, subscrições e informação baseada nos seus dados.",
                        "Recommendations, subscriptions, and information based on your data."
                    ),
                    systemImage: "lightbulb",
                    tutorial: .financialInsights
                )
            } header: {
                Text(localizedTutorialText("Análises", "Analytics"))
            }
            .listRowBackground(AppPalette.surface)

            Section {
                tutorialReplayRow(
                    title: localizedTutorialText("Introdução aos planeamentos", "Introduction to Planning"),
                    description: localizedTutorialText(
                        "Para que servem os planeamentos e como criar um novo.",
                        "What planning is for and how to create a new plan."
                    ),
                    systemImage: "map",
                    tutorial: .planFuture
                )

                tutorialReplayRow(
                    title: localizedTutorialText("Itens do planeamento", "Planning Items"),
                    description: localizedTutorialText(
                        "Itens sugeridos e como os editar, remover ou acrescentar.",
                        "Suggested items and how to edit, remove, or add them."
                    ),
                    systemImage: "list.bullet.rectangle",
                    tutorial: .planningDetail
                )

                tutorialReplayRow(
                    title: localizedTutorialText("Movimentos do planeamento", "Planning Movements"),
                    description: localizedTutorialText(
                        "Diferença entre afetar apenas o planeamento, uma conta ou uma poupança.",
                        "The difference between affecting only the plan, an account, or a saving."
                    ),
                    systemImage: "arrow.left.arrow.right.circle",
                    tutorial: .planningMovement
                )
            } header: {
                Text(localizedTutorialText("Planeamentos", "Planning"))
            }
            .listRowBackground(AppPalette.surface)
        }
        .navigationTitle(localizedTutorialText("Tutoriais", "Tutorials"))
        .navigationBarTitleDisplayMode(.inline)
        .scrollContentBackground(.hidden)
        .foregroundStyle(AppPalette.background)
        .tint(AppPalette.background)
        .background(AppPalette.appBackground)
    }

    private func tutorialReplayRow(
        title: String,
        description: String,
        systemImage: String,
        tutorial: SpendWiseTutorialID
    ) -> some View {
        let isCompleted = MoneyControlApp.setupPreferences.bool(forKey: tutorial.presentedKey) || MoneyControlApp.setupPreferences.bool(forKey: tutorial.completedKey)
        return Button { onSelect(tutorial) } label: {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: systemImage)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(AppPalette.primary)
                    .frame(width: 30)

                VStack(alignment: .leading, spacing: 5) {
                    Text(title)
                        .font(.headline.bold())
                        .foregroundStyle(AppPalette.background)

                    Text(description)
                        .font(.caption)
                        .foregroundStyle(AppPalette.mutedText)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 8)

                Image(systemName: isCompleted ? "checkmark.circle.fill" : "circle.dashed")
                    .foregroundStyle(isCompleted ? AppPalette.savings : AppPalette.secondaryText)
                    .accessibilityLabel(
                        isCompleted
                            ? localizedTutorialText("Apresentado", "Presented")
                            : localizedTutorialText("Por apresentar", "Not yet presented")
                    )
            }
            .padding(.vertical, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("tutorial." + tutorial.rawValue)
        .accessibilityHint(localizedTutorialText("Repete este tutorial", "Replays this tutorial"))
    }

    private func localizedTutorialText(_ portuguese: String, _ english: String) -> String {
        AppStrings.currentLanguage == .portuguese ? portuguese : english
    }

}

extension SpendWiseTutorialID {
    var steps: [TutorialStep] {
        switch self {
        case .firstSteps: SpendWiseTutorials.firstSteps
        case .multipleAccounts: SpendWiseTutorials.multipleAccounts
        case .newExpense: SpendWiseTutorials.newExpense
        case .automateMonth: SpendWiseTutorials.recurringSetup
        case .firstPayment: SpendWiseTutorials.firstPayment
        case .growSavings: SpendWiseTutorials.newSaving
        case .manageDebt: SpendWiseTutorials.newCredit
        case .monthYear: SpendWiseTutorials.analyticsMonthYear
        case .financialInsights: SpendWiseTutorials.analyticsInsights
        case .planFuture: SpendWiseTutorials.planningOverview
        case .planningDetail: SpendWiseTutorials.planningDetail
        case .planningMovement: SpendWiseTutorials.planningMovement
        }
    }

    var presentedKey: String { "tutorial.\(rawValue).presented" }

    var completedKey: String {
        switch self {
        case .firstSteps: TutorialPreferences.firstStepsCompletedKey
        case .multipleAccounts: TutorialPreferences.multipleAccountsCompletedKey
        case .newExpense: ExpenseEditorTutorialPreferences.completedKey
        case .automateMonth: RecurringSetupTutorialPreferences.completedKey
        case .firstPayment: PaymentTutorialPreferences.completedKey
        case .growSavings: SavingEditorTutorialPreferences.completedKey
        case .manageDebt: CreditEditorTutorialPreferences.completedKey
        case .monthYear: AnalyticsTutorialPreferences.monthYearCompletedKey
        case .financialInsights: AnalyticsTutorialPreferences.insightsCompletedKey
        case .planFuture: PlanningTutorialPreferences.overviewCompletedKey
        case .planningDetail: PlanningTutorialPreferences.detailCompletedKey
        case .planningMovement: PlanningTutorialPreferences.movementCompletedKey
        }
    }
}

struct TutorialDestination: View {
    let tutorial: SpendWiseTutorialID
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var planID: UUID?
    @State private var item: PlanningItemDisplay?
    @State private var message: String?

    var body: some View {
        switch tutorial {
        case .growSavings:
            SavingEditor(request: SavingEditorRequest())
        case .manageDebt:
            CreditEditor(request: CreditEditorRequest())
        default:
            NavigationStack {
                destination
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button(AppStrings.text(.ok)) { dismiss() }
                        }
                    }
            }
        }
    }

    @ViewBuilder private var destination: some View {
        switch tutorial {
        case .automateMonth:
            BudgetSettingsView()
        case .planFuture:
            PlanningManagementView()
        default:
            Group {
                if let message {
                    ContentUnavailableView(message, systemImage: "map")
                } else if let item {
                    PlanningItemDetailView(item: item)
                } else if let planID {
                    PlanningV2DetailView(planningID: planID)
                } else {
                    ProgressView()
                }
            }
            .task { loadPlanning() }
        }
    }

    private func loadPlanning() {
        do {
            if tutorial == .planningMovement {
                var query = FetchDescriptor<PlanningItemV2>(sortBy: [SortDescriptor(\.createdAt)])
                query.fetchLimit = 1
                if let first = try context.fetch(query).first {
                    let model = PlanningV2DetailViewModel(context: context, planningID: first.planningID)
                    model.reload()
                    item = model.displayItems.first
                }
                if item == nil {
                    message = planningText("Crie primeiro um item de planeamento.", "Create a planning item first.")
                }
            } else {
                var query = FetchDescriptor<PlanningV2>(sortBy: [SortDescriptor(\.createdAt, order: .reverse)])
                query.fetchLimit = 1
                planID = try context.fetch(query).first?.id
                if planID == nil {
                    message = planningText("Crie primeiro um planeamento.", "Create a plan first.")
                }
            }
        } catch { message = error.localizedDescription }
    }
}

struct RecurringSetupInvitation: View {
    let onConfigure: () -> Void
    let onLater: () -> Void
    private var pt: Bool { AppStrings.currentLanguage == .portuguese }

    var body: some View {
        ZStack {
            Color.black.opacity(0.62).ignoresSafeArea()
            ViewThatFits(in: .vertical) {
                invitation.fixedSize(horizontal: false, vertical: true)
                ScrollView { invitation }
            }
            .frame(maxWidth: 380)
            .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 22))
            .padding(20)
        }
        .accessibilityAddTraits(.isModal)
    }

    private var setupHint: String {
        if UIDevice.current.userInterfaceIdiom == .pad {
            return pt
                ? "Registe cada movimento uma vez e escolha a frequência. Pode voltar a Recorrentes na barra lateral."
                : "Add each transaction once and choose how often it repeats. You can return to Recurring in the sidebar."
        }
        return pt
            ? "Registe cada movimento uma vez e escolha a frequência. Pode voltar aqui em Gestão → Recorrentes."
            : "Add each transaction once and choose how often it repeats. You can return via Management → Recurring."
    }

    private var invitation: some View {
        VStack(alignment: .leading, spacing: 16) {
            Image(pt ? "RecurringCombinedHero" : "RecurringCombinedHeroEnglish")
                .resizable()
                .scaledToFit()
                .clipShape(RoundedRectangle(cornerRadius: 14))
                .accessibilityHidden(true)

            Text(pt ? "Comece pelas recorrências" : "Start with recurring transactions")
                .font(.title2.bold())
                .foregroundStyle(AppPalette.background)

            Text(pt
                 ? "O passo mais importante é indicar o que recebe e paga regularmente. Assim, a SpendWise consegue mostrar quanto fica disponível e ajudar a perceber para onde vai o seu dinheiro."
                 : "The most important step is to add what you earn and pay regularly. This helps SpendWise show how much you have left and where your money goes.")

            Label(pt ? "Receitas, como o ordenado ou a pensão." : "Income, such as a salary or pension.",
                  systemImage: "banknote")
                .tint(AppPalette.positive)
            Label(pt ? "Despesas, como a renda, a internet ou o seguro anual." : "Expenses, such as rent, internet or annual insurance.",
                  systemImage: "calendar.badge.clock")
                .tint(AppPalette.primary)

            Text(setupHint)
                .font(.subheadline)
                .foregroundStyle(AppPalette.mutedText)

            Button(action: onConfigure) {
                Text(pt ? "Configurar agora" : "Set up now")
                    .font(.headline)
                    .foregroundStyle(AppPalette.surface)
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .background(AppPalette.background, in: Capsule())
            }
            .accessibilityIdentifier("tutorial.configureRecurring")
            Button(action: onLater) {
                Text(pt ? "Mais tarde" : "Later")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity, minHeight: 36)
            }
            .accessibilityIdentifier("tutorial.later")
        }
        .buttonStyle(.plain)
        .foregroundStyle(AppPalette.bodyText)
        .padding(20)
    }
}
