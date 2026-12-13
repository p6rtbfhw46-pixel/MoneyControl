import Foundation
import SwiftData

struct SpendWiseV2BackupEnvelope: Codable, Sendable {
    let format: String
    let version: Int
    let createdAt: Date
    let records: [SpendWiseV2BackupRecord]

    static let formatIdentifier = "spendwise-v2-backup"
    static let currentVersion = 1
}

struct SpendWiseV2BackupRecord: Codable, Sendable {
    let type: String
    let fields: [String: String]
}

@MainActor
final class SpendWiseV2BackupService {
    private let context: ModelContext

    init(context: ModelContext) {
        self.context = context
    }

    func exportData() throws -> Data {
        var records: [SpendWiseV2BackupRecord] = []
        records += try context.fetch(FetchDescriptor<MonthlyPeriodV2>()).map {
            record("period", ["id": $0.id.uuidString, "periodKey": "\($0.periodKey)", "year": "\($0.year)", "month": "\($0.month)", "state": $0.state, "createdAt": date($0.createdAt), "updatedAt": date($0.updatedAt)])
        }
        records += try context.fetch(FetchDescriptor<RecurringTransactionV2>()).map {
            record("recurring", ["resumePeriodKey": $0.resumePeriodKey.map(String.init) ?? "", "id": $0.id.uuidString, "stableIdentity": $0.stableIdentity, "revisionID": $0.revisionID, "startsAt": date($0.startsAt), "endsAt": $0.endsAt.map(date) ?? "", "frequency": $0.frequency, "occurrenceDay": $0.occurrenceDay.map(String.init) ?? "", "occurrenceWeekday": $0.occurrenceWeekday.map(String.init) ?? "", "description": $0.descriptionText, "amount": "\($0.amountMinorUnits)", "currency": $0.currencyCode, "scale": "\($0.minorUnitScale)", "kind": $0.kind, "category": $0.category ?? "", "incomeDescription": $0.incomeDescription ?? "", "creditID": $0.linkedCreditID?.uuidString ?? "", "savingID": $0.linkedSavingID?.uuidString ?? "", "autoMark": String($0.autoMarkPaidOnDay), "brand": $0.customIconBrandName ?? "", "domain": $0.customIconBrandDomain ?? "", "url": $0.customIconURL ?? "", "expenseName": $0.expenseName ?? "", "accountID": $0.accountID?.uuidString ?? "", "status": $0.status, "budgetPeriodKey": $0.budgetPeriodRule ?? "", "automatic": "\($0.isAutomatic)", "createdAt": date($0.createdAt), "updatedAt": date($0.updatedAt)])
        }
        records += try context.fetch(FetchDescriptor<MonthlyTransactionV2>()).map {
            record("transaction", ["occurrenceIdentity": $0.occurrenceIdentity, "id": $0.id.uuidString, "periodID": $0.periodID.uuidString, "periodKey": "\($0.periodKey)", "recurringID": $0.recurringTransactionID?.uuidString ?? "", "occurrenceKey": $0.occurrenceKey, "revisionID": $0.revisionID ?? "", "scheduledDate": date($0.scheduledDate), "description": $0.descriptionText, "scheduledAmount": "\($0.scheduledAmountMinorUnits)", "paidAmount": "\($0.paidOrReceivedAmountMinorUnits)", "currency": $0.currencyCode, "kind": $0.kind, "status": $0.status, "category": $0.category ?? "", "incomeDescription": $0.incomeDescription ?? "", "creditID": $0.linkedCreditID?.uuidString ?? "", "savingID": $0.linkedSavingID?.uuidString ?? "", "autoMark": String($0.autoMarkPaidOnDay), "brand": $0.customIconBrandName ?? "", "domain": $0.customIconBrandDomain ?? "", "url": $0.customIconURL ?? "", "expenseName": $0.expenseName ?? "", "accountID": $0.accountID?.uuidString ?? "", "budgetPeriodKey": $0.budgetPeriodKey.map(String.init) ?? "", "operationID": $0.operationID ?? "", "wholeMonthExpense": $0.wholeMonthExpense.map { String($0) } ?? "", "modified": "\($0.isIndividuallyModified)", "excluded": "\($0.isExcluded)", "cancelled": "\($0.isCancelled)", "automatic": "\($0.isAutomatic)", "createdAt": date($0.createdAt), "updatedAt": date($0.updatedAt)])
        }
        records += try context.fetch(FetchDescriptor<MonthlySummaryV2>()).map {
            record("summary", ["periodKey": "\($0.periodKey)", "id": $0.id.uuidString, "periodID": $0.periodID.uuidString, "opening": "\($0.openingBalanceMinorUnits)", "projectedIncome": "\($0.projectedIncomeMinorUnits)", "receivedIncome": "\($0.receivedIncomeMinorUnits)", "projectedExpenses": "\($0.projectedExpensesMinorUnits)", "paidExpenses": "\($0.paidExpensesMinorUnits)", "unpaidExpenses": "\($0.unpaidExpensesMinorUnits)", "needs": "\($0.needsMinorUnits)", "wants": "\($0.wantsMinorUnits)", "savingsDebt": "\($0.savingsAndDebtMinorUnits)", "projectedClosing": "\($0.projectedClosingBalanceMinorUnits)", "actualClosing": $0.actualClosingBalanceMinorUnits.map(String.init) ?? "", "version": "\($0.calculationVersion)", "dirty": "\($0.isDirty)", "updatedAt": date($0.lastUpdatedAt)])
        }
        records += try context.fetch(FetchDescriptor<SpendAccountV2>()).map {
            record("spendAccount", ["brandName": $0.customIconBrandName ?? "", "brandDomain": $0.customIconBrandDomain ?? "", "brandURL": $0.customIconURL ?? "", "icon": $0.iconName, "color": $0.colorName, "primary": String($0.isPrimary), "id": $0.id.uuidString, "name": $0.name, "currency": $0.currencyCode, "scale": "\($0.minorUnitScale)", "initial": "\($0.initialBalanceMinorUnits)", "current": "\($0.currentBalanceMinorUnits)", "version": "\($0.balanceVersion)", "updatedAt": date($0.balanceUpdatedAt)])
        }
        records += try context.fetch(FetchDescriptor<AccountMovementV2>()).map {
            record("accountMovement", ["note": $0.note ?? "", "effectID": $0.effectID, "operationID": $0.operationID, "role": $0.effectRole, "accountID": $0.accountID.uuidString, "relatedAccountID": $0.relatedAccountID?.uuidString ?? "", "transactionID": $0.transactionID?.uuidString ?? "", "amount": "\($0.amountMinorUnits)", "currency": $0.currencyCode, "date": date($0.occurredAt), "kind": $0.kind, "createdAt": date($0.createdAt)])
        }
        records += try context.fetch(FetchDescriptor<CreditAccountV2>()).map {
            record("creditAccount", ["details": $0.details ?? "", "type": $0.creditType, "limit": $0.creditLimitMinorUnits.map(String.init) ?? "", "status": $0.status, "id": $0.id.uuidString, "name": $0.name, "currency": $0.currencyCode, "current": "\($0.currentBalanceMinorUnits)", "version": "\($0.balanceVersion)", "updatedAt": date($0.balanceUpdatedAt)])
        }
        records += try context.fetch(FetchDescriptor<SavingAccountV2>()).map {
            record("savingAccount", ["details": $0.details ?? "", "target": $0.targetAmountMinorUnits.map(String.init) ?? "", "status": $0.status, "id": $0.id.uuidString, "name": $0.name, "currency": $0.currencyCode, "current": "\($0.currentBalanceMinorUnits)", "version": "\($0.balanceVersion)", "updatedAt": date($0.balanceUpdatedAt)])
        }
        records += try context.fetch(FetchDescriptor<CreditMovementV2>()).map {
            record("creditMovement", ["expenseName": $0.expenseName ?? "", "expenseCategory": $0.expenseCategory ?? "", "note": $0.note ?? "", "effectID": $0.effectID, "operationID": $0.operationID, "accountID": $0.creditAccountID.uuidString, "amount": "\($0.amountMinorUnits)", "currency": $0.currencyCode, "kind": $0.kind, "date": date($0.occurredAt)])
        }
        records += try context.fetch(FetchDescriptor<SavingMovementV2>()).map {
            record("savingMovement", ["note": $0.note ?? "", "effectID": $0.effectID, "operationID": $0.operationID, "accountID": $0.savingAccountID.uuidString, "amount": "\($0.amountMinorUnits)", "currency": $0.currencyCode, "kind": $0.kind, "date": date($0.occurredAt)])
        }
        records += try context.fetch(FetchDescriptor<PlanningV2>()).map {
            record("planning", ["type": $0.type ?? "", "budget": $0.totalBudgetMinorUnits.map(String.init) ?? "", "start": $0.startDate.map(date) ?? "", "end": $0.endDate.map(date) ?? "", "id": $0.id.uuidString, "name": $0.name, "status": $0.status, "createdAt": date($0.createdAt), "updatedAt": date($0.updatedAt)])
        }
        records += try context.fetch(FetchDescriptor<PlanningItemTypeV2>()).map {
            record("planningItemType", ["id": $0.id.uuidString, "planningID": $0.planningID.uuidString,
                "name": $0.name, "icon": $0.icon ?? "", "color": $0.colorIdentifier ?? "",
                "custom": String($0.isCustom), "createdAt": date($0.createdAt)])
        }
        records += try context.fetch(FetchDescriptor<PlanningItemV2>()).map {
            record("planningItem", ["itemTypeID": $0.itemTypeID?.uuidString ?? "", "details": $0.details ?? "", "color": $0.colorIdentifier ?? "", "icon": $0.icon ?? "", "sort": $0.sortOrder.map { String($0) } ?? "", "createdAt": $0.createdAt.map(date) ?? "", "id": $0.id.uuidString, "planningID": $0.planningID.uuidString, "title": $0.title, "target": "\($0.targetAmountMinorUnits)", "currency": $0.currencyCode, "status": $0.status])
        }
        records += try context.fetch(FetchDescriptor<PlanningMovementV2>()).map {
            record("planningMovement", ["title": $0.title ?? "", "note": $0.note ?? "", "accountID": $0.accountID?.uuidString ?? "", "savingID": $0.savingID?.uuidString ?? "", "accountEffect": $0.accountEffectID ?? "", "savingEffect": $0.savingEffectID ?? "", "effectID": $0.effectID, "operationID": $0.operationID, "planningID": $0.planningID.uuidString, "planningItemID": $0.planningItemID?.uuidString ?? "", "amount": "\($0.amountMinorUnits)", "currency": $0.currencyCode, "date": date($0.occurredAt), "kind": $0.kind])
        }
        records += try context.fetch(FetchDescriptor<PaymentHistoryEntryV2>()).map {
            record("paymentHistory", ["postingRetired": String($0.postingRetired == true), "note": $0.note ?? "", "id": $0.id.uuidString, "transactionID": $0.transactionID.uuidString, "periodKey": "\($0.periodKey)", "amount": "\($0.amountMinorUnits)", "currency": $0.currencyCode, "paidAt": date($0.paidAt), "accountID": $0.accountID?.uuidString ?? "", "operationID": $0.operationID, "effectID": $0.effectID, "createdAt": date($0.createdAt)])
        }
        records += try context.fetch(FetchDescriptor<RecurrenceExclusionV2>()).map {
            record("recurrenceExclusion", ["identity": $0.exclusionIdentity, "id": $0.id.uuidString, "recurringID": $0.recurringTransactionID?.uuidString ?? "", "transactionID": $0.transactionID?.uuidString ?? "", "periodKey": "\($0.periodKey)", "occurrenceKey": $0.occurrenceKey, "reason": $0.reason ?? "", "status": $0.status, "createdAt": date($0.createdAt), "updatedAt": date($0.updatedAt)])
        }
        records += try context.fetch(FetchDescriptor<AuditLogEntryV2>()).map {
            record("audit", ["note": $0.note ?? "", "historyID": $0.paymentHistoryID?.uuidString ?? "", "creditID": $0.creditID?.uuidString ?? "", "savingID": $0.savingID?.uuidString ?? "", "identity": $0.eventIdentity, "id": $0.id.uuidString, "date": date($0.date), "action": $0.action, "title": $0.title, "details": $0.details ?? "", "amount": $0.amountMinorUnits.map(String.init) ?? "", "balance": $0.balanceAfterMinorUnits.map(String.init) ?? "", "accountID": $0.accountID?.uuidString ?? "", "relatedAccountID": $0.relatedAccountID?.uuidString ?? "", "transactionID": $0.transactionID?.uuidString ?? "", "operationID": $0.operationID ?? ""])
        }
        records += try context.fetch(FetchDescriptor<RecurrenceGenerationMarkerV2>()).map {
            record("generationMarker", ["scope": $0.scopeKey, "lastPeriodKey": $0.lastCompletedPeriodKey.map(String.init) ?? "", "updatedAt": date($0.updatedAt)])
        }

        let envelope = SpendWiseV2BackupEnvelope(format: SpendWiseV2BackupEnvelope.formatIdentifier, version: SpendWiseV2BackupEnvelope.currentVersion, createdAt: .now, records: records)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(envelope)
    }

