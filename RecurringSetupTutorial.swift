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
                    ? "Pode chegar a esta área através de Gestão > Recorrentes. Os movimentos recorrentes ajudam a prever o dinheiro que entra, os compromissos fixos e a margem que fica disponível todos os meses."
                    : "You can reach this area through Management > Recurring. Recurring movements help you forecast incoming money, fixed commitments, and the amount left available every month.",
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
