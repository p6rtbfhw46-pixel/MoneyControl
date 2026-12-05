import Foundation
import SwiftData

@MainActor
final class PaymentServiceV2 {
    private let context: ModelContext

    init(context: ModelContext) {
        self.context = context
    }

    func recordPayment(
        transactionID: UUID,
        accountID: UUID,
        amountMinorUnits: Int64,
        operationID: String,
        effectID: String,
        occurredAt: Date = .now
    ) throws {
        guard amountMinorUnits > 0 else {
            throw PaymentServiceV2Error.invalidAmount
        }

        if try accountMovement(effectID: effectID) != nil {
            return
        }

        guard let transaction = try monthlyTransaction(id: transactionID) else {
            throw PaymentServiceV2Error.transactionNotFound(transactionID)
        }
        guard let account = try spendAccount(id: accountID) else {
            throw PaymentServiceV2Error.accountNotFound(accountID)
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
        )
        context.insert(movement)

        do {
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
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
}