    func exportEncryptedData(password: String) throws -> Data {
        guard !password.isEmpty else { throw BackupError.emptyPassword }
        let encrypted = try EncryptedSpendWiseBackup(backupData: exportData(), password: password)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(encrypted)
    }

    private func decodeEnvelope(_ data: Data) throws -> SpendWiseV2BackupEnvelope {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard let envelope = try? decoder.decode(SpendWiseV2BackupEnvelope.self, from: data),
              envelope.format == SpendWiseV2BackupEnvelope.formatIdentifier,
              envelope.version == SpendWiseV2BackupEnvelope.currentVersion else {
            throw SpendWiseV2BackupError.invalidFormat
        }
        return envelope
    }

    func validateBackup(_ data: Data) throws {
        try validateRecords(decodeEnvelope(data).records)
    }

    func importData(_ data: Data) throws {
        let envelope = try decodeEnvelope(data)
        try validateRecords(envelope.records)
        do {
            try deleteAll()
            for item in envelope.records {
                try importRecord(item)
            }
            try reconcileNativeLedger()
            try finishRestore()
        } catch {
            context.rollback()
            throw error
        }
    }

    private func validateRecords(_ records: [SpendWiseV2BackupRecord]) throws {
        let keys = ["period": "periodKey", "summary": "periodKey", "recurring": "stableIdentity",
                    "transaction": "occurrenceIdentity", "spendAccount": "id", "creditAccount": "id",
                    "savingAccount": "id", "planning": "id", "planningItemType": "id", "planningItem": "id", "paymentHistory": "id",
                    "accountMovement": "effectID", "creditMovement": "effectID", "savingMovement": "effectID",
                    "planningMovement": "effectID", "recurrenceExclusion": "identity", "audit": "identity",
                    "generationMarker": "scope"]
        let typesWithIDs: Set<String> = ["period", "summary", "recurring", "transaction", "spendAccount",
            "creditAccount", "savingAccount", "planning", "planningItemType", "planningItem", "paymentHistory", "recurrenceExclusion", "audit"]
        var seen = [String: Set<String>]()
        var ids = [String: Set<UUID>]()
        for record in records {
            guard let key = keys[record.type] else { throw SpendWiseV2BackupError.unknownRecord(record.type) }
            guard let value = record.fields[key], !value.isEmpty,
                  seen[record.type, default: []].insert(value).inserted else { throw SpendWiseV2BackupError.invalidFormat }
            if typesWithIDs.contains(record.type) {
                guard let id = optionalUUID(record.fields, "id"), ids[record.type, default: []].insert(id).inserted else {
                    throw SpendWiseV2BackupError.invalidFormat
                }
            }
        }
        let required = ["transaction": ["periodID": "period"], "summary": ["periodID": "period"],
            "paymentHistory": ["transactionID": "transaction"], "accountMovement": ["accountID": "spendAccount"],
            "creditMovement": ["accountID": "creditAccount"], "savingMovement": ["accountID": "savingAccount"],
            "planningItemType": ["planningID": "planning"], "planningItem": ["planningID": "planning"], "planningMovement": ["planningID": "planning"]]
        for record in records {
            for (field, type) in required[record.type] ?? [:] {
                guard let id = optionalUUID(record.fields, field), ids[type]?.contains(id) == true else {
                    throw SpendWiseV2BackupError.invalidFormat
                }
            }
        }
    }

