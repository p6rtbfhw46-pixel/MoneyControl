import SwiftUI

struct TutorialsV2View: View {
    @State private var selectedTutorial: SpendWiseTutorialID?

    var body: some View {
        List {
            Section("Tutoriais") {
                ForEach(SpendWiseTutorialID.allCases, id: \.self) { tutorial in
                    Button(tutorial.displayTitle) {
                        selectedTutorial = tutorial
                    }
                }
            }
        }
        .navigationTitle("Tutoriais")
        .sheet(item: $selectedTutorial) { tutorial in
            TutorialStepsV2View(tutorial: tutorial)
        }
    }
}

private extension SpendWiseTutorialID {
    var displayTitle: String {
        switch self {
        case .firstSteps: "Primeiros passos"
        case .multipleAccounts: "Várias contas"
        case .newExpense: "Nova despesa"
        case .automateMonth: "Automatizar o mês"
        case .financialInsights: "Insights"
        case .growSavings: "Adicionar poupança"
        case .manageDebt: "Adicionar crédito"
        case .planFuture: "Planeamentos"
        case .firstPayment: "Pagar uma despesa"
        }
    }
}

private struct TutorialStepsV2View: View {
    let tutorial: SpendWiseTutorialID
    @Environment(\.dismiss) private var dismiss
    @State private var index = 0

    private var steps: [TutorialStep] {
        switch tutorial {
        case .firstSteps: SpendWiseTutorials.firstSteps
        case .multipleAccounts: SpendWiseTutorials.multipleAccounts
        case .newExpense: SpendWiseTutorials.newExpense
        case .automateMonth: SpendWiseTutorials.recurringSetup
        case .financialInsights: SpendWiseTutorials.analyticsInsights
        case .growSavings: SpendWiseTutorials.newSaving
        case .manageDebt: SpendWiseTutorials.newCredit
        case .planFuture: SpendWiseTutorials.planningOverview
        case .firstPayment: SpendWiseTutorials.firstPayment
        }
    }

    var body: some View {
        NavigationStack {
            if steps.isEmpty {
                ContentUnavailableView("Tutorial indisponível", systemImage: "questionmark.circle")
            } else {
                let step = steps[min(index, steps.count - 1)]
                VStack(alignment: .leading, spacing: 16) {
                    Text("Passo \(index + 1) de \(steps.count)")
                        .font(.caption)
                        .foregroundStyle(AppPalette.mutedText)
                    Text(step.title)
                        .font(.title2.bold())
                        .foregroundStyle(AppPalette.background)
                    Text(step.message)
                        .foregroundStyle(AppPalette.bodyText)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer()
                    HStack {
                        Button("Saltar") { dismiss() }
                        Spacer()
                        Button(index + 1 == steps.count ? "Concluir" : "Seguinte") {
                            if index + 1 == steps.count { dismiss() } else { index += 1 }
                        }
                        .buttonStyle(.borderedProminent)
                    }
                }
                .padding(24)
            }
        }
    }
}
