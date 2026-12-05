import Foundation

enum PaymentTutorialPreferences {
    static let completedKey = "tutorial.firstPayment.completed"
    static let replayRequestKey = "tutorial.firstPayment.replayRequest"
}

extension SpendWiseTutorials {
    static var firstPayment: [TutorialStep] {
        let isPortuguese = AppStrings.currentLanguage == .portuguese
        return [
            TutorialStep(
                id: "firstPayment.quickActions",
                target: .paymentQuickActions,
                title: isPortuguese ? "Ações rápidas" : "Quick actions",
                message: isPortuguese
                    ? "Abra esta área para pagar de uma só vez todo o valor em falta. Se já pagou apenas parte do orçamento, também poderá fechá-lo com o valor utilizado."
                    : "Open this area to pay the full outstanding amount at once. If you have only paid part of the budget, you can also close it with the amount used.",
                advanceMode: .targetTap
            ),
            TutorialStep(
                id: "firstPayment.partialPayment",
                target: .paymentAmount,
                title: isPortuguese ? "Também pode pagar parcialmente" : "You can also make a partial payment",
                message: isPortuguese
                    ? "Introduza apenas o valor que pagou e guarde. A despesa continua pendente com o valor restante e pode registar novos pagamentos mais tarde."
                    : "Enter only the amount you paid and save. The expense remains pending with the outstanding balance, and you can record more payments later.",
                advanceMode: .nextButton
            )
        ]
    }
}
