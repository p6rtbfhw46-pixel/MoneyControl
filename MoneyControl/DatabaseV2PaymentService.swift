import Foundation
import SwiftData

@MainActor
final class PaymentServiceV2 {
    private let context: ModelContext

    private let saveChanges: () throws -> Void
    private let updateCashFlow: (Int64, Date) throws -> Void

    init(context: ModelContext, saveChanges: (() throws -> Void)? = nil, updateCashFlow: ((Int64, Date) throws -> Void)? = nil) {
        self.context = context
        self.saveChanges = saveChanges ?? { try context.save() }
        self.updateCashFlow = updateCashFlow ?? MonthlyCashFlowServiceV2(context: context).apply
    }

    func recordPayment(
        transactionID: UUID,
        accountID: UUID,
        amountMinorUnits: Int64,
        operationID: String,
        effectID: String,
        note: String? = nil,
        occurredAt: Date = .now,
        closeBudget: Bool = false,
        persist: Bool = true
    ) throws {
        do {
            try applyPayment(transactionID: transactionID, accountID: accountID, amountMinorUnits: amountMinorUnits,
                             operationID: operationID, effectID: effectID, note: note, occurredAt: occurredAt,
                             closeBudget: closeBudget, persist: persist)
        } catch {
            context.rollback()
            throw error
        }
    }

    private func applyPayment(
        transactionID: UUID,
        accountID: UUID,
        amountMinorUnits: Int64,
        operationID: String,
        effectID: String,
        note: String? = nil,
        occurredAt: Date = .now,
        closeBudget: Bool = false,
        persist: Bool = true
    ) throws {
        guard amountMinorUnits > 0 else {
            throw PaymentServiceV2Error.invalidAmount
        }

        if try accountMovement(effectID: effectID) != nil {
            return
        }

        var retired = FetchDescriptor<PaymentHistoryEntryV2>(predicate: #Predicate {
            $0.effectID == effectID && $0.postingRetired == true
        })
        retired.fetchLimit = 1
        if try context.fetch(retired).first != nil { return }

        guard let transaction = try monthlyTransaction(id: transactionID) else {
            throw PaymentServiceV2Error.transactionNotFound(transactionID)
        }
        guard let account = try spendAccount(id: accountID) else {
            throw PaymentServiceV2Error.accountNotFound(accountID)
        }
        guard transaction.currencyCode == account.currencyCode else {
            throw PaymentServiceV2Error.currencyMismatch(
                transaction.currencyCode,
                account.currencyCode
            )
        }

        let remaining = transaction.scheduledAmountMinorUnits
            - transaction.paidOrReceivedAmountMinorUnits
        guard amountMinorUnits <= remaining else {
            throw PaymentServiceV2Error.amountExceedsRemaining
        }

        let isIncome = transaction.kind.lowercased() == "income"
        let signedAmount = isIncome ? amountMinorUnits : -amountMinorUnits
        transaction.paidOrReceivedAmountMinorUnits += amountMinorUnits
        transaction.status = transaction.paidOrReceivedAmountMinorUnits >= transaction.scheduledAmountMinorUnits
            ? "paid"
            : "partiallyPaid"
        transaction.updatedAt = occurredAt

        account.currentBalanceMinorUnits += signedAmount
        account.balanceVersion += 1
        account.balanceUpdatedAt = occurredAt

        let paymentHistory = PaymentHistoryEntryV2(
            transactionID: transactionID,
            periodKey: transaction.periodKey,
            amountMinorUnits: amountMinorUnits,
            currencyCode: account.currencyCode,
            paidAt: occurredAt,
            note: note,
            accountID: accountID,
            operationID: operationID,
            effectID: effectID,
            now: occurredAt
        )
        context.insert(paymentHistory)

        try AuditLogServiceV2(context: context).append(
            eventIdentity: "payment::\(effectID)",
            date: occurredAt,
            action: isIncome ? "incomeReceived" : "expensePaid",
            title: isIncome ? "Income received" : "Expense paid",
            amountMinorUnits: amountMinorUnits,
            balanceAfterMinorUnits: account.currentBalanceMinorUnits,
            accountID: accountID,
            transactionID: transactionID,
            paymentHistoryID: paymentHistory.id,
            operationID: operationID
        )

        let movement = AccountMovementV2(
            effectID: effectID,
            operationID: operationID,
            effectRole: isIncome ? "income" : "expense",
            accountID: accountID,
            transactionID: transactionID,
            amountMinorUnits: signedAmount,
            currencyCode: account.currencyCode,
            occurredAt: occurredAt,
            kind: isIncome ? "incomeReceived" : "expensePaid"
            , note: note
        )
        context.insert(movement)
        try updateCashFlow(signedAmount, occurredAt)
        if !isIncome {
            let assets = AssetMovementServiceV2(context: context)
            let linkedID = "linked::" + effectID
            if let creditID = transaction.linkedCreditID {
                try assets.recordCreditMovement(accountID: creditID, amountMinorUnits: -amountMinorUnits,
                    kind: "payment", operationID: operationID, effectID: linkedID, note: note, occurredAt: occurredAt, persist: false)
            }
            if let savingID = transaction.linkedSavingID {
                try assets.recordSavingMovement(accountID: savingID, amountMinorUnits: amountMinorUnits,
                    kind: "deposit", operationID: operationID, effectID: linkedID, note: note, occurredAt: occurredAt, persist: false)
            }
        }

        if closeBudget && transaction.paidOrReceivedAmountMinorUnits < transaction.scheduledAmountMinorUnits {
            try MonthlyTransactionServiceV2(context: context).applyBudgetClosure(transaction,
                consumedAmountMinorUnits: transaction.paidOrReceivedAmountMinorUnits, operationID: operationID, date: occurredAt)
        }
        guard persist else { return }
        let summaryService = MonthlySummaryServiceV2(context: context)
        try summaryService.rebuildSummary(
            periodKey: transaction.periodKey,
            updatedAt: occurredAt,
            persist: false
        )

        try saveChanges()
    }

    private func monthlyTransaction(id: UUID) throws -> MonthlyTransactionV2? {
        var descriptor = FetchDescriptor<MonthlyTransactionV2>(
            predicate: #Predicate { $0.id == id }
        )
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    private func spendAccount(id: UUID) throws -> SpendAccountV2? {
        var descriptor = FetchDescriptor<SpendAccountV2>(
            predicate: #Predicate { $0.id == id }
        )
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    private func accountMovement(effectID: String) throws -> AccountMovementV2? {
        var descriptor = FetchDescriptor<AccountMovementV2>(
            predicate: #Predicate { $0.effectID == effectID }
        )
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }
}

enum PaymentServiceV2Error: Error, Equatable {
    case invalidAmount
    case amountExceedsRemaining
    case transactionNotFound(UUID)
    case accountNotFound(UUID)
    case currencyMismatch(String, String)
}