    private func reconcileNativeLedger() throws {
        let movements = try context.fetch(FetchDescriptor<AccountMovementV2>())
        let accounts = try context.fetch(FetchDescriptor<SpendAccountV2>(sortBy: [SortDescriptor(\.id)]))
        let accountByID = Dictionary(uniqueKeysWithValues: accounts.map { ($0.id, $0) })
        var accountTotals = Dictionary(grouping: movements, by: \.accountID).mapValues { $0.reduce(Int64.zero) { $0 + $1.amountMinorUnits } }
        var effectIDs = Set(movements.map(\.effectID))
        let history = try context.fetch(FetchDescriptor<PaymentHistoryEntryV2>(
            sortBy: [SortDescriptor(\.paidAt), SortDescriptor(\.id)]
        ))
        let byHistory = Dictionary(grouping: history, by: \.transactionID)
        let byTransaction = Dictionary(grouping: movements, by: \.transactionID)
        var historyIDs = Set(history.map(\.id))
        var seenPayments = Set<String>()
        for entry in history {
            guard !entry.effectID.isEmpty, seenPayments.insert(entry.effectID).inserted,
                  entry.amountMinorUnits > 0 else { throw SpendWiseV2BackupError.invalidFormat }
            if entry.postingRetired == true, effectIDs.contains(entry.effectID) {
                throw SpendWiseV2BackupError.invalidFormat
            }
        }
        var auditHistoryIDs: [String: UUID] = [:]
        for event in try context.fetch(FetchDescriptor<AuditLogEntryV2>(
            predicate: #Predicate { $0.paymentHistoryID != nil }
        )) {
            auditHistoryIDs[event.eventIdentity] = event.paymentHistoryID
        }
        for row in try context.fetch(FetchDescriptor<MonthlyTransactionV2>()) where !row.isExcluded && !row.isCancelled {
            let entries = byHistory[row.id] ?? []
            let historyAmount = entries.reduce(Int64.zero) { $0 + $1.amountMinorUnits }
            let sign: Int64 = row.kind == "income" ? 1 : -1
            let retired = entries.reduce(Int64.zero) { $0 + ($1.postingRetired == true ? $1.amountMinorUnits : 0) }
            let posted = retired + (byTransaction[row.id]?.reduce(Int64.zero) { $0 + sign * $1.amountMinorUnits } ?? 0)
            let evidence = max(row.paidOrReceivedAmountMinorUnits, historyAmount, posted)
            let paidFlag = row.status == "paid" || row.status == "received"
            let amount = min(row.scheduledAmountMinorUnits, evidence == 0 && paidFlag ? row.scheduledAmountMinorUnits : evidence)
            var missing = amount - posted
            // A movement already affected the balance. Recover only the missing history
            // so that reversing the latest payment targets its original effect.
            if posted > historyAmount {
                let knownEffects = Set(entries.map(\.effectID))
                var uncovered = posted - historyAmount
                for movement in byTransaction[row.id] ?? [] where !knownEffects.contains(movement.effectID) {
                    let units = sign * movement.amountMinorUnits
                    guard units > 0, units <= uncovered else { continue }
                    let entry = PaymentHistoryEntryV2(transactionID: row.id, periodKey: row.periodKey,
                        amountMinorUnits: units, currencyCode: movement.currencyCode, paidAt: movement.occurredAt,
                        note: movement.note, accountID: movement.accountID, operationID: movement.operationID,
                        effectID: movement.effectID, now: movement.createdAt)
                    if let id = auditHistoryIDs["payment::\(movement.effectID)"] {
                        guard historyIDs.insert(id).inserted else { throw SpendWiseV2BackupError.invalidFormat }
                        entry.id = id
                    }
                    context.insert(entry)
                    uncovered -= units
                }
            }

            func recover(_ units: Int64, effect: String, operation: String, accountID: UUID?, date: Date, note: String?) throws -> UUID {
                let account = accountID.flatMap { accountByID[$0] } ?? accounts.first { $0.isPrimary && $0.currencyCode == row.currencyCode }
                    ?? accounts.first { $0.currencyCode == row.currencyCode }
                guard let account, account.currencyCode == row.currencyCode, effectIDs.insert(effect).inserted else {
                    throw SpendWiseV2BackupError.invalidFormat
                }
                context.insert(AccountMovementV2(effectID: effect, operationID: operation, effectRole: row.kind,
                    accountID: account.id, transactionID: row.id, amountMinorUnits: sign * units, currencyCode: row.currencyCode,
                    occurredAt: date, kind: sign > 0 ? "incomeReceived" : "expensePaid", note: note))
                accountTotals[account.id, default: 0] += sign * units
                if row.accountID == nil { row.accountID = account.id }
                return account.id
            }
            for entry in entries where entry.postingRetired != true && missing > 0 && !effectIDs.contains(entry.effectID) {
                let units = min(missing, entry.amountMinorUnits)
                guard units > 0 else { continue }
                entry.accountID = try recover(units, effect: entry.effectID, operation: entry.operationID,
                    accountID: entry.accountID ?? row.accountID, date: entry.paidAt, note: entry.note)
                missing -= units
            }
            if missing > 0 {
                let effect = "restore-receipt::" + row.id.uuidString
                let id = try recover(missing, effect: effect, operation: effect, accountID: row.accountID, date: row.scheduledDate, note: nil)
                context.insert(PaymentHistoryEntryV2(transactionID: row.id, periodKey: row.periodKey,
                    amountMinorUnits: missing, currencyCode: row.currencyCode, paidAt: row.scheduledDate,
                    accountID: id, operationID: effect, effectID: effect))
            }
            row.paidOrReceivedAmountMinorUnits = amount
            row.status = amount == 0 ? "projected" : amount == row.scheduledAmountMinorUnits ? "paid" : "partiallyPaid"
        }
        for account in accounts {
            if let total = accountTotals[account.id] { account.currentBalanceMinorUnits = account.initialBalanceMinorUnits + total }
        }
    }

