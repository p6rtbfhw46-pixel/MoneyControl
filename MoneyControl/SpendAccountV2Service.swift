import Foundation
import SwiftData

struct AccountBrand: Equatable, Sendable {
    var name: String?
    var domain: String?
    var url: String?
}

extension SpendAccountV2 {
    var brand: AccountBrand {
        AccountBrand(name: customIconBrandName, domain: customIconBrandDomain, url: customIconURL)
    }

    fileprivate func setBrand(_ brand: AccountBrand?) {
        guard let brand else { return }
        customIconBrandName = brand.name
        customIconBrandDomain = brand.domain
        customIconURL = brand.url
    }
}

@MainActor
final class SpendAccountV2Service {
    private let repository: SpendAccountV2Repository
    private let context: ModelContext

    init(context: ModelContext) {
        self.context = context
        self.repository = SpendAccountV2Repository(context: context)
    }

    /// Creates the account requested by the original onboarding exactly once.
    /// Repeated calls are idempotent and never overwrite an existing balance.
    func createInitialPrimaryAccountIfNeeded(
        name: String,
        currencyCode: String,
        minorUnitScale: Int,
        initialBalance: MoneyV2Value,
        now: Date = .now
    ) throws -> SpendAccountV2 {
        if let primary = try repository.primaryAccount() {
            return primary
        }

        if let existing = try repository.accounts(limit: 1).first {
            existing.isPrimary = true
            existing.balanceUpdatedAt = now
            try context.save()
            return existing
        }

        let account = SpendAccountV2(
            name: name,
            currencyCode: currencyCode,
            minorUnitScale: minorUnitScale,
            initialBalanceMinorUnits: initialBalance.minorUnits,
            currentBalanceMinorUnits: initialBalance.minorUnits,
            isPrimary: true,
            now: now
        )
        context.insert(account)
        try MonthlyCashFlowServiceV2(context: context).refresh()
        try context.save()
        return account
    }

    func createAccount(
        name: String,
        currencyCode: String,
        minorUnitScale: Int,
        iconName: String,
        colorName: String,
        initialBalance: MoneyV2Value,
        isPrimary: Bool,
        brand: AccountBrand? = nil,
        now: Date = .now
    ) throws -> SpendAccountV2 {
        do {
            let makePrimary = try isPrimary || repository.primaryAccount() == nil
            if makePrimary {
                for account in try repository.allAccounts() {
                    account.isPrimary = false
                }
            }
            let account = SpendAccountV2(
                name: name,
                currencyCode: currencyCode,
                minorUnitScale: minorUnitScale,
                iconName: iconName,
                colorName: colorName,
                initialBalanceMinorUnits: initialBalance.minorUnits,
                currentBalanceMinorUnits: initialBalance.minorUnits,
                isPrimary: makePrimary,
                now: now
            )
            account.setBrand(brand)
            context.insert(account)
            let operation = "account-create::\(account.id.uuidString)"
            try AuditLogServiceV2(context: context).append(eventIdentity: operation, date: now,
                action: "accountCreated", title: name, amountMinorUnits: initialBalance.minorUnits,
                balanceAfterMinorUnits: account.currentBalanceMinorUnits, accountID: account.id, operationID: operation)
            try MonthlyCashFlowServiceV2(context: context).refresh()
            try context.save()
            return account
        } catch {
            context.rollback()
            throw error
        }
    }

