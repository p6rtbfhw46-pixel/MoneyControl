import Foundation
import SwiftData

@MainActor
final class AssetMovementServiceV2 {
    private let context: ModelContext

    init(context: ModelContext) {
        self.context = context
    }

    func createCreditEntry(creditID: UUID, amount: Int64, kind: CreditMovementKind, date: Date,
                           note: String, category: String, expenseName: String, accountID: UUID?,
                           paid: Bool, operationID: String) throws {
        guard amount > 0, let credit = try creditAccount(id: creditID), credit.status == "active" else {
            throw AssetMovementServiceV2Error.invalidAmount
        }
        let identity = "credit-entry::" + operationID
        do {
            let destination = try accountID.flatMap { try SpendAccountV2Repository(context: context).account(id: $0) }
            guard accountID == nil || destination?.currencyCode == credit.currencyCode else {
                throw AssetMovementServiceV2Error.invalidAmount
            }
            switch kind {
            case .payment:
                guard let destination else { throw AssetMovementServiceV2Error.invalidAmount }
                let key = V2PeriodKey(date: date, calendar: .current)
                let period = try MonthlyPeriodV2Repository(context: context).periodOrCreate(
                    periodKey: key.rawValue, year: key.year, month: key.month)
                _ = try MonthlyTransactionServiceV2(context: context).create(occurrenceIdentity: identity,
                    periodKey: key.rawValue, periodID: period.id, occurrenceKey: identity, scheduledDate: date,
                    description: note, amountMinorUnits: amount, currencyCode: credit.currencyCode,
                    kind: "expense", category: category, expenseName: expenseName, linkedCreditID: creditID,
                    accountID: destination.id, markAsPaid: paid, paymentNote: note,
                    paymentOperationID: operationID, persist: false)
            case .debtIncrease:
                if try creditMovement(effectID: identity) != nil { return }
                try recordCreditMovement(accountID: creditID, amountMinorUnits: amount, kind: kind.rawValue,
                    operationID: operationID, effectID: identity, note: note, occurredAt: date, persist: false)
                guard let movement = try creditMovement(effectID: identity) else {
                    throw AssetMovementServiceV2Error.creditMovementNotFound(identity)
                }
                movement.expenseCategory = category
                movement.expenseName = expenseName
                if let destination {
                    let effect = "cash-advance::" + identity
                    destination.currentBalanceMinorUnits += amount
                    destination.balanceVersion += 1
                    destination.balanceUpdatedAt = date
                    context.insert(AccountMovementV2(effectID: effect, operationID: operationID, effectRole: "creditAdvance",
                        accountID: destination.id, amountMinorUnits: amount, currencyCode: credit.currencyCode,
                        occurredAt: date, kind: "transferIn", note: note))
                    try MonthlyCashFlowServiceV2(context: context).apply(amount, on: date)
                    try AuditLogServiceV2(context: context).append(eventIdentity: effect, date: date,
                        action: "accountTransfer", title: expenseName, amountMinorUnits: amount,
                        balanceAfterMinorUnits: destination.currentBalanceMinorUnits,
                        accountID: destination.id, creditID: creditID, operationID: operationID)
                }
            default:
                throw AssetMovementServiceV2Error.invalidAmount
            }
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }

    private func reconcileAdvance(effectID: String, amount: Int64, note: String?, date: Date) throws {
        guard effectID.hasPrefix("credit-entry::") else { return }
        let identity = "cash-advance::" + effectID
        var query = FetchDescriptor<AccountMovementV2>(predicate: #Predicate { $0.effectID == identity })
        query.fetchLimit = 1
        guard let posting = try context.fetch(query).first else { return }
        guard amount >= 0, posting.effectRole == "creditAdvance",
              let account = try SpendAccountV2Repository(context: context).account(id: posting.accountID) else {
            throw AssetMovementServiceV2Error.invalidAmount
        }
        var changes: [Int: Int64] = [:]
        changes[V2PeriodKey(date: posting.occurredAt, calendar: .current).rawValue, default: 0] -= posting.amountMinorUnits
        if amount != 0 { changes[V2PeriodKey(date: date, calendar: .current).rawValue, default: 0] += amount }
        account.currentBalanceMinorUnits += amount - posting.amountMinorUnits
        account.balanceVersion += 1
        account.balanceUpdatedAt = date
        if amount == 0 {
            context.delete(posting)
        } else {
            posting.amountMinorUnits = amount
            posting.occurredAt = date
            posting.note = note
        }
        try MonthlyCashFlowServiceV2(context: context).refresh(changes: changes)
    }

    func recordCreditMovement(
        accountID: UUID,
        amountMinorUnits: Int64,
        kind: String,
        operationID: String,
        effectID: String,
        note: String? = nil,
        occurredAt: Date = .now, persist: Bool = true
    ) throws {
        guard amountMinorUnits != 0 else {
            throw AssetMovementServiceV2Error.invalidAmount
        }
        if try creditMovement(effectID: effectID) != nil {
            return
        }
        guard let account = try creditAccount(id: accountID) else {
            throw AssetMovementServiceV2Error.creditAccountNotFound(accountID)
        }

        account.currentBalanceMinorUnits += amountMinorUnits
        account.balanceVersion += 1
        account.balanceUpdatedAt = occurredAt
        context.insert(CreditMovementV2(
            effectID: effectID,
            operationID: operationID,
            creditAccountID: accountID,
            amountMinorUnits: amountMinorUnits,
            currencyCode: account.currencyCode,
            kind: kind,
            note: note,
            occurredAt: occurredAt
        ))
        try AuditLogServiceV2(context: context).append(
            eventIdentity: "credit::\(effectID)",
            date: occurredAt,
            action: kind,
            title: "Credit movement",
            amountMinorUnits: amountMinorUnits,
            balanceAfterMinorUnits: account.currentBalanceMinorUnits,
            creditID: accountID,
            operationID: operationID
        )
        if persist { try saveOrRollback() }
    }

    func recordSavingMovement(
        accountID: UUID,
        amountMinorUnits: Int64,
        kind: String,
        operationID: String,
        effectID: String,
        note: String? = nil,
        occurredAt: Date = .now, persist: Bool = true
    ) throws {
        guard amountMinorUnits != 0 else {
            throw AssetMovementServiceV2Error.invalidAmount
        }
        if try savingMovement(effectID: effectID) != nil {
            return
        }
        guard let account = try savingAccount(id: accountID) else {
            throw AssetMovementServiceV2Error.savingAccountNotFound(accountID)
        }

        account.currentBalanceMinorUnits += amountMinorUnits
        account.balanceVersion += 1
        account.balanceUpdatedAt = occurredAt
        context.insert(SavingMovementV2(
            effectID: effectID,
            operationID: operationID,
            savingAccountID: accountID,
            amountMinorUnits: amountMinorUnits,
            currencyCode: account.currencyCode,
            kind: kind,
            note: note,
            occurredAt: occurredAt
        ))
        try AuditLogServiceV2(context: context).append(
            eventIdentity: "saving::\(effectID)",
            date: occurredAt,
            action: kind,
            title: "Saving movement",
            amountMinorUnits: amountMinorUnits,
            balanceAfterMinorUnits: account.currentBalanceMinorUnits,
            savingID: accountID,
            operationID: operationID
        )
        if persist { try saveOrRollback() }
    }

    func updateCreditMovement(
        effectID: String,
        amountMinorUnits: Int64,
        kind: String,
        operationID: String,
        note: String? = nil,
        occurredAt: Date = .now,
        expenseCategory: String? = nil, expenseName: String? = nil
    ) throws {
        guard amountMinorUnits != 0 else { throw AssetMovementServiceV2Error.invalidAmount }
        guard let movement = try creditMovement(effectID: effectID),
              let account = try creditAccount(id: movement.creditAccountID) else {
            throw AssetMovementServiceV2Error.creditMovementNotFound(effectID)
        }
        if movement.operationID == operationID { return }
        try reconcileAdvance(effectID: effectID, amount: amountMinorUnits, note: note, date: occurredAt)

        account.currentBalanceMinorUnits += amountMinorUnits - movement.amountMinorUnits
        account.balanceVersion += 1
        account.balanceUpdatedAt = occurredAt
        movement.amountMinorUnits = amountMinorUnits
        movement.kind = kind
        if kind != "debtIncrease" || expenseName != nil {
            movement.expenseCategory = kind == "debtIncrease" ? expenseCategory : nil
            movement.expenseName = kind == "debtIncrease" ? expenseName : nil
        }
        movement.note = note
        movement.operationID = operationID
        movement.occurredAt = occurredAt
        try AuditLogServiceV2(context: context).append(
            eventIdentity: "credit-update::\(operationID)",
            date: occurredAt,
            action: "creditMovementUpdated",
            title: "Credit movement updated",
            amountMinorUnits: amountMinorUnits,
            balanceAfterMinorUnits: account.currentBalanceMinorUnits,
            creditID: account.id,
            operationID: operationID
        )
        try saveOrRollback()
    }

    func deleteCreditMovement(effectID: String, operationID: String, occurredAt: Date = .now, persist: Bool = true) throws {
        guard let movement = try creditMovement(effectID: effectID),
              let account = try creditAccount(id: movement.creditAccountID) else {
            throw AssetMovementServiceV2Error.creditMovementNotFound(effectID)
        }
        try reconcileAdvance(effectID: effectID, amount: 0, note: nil, date: occurredAt)
        account.currentBalanceMinorUnits -= movement.amountMinorUnits
        account.balanceVersion += 1
        account.balanceUpdatedAt = occurredAt
        context.delete(movement)
        try AuditLogServiceV2(context: context).append(
            eventIdentity: "credit-delete::\(operationID)",
            date: occurredAt,
            action: "creditMovementDeleted",
            title: "Credit movement deleted",
            amountMinorUnits: -movement.amountMinorUnits,
            balanceAfterMinorUnits: account.currentBalanceMinorUnits,
            creditID: account.id,
            operationID: operationID
        )
        if persist { try saveOrRollback() }
    }

    func linkedWithdrawal(for income: MonthlyTransactionV2) throws -> SavingMovementV2? {
        let prefix = "saving-income::"
        guard income.kind == "income", let savingID = income.linkedSavingID,
              income.occurrenceIdentity.hasPrefix(prefix) else { return nil }
        let effectID = String(income.occurrenceIdentity.dropFirst(prefix.count))
        guard let movement = try savingMovement(effectID: effectID),
              movement.savingAccountID == savingID, movement.kind == SavingMovementKind.withdrawal.rawValue,
              movement.amountMinorUnits == -income.scheduledAmountMinorUnits else {
            throw AssetMovementServiceV2Error.savingMovementNotFound(effectID)
        }
        return movement
    }

    func withdrawalIncome(effectID: String) throws -> MonthlyTransactionV2? {
        let identity = "saving-income::" + effectID
        var descriptor = FetchDescriptor<MonthlyTransactionV2>(
            predicate: #Predicate { $0.occurrenceIdentity == identity })
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    func saveSavingEntry(savingID: UUID, effectID: String, operationID: String, amountMinorUnits: Int64,
                         kind: SavingMovementKind, note: String?, date: Date, incomeAccountID: UUID?,
                         editing: Bool) throws {
        guard amountMinorUnits > 0, let saving = try savingAccount(id: savingID),
              incomeAccountID == nil || kind == .withdrawal else { throw AssetMovementServiceV2Error.invalidAmount }
        let existing = try savingMovement(effectID: effectID)
        if existing?.operationID == operationID { return }
        guard editing == (existing != nil), existing == nil || existing?.savingAccountID == savingID else {
            throw AssetMovementServiceV2Error.savingMovementNotFound(effectID)
        }
        let signed = kind == .withdrawal ? -amountMinorUnits : amountMinorUnits
        if kind == .withdrawal && saving.currentBalanceMinorUnits - (existing?.amountMinorUnits ?? 0) < amountMinorUnits {
            throw AssetMovementServiceV2Error.invalidAmount
        }
        if let incomeAccountID {
            guard try SpendAccountV2Repository(context: context).account(id: incomeAccountID)?.currencyCode == saving.currencyCode
            else { throw AssetMovementServiceV2Error.invalidAmount }
        }
        do {
            if editing {
                try updateSavingMovement(effectID: effectID, amountMinorUnits: signed, kind: kind.rawValue,
                    operationID: operationID, note: note, occurredAt: date, persist: false)
            } else {
                try recordSavingMovement(accountID: savingID, amountMinorUnits: signed, kind: kind.rawValue,
                    operationID: operationID, effectID: effectID, note: note, occurredAt: date, persist: false)
            }
            let transactions = MonthlyTransactionServiceV2(context: context)
            let income = try withdrawalIncome(effectID: effectID)
            if let incomeAccountID {
                let title = note ?? saving.name
                if let income {
                    try transactions.update(transactionID: income.id, description: title, amountMinorUnits: amountMinorUnits,
                        kind: "income", category: nil, linkedSavingID: savingID, scheduledDate: date,
                        accountID: incomeAccountID, fromSaving: true, persist: false)
                } else {
                    let month = V2PeriodKey(date: date, calendar: .current)
                    let period = try MonthlyPeriodV2Repository(context: context).periodOrCreate(
                        periodKey: month.rawValue, year: month.year, month: month.month)
                    let identity = "saving-income::" + effectID
                    _ = try transactions.create(occurrenceIdentity: identity, periodKey: month.rawValue,
                        periodID: period.id, occurrenceKey: identity, scheduledDate: date, description: title,
                        amountMinorUnits: amountMinorUnits, currencyCode: saving.currencyCode, kind: "income",
                        linkedSavingID: savingID, accountID: incomeAccountID, persist: false)
                }
            } else if let income {
                try transactions.delete(transactionID: income.id, persist: false, fromSaving: true)
            }
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }

    func updateSavingMovement(
        effectID: String,
        amountMinorUnits: Int64,
        kind: String,
        operationID: String,
        note: String? = nil,
        occurredAt: Date = .now, persist: Bool = true
    ) throws {
        guard amountMinorUnits != 0 else { throw AssetMovementServiceV2Error.invalidAmount }
        guard let movement = try savingMovement(effectID: effectID),
              let account = try savingAccount(id: movement.savingAccountID) else {
            throw AssetMovementServiceV2Error.savingMovementNotFound(effectID)
        }
        guard movement.kind != "transferIn", movement.kind != "transferOut" else {
            throw AssetMovementServiceV2Error.invalidAmount
        }
        if movement.operationID == operationID { return }

        if amountMinorUnits < movement.amountMinorUnits && amountMinorUnits < 0 &&
            account.currentBalanceMinorUnits < movement.amountMinorUnits - amountMinorUnits {
            throw AssetMovementServiceV2Error.invalidAmount
        }
        account.currentBalanceMinorUnits += amountMinorUnits - movement.amountMinorUnits
        account.balanceVersion += 1
        account.balanceUpdatedAt = occurredAt
        movement.amountMinorUnits = amountMinorUnits
        movement.kind = kind
        movement.note = note
        movement.operationID = operationID
        movement.occurredAt = occurredAt
        try AuditLogServiceV2(context: context).append(
            eventIdentity: "saving-update::\(operationID)",
            date: occurredAt,
            action: "savingMovementUpdated",
            title: "Saving movement updated",
            amountMinorUnits: amountMinorUnits,
            balanceAfterMinorUnits: account.currentBalanceMinorUnits,
            savingID: account.id,
            operationID: operationID
        )
        if persist { try saveOrRollback() }
    }

    func deleteSavingMovement(effectID: String, operationID: String, occurredAt: Date = .now, persist: Bool = true,
                              fromPlanning: Bool = false, fromIncome: Bool = false) throws {
        guard let movement = try savingMovement(effectID: effectID),
              let account = try savingAccount(id: movement.savingAccountID) else {
            throw AssetMovementServiceV2Error.savingMovementNotFound(effectID)
        }
        guard movement.kind != "transferIn", movement.kind != "transferOut" else {
            throw AssetMovementServiceV2Error.invalidAmount
        }
        do {
            if !fromPlanning && movement.amountMinorUnits < 0 {
                if !fromIncome, let income = try withdrawalIncome(effectID: effectID) {
                    _ = try linkedWithdrawal(for: income)
                    try MonthlyTransactionServiceV2(context: context).delete(transactionID: income.id, persist: false, fromSaving: true)
                }
                try PlanningServiceV2(context: context).detachPosting(effectID: effectID, saving: true)
            }
            account.currentBalanceMinorUnits -= movement.amountMinorUnits
            account.balanceVersion += 1
            account.balanceUpdatedAt = occurredAt
            context.delete(movement)
            try AuditLogServiceV2(context: context).append(
                eventIdentity: "saving-delete::\(operationID)",
                date: occurredAt,
                action: "savingMovementDeleted",
                title: "Saving movement deleted",
                amountMinorUnits: -movement.amountMinorUnits,
                balanceAfterMinorUnits: account.currentBalanceMinorUnits,
                savingID: account.id,
                operationID: operationID
            )
            if persist { try saveOrRollback() }
        } catch {
            context.rollback()
            throw error
        }
    }

    private func creditAccount(id: UUID) throws -> CreditAccountV2? {
        var descriptor = FetchDescriptor<CreditAccountV2>(
            predicate: #Predicate { $0.id == id }
        )
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    private func savingAccount(id: UUID) throws -> SavingAccountV2? {
        var descriptor = FetchDescriptor<SavingAccountV2>(
            predicate: #Predicate { $0.id == id }
        )
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    func reverseLinkedEffects(paymentEffectID: String) throws {
        let linkedID = "linked::" + paymentEffectID
        let operation = "reverse::" + paymentEffectID
        if try creditMovement(effectID: linkedID) != nil {
            try deleteCreditMovement(effectID: linkedID, operationID: operation, persist: false)
        }
        if try savingMovement(effectID: linkedID) != nil {
            try deleteSavingMovement(effectID: linkedID, operationID: operation, persist: false)
        }
    }

    private func creditMovement(effectID: String) throws -> CreditMovementV2? {
        var descriptor = FetchDescriptor<CreditMovementV2>(
            predicate: #Predicate { $0.effectID == effectID }
        )
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    private func savingMovement(effectID: String) throws -> SavingMovementV2? {
        var descriptor = FetchDescriptor<SavingMovementV2>(
            predicate: #Predicate { $0.effectID == effectID }
        )
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    private func saveOrRollback() throws {
        do {
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }
}

enum AssetMovementServiceV2Error: Error, Equatable {
    case invalidAmount
    case creditAccountNotFound(UUID)
    case savingAccountNotFound(UUID)
    case creditMovementNotFound(String)
    case savingMovementNotFound(String)
}