    private func importRecord(_ item: SpendWiseV2BackupRecord) throws {
        let f = item.fields
        switch item.type {
        case "period":
            let period = MonthlyPeriodV2(periodKey: int(f, "periodKey"), year: int(f, "year"), month: int(f, "month"), state: f["state"] ?? "open", now: date(f, "createdAt"))
            period.id = uuid(f, "id")
            context.insert(period)
        case "recurring":
            let recurring = RecurringTransactionV2(stableIdentity: f["stableIdentity"] ?? "", revisionID: f["revisionID"] ?? "", startsAt: date(f, "startsAt"), endsAt: optionalDate(f, "endsAt"), frequency: f["frequency"] ?? "monthly", occurrenceDay: optionalInt(f, "occurrenceDay"), occurrenceWeekday: optionalInt(f, "occurrenceWeekday"), descriptionText: f["description"] ?? "", amountMinorUnits: int64(f, "amount"), currencyCode: f["currency"] ?? "EUR", minorUnitScale: int(f, "scale"), kind: f["kind"] ?? "expense", category: emptyNil(f["category"]), expenseName: emptyNil(f["expenseName"]), accountID: optionalUUID(f, "accountID"), status: f["status"] ?? "active", budgetPeriodRule: emptyNil(f["budgetPeriodKey"]), isAutomatic: bool(f, "automatic"), now: date(f, "createdAt"))
            recurring.resumePeriodKey = optionalInt(f, "resumePeriodKey")
            recurring.incomeDescription = emptyNil(f["incomeDescription"])
            recurring.linkedCreditID = optionalUUID(f, "creditID")
            recurring.linkedSavingID = optionalUUID(f, "savingID")
            recurring.autoMarkPaidOnDay = bool(f, "autoMark")
            recurring.customIconBrandName = emptyNil(f["brand"])
            recurring.customIconBrandDomain = emptyNil(f["domain"])
            recurring.customIconURL = emptyNil(f["url"])
            recurring.updatedAt = date(f, "updatedAt")
            recurring.id = uuid(f, "id")
            context.insert(recurring)
        case "transaction":
            let transaction = MonthlyTransactionV2(occurrenceIdentity: f["occurrenceIdentity"] ?? "", periodID: uuid(f, "periodID"), periodKey: int(f, "periodKey"), recurringTransactionID: optionalUUID(f, "recurringID"), occurrenceKey: f["occurrenceKey"] ?? "", revisionID: emptyNil(f["revisionID"]), scheduledDate: date(f, "scheduledDate"), descriptionText: f["description"] ?? "", scheduledAmountMinorUnits: int64(f, "scheduledAmount"), paidOrReceivedAmountMinorUnits: int64(f, "paidAmount"), currencyCode: f["currency"] ?? "EUR", kind: f["kind"] ?? "expense", status: f["status"] ?? "projected", category: emptyNil(f["category"]), expenseName: emptyNil(f["expenseName"]), accountID: optionalUUID(f, "accountID"), budgetPeriodKey: optionalInt(f, "budgetPeriodKey"), operationID: emptyNil(f["operationID"]), isIndividuallyModified: bool(f, "modified"), isExcluded: bool(f, "excluded"), isCancelled: bool(f, "cancelled"), isAutomatic: bool(f, "automatic"), now: date(f, "createdAt"))
            transaction.wholeMonthExpense = f["wholeMonthExpense"].flatMap(Bool.init)
            transaction.incomeDescription = emptyNil(f["incomeDescription"])
            transaction.linkedCreditID = optionalUUID(f, "creditID")
            transaction.linkedSavingID = optionalUUID(f, "savingID")
            transaction.autoMarkPaidOnDay = bool(f, "autoMark")
            transaction.customIconBrandName = emptyNil(f["brand"])
            transaction.customIconBrandDomain = emptyNil(f["domain"])
            transaction.customIconURL = emptyNil(f["url"])
            transaction.updatedAt = date(f, "updatedAt")
            transaction.id = uuid(f, "id")
            context.insert(transaction)
        case "spendAccount":
            let account = SpendAccountV2(name: f["name"] ?? "", currencyCode: f["currency"] ?? "EUR", minorUnitScale: int(f, "scale"), iconName: f["icon"] ?? "wallet.pass", colorName: f["color"] ?? "blue", initialBalanceMinorUnits: int64(f, "initial"), isPrimary: bool(f, "primary"), now: date(f, "updatedAt"))
            account.customIconBrandName = emptyNil(f["brandName"])
            account.customIconBrandDomain = emptyNil(f["brandDomain"])
            account.customIconURL = emptyNil(f["brandURL"])
            account.id = uuid(f, "id")
            account.currentBalanceMinorUnits = int64(f, "current")
            account.balanceVersion = int(f, "version")
            context.insert(account)
        case "creditAccount":
            let account = CreditAccountV2(name: f["name"] ?? "", currencyCode: f["currency"] ?? "EUR", details: emptyNil(f["details"]), creditType: f["type"] ?? "creditCard", creditLimitMinorUnits: optionalInt64(f, "limit"), status: f["status"] ?? "active", now: date(f, "updatedAt"))
            account.id = uuid(f, "id")
            account.currentBalanceMinorUnits = int64(f, "current")
            account.balanceVersion = int(f, "version")
            context.insert(account)
        case "savingAccount":
            let account = SavingAccountV2(name: f["name"] ?? "", currencyCode: f["currency"] ?? "EUR", details: emptyNil(f["details"]), targetAmountMinorUnits: optionalInt64(f, "target"), status: f["status"] ?? "active", now: date(f, "updatedAt"))
            account.id = uuid(f, "id")
            account.currentBalanceMinorUnits = int64(f, "current")
            account.balanceVersion = int(f, "version")
            context.insert(account)
        case "planning":
            let planning = PlanningV2(name: f["name"] ?? "", status: f["status"] ?? "open", now: date(f, "updatedAt"))
            planning.type = emptyNil(f["type"])
            planning.totalBudgetMinorUnits = optionalInt64(f, "budget")
            planning.startDate = optionalDate(f, "start")
            planning.endDate = optionalDate(f, "end")
            planning.updatedAt = date(f, "updatedAt")
            planning.id = uuid(f, "id")
            context.insert(planning)
        case "planningItemType":
            context.insert(PlanningItemTypeV2(id: uuid(f, "id"), planningID: uuid(f, "planningID"),
                name: f["name"] ?? "", icon: emptyNil(f["icon"]), colorIdentifier: emptyNil(f["color"]),
                isCustom: bool(f, "custom"), createdAt: date(f, "createdAt")))
        case "planningItem":
            let item = PlanningItemV2(planningID: uuid(f, "planningID"), title: f["title"] ?? "", targetAmountMinorUnits: int64(f, "target"), currencyCode: f["currency"] ?? "EUR", status: f["status"] ?? "open")
            item.itemTypeID = optionalUUID(f, "itemTypeID")
            item.details = emptyNil(f["details"])
            item.icon = emptyNil(f["icon"])
            item.colorIdentifier = emptyNil(f["color"])
            item.sortOrder = f["sort"].flatMap(Double.init)
            item.createdAt = optionalDate(f, "createdAt")
            item.id = uuid(f, "id")
            context.insert(item)
        case "accountMovement":
            context.insert(AccountMovementV2(effectID: f["effectID"] ?? "", operationID: f["operationID"] ?? "", effectRole: f["role"] ?? "", accountID: uuid(f, "accountID"), relatedAccountID: optionalUUID(f, "relatedAccountID"), transactionID: optionalUUID(f, "transactionID"), amountMinorUnits: int64(f, "amount"), currencyCode: f["currency"] ?? "EUR", occurredAt: date(f, "date"), kind: f["kind"] ?? "movement", note: emptyNil(f["note"]), createdAt: date(f, "createdAt")))
        case "creditMovement":
            let movement = CreditMovementV2(effectID: f["effectID"] ?? "", operationID: f["operationID"] ?? "", creditAccountID: uuid(f, "accountID"), amountMinorUnits: int64(f, "amount"), currencyCode: f["currency"] ?? "EUR", kind: f["kind"] ?? "movement", note: emptyNil(f["note"]), occurredAt: date(f, "date"))
            movement.expenseName = emptyNil(f["expenseName"])
            movement.expenseCategory = emptyNil(f["expenseCategory"])
            context.insert(movement)
        case "savingMovement":
            context.insert(SavingMovementV2(effectID: f["effectID"] ?? "", operationID: f["operationID"] ?? "", savingAccountID: uuid(f, "accountID"), amountMinorUnits: int64(f, "amount"), currencyCode: f["currency"] ?? "EUR", kind: f["kind"] ?? "movement", note: emptyNil(f["note"]), occurredAt: date(f, "date")))
        case "planningMovement":
            let movement = PlanningMovementV2(effectID: f["effectID"] ?? "", operationID: f["operationID"] ?? "", planningID: uuid(f, "planningID"), planningItemID: optionalUUID(f, "planningItemID"), amountMinorUnits: int64(f, "amount"), currencyCode: f["currency"] ?? "EUR", occurredAt: date(f, "date"), kind: f["kind"] ?? "movement")
            movement.title = emptyNil(f["title"])
            movement.note = emptyNil(f["note"])
            movement.accountID = optionalUUID(f, "accountID")
            movement.savingID = optionalUUID(f, "savingID")
            movement.accountEffectID = emptyNil(f["accountEffect"])
            movement.savingEffectID = emptyNil(f["savingEffect"])
            context.insert(movement)
        case "paymentHistory":
            let model = PaymentHistoryEntryV2(transactionID: uuid(f, "transactionID"), periodKey: int(f, "periodKey"), amountMinorUnits: int64(f, "amount"), currencyCode: f["currency"] ?? "EUR", paidAt: date(f, "paidAt"), note: emptyNil(f["note"]), accountID: optionalUUID(f, "accountID"), operationID: f["operationID"] ?? "", effectID: f["effectID"] ?? "", now: date(f, "createdAt"))
            model.postingRetired = bool(f, "postingRetired")
            model.id = uuid(f, "id")
            context.insert(model)
        case "recurrenceExclusion":
            let model = RecurrenceExclusionV2(exclusionIdentity: f["identity"] ?? "", periodKey: int(f, "periodKey"), occurrenceKey: f["occurrenceKey"] ?? "", recurringTransactionID: optionalUUID(f, "recurringID"), transactionID: optionalUUID(f, "transactionID"), reason: emptyNil(f["reason"]), status: f["status"] ?? "excluded", now: date(f, "createdAt"))
            model.id = uuid(f, "id")
            context.insert(model)
        case "audit":
            let model = AuditLogEntryV2(eventIdentity: f["identity"] ?? "", date: date(f, "date"), action: f["action"] ?? "", title: f["title"] ?? "", details: emptyNil(f["details"]), note: emptyNil(f["note"]), amountMinorUnits: optionalInt64(f, "amount"), balanceAfterMinorUnits: optionalInt64(f, "balance"), accountID: optionalUUID(f, "accountID"), relatedAccountID: optionalUUID(f, "relatedAccountID"), transactionID: optionalUUID(f, "transactionID"), paymentHistoryID: optionalUUID(f, "historyID"), creditID: optionalUUID(f, "creditID"), savingID: optionalUUID(f, "savingID"), operationID: emptyNil(f["operationID"]))
            model.id = uuid(f, "id")
            context.insert(model)
        case "summary":
            let summary = MonthlySummaryV2(periodKey: int(f, "periodKey"), periodID: uuid(f, "periodID"))
            summary.id = uuid(f, "id")
            summary.openingBalanceMinorUnits = int64(f, "opening")
            context.insert(summary)
        case "generationMarker":
            context.insert(RecurrenceGenerationMarkerV2(scopeKey: f["scope"] ?? "default",
                lastCompletedPeriodKey: optionalInt(f, "lastPeriodKey"), now: date(f, "updatedAt")))
        default:
            throw SpendWiseV2BackupError.unknownRecord(item.type)
        }
    }