    func updateAccount(
        id: UUID,
        name: String,
        iconName: String,
        colorName: String,
        isPrimary: Bool,
        operationID: String,
        brand: AccountBrand? = nil,
        now: Date = .now
    ) throws {
        do {
            guard let account = try repository.account(id: id) else { return }
            if isPrimary {
                for other in try repository.allAccounts() where other.id != id {
                    other.isPrimary = false
                }
            }
            account.name = name
            account.iconName = iconName
            account.colorName = colorName
            account.setBrand(brand)
            account.isPrimary = isPrimary || account.isPrimary
            account.balanceVersion += 1
            account.balanceUpdatedAt = now
            try AuditLogServiceV2(context: context).append(
                eventIdentity: "account-update::\(operationID)",
                date: now,
                action: "accountUpdated",
                title: name,
                balanceAfterMinorUnits: account.currentBalanceMinorUnits,
                accountID: id,
                operationID: operationID
            )
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }

    func adjustBalance(
        accountID: UUID,
        differenceMinorUnits: Int64,
        operationID: String,
        note: String? = nil,
        occurredAt: Date = .now
    ) throws {
        guard differenceMinorUnits != 0 else { return }
        let effectID = "account-adjustment::\(operationID)"
        if try context.fetch(FetchDescriptor<AccountMovementV2>(predicate: #Predicate { $0.effectID == effectID })).first != nil {
            return
        }
        guard let account = try repository.account(id: accountID) else { return }
        account.currentBalanceMinorUnits += differenceMinorUnits
        account.balanceVersion += 1
        account.balanceUpdatedAt = occurredAt
        context.insert(AccountMovementV2(
            effectID: effectID,
            operationID: operationID,
            effectRole: "balanceAdjustment",
            accountID: accountID,
            amountMinorUnits: differenceMinorUnits,
            currencyCode: account.currencyCode,
            occurredAt: occurredAt,
            kind: "adjustment",
            note: note
        ))
        try AuditLogServiceV2(context: context).append(
            eventIdentity: "account-adjustment-audit::\(operationID)",
            date: occurredAt,
            action: "accountBalanceAdjusted",
            title: account.name,
            note: note,
            amountMinorUnits: differenceMinorUnits,
            balanceAfterMinorUnits: account.currentBalanceMinorUnits,
            accountID: accountID,
            operationID: operationID
        )
        try MonthlyCashFlowServiceV2(context: context).apply(differenceMinorUnits, on: occurredAt)
        try context.save()
    }

    func deleteAccount(id: UUID, operationID: String, occurredAt: Date = .now) throws {
        guard let account = try repository.account(id: id) else { return }
        guard !account.isPrimary else { throw SpendAccountV2ServiceError.primaryAccountCannotBeDeleted }
        var income = FetchDescriptor<RecurringTransactionV2>(predicate: #Predicate { $0.accountID == id && $0.kind == "income" })
        income.fetchLimit = 1
        if try !context.fetch(income).isEmpty { throw SpendAccountV2ServiceError.recurringIncome }
        guard account.currentBalanceMinorUnits == 0 else {
            throw SpendAccountV2ServiceError.accountHasBalance
        }

        var incoming = FetchDescriptor<AccountMovementV2>(predicate: #Predicate { $0.relatedAccountID == id && $0.accountID != id })
        incoming.fetchLimit = 1
        if try !context.fetch(incoming).isEmpty {
            throw SpendAccountV2ServiceError.accountHasRelatedTransfers
        }

        let remaining = try repository.allAccounts().filter { $0.id != id && $0.currencyCode == account.currencyCode }
        let fallback = (remaining.first(where: \.isPrimary) ?? remaining.first)?.id
        do {
            for row in try context.fetch(FetchDescriptor<MonthlyTransactionV2>(predicate: #Predicate { $0.accountID == id })) {
                row.accountID = fallback
            }
            for row in try context.fetch(FetchDescriptor<RecurringTransactionV2>(predicate: #Predicate { $0.accountID == id })) {
                row.accountID = fallback
            }
            for entry in try context.fetch(FetchDescriptor<PaymentHistoryEntryV2>(predicate: #Predicate { $0.accountID == id })) {
                entry.accountID = fallback
                entry.postingRetired = true
            }
            for row in try context.fetch(FetchDescriptor<PlanningMovementV2>(predicate: #Predicate { $0.accountID == id })) {
                row.accountID = nil
                row.accountEffectID = nil
                if row.savingEffectID == nil { row.kind = PlanningMovementAffectMode.planningOnly.rawValue }
            }
            try AuditLogServiceV2(context: context).append(
                eventIdentity: "account-delete::\(operationID)",
                date: occurredAt,
                action: "accountDeleted",
                title: account.name,
                balanceAfterMinorUnits: account.currentBalanceMinorUnits,
                accountID: id,
                operationID: operationID
            )
            let descriptor = FetchDescriptor<AccountMovementV2>(predicate: #Predicate { $0.accountID == id })
            for movement in try context.fetch(descriptor) {
                context.delete(movement)
            }
            context.delete(account)
            try MonthlyCashFlowServiceV2(context: context).refresh(rebuild: true)
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }
}

enum SpendAccountV2ServiceError: Error, Equatable {
    case primaryAccountCannotBeDeleted
    case accountHasBalance
    case recurringIncome
    case accountHasRelatedTransfers
}
