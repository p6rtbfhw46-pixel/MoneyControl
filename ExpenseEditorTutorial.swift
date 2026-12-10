import Foundation

enum ExpenseEditorTutorialPreferences {
    static let completedKey = "tutorial.newExpense.completed"
    static let replayRequestKey = "tutorial.newExpense.replayRequest"
}

extension SpendWiseTutorials {
    static var newExpense: [TutorialStep] {
        let isPortuguese = AppStrings.currentLanguage == .portuguese
        return [
            TutorialStep(
                id: "newExpense.name",
                target: .newExpenseName,
                title: isPortuguese ? "Identifique a despesa" : "Identify the expense",
                message: isPortuguese
                    ? "Dê um nome que lhe permita reconhecer facilmente este movimento."
                    : "Give it a name that makes this movement easy to recognise.",
                advanceMode: .nextButton
            ),
            TutorialStep(
                id: "newExpense.amount",
                target: .newExpenseAmount,
                title: isPortuguese ? "Indique o valor" : "Enter the amount",
                message: isPortuguese
                    ? "Introduza o valor previsto. Poderá ajustá-lo mais tarde, se necessário."
                    : "Enter the expected amount. You can adjust it later if needed.",
                advanceMode: .nextButton
            ),
            TutorialStep(
                id: "newExpense.date",
                target: .newExpenseDate,
                title: isPortuguese ? "Escolha o dia ou torne-a Flexível" : "Choose a day or make it Flexible",
                message: isPortuguese
                    ? "Uma despesa Flexível não tem um dia específico. Fica visível na Conta Corrente, numa área própria chamada Flexível, durante todo o mês e até ser paga."
                    : "A Flexible expense has no specific day. It remains visible in the Current Account, in its own Flexible section, throughout the month and until it is paid.",
                advanceMode: .nextButton
            ),
            TutorialStep(
                id: "newExpense.account",
                target: .newExpenseAccount,
                title: isPortuguese ? "Selecione a conta" : "Select the account",
                message: isPortuguese
                    ? "Esta é a conta de onde o valor será retirado quando a despesa for paga."
                    : "This is the account the amount will be taken from when the expense is paid.",
                advanceMode: .nextButton
            ),
            TutorialStep(
                id: "newExpense.paymentStatus",
                target: .newExpensePaymentStatus,
                title: isPortuguese ? "Pago ou por pagar" : "Paid or unpaid",
                message: isPortuguese
                    ? "Ative esta opção se a despesa já foi paga. Caso contrário, ficará pendente."
                    : "Turn this on if the expense has already been paid. Otherwise, it remains pending.",
                advanceMode: .nextButton
            ),
            TutorialStep(
                id: "newExpense.classification",
                target: .newExpenseClassification,
                title: isPortuguese ? "Classifique a despesa" : "Classify the expense",
                message: isPortuguese
                    ? "Escolha a categoria 50/30/20 e o tipo de despesa. Esta informação melhora as análises."
                    : "Choose the 50/30/20 category and expense type. This improves your insights.",
                advanceMode: .nextButton
            )
        ]
    }
}
