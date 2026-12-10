import Foundation
import SwiftData

@MainActor
final class MonthlyTransactionServiceV2 {
    private let context: ModelContext

    init(context: ModelContext) {
        self.context = context
    }

    func create(
        occurrenceIdentity: String,
        periodKey: Int,
        periodID: UUID,
        occurrenceKey: String,
        scheduledDate: Date,
        description: String,
        amountMinorUnits: Int64,
        currencyCode: String,
        kind: String,
        category: String? = nil,
        expenseName: String? = nil,
        incomeDescription: String? = nil,
        linkedCreditID: UUID? = nil,
        linkedSavingID: UUID? = nil,
        autoMarkPaidOnDay: Bool = false,
        customIconBrandName: String? = nil,
        customIconBrandDomain: String? = nil,
        customIconURL: String? = nil,
        accountID: UUID? = nil,
        recurringTransactionID: UUID? = nil,
        revisionID: String? = nil,
        budgetPeriodKey: Int? = nil
    ) throws -> MonthlyTransactionV2 {
        guard amountMinorUnits > 0 else { throw MonthlyTransactionServiceV2Error.invalidAmount }
        guard try period(periodKey: periodKey)?.id == periodID else {
            throw MonthlyTransactionServiceV2Error.periodNotFound(periodKey)
        }

        if let existing = try transaction(occurrenceIdentity: occurrenceIdentity) {
            return existing
        }

        let transaction = MonthlyTransactionV2(
            occurrenceIdentity: occurrenceIdentity,
            periodID: periodID,
            periodKey: periodKey,
            recurringTransactionID: recurringTransactionID,
            occurrenceKey: occurrenceKey,
            revisionID: revisionID,
            scheduledDate: scheduledDate,
            descriptionText: description,
            scheduledAmountMinorUnits: amountMinorUnits,
            currencyCode: currencyCode,
            kind: kind,
            category: category,
            expenseName: expenseName,
            incomeDescription: incomeDescription,
            linkedCreditID: linkedCreditID,
            linkedSavingID: linkedSavingID,
            autoMarkPaidOnDay: autoMarkPaidOnDay,
            customIconBrandName: customIconBrandName,
            customIconBrandDomain: customIconBrandDomain,
            customIconURL: customIconURL,
            accountID: accountID,
            budgetPeriodKey: budgetPeriodKey
        )
        context.insert(transaction)
        do {
            try AutomaticPaymentServiceV2(context: context).settle(transaction)
            try rebuildAndSave(periodKey: periodKey)
        } catch {
            context.rollback()
            throw error
        }
        return transaction
    }

    func update(
        transactionID: UUID,
        description: String,
        amountMinorUnits: Int64,
        kind: String,
        category: String?,
        expenseName: String? = nil,
        incomeDescription: String? = nil,
        linkedCreditID: UUID? = nil,
        linkedSavingID: UUID? = nil,
        autoMarkPaidOnDay: Bool = false,
        customIconBrandName: String? = nil,
        customIconBrandDomain: String? = nil,
        customIconURL: String? = nil,
        scheduledDate: Date,
        accountID: UUID?
    ) throws {
        guard amountMinorUnits > 0 else { throw MonthlyTransactionServiceV2Error.invalidAmount }
        guard let transaction = try transaction(id: transactionID) else {
            throw MonthlyTransactionServiceV2Error.transactionNotFound(transactionID)
        }
        guard transaction.kind == "income" || transaction.paidOrReceivedAmountMinorUnits <= amountMinorUnits else {
            throw MonthlyTransactionServiceV2Error.amountBelowPaidAmount
        }

        do {
            let oldPeriod = transaction.periodKey
            if transaction.kind == "income", transaction.paidOrReceivedAmountMinorUnits > 0,
               transaction.scheduledAmountMinorUnits != amountMinorUnits || transaction.accountID != accountID
                || transaction.scheduledDate != scheduledDate || kind != transaction.kind {
                try removePostings(for: transactionID)
                transaction.paidOrReceivedAmountMinorUnits = 0
            }
            transaction.descriptionText = description
            transaction.scheduledAmountMinorUnits = amountMinorUnits
            transaction.kind = kind
            transaction.category = category
            transaction.expenseName = expenseName
            transaction.incomeDescription = incomeDescription
            transaction.linkedCreditID = linkedCreditID
            transaction.linkedSavingID = linkedSavingID
            transaction.autoMarkPaidOnDay = autoMarkPaidOnDay
            transaction.customIconBrandName = customIconBrandName
            transaction.customIconBrandDomain = customIconBrandDomain
            transaction.customIconURL = customIconURL
            transaction.scheduledDate = scheduledDate
            transaction.accountID = accountID
            transaction.isIndividuallyModified = true
            transaction.status = transaction.paidOrReceivedAmountMinorUnits == 0
                ? "projected"
                : (transaction.paidOrReceivedAmountMinorUnits >= amountMinorUnits ? "paid" : "partiallyPaid")
            transaction.updatedAt = .now

            let period = V2PeriodKey(date: scheduledDate, calendar: .current)
            if oldPeriod != period.rawValue {
                let newPeriod = try MonthlyPeriodV2Repository(context: context).periodOrCreate(
                    periodKey: period.rawValue, year: period.year, month: period.month
                )
                transaction.periodKey = period.rawValue
                transaction.periodID = newPeriod.id
                if transaction.budgetPeriodKey == oldPeriod { transaction.budgetPeriodKey = period.rawValue }
                try MonthlySummaryServiceV2(context: context).rebuildSummary(periodKey: oldPeriod, persist: false)
            }
            try AutomaticPaymentServiceV2(context: context).settle(transaction)
            try rebuildAndSave(periodKey: transaction.periodKey)
        } catch {
            context.rollback()
            throw error
        }
    }

