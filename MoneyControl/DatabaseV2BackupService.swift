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

enum SpendWiseBackupKind: Sendable, Equatable {
    case v1Legacy
    case v2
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
            record("recurring", ["id": $0.id.uuidString, "stableIdentity": $0.stableIdentity, "revisionID": $0.revisionID, "startsAt": date($0.startsAt), "endsAt": $0.endsAt.map(date) ?? "", "frequency": $0.frequency, "occurrenceDay": $0.occurrenceDay.map(String.init) ?? "", "occurrenceWeekday": $0.occurrenceWeekday.map(String.init) ?? "", "description": $0.descriptionText, "amount": "\($0.amountMinorUnits)", "currency": $0.currencyCode, "scale": "\($0.minorUnitScale)", "kind": $0.kind, "category": $0.category ?? "", "expenseName": $0.expenseName ?? "", "accountID": $0.accountID?.uuidString ?? "", "status": $0.status, "budgetPeriodKey": $0.budgetPeriodRule ?? "", "automatic": "\($0.isAutomatic)", "createdAt": date($0.createdAt), "updatedAt": date($0.updatedAt)])
        }
        records += try context.fetch(FetchDescriptor<MonthlyTransactionV2>()).map {
            record("transaction", ["occurrenceIdentity": $0.occurrenceIdentity, "id": $0.id.uuidString, "periodID": $0.periodID.uuidString, "periodKey": "\($0.periodKey)", "recurringID": $0.recurringTransactionID?.uuidString ?? "", "occurrenceKey": $0.occurrenceKey, "revisionID": $0.revisionID ?? "", "scheduledDate": date($0.scheduledDate), "description": $0.descriptionText, "scheduledAmount": "\($0.scheduledAmountMinorUnits)", "paidAmount": "\($0.paidOrReceivedAmountMinorUnits)", "currency": $0.currencyCode, "kind": $0.kind, "status": $0.status, "category": $0.category ?? "", "expenseName": $0.expenseName ?? "", "accountID": $0.accountID?.uuidString ?? "", "budgetPeriodKey": $0.budgetPeriodKey.map(String.init) ?? "", "operationID": $0.operationID ?? "", "modified": "\($0.isIndividuallyModified)", "excluded": "\($0.isExcluded)", "cancelled": "\($0.isCancelled)", "automatic": "\($0.isAutomatic)", "createdAt": date($0.createdAt), "updatedAt": date($0.updatedAt)])
        }
        records += try context.fetch(FetchDescriptor<MonthlySummaryV2>()).map {
            record("summary", ["periodKey": "\($0.periodKey)", "id": $0.id.uuidString, "periodID": $0.periodID.uuidString, "opening": "\($0.openingBalanceMinorUnits)", "projectedIncome": "\($0.projectedIncomeMinorUnits)", "receivedIncome": "\($0.receivedIncomeMinorUnits)", "projectedExpenses": "\($0.projectedExpensesMinorUnits)", "paidExpenses": "\($0.paidExpensesMinorUnits)", "unpaidExpenses": "\($0.unpaidExpensesMinorUnits)", "needs": "\($0.needsMinorUnits)", "wants": "\($0.wantsMinorUnits)", "savingsDebt": "\($0.savingsAndDebtMinorUnits)", "projectedClosing": "\($0.projectedClosingBalanceMinorUnits)", "actualClosing": $0.actualClosingBalanceMinorUnits.map(String.init) ?? "", "version": "\($0.calculationVersion)", "dirty": "\($0.isDirty)", "updatedAt": date($0.lastUpdatedAt)])
        }
        records += try context.fetch(FetchDescriptor<SpendAccountV2>()).map {
            record("spendAccount", ["id": $0.id.uuidString, "name": $0.name, "currency": $0.currencyCode, "scale": "\($0.minorUnitScale)", "initial": "\($0.initialBalanceMinorUnits)", "current": "\($0.currentBalanceMinorUnits)", "version": "\($0.balanceVersion)", "updatedAt": date($0.balanceUpdatedAt)])
        }
        records += try context.fetch(FetchDescriptor<AccountMovementV2>()).map {
            record("accountMovement", ["effectID": $0.effectID, "operationID": $0.operationID, "role": $0.effectRole, "accountID": $0.accountID.uuidString, "relatedAccountID": $0.relatedAccountID?.uuidString ?? "", "transactionID": $0.transactionID?.uuidString ?? "", "amount": "\($0.amountMinorUnits)", "currency": $0.currencyCode, "date": date($0.occurredAt), "kind": $0.kind, "createdAt": date($0.createdAt)])
        }
        records += try context.fetch(FetchDescriptor<CreditAccountV2>()).map {
            record("creditAccount", ["id": $0.id.uuidString, "name": $0.name, "currency": $0.currencyCode, "current": "\($0.currentBalanceMinorUnits)", "version": "\($0.balanceVersion)", "updatedAt": date($0.balanceUpdatedAt)])
        }
        records += try context.fetch(FetchDescriptor<SavingAccountV2>()).map {
            record("savingAccount", ["id": $0.id.uuidString, "name": $0.name, "currency": $0.currencyCode, "current": "\($0.currentBalanceMinorUnits)", "version": "\($0.balanceVersion)", "updatedAt": date($0.balanceUpdatedAt)])
        }
        records += try context.fetch(FetchDescriptor<CreditMovementV2>()).map {
            record("creditMovement", ["effectID": $0.effectID, "operationID": $0.operationID, "accountID": $0.creditAccountID.uuidString, "amount": "\($0.amountMinorUnits)", "currency": $0.currencyCode, "kind": $0.kind, "date": date($0.occurredAt)])
        }
        records += try context.fetch(FetchDescriptor<SavingMovementV2>()).map {
            record("savingMovement", ["effectID": $0.effectID, "operationID": $0.operationID, "accountID": $0.savingAccountID.uuidString, "amount": "\($0.amountMinorUnits)", "currency": $0.currencyCode, "kind": $0.kind, "date": date($0.occurredAt)])
        }
        records += try context.fetch(FetchDescriptor<PlanningV2>()).map {
            record("planning", ["id": $0.id.uuidString, "name": $0.name, "status": $0.status, "createdAt": date($0.createdAt), "updatedAt": date($0.updatedAt)])
        }
        records += try context.fetch(FetchDescriptor<PlanningItemV2>()).map {
            record("planningItem", ["id": $0.id.uuidString, "planningID": $0.planningID.uuidString, "title": $0.title, "target": "\($0.targetAmountMinorUnits)", "currency": $0.currencyCode, "status": $0.status])
        }
        records += try context.fetch(FetchDescriptor<PlanningMovementV2>()).map {
            record("planningMovement", ["effectID": $0.effectID, "operationID": $0.operationID, "planningID": $0.planningID.uuidString, "planningItemID": $0.planningItemID?.uuidString ?? "", "amount": "\($0.amountMinorUnits)", "currency": $0.currencyCode, "date": date($0.occurredAt), "kind": $0.kind])
        }
        records += try context.fetch(FetchDescriptor<PaymentHistoryEntryV2>()).map {
            record("paymentHistory", ["id": $0.id.uuidString, "transactionID": $0.transactionID.uuidString, "periodKey": "\($0.periodKey)", "amount": "\($0.amountMinorUnits)", "currency": $0.currencyCode, "paidAt": date($0.paidAt), "accountID": $0.accountID?.uuidString ?? "", "operationID": $0.operationID, "effectID": $0.effectID, "createdAt": date($0.createdAt)])
        }
        records += try context.fetch(FetchDescriptor<RecurrenceExclusionV2>()).map {
            record("recurrenceExclusion", ["identity": $0.exclusionIdentity, "id": $0.id.uuidString, "recurringID": $0.recurringTransactionID?.uuidString ?? "", "transactionID": $0.transactionID?.uuidString ?? "", "periodKey": "\($0.periodKey)", "occurrenceKey": $0.occurrenceKey, "reason": $0.reason ?? "", "status": $0.status, "createdAt": date($0.createdAt), "updatedAt": date($0.updatedAt)])
        }
        records += try context.fetch(FetchDescriptor<AuditLogEntryV2>()).map {
            record("audit", ["identity": $0.eventIdentity, "id": $0.id.uuidString, "date": date($0.date), "action": $0.action, "title": $0.title, "details": $0.details ?? "", "amount": $0.amountMinorUnits.map(String.init) ?? "", "balance": $0.balanceAfterMinorUnits.map(String.init) ?? "", "accountID": $0.accountID?.uuidString ?? "", "relatedAccountID": $0.relatedAccountID?.uuidString ?? "", "transactionID": $0.transactionID?.uuidString ?? "", "operationID": $0.operationID ?? ""])
        }
        records += try context.fetch(FetchDescriptor<RecurrenceGenerationMarkerV2>()).map {
            record("generationMarker", ["scope": $0.scopeKey, "lastPeriodKey": $0.lastCompletedPeriodKey.map(String.init) ?? "", "updatedAt": date($0.updatedAt)])
        }

        let envelope = SpendWiseV2BackupEnvelope(format: SpendWiseV2BackupEnvelope.formatIdentifier, version: SpendWiseV2BackupEnvelope.currentVersion, createdAt: .now, records: records)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(envelope)
    }

    func detectBackupKind(_ data: Data) throws -> SpendWiseBackupKind {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        if let envelope = try? decoder.decode(SpendWiseV2BackupEnvelope.self, from: data) {
            guard envelope.format == SpendWiseV2BackupEnvelope.formatIdentifier,
                  envelope.version == SpendWiseV2BackupEnvelope.currentVersion
            else {
                throw SpendWiseV2BackupError.invalidFormat
            }
            return .v2
        }

        if (try? decoder.decode(SpendWiseBackup.self, from: data)) != nil {
            return .v1Legacy
        }

        throw SpendWiseV2BackupError.invalidFormat
    }

    func importData(_ data: Data) throws {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        do {
            switch try detectBackupKind(data) {
            case .v2:
                let envelope = try decoder.decode(SpendWiseV2BackupEnvelope.self, from: data)
                try deleteAll()
                for item in envelope.records {
                    try importRecord(item)
                }
                try context.save()
            case .v1Legacy:
                let legacy = try decoder.decode(SpendWiseBackup.self, from: data)
                try importLegacyData(legacy)
            }
        } catch {
            context.rollback()
            throw error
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
            recurring.id = uuid(f, "id")
            context.insert(recurring)
        case "transaction":
            let transaction = MonthlyTransactionV2(occurrenceIdentity: f["occurrenceIdentity"] ?? "", periodID: uuid(f, "periodID"), periodKey: int(f, "periodKey"), recurringTransactionID: optionalUUID(f, "recurringID"), occurrenceKey: f["occurrenceKey"] ?? "", revisionID: emptyNil(f["revisionID"]), scheduledDate: date(f, "scheduledDate"), descriptionText: f["description"] ?? "", scheduledAmountMinorUnits: int64(f, "scheduledAmount"), paidOrReceivedAmountMinorUnits: int64(f, "paidAmount"), currencyCode: f["currency"] ?? "EUR", kind: f["kind"] ?? "expense", status: f["status"] ?? "projected", category: emptyNil(f["category"]), expenseName: emptyNil(f["expenseName"]), accountID: optionalUUID(f, "accountID"), budgetPeriodKey: optionalInt(f, "budgetPeriodKey"), operationID: emptyNil(f["operationID"]), isIndividuallyModified: bool(f, "modified"), isExcluded: bool(f, "excluded"), isCancelled: bool(f, "cancelled"), isAutomatic: bool(f, "automatic"), now: date(f, "createdAt"))
            transaction.id = uuid(f, "id")
            context.insert(transaction)
        case "spendAccount":
            let account = SpendAccountV2(name: f["name"] ?? "", currencyCode: f["currency"] ?? "EUR", minorUnitScale: int(f, "scale"), initialBalanceMinorUnits: int64(f, "initial"), now: date(f, "updatedAt"))
            account.id = uuid(f, "id")
            account.currentBalanceMinorUnits = int64(f, "current")
            account.balanceVersion = int(f, "version")
            context.insert(account)
        case "creditAccount":
            let account = CreditAccountV2(name: f["name"] ?? "", currencyCode: f["currency"] ?? "EUR", now: date(f, "updatedAt"))
            account.id = uuid(f, "id")
            account.currentBalanceMinorUnits = int64(f, "current")
            account.balanceVersion = int(f, "version")
            context.insert(account)
        case "savingAccount":
            let account = SavingAccountV2(name: f["name"] ?? "", currencyCode: f["currency"] ?? "EUR", now: date(f, "updatedAt"))
            account.id = uuid(f, "id")
            account.currentBalanceMinorUnits = int64(f, "current")
            account.balanceVersion = int(f, "version")
            context.insert(account)
        case "planning":
            let planning = PlanningV2(name: f["name"] ?? "", status: f["status"] ?? "open", now: date(f, "updatedAt"))
            planning.id = uuid(f, "id")
            context.insert(planning)
        case "planningItem":
            let item = PlanningItemV2(planningID: uuid(f, "planningID"), title: f["title"] ?? "", targetAmountMinorUnits: int64(f, "target"), currencyCode: f["currency"] ?? "EUR", status: f["status"] ?? "open")
            item.id = uuid(f, "id")
            context.insert(item)
        case "accountMovement":
            context.insert(AccountMovementV2(effectID: f["effectID"] ?? "", operationID: f["operationID"] ?? "", effectRole: f["role"] ?? "", accountID: uuid(f, "accountID"), relatedAccountID: optionalUUID(f, "relatedAccountID"), transactionID: optionalUUID(f, "transactionID"), amountMinorUnits: int64(f, "amount"), currencyCode: f["currency"] ?? "EUR", occurredAt: date(f, "date"), kind: f["kind"] ?? "movement", createdAt: date(f, "createdAt")))
        case "creditMovement":
            context.insert(CreditMovementV2(effectID: f["effectID"] ?? "", operationID: f["operationID"] ?? "", creditAccountID: uuid(f, "accountID"), amountMinorUnits: int64(f, "amount"), currencyCode: f["currency"] ?? "EUR", kind: f["kind"] ?? "movement", occurredAt: date(f, "date")))
        case "savingMovement":
            context.insert(SavingMovementV2(effectID: f["effectID"] ?? "", operationID: f["operationID"] ?? "", savingAccountID: uuid(f, "accountID"), amountMinorUnits: int64(f, "amount"), currencyCode: f["currency"] ?? "EUR", kind: f["kind"] ?? "movement", occurredAt: date(f, "date")))
        case "planningMovement":
            context.insert(PlanningMovementV2(effectID: f["effectID"] ?? "", operationID: f["operationID"] ?? "", planningID: uuid(f, "planningID"), planningItemID: optionalUUID(f, "planningItemID"), amountMinorUnits: int64(f, "amount"), currencyCode: f["currency"] ?? "EUR", occurredAt: date(f, "date"), kind: f["kind"] ?? "movement"))
        case "paymentHistory":
            context.insert(PaymentHistoryEntryV2(transactionID: uuid(f, "transactionID"), periodKey: int(f, "periodKey"), amountMinorUnits: int64(f, "amount"), currencyCode: f["currency"] ?? "EUR", paidAt: date(f, "paidAt"), accountID: optionalUUID(f, "accountID"), operationID: f["operationID"] ?? "", effectID: f["effectID"] ?? "", now: date(f, "createdAt")))
        case "recurrenceExclusion":
            context.insert(RecurrenceExclusionV2(exclusionIdentity: f["identity"] ?? "", periodKey: int(f, "periodKey"), occurrenceKey: f["occurrenceKey"] ?? "", recurringTransactionID: optionalUUID(f, "recurringID"), transactionID: optionalUUID(f, "transactionID"), reason: emptyNil(f["reason"]), status: f["status"] ?? "excluded", now: date(f, "createdAt")))
        case "audit":
            context.insert(AuditLogEntryV2(eventIdentity: f["identity"] ?? "", date: date(f, "date"), action: f["action"] ?? "", title: f["title"] ?? "", details: emptyNil(f["details"]), amountMinorUnits: optionalInt64(f, "amount"), balanceAfterMinorUnits: optionalInt64(f, "balance"), accountID: optionalUUID(f, "accountID"), relatedAccountID: optionalUUID(f, "relatedAccountID"), transactionID: optionalUUID(f, "transactionID"), operationID: emptyNil(f["operationID"])))
        case "summary", "generationMarker":
            break
        default:
            throw SpendWiseV2BackupError.unknownRecord(item.type)
        }
    }

    func importLegacyData(_ source: SpendWiseBackup) throws {
        try source.validateIntegrity()
        try deleteAll()

        let calendar = Calendar.autoupdatingCurrent
        let migration = DatabaseV2MigrationService(calendar: calendar, currencyCode: "EUR", minorUnitScale: 2)

        for account in source.spendAccounts {
            let model = SpendAccountV2(
                name: account.name,
                currencyCode: "EUR",
                minorUnitScale: 2,
                initialBalanceMinorUnits: MoneyV2Value(legacyDouble: account.initialBalance, currencyCode: "EUR", minorUnitScale: 2).minorUnits,
                now: account.createdAt
            )
            model.id = account.id
            context.insert(model)
        }

        for legacy in source.transactions {
            let snapshot = LegacyTransactionSnapshot(
                id: legacy.id,
                title: legacy.title,
                monthStart: legacy.monthStart,
                day: legacy.day,
                amount: legacy.amount,
                kind: legacy.kind,
                repeatsEveryMonth: legacy.repeatsEveryMonth,
                recurrenceType: legacy.recurrenceType,
                recurrenceMonth: legacy.recurrenceMonth,
                recurrenceEndMonthStart: legacy.recurrenceEndMonthStart,
                recurrenceDisabledFromMonthStart: legacy.recurrenceDisabledFromMonthStart,
                accountID: legacy.accountID,
                expenseCategory: legacy.expenseCategory,
                budgetMonthStart: legacy.budgetMonthStart
            )
            let recurring = migration.recurringDraft(from: snapshot)
            let occurrenceToken = recurring.map {
                migration.occurrenceToken(
                    from: snapshot,
                    frequency: $0.frequency,
                    periodKey: V2PeriodKey(date: legacy.monthStart, calendar: calendar).rawValue
                )
            } ?? "one-off"
            let draft = migration.transactionDraft(from: snapshot, occurrenceToken: occurrenceToken)
            let period = try periodOrCreate(periodKey: draft.periodKey, calendar: calendar)
            let transaction = MonthlyTransactionV2(
                occurrenceIdentity: draft.occurrenceIdentity,
                periodID: period.id,
                periodKey: draft.periodKey,
                recurringTransactionID: recurring == nil ? nil : legacy.id,
                occurrenceKey: draft.occurrenceKey,
                scheduledDate: draft.scheduledDate,
                descriptionText: draft.descriptionText,
                scheduledAmountMinorUnits: draft.scheduledAmountMinorUnits,
                currencyCode: draft.currencyCode,
                kind: draft.kind,
                category: legacy.expenseCategory,
                accountID: draft.accountID,
                budgetPeriodKey: draft.budgetPeriodKey
            )
            transaction.id = legacy.id
            transaction.paidOrReceivedAmountMinorUnits = legacy.isPaid ? transaction.scheduledAmountMinorUnits : 0
            transaction.status = legacy.isPaid ? "paid" : "projected"
            context.insert(transaction)

            if let recurring {
                let model = RecurringTransactionV2(
                    stableIdentity: recurring.stableIdentity,
                    revisionID: recurring.revisionID,
                    startsAt: recurring.startsAt,
                    endsAt: recurring.endsAt,
                    frequency: recurring.frequency,
                    occurrenceDay: recurring.occurrenceDay,
                    descriptionText: recurring.descriptionText,
                    amountMinorUnits: recurring.amountMinorUnits,
                    currencyCode: recurring.currencyCode,
                    minorUnitScale: recurring.minorUnitScale,
                    kind: recurring.kind,
                    category: recurring.category,
                    accountID: recurring.accountID
                )
                model.id = legacy.id
                context.insert(model)
            }
        }

        // SwiftData does not reliably include newly inserted occurrences in a
        // predicate fetch before they are saved. Persist the imported base
        // occurrence first so generation can see it and remain idempotent.
        try context.save()
        try RecurrenceGenerationServiceV2(context: context, calendar: calendar)
            .ensureCurrentWindow(now: .now, persist: false)

        for entry in source.paymentHistory {
            let periodKey = V2PeriodKey(date: entry.monthStart, calendar: calendar).rawValue
            let amountMinorUnits = MoneyV2Value(
                legacyDouble: entry.amount,
                currencyCode: "EUR",
                minorUnitScale: 2
            ).minorUnits
            let recurringTransactionID = entry.transactionID
            let transaction = try context.fetch(
                FetchDescriptor<MonthlyTransactionV2>(
                    predicate: #Predicate {
                        $0.recurringTransactionID == recurringTransactionID
                            && $0.periodKey == periodKey
                    }
                )
            ).first ?? context.fetch(
                FetchDescriptor<MonthlyTransactionV2>(
                    predicate: #Predicate { $0.id == recurringTransactionID }
                )
            ).first

            if let transaction {
                transaction.paidOrReceivedAmountMinorUnits = min(
                    transaction.scheduledAmountMinorUnits,
                    transaction.paidOrReceivedAmountMinorUnits + amountMinorUnits
                )
                transaction.status = transaction.paidOrReceivedAmountMinorUnits >= transaction.scheduledAmountMinorUnits
                    ? "paid"
                    : "projected"
            }

            let model = PaymentHistoryEntryV2(
                transactionID: transaction?.id ?? entry.transactionID,
                periodKey: periodKey,
                amountMinorUnits: amountMinorUnits,
                currencyCode: "EUR",
                paidAt: entry.paidAt,
                note: entry.note,
                accountID: entry.accountID,
                operationID: "legacy-payment::\(entry.id.uuidString)",
                effectID: "legacy-payment-effect::\(entry.id.uuidString)"
            )
            model.id = entry.id
            context.insert(model)
        }

        for movement in source.accountMovements {
            context.insert(AccountMovementV2(
                effectID: "legacy-account-movement::\(movement.id.uuidString)",
                operationID: "legacy-operation::\(movement.id.uuidString)",
                effectRole: movement.type,
                accountID: movement.accountID,
                relatedAccountID: movement.relatedAccountID,
                transactionID: movement.transactionID,
                amountMinorUnits: MoneyV2Value(legacyDouble: movement.amount, currencyCode: "EUR", minorUnitScale: 2).minorUnits,
                currencyCode: "EUR",
                occurredAt: movement.date,
                kind: movement.type
            ))
        }

        for account in source.creditAccounts {
            let model = CreditAccountV2(name: account.name, currencyCode: "EUR", now: account.createdAt)
            model.id = account.id
            model.currentBalanceMinorUnits = MoneyV2Value(legacyDouble: account.initialDebt, currencyCode: "EUR", minorUnitScale: 2).minorUnits
            context.insert(model)
        }
        for movement in source.creditMovements {
            context.insert(CreditMovementV2(
                effectID: "legacy-credit::\(movement.id.uuidString)",
                operationID: "legacy-credit-operation::\(movement.id.uuidString)",
                creditAccountID: movement.creditID,
                amountMinorUnits: MoneyV2Value(legacyDouble: movement.amount, currencyCode: "EUR", minorUnitScale: 2).minorUnits,
                currencyCode: "EUR",
                kind: movement.type,
                occurredAt: movement.date
            ))
        }

        for account in source.savingAccounts {
            let model = SavingAccountV2(name: account.name, currencyCode: "EUR", now: account.createdAt)
            model.id = account.id
            model.currentBalanceMinorUnits = MoneyV2Value(legacyDouble: account.initialAmount, currencyCode: "EUR", minorUnitScale: 2).minorUnits
            context.insert(model)
        }
        for movement in source.savingMovements {
            context.insert(SavingMovementV2(
                effectID: "legacy-saving::\(movement.id.uuidString)",
                operationID: "legacy-saving-operation::\(movement.id.uuidString)",
                savingAccountID: movement.savingID,
                amountMinorUnits: MoneyV2Value(legacyDouble: movement.amount, currencyCode: "EUR", minorUnitScale: 2).minorUnits,
                currencyCode: "EUR",
                kind: movement.type,
                occurredAt: movement.date
            ))
        }

        for planning in source.plannings {
            let model = PlanningV2(name: planning.name, status: planning.status, now: planning.createdAt)
            model.id = planning.id
            context.insert(model)
        }
        for item in source.planningItems {
            context.insert(PlanningItemV2(
                planningID: item.planningId,
                title: item.name,
                targetAmountMinorUnits: MoneyV2Value(legacyDouble: item.plannedAmount, currencyCode: "EUR", minorUnitScale: 2).minorUnits,
                currencyCode: "EUR"
            ))
        }
        for movement in source.planningMovements {
            context.insert(PlanningMovementV2(
                effectID: "legacy-planning::\(movement.id.uuidString)",
                operationID: "legacy-planning-operation::\(movement.id.uuidString)",
                planningID: movement.planningId,
                planningItemID: movement.itemId,
                amountMinorUnits: MoneyV2Value(legacyDouble: movement.amount, currencyCode: "EUR", minorUnitScale: 2).minorUnits,
                currencyCode: "EUR",
                occurredAt: movement.date,
                kind: movement.affectModeRawValue
            ))
        }

        for exclusion in source.exclusions {
            let periodKey = V2PeriodKey(date: exclusion.monthStart, calendar: calendar).rawValue
            context.insert(RecurrenceExclusionV2(
                exclusionIdentity: "legacy-exclusion::\(exclusion.transactionID.uuidString)::\(periodKey)::\(exclusion.occurrenceDay ?? 0)",
                periodKey: periodKey,
                occurrenceKey: "legacy:\(exclusion.transactionID.uuidString)::\(exclusion.occurrenceDay ?? 0)",
                transactionID: exclusion.transactionID
            ))
        }

        for entry in source.auditLogEntries {
            context.insert(AuditLogEntryV2(
                eventIdentity: "legacy-audit::\(entry.id.uuidString)",
                date: entry.date,
                action: entry.action,
                title: entry.title,
                details: entry.details,
                amountMinorUnits: MoneyV2Value(legacyDouble: entry.amount, currencyCode: "EUR", minorUnitScale: 2).minorUnits,
                balanceAfterMinorUnits: MoneyV2Value(legacyDouble: entry.balanceAfter, currencyCode: "EUR", minorUnitScale: 2).minorUnits,
                accountID: entry.accountID,
                relatedAccountID: entry.relatedAccountID,
                transactionID: entry.transactionID
            ))
        }

        try context.save()
    }

    private func periodOrCreate(periodKey: Int, calendar: Calendar) throws -> MonthlyPeriodV2 {
        if let period = try context.fetch(FetchDescriptor<MonthlyPeriodV2>(predicate: #Predicate { $0.periodKey == periodKey })).first {
            return period
        }
        let date = V2PeriodKey(rawValue: periodKey).startDate ?? .now
        let components = calendar.dateComponents([.year, .month], from: date)
        let period = MonthlyPeriodV2(periodKey: periodKey, year: components.year ?? 0, month: components.month ?? 0)
        context.insert(period)
        return period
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
