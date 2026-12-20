import Foundation
import SwiftData

enum TransferTargetV2: Hashable {
    case account(UUID)
    case saving(UUID)

    var bankID: UUID? {
        if case .account(let id) = self { return id }
        return nil
    }
    var savingID: UUID? {
        if case .saving(let id) = self { return id }
        return nil
    }
}

@MainActor
final class TransferServiceV2 {
    private let context: ModelContext

    init(context: ModelContext) { self.context = context }

    func transfer(amountMinorUnits: Int64, from source: UUID, to destination: UUID,
                  operationID: String, note: String? = nil, occurredAt: Date = .now) throws {
        try transfer(amountMinorUnits: amountMinorUnits, from: .account(source), to: .account(destination),
                     operationID: operationID, note: note, occurredAt: occurredAt)
    }

    private struct Ledger {
        let target: TransferTargetV2
        let name: String
        let currency: String
        let scale: Int
        let balance: Int64
        let updateBalance: (Int64, Date) -> Void
    }

    private func ledger(_ target: TransferTargetV2) throws -> Ledger {
        switch target {
        case .account(let id):
            guard let bank = try SpendAccountV2Repository(context: context).account(id: id) else {
                throw TransferServiceV2Error.accountNotFound
            }
            return Ledger(target: target, name: bank.name, currency: bank.currencyCode,
                          scale: bank.minorUnitScale, balance: bank.currentBalanceMinorUnits) { value, date in
                bank.currentBalanceMinorUnits = value
                bank.balanceVersion += 1
                bank.balanceUpdatedAt = date
            }
        case .saving(let id):
            guard let saving = try SavingAccountV2Repository(context: context).account(id: id),
                  saving.status == "active" else { throw TransferServiceV2Error.accountNotFound }
            let detail = saving.details?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let name = detail.isEmpty ? saving.name : saving.name + " · " + detail
            return Ledger(target: target, name: name, currency: saving.currencyCode,
                          scale: 2, balance: saving.currentBalanceMinorUnits) { value, date in
                saving.currentBalanceMinorUnits = value
                saving.balanceVersion += 1
                saving.balanceUpdatedAt = date
            }
        }
    }

    private func existing(_ effect: String, operation: String, amount: Int64) throws -> TransferTargetV2? {
        let bank = try context.fetch(FetchDescriptor<AccountMovementV2>(predicate: #Predicate { $0.effectID == effect })).first
        let saving = try context.fetch(FetchDescriptor<SavingMovementV2>(predicate: #Predicate { $0.effectID == effect })).first
        if let bank {
            guard saving == nil, bank.operationID == operation, bank.amountMinorUnits == amount, bank.kind == "transfer"
            else { throw TransferServiceV2Error.partialOperation(operation) }
            return .account(bank.accountID)
        }
        if let saving {
            guard saving.operationID == operation, saving.amountMinorUnits == amount,
                  saving.kind == (amount < 0 ? "transferOut" : "transferIn")
            else { throw TransferServiceV2Error.partialOperation(operation) }
            return .saving(saving.savingAccountID)
        }
        return nil
    }

    func transfer(amountMinorUnits amount: Int64, from: TransferTargetV2, to: TransferTargetV2,
                  operationID: String, note: String? = nil, occurredAt: Date = .now) throws {
        guard amount > 0 else { throw TransferServiceV2Error.invalidAmount }
        guard from != to else { throw TransferServiceV2Error.sameAccount }
        let debit = operationID + "::debit"
        let credit = operationID + "::credit"
        let previousSource = try existing(debit, operation: operationID, amount: -amount)
        let previousDestination = try existing(credit, operation: operationID, amount: amount)
        if previousSource != nil || previousDestination != nil {
            guard previousSource == from, previousDestination == to else {
                throw TransferServiceV2Error.partialOperation(operationID)
            }
            return
        }

        let source = try ledger(from)
        let destination = try ledger(to)
        guard source.currency == destination.currency, source.scale == destination.scale else {
            throw TransferServiceV2Error.currencyMismatch
        }
        guard source.balance >= amount else { throw TransferServiceV2Error.insufficientBalance }
        guard destination.balance <= Int64.max - amount else { throw TransferServiceV2Error.invalidAmount }
        let route = source.name + " → " + destination.name
        // relatedAccountID is a bank reference only. Keep the route on mixed statements.
        let statementNote = from.savingID == nil && to.savingID == nil ? note :
            [route, note].compactMap { $0 }.joined(separator: " · ")

        func post(_ ledger: Ledger, other: TransferTargetV2, units: Int64, effect: String) {
            ledger.updateBalance(ledger.balance + units, occurredAt)
            switch ledger.target {
            case .account(let id):
                context.insert(AccountMovementV2(effectID: effect, operationID: operationID,
                    effectRole: units < 0 ? "transferDebit" : "transferCredit",
                    accountID: id, relatedAccountID: other.bankID, amountMinorUnits: units,
                    currencyCode: ledger.currency, occurredAt: occurredAt, kind: "transfer", note: statementNote))
            case .saving(let id):
                context.insert(SavingMovementV2(effectID: effect, operationID: operationID,
                    savingAccountID: id, amountMinorUnits: units, currencyCode: ledger.currency,
                    kind: units < 0 ? "transferOut" : "transferIn", note: statementNote, occurredAt: occurredAt))
            }
        }
        do {
            post(source, other: to, units: -amount, effect: debit)
            post(destination, other: from, units: amount, effect: credit)
            try AuditLogServiceV2(context: context).append(
                eventIdentity: "transfer::" + operationID, date: occurredAt,
                action: AuditLogAction.accountTransfer.rawValue, title: source.name,
                details: route, note: note, amountMinorUnits: amount, accountID: from.bankID,
                relatedAccountID: to.bankID, savingID: from.savingID ?? to.savingID, operationID: operationID)
            // Only a transfer crossing the bank/savings boundary changes total cash.
            if (from.bankID == nil) != (to.bankID == nil) {
                try MonthlyCashFlowServiceV2(context: context).apply(from.bankID == nil ? amount : -amount, on: occurredAt)
            }
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }
}

enum TransferServiceV2Error: Error, Equatable {
    case invalidAmount
    case insufficientBalance
    case sameAccount
    case accountNotFound
    case currencyMismatch
    case partialOperation(String)
}
