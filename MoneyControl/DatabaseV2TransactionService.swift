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
        budgetPeriodKey: Int? = nil,
        wholeMonthExpense: Bool? = nil,
        markAsPaid: Bool = false,
        paymentNote: String? = nil,
        paymentOperationID: String? = nil,
        persist: Bool = true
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
            budgetPeriodKey: budgetPeriodKey,
            isAutomatic: autoMarkPaidOnDay
        )
        transaction.wholeMonthExpense = wholeMonthExpense
        context.insert(transaction)
        do {
            if markAsPaid && kind == "expense", let accountID {
                let effect = "expense-ui::\(transaction.id.uuidString)"
                try PaymentServiceV2(context: context).recordPayment(transactionID: transaction.id, accountID: accountID,
                    amountMinorUnits: amountMinorUnits, operationID: paymentOperationID ?? effect, effectID: effect, note: paymentNote,
                    occurredAt: scheduledDate, persist: false)
            } else {
                try AutomaticPaymentServiceV2(context: context).settle(transaction)
            }
            try rebuildBudgetPeriod(transaction.budgetPeriodKey, excluding: periodKey)
            try rebuildAndSave(periodKey: periodKey, persist: persist)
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
        accountID: UUID?,
        budgetPeriodKey: Int? = nil,
        wholeMonthExpense: Bool? = nil,
        fromSaving: Bool = false,
        persist: Bool = true
    ) throws {
        guard amountMinorUnits > 0 else { throw MonthlyTransactionServiceV2Error.invalidAmount }
        guard let transaction = try transaction(id: transactionID) else {
            throw MonthlyTransactionServiceV2Error.transactionNotFound(transactionID)
        }
        guard transaction.kind == "income" || transaction.paidOrReceivedAmountMinorUnits <= amountMinorUnits else {
            throw MonthlyTransactionServiceV2Error.amountBelowPaidAmount
        }

        do {
            let oldBudgetPeriod = transaction.budgetPeriodKey
            let oldPeriod = transaction.periodKey
            let assets = AssetMovementServiceV2(context: context)
            var resolvedSavingID = linkedSavingID
            if !fromSaving, let movement = try assets.linkedWithdrawal(for: transaction) {
                guard kind == "income", let accountID,
                      try SpendAccountV2Repository(context: context).account(id: accountID)?.currencyCode == transaction.currencyCode
                else { throw MonthlyTransactionServiceV2Error.invalidAmount }
                resolvedSavingID = movement.savingAccountID
                try assets.updateSavingMovement(effectID: movement.effectID, amountMinorUnits: -amountMinorUnits,
                    kind: movement.kind, operationID: UUID().uuidString, note: description,
                    occurredAt: scheduledDate, persist: false)
            }
            if transaction.kind == "income", transaction.paidOrReceivedAmountMinorUnits > 0,
               transaction.scheduledAmountMinorUnits != amountMinorUnits || transaction.accountID != accountID
                || !Calendar.current.isDate(transaction.scheduledDate, inSameDayAs: scheduledDate) || kind != transaction.kind {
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
            transaction.linkedSavingID = resolvedSavingID
            transaction.autoMarkPaidOnDay = autoMarkPaidOnDay
            transaction.isAutomatic = autoMarkPaidOnDay
            transaction.customIconBrandName = customIconBrandName
            transaction.customIconBrandDomain = customIconBrandDomain
            transaction.customIconURL = customIconURL
            if let wholeMonthExpense { transaction.wholeMonthExpense = wholeMonthExpense }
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
            if let budgetPeriodKey { transaction.budgetPeriodKey = budgetPeriodKey }
            try AutomaticPaymentServiceV2(context: context).settle(transaction)
            try rebuildBudgetPeriod(oldBudgetPeriod, excluding: transaction.periodKey)
            try rebuildBudgetPeriod(transaction.budgetPeriodKey, excluding: transaction.periodKey)
            try rebuildAndSave(periodKey: transaction.periodKey, persist: persist)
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
        do {
            try applyBudgetClosure(transaction, consumedAmountMinorUnits: consumedAmountMinorUnits,
                                   operationID: operationID, date: .now)
            try rebuildAndSave(periodKey: transaction.periodKey)
        } catch {
            context.rollback()
            throw error
        }
    }

    // The caller rebuilds the summary and commits the entire operation.
    func applyBudgetClosure(_ transaction: MonthlyTransactionV2, consumedAmountMinorUnits: Int64,
                            operationID: String, date: Date) throws {
        guard transaction.kind == "expense", consumedAmountMinorUnits > 0,
              consumedAmountMinorUnits < transaction.scheduledAmountMinorUnits,
              transaction.paidOrReceivedAmountMinorUnits == consumedAmountMinorUnits else {
            throw MonthlyTransactionServiceV2Error.amountBelowPaidAmount
        }
        transaction.scheduledAmountMinorUnits = consumedAmountMinorUnits
        transaction.status = "paid"
        transaction.isIndividuallyModified = true
        transaction.updatedAt = date
        try AuditLogServiceV2(context: context).append(
            eventIdentity: "close-budget::\(operationID)",
            date: date,
            action: "budgetClosedWithConsumedValue",
            title: transaction.descriptionText,
            amountMinorUnits: consumedAmountMinorUnits,
            transactionID: transaction.id,
            operationID: operationID
        )
    }

    func delete(transactionID: UUID, persist: Bool = true, fromPlanning: Bool = false, fromSaving: Bool = false) throws {
        guard let transaction = try transaction(id: transactionID) else {
            throw MonthlyTransactionServiceV2Error.transactionNotFound(transactionID)
        }

        let periodKey = transaction.periodKey
        let budget = transaction.budgetPeriodKey
        do {
            let assets = AssetMovementServiceV2(context: context)
            if !fromSaving, let movement = try assets.linkedWithdrawal(for: transaction) {
                try assets.deleteSavingMovement(effectID: movement.effectID, operationID: UUID().uuidString,
                    persist: false, fromIncome: true)
            }
            try removePostings(for: transactionID, fromPlanning: fromPlanning)
            if transaction.recurringTransactionID != nil {
                transaction.paidOrReceivedAmountMinorUnits = 0
                transaction.isExcluded = true
                transaction.isCancelled = true
                transaction.status = "cancelled"
                transaction.updatedAt = .now
            } else {
                context.delete(transaction)
            }
            try rebuildBudgetPeriod(budget, excluding: periodKey)
            try MonthlySummaryServiceV2(context: context).rebuildSummary(periodKey: periodKey, persist: false)
            if persist { try context.save() }
        } catch {
            context.rollback()
            throw error
        }
    }

    private func removePostings(for transactionID: UUID, fromPlanning: Bool = false) throws {
        var changes: [Int: Int64] = [:]
        for movement in try context.fetch(FetchDescriptor<AccountMovementV2>(
            predicate: #Predicate { $0.transactionID == transactionID }
        )) {
            if let account = try account(id: movement.accountID) {
                account.currentBalanceMinorUnits -= movement.amountMinorUnits
                account.balanceVersion += 1
                account.balanceUpdatedAt = .now
            }
            if !fromPlanning && movement.amountMinorUnits < 0 {
                try PlanningServiceV2(context: context).detachPosting(effectID: movement.effectID, saving: false)
            }
            try AssetMovementServiceV2(context: context).reverseLinkedEffects(paymentEffectID: movement.effectID)
            let key = V2PeriodKey(date: movement.occurredAt, calendar: .current).rawValue
            changes[key, default: 0] -= movement.amountMinorUnits
            context.delete(movement)
        }
        if !changes.isEmpty { try MonthlyCashFlowServiceV2(context: context).refresh(changes: changes) }
        for entry in try context.fetch(FetchDescriptor<PaymentHistoryEntryV2>(
            predicate: #Predicate { $0.transactionID == transactionID }
        )) {
            if entry.postingRetired == true {
                try AssetMovementServiceV2(context: context).reverseLinkedEffects(paymentEffectID: entry.effectID)
            }
            context.delete(entry)
        }
        try context.fetch(FetchDescriptor<AuditLogEntryV2>(
            predicate: #Predicate { $0.transactionID == transactionID }
        )).forEach(context.delete)
    }

    func reversePayment(effectID: String) throws {
        do {
            try reversePosting(effectID: effectID)
        } catch {
            context.rollback()
            throw error
        }
    }

    private func reversePosting(effectID: String) throws {
        let history = try context.fetch(FetchDescriptor<PaymentHistoryEntryV2>(
            predicate: #Predicate { $0.effectID == effectID }
        )).first
        let movement = try accountMovement(effectID: effectID)
        guard let transactionID = movement?.transactionID ?? history?.transactionID,
              let transaction = try transaction(id: transactionID) else {
            throw MonthlyTransactionServiceV2Error.paymentNotFound(effectID)
        }

        let amount: Int64
        if let movement, let account = try account(id: movement.accountID) {
            if movement.amountMinorUnits < 0 {
                try PlanningServiceV2(context: context).detachPosting(effectID: effectID, saving: false)
            }
            amount = abs(movement.amountMinorUnits)
            let signed = movement.amountMinorUnits
            let date = movement.occurredAt
            account.currentBalanceMinorUnits -= signed
            account.balanceVersion += 1
            account.balanceUpdatedAt = .now
            context.delete(movement)
            try MonthlyCashFlowServiceV2(context: context).apply(-signed, on: date)
        } else if movement == nil, let history, history.postingRetired == true {
            amount = history.amountMinorUnits
        } else {
            throw MonthlyTransactionServiceV2Error.paymentNotFound(effectID)
        }
        try AssetMovementServiceV2(context: context).reverseLinkedEffects(paymentEffectID: effectID)
        transaction.paidOrReceivedAmountMinorUnits = max(0, transaction.paidOrReceivedAmountMinorUnits - amount)
        transaction.status = transaction.paidOrReceivedAmountMinorUnits == 0
            ? "projected"
            : (transaction.paidOrReceivedAmountMinorUnits >= transaction.scheduledAmountMinorUnits ? "paid" : "partiallyPaid")
        transaction.updatedAt = .now

        if let history { context.delete(history) }
        if let audit = try context.fetch(FetchDescriptor<AuditLogEntryV2>(
            predicate: #Predicate { $0.eventIdentity == "payment::\(effectID)" }
        )).first {
            context.delete(audit)
        }
        try rebuildAndSave(periodKey: transaction.periodKey)
    }

    private func rebuildBudgetPeriod(_ key: Int?, excluding periodKey: Int) throws {
        guard let key, key != periodKey else { return }
        let period = V2PeriodKey(rawValue: key)
        _ = try MonthlyPeriodV2Repository(context: context).periodOrCreate(periodKey: key, year: period.year, month: period.month)
        try MonthlySummaryServiceV2(context: context).rebuildSummary(periodKey: key, persist: false)
    }

    private func rebuildAndSave(periodKey: Int, persist: Bool = true) throws {
        try MonthlySummaryServiceV2(context: context).rebuildSummary(
            periodKey: periodKey,
            persist: false
        )
        guard persist else { return }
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
