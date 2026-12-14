import Foundation

enum RecurringSetupTutorialPreferences {
    static let completedKey = "tutorial.recurringSetup.completed"
    static let replayRequestKey = "tutorial.recurringSetup.replayRequest"
}

extension SpendWiseTutorials {
    static var recurringSetup: [TutorialStep] {
        let isPortuguese = AppStrings.currentLanguage == .portuguese
        return [
            TutorialStep(
                id: "recurringSetup.summary",
                target: .recurringSummary,
                title: isPortuguese ? "Automatize o seu mês" : "Automate your month",
                message: isPortuguese
                    ? "Ao indicar o valor e a frequência de cada receita e despesa, consegue prever quanto vai receber, quanto vai pagar e quanto lhe sobra por mês."
                    : "Enter the amount and frequency of each income and expense to see how much you expect to receive, pay and have left each month.",
                advanceMode: .nextButton
            ),
            TutorialStep(
                id: "recurringSetup.lists",
                target: .recurringListSwitcher,
                title: isPortuguese ? "Tudo organizado" : "Everything organised",
                message: isPortuguese
                    ? "Alterne entre despesas e rendimentos recorrentes para consultar, editar, pausar ou eliminar cada registo."
                    : "Switch between recurring expenses and income to review, edit, pause, or delete each entry.",
                advanceMode: .nextButton
            ),
            TutorialStep(
                id: "recurringSetup.add",
                target: .recurringAddButton,
                title: isPortuguese ? "Comece a configurar" : "Start setting things up",
                message: isPortuguese
                    ? "Toque no botão + para escolher o tipo de movimento recorrente que pretende adicionar."
                    : "Tap the + button to choose the type of recurring movement you want to add.",
                advanceMode: .targetTap
            ),
            TutorialStep(
                id: "recurringSetup.expense",
                target: .recurringExpenseAction,
                title: isPortuguese ? "Despesas recorrentes" : "Recurring expenses",
                message: isPortuguese
                    ? "Registe subscrições, renda ou prestação da casa, despesas do carro, seguros e outros compromissos. A SpendWise passa a incluí-los automaticamente nos meses seguintes."
                    : "Add subscriptions, rent or mortgage payments, car costs, insurance, and other commitments. SpendWise then includes them automatically in future months.",
                advanceMode: .nextButton
            ),
            TutorialStep(
                id: "recurringSetup.income",
                target: .recurringIncomeAction,
                title: isPortuguese ? "Rendimentos recorrentes" : "Recurring income",
                message: isPortuguese
                    ? "Registe o ordenado, pensão ou outros rendimentos regulares. Assim, o saldo previsto e a margem mensal ficam mais próximos da realidade. No fim, escolha uma das opções para começar."
                    : "Add salary, pension, or other regular income. This makes your forecast balance and monthly margin more realistic. When finished, choose an option to begin.",
                advanceMode: .nextButton
            )
        ]
    }
}