    func closeBudgetWithConsumedValue(
        transactionID: UUID,
        consumedAmountMinorUnits: Int64,
        operationID: String
    ) throws {
        guard consumedAmountMinorUnits > 0 else { throw MonthlyTransactionServiceV2Error.invalidAmount }
        guard let transaction = try transaction(id: transactionID) else {
            throw MonthlyTransactionServiceV2Error.transactionNotFound(transactionID)
        }
        guard consumedAmountMinorUnits < transaction.scheduledAmountMinorUnits,
              transaction.paidOrReceivedAmountMinorUnits >= consumedAmountMinorUnits else {
            throw MonthlyTransactionServiceV2Error.amountBelowPaidAmount
        }

        transaction.scheduledAmountMinorUnits = consumedAmountMinorUnits
        transaction.status = "paid"
        transaction.isIndividuallyModified = true
        transaction.updatedAt = .now
        try AuditLogServiceV2(context: context).append(
            eventIdentity: "close-budget::\(operationID)",
            date: .now,
            action: "budgetClosedWithConsumedValue",
            title: transaction.descriptionText,
            amountMinorUnits: consumedAmountMinorUnits,
            operationID: operationID
        )
        try rebuildAndSave(periodKey: transaction.periodKey)
    }

    func delete(transactionID: UUID) throws {
        guard let transaction = try transaction(id: transactionID) else {
            throw MonthlyTransactionServiceV2Error.transactionNotFound(transactionID)
        }

        let periodKey = transaction.periodKey
        do {
            try removePostings(for: transactionID)
            if transaction.recurringTransactionID != nil {
                transaction.paidOrReceivedAmountMinorUnits = 0
                transaction.isExcluded = true
                transaction.isCancelled = true
                transaction.status = "cancelled"
                transaction.updatedAt = .now
            } else {
                context.delete(transaction)
            }
            try rebuildAndSave(periodKey: periodKey)
        } catch {
            context.rollback()
            throw error
        }
    }

    private func removePostings(for transactionID: UUID) throws {
        for movement in try context.fetch(FetchDescriptor<AccountMovementV2>(
            predicate: #Predicate { $0.transactionID == transactionID }
        )) {
            if let account = try account(id: movement.accountID) {
                account.currentBalanceMinorUnits -= movement.amountMinorUnits
                account.balanceVersion += 1
                account.balanceUpdatedAt = .now
            }
            context.delete(movement)
        }
        try context.fetch(FetchDescriptor<PaymentHistoryEntryV2>(
            predicate: #Predicate { $0.transactionID == transactionID }
        )).forEach(context.delete)
        try context.fetch(FetchDescriptor<AuditLogEntryV2>(
            predicate: #Predicate { $0.transactionID == transactionID }
        )).forEach(context.delete)
    }

    func reversePayment(effectID: String) throws {
        guard let movement = try accountMovement(effectID: effectID),
              let transactionID = movement.transactionID,
              let transaction = try transaction(id: transactionID),
              let account = try account(id: movement.accountID) else {
            throw MonthlyTransactionServiceV2Error.paymentNotFound(effectID)
        }

        let amount = abs(movement.amountMinorUnits)
        account.currentBalanceMinorUnits -= movement.amountMinorUnits
        account.balanceVersion += 1
        account.balanceUpdatedAt = .now
        transaction.paidOrReceivedAmountMinorUnits = max(0, transaction.paidOrReceivedAmountMinorUnits - amount)
        transaction.status = transaction.paidOrReceivedAmountMinorUnits == 0
            ? "projected"
            : (transaction.paidOrReceivedAmountMinorUnits >= transaction.scheduledAmountMinorUnits ? "paid" : "partiallyPaid")
        transaction.updatedAt = .now

        if let history = try context.fetch(FetchDescriptor<PaymentHistoryEntryV2>(
            predicate: #Predicate { $0.effectID == effectID }
        )).first {
            context.delete(history)
        }
        if let audit = try context.fetch(FetchDescriptor<AuditLogEntryV2>(
            predicate: #Predicate { $0.eventIdentity == "payment::\(effectID)" }
        )).first {
            context.delete(audit)
        }
        context.delete(movement)

        try rebuildAndSave(periodKey: transaction.periodKey)
    }

    private func rebuildAndSave(periodKey: Int) throws {
        try MonthlySummaryServiceV2(context: context).rebuildSummary(
            periodKey: periodKey,
            persist: false
        )
        do {
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }

    private func transaction(id: UUID) throws -> MonthlyTransactionV2? {
        var descriptor = FetchDescriptor<MonthlyTransactionV2>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    private func transaction(occurrenceIdentity: String) throws -> MonthlyTransactionV2? {
        var descriptor = FetchDescriptor<MonthlyTransactionV2>(
            predicate: #Predicate { $0.occurrenceIdentity == occurrenceIdentity }
        )
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    private func period(periodKey: Int) throws -> MonthlyPeriodV2? {
        var descriptor = FetchDescriptor<MonthlyPeriodV2>(
            predicate: #Predicate { $0.periodKey == periodKey }
        )
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    private func account(id: UUID) throws -> SpendAccountV2? {
        var descriptor = FetchDescriptor<SpendAccountV2>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    private func accountMovement(effectID: String) throws -> AccountMovementV2? {
        var descriptor = FetchDescriptor<AccountMovementV2>(predicate: #Predicate { $0.effectID == effectID })
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }
}

enum MonthlyTransactionServiceV2Error: Error, Equatable {
    case invalidAmount
    case amountBelowPaidAmount
    case periodNotFound(Int)
    case transactionNotFound(UUID)
    case paymentNotFound(String)
}