    private func finishRestore() throws {
        let automatic = AutomaticPaymentServiceV2(context: context)
        try automatic.settleDueTransactions(persist: false, incomeOnly: true)
        for period in try context.fetch(FetchDescriptor<MonthlyPeriodV2>()) {
            try MonthlySummaryServiceV2(context: context).rebuildSummary(periodKey: period.periodKey, persist: false)
        }
        try MonthlyCashFlowServiceV2(context: context).refresh(rebuild: true)
        try context.save()
    }

    func deleteAllData() throws {
        do {
            try deleteAll()
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }

    private func deleteAll() throws {
        try context.fetch(FetchDescriptor<MonthlyTransactionV2>()).forEach(context.delete)
        try context.fetch(FetchDescriptor<RecurringTransactionV2>()).forEach(context.delete)
        try context.fetch(FetchDescriptor<MonthlySummaryV2>()).forEach(context.delete)
        try context.fetch(FetchDescriptor<MonthlyPeriodV2>()).forEach(context.delete)
        try context.fetch(FetchDescriptor<SpendAccountV2>()).forEach(context.delete)
        try context.fetch(FetchDescriptor<AccountMovementV2>()).forEach(context.delete)
        try context.fetch(FetchDescriptor<CreditAccountV2>()).forEach(context.delete)
        try context.fetch(FetchDescriptor<CreditMovementV2>()).forEach(context.delete)
        try context.fetch(FetchDescriptor<SavingAccountV2>()).forEach(context.delete)
        try context.fetch(FetchDescriptor<SavingMovementV2>()).forEach(context.delete)
        try context.fetch(FetchDescriptor<PlanningV2>()).forEach(context.delete)
        try context.fetch(FetchDescriptor<PlanningItemV2>()).forEach(context.delete)
        try context.fetch(FetchDescriptor<PlanningItemTypeV2>()).forEach(context.delete)
        try context.fetch(FetchDescriptor<PlanningMovementV2>()).forEach(context.delete)
        try context.fetch(FetchDescriptor<PaymentHistoryEntryV2>()).forEach(context.delete)
        try context.fetch(FetchDescriptor<RecurrenceExclusionV2>()).forEach(context.delete)
        try context.fetch(FetchDescriptor<AuditLogEntryV2>()).forEach(context.delete)
        try context.fetch(FetchDescriptor<RecurrenceGenerationMarkerV2>()).forEach(context.delete)
    }

    private func record(_ type: String, _ fields: [String: String]) -> SpendWiseV2BackupRecord {
        SpendWiseV2BackupRecord(type: type, fields: fields)
    }

    private func date(_ value: Date) -> String { ISO8601DateFormatter().string(from: value) }
    private func date(_ fields: [String: String], _ key: String) -> Date { ISO8601DateFormatter().date(from: fields[key] ?? "") ?? .now }
    private func optionalDate(_ fields: [String: String], _ key: String) -> Date? { guard let raw = fields[key], !raw.isEmpty else { return nil }; return ISO8601DateFormatter().date(from: raw) }
    private func bool(_ fields: [String: String], _ key: String) -> Bool { fields[key] == "true" }
    private func int(_ fields: [String: String], _ key: String) -> Int { Int(fields[key] ?? "") ?? 0 }
    private func int64(_ fields: [String: String], _ key: String) -> Int64 { Int64(fields[key] ?? "") ?? 0 }
    private func optionalInt(_ fields: [String: String], _ key: String) -> Int? { guard let raw = fields[key], !raw.isEmpty else { return nil }; return Int(raw) }
    private func optionalInt64(_ fields: [String: String], _ key: String) -> Int64? { guard let raw = fields[key], !raw.isEmpty else { return nil }; return Int64(raw) }
    private func uuid(_ fields: [String: String], _ key: String) -> UUID { UUID(uuidString: fields[key] ?? "") ?? UUID() }
    private func optionalUUID(_ fields: [String: String], _ key: String) -> UUID? { guard let raw = fields[key], !raw.isEmpty else { return nil }; return UUID(uuidString: raw) }
    private func emptyNil(_ raw: String?) -> String? { guard let raw, !raw.isEmpty else { return nil }; return raw }
}

enum SpendWiseV2BackupError: Error, Equatable {
    case invalidFormat
    case unknownRecord(String)
}
