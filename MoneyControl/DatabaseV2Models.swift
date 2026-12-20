import Foundation
import SwiftData

/// Persistent models registered by SpendWiseSchemaV2 in the app and isolated tests.
@Model
final class MonthlyPeriodV2 {
    #Index<MonthlyPeriodV2>([\.id])
    @Attribute(.unique) var periodKey: Int
    var id: UUID
    var year: Int
    var month: Int
    var state: String
    var createdAt: Date
    var updatedAt: Date

    init(periodKey: Int, year: Int, month: Int, state: String = "open", now: Date = .now) {
        self.id = UUID()
        self.periodKey = periodKey
        self.year = year
        self.month = month
        self.state = state
        self.createdAt = now
        self.updatedAt = now
    }
}

@Model
final class RecurringTransactionV2 {
    @Attribute(.unique) var id: UUID
    var stableIdentity: String
    var revisionID: String
    var resumePeriodKey: Int?
    var startsAt: Date
    var endsAt: Date?
    var frequency: String
    var occurrenceDay: Int?
    var occurrenceWeekday: Int?
    var descriptionText: String
    var amountMinorUnits: Int64
    var currencyCode: String
    var minorUnitScale: Int
    var kind: String
    var category: String?
    var expenseName: String?
    var incomeDescription: String?
    var linkedCreditID: UUID?
    var linkedSavingID: UUID?
    var autoMarkPaidOnDay: Bool
    var customIconBrandName: String?
    var customIconBrandDomain: String?
    var customIconURL: String?
    var accountID: UUID?
    var status: String
    var budgetPeriodRule: String?
    var isAutomatic: Bool
    var createdAt: Date
    var updatedAt: Date

    init(
        stableIdentity: String,
        revisionID: String,
        startsAt: Date,
        endsAt: Date? = nil,
        frequency: String,
        occurrenceDay: Int? = nil,
        occurrenceWeekday: Int? = nil,
        descriptionText: String,
        amountMinorUnits: Int64,
        currencyCode: String,
        minorUnitScale: Int,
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
        status: String = "active",
        budgetPeriodRule: String? = nil,
        isAutomatic: Bool = false,
        now: Date = .now
    ) {
        self.id = UUID()
        self.stableIdentity = stableIdentity
        self.revisionID = revisionID
        self.startsAt = startsAt
        self.endsAt = endsAt
        self.frequency = frequency
        self.occurrenceDay = occurrenceDay
        self.occurrenceWeekday = occurrenceWeekday
        self.descriptionText = descriptionText
        self.amountMinorUnits = amountMinorUnits
        self.currencyCode = currencyCode
        self.minorUnitScale = minorUnitScale
        self.kind = kind
        self.category = category
        self.expenseName = expenseName
        self.incomeDescription = incomeDescription
        self.linkedCreditID = linkedCreditID
        self.linkedSavingID = linkedSavingID
        self.autoMarkPaidOnDay = autoMarkPaidOnDay
        self.customIconBrandName = customIconBrandName
        self.customIconBrandDomain = customIconBrandDomain
        self.customIconURL = customIconURL
        self.accountID = accountID
        self.status = status
        self.budgetPeriodRule = budgetPeriodRule
        self.isAutomatic = isAutomatic
        self.createdAt = now
        self.updatedAt = now
    }
}

@Model
final class MonthlyTransactionV2 {
    #Index<MonthlyTransactionV2>([\.periodKey, \.scheduledDate, \.id], [\.budgetPeriodKey], [\.id], [\.scheduledDate, \.status], [\.isIndividuallyModified, \.recurringTransactionID])
    @Attribute(.unique) var occurrenceIdentity: String
    var id: UUID
    var periodID: UUID
    var periodKey: Int
    var recurringTransactionID: UUID?
    var occurrenceKey: String
    var revisionID: String?
    var scheduledDate: Date
    var descriptionText: String
    var scheduledAmountMinorUnits: Int64
    var paidOrReceivedAmountMinorUnits: Int64
    var currencyCode: String
    var kind: String
    var status: String
    var category: String?
    var expenseName: String?
    var incomeDescription: String?
    var linkedCreditID: UUID?
    var linkedSavingID: UUID?
    var autoMarkPaidOnDay: Bool
    var customIconBrandName: String?
    var customIconBrandDomain: String?
    var customIconURL: String?
    var accountID: UUID?
    var budgetPeriodKey: Int?
    var operationID: String?
    var wholeMonthExpense: Bool?
    var isIndividuallyModified: Bool
    var isExcluded: Bool
    var isCancelled: Bool
    var isAutomatic: Bool
    var createdAt: Date
    var updatedAt: Date

    init(
        occurrenceIdentity: String,
        periodID: UUID,
        periodKey: Int,
        recurringTransactionID: UUID? = nil,
        occurrenceKey: String,
        revisionID: String? = nil,
        scheduledDate: Date,
        descriptionText: String,
        scheduledAmountMinorUnits: Int64,
        paidOrReceivedAmountMinorUnits: Int64 = 0,
        currencyCode: String,
        kind: String,
        status: String = "projected",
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
        budgetPeriodKey: Int? = nil,
        operationID: String? = nil,
        isIndividuallyModified: Bool = false,
        isExcluded: Bool = false,
        isCancelled: Bool = false,
        isAutomatic: Bool = false,
        now: Date = .now
    ) {
        self.occurrenceIdentity = occurrenceIdentity
        self.id = UUID()
        self.periodID = periodID
        self.periodKey = periodKey
        self.recurringTransactionID = recurringTransactionID
        self.occurrenceKey = occurrenceKey
        self.revisionID = revisionID
        self.scheduledDate = scheduledDate
        self.descriptionText = descriptionText
        self.scheduledAmountMinorUnits = scheduledAmountMinorUnits
        self.paidOrReceivedAmountMinorUnits = paidOrReceivedAmountMinorUnits
        self.currencyCode = currencyCode
        self.kind = kind
        self.status = status
        self.category = category
        self.expenseName = expenseName
        self.incomeDescription = incomeDescription
        self.linkedCreditID = linkedCreditID
        self.linkedSavingID = linkedSavingID
        self.autoMarkPaidOnDay = autoMarkPaidOnDay
        self.customIconBrandName = customIconBrandName
        self.customIconBrandDomain = customIconBrandDomain
        self.customIconURL = customIconURL
        self.accountID = accountID
        self.budgetPeriodKey = budgetPeriodKey
        self.operationID = operationID
        self.isIndividuallyModified = isIndividuallyModified
        self.isExcluded = isExcluded
        self.isCancelled = isCancelled
        self.isAutomatic = isAutomatic
        self.createdAt = now
        self.updatedAt = now
    }
}

@Model
final class MonthlySummaryV2 {
    @Attribute(.unique) var periodKey: Int
    var id: UUID
    var periodID: UUID
    var cashMovementMinorUnits: Int64?
    var openingBalanceMinorUnits: Int64
    var projectedIncomeMinorUnits: Int64
    var receivedIncomeMinorUnits: Int64
    var projectedExpensesMinorUnits: Int64
    var paidExpensesMinorUnits: Int64
    var unpaidExpensesMinorUnits: Int64
    var needsMinorUnits: Int64
    var wantsMinorUnits: Int64
    var savingsAndDebtMinorUnits: Int64
    var projectedClosingBalanceMinorUnits: Int64
    var actualClosingBalanceMinorUnits: Int64?
    var calculationVersion: Int
    var isDirty: Bool
    var lastUpdatedAt: Date

    init(periodKey: Int, periodID: UUID, now: Date = .now) {
        self.periodKey = periodKey
        self.id = UUID()
        self.periodID = periodID
        self.openingBalanceMinorUnits = 0
        self.projectedIncomeMinorUnits = 0
        self.receivedIncomeMinorUnits = 0
        self.projectedExpensesMinorUnits = 0
        self.paidExpensesMinorUnits = 0
        self.unpaidExpensesMinorUnits = 0
        self.needsMinorUnits = 0
        self.wantsMinorUnits = 0
        self.savingsAndDebtMinorUnits = 0
        self.projectedClosingBalanceMinorUnits = 0
        self.actualClosingBalanceMinorUnits = nil
        self.calculationVersion = 1
        self.isDirty = true
        self.lastUpdatedAt = now
    }
}

@Model
final class SpendAccountV2 {
    @Attribute(.unique) var id: UUID
    var name: String
    var iconName: String
    var colorName: String
    var customIconBrandName: String?
    var customIconBrandDomain: String?
    var customIconURL: String?
    var currencyCode: String
    var minorUnitScale: Int
    var initialBalanceMinorUnits: Int64
    var currentBalanceMinorUnits: Int64
    var isPrimary: Bool
    var balanceVersion: Int
    var balanceUpdatedAt: Date

    init(
        name: String,
        currencyCode: String,
        minorUnitScale: Int,
        iconName: String = "wallet.pass",
        colorName: String = "blue",
        initialBalanceMinorUnits: Int64 = 0,
        currentBalanceMinorUnits: Int64? = nil,
        isPrimary: Bool = false,
        now: Date = .now
    ) {
        self.id = UUID()
        self.name = name
        self.iconName = iconName
        self.colorName = colorName
        self.currencyCode = currencyCode
        self.minorUnitScale = minorUnitScale
        self.initialBalanceMinorUnits = initialBalanceMinorUnits
        self.currentBalanceMinorUnits = currentBalanceMinorUnits ?? initialBalanceMinorUnits
        self.isPrimary = isPrimary
        self.balanceVersion = 1
        self.balanceUpdatedAt = now
    }
}

@Model
final class AccountMovementV2 {
    #Index<AccountMovementV2>([\.transactionID], [\.accountID, \.occurredAt])
    @Attribute(.unique) var effectID: String
    var operationID: String
    var effectRole: String
    var accountID: UUID
    var relatedAccountID: UUID?
    var transactionID: UUID?
    var amountMinorUnits: Int64
    var currencyCode: String
    var occurredAt: Date
    var kind: String
    var note: String?
    var createdAt: Date

    init(
        effectID: String,
        operationID: String,
        effectRole: String,
        accountID: UUID,
        relatedAccountID: UUID? = nil,
        transactionID: UUID? = nil,
        amountMinorUnits: Int64,
        currencyCode: String,
        occurredAt: Date,
        kind: String,
        note: String? = nil,
        createdAt: Date = .now
    ) {
        self.effectID = effectID
        self.operationID = operationID
        self.effectRole = effectRole
        self.accountID = accountID
        self.relatedAccountID = relatedAccountID
        self.transactionID = transactionID
        self.amountMinorUnits = amountMinorUnits
        self.currencyCode = currencyCode
        self.occurredAt = occurredAt
        self.kind = kind
        self.note = note
        self.createdAt = createdAt
    }
}

@Model
final class CreditAccountV2 {
    @Attribute(.unique) var id: UUID
    var name: String
    var currencyCode: String
    var currentBalanceMinorUnits: Int64
    var details: String?
    var creditType: String
    var creditLimitMinorUnits: Int64?
    var status: String
    var balanceVersion: Int
    var balanceUpdatedAt: Date

    init(
        name: String,
        currencyCode: String,
        details: String? = nil,
        creditType: String = "creditCard",
        creditLimitMinorUnits: Int64? = nil,
        status: String = "active",
        now: Date = .now
    ) {
        self.id = UUID()
        self.name = name
        self.currencyCode = currencyCode
        self.currentBalanceMinorUnits = 0
        self.details = details
        self.creditType = creditType
        self.creditLimitMinorUnits = creditLimitMinorUnits
        self.status = status
        self.balanceVersion = 1
        self.balanceUpdatedAt = now
    }
}

@Model
final class SavingAccountV2 {
    @Attribute(.unique) var id: UUID
    var name: String
    var currencyCode: String
    var currentBalanceMinorUnits: Int64
    var details: String?
    var targetAmountMinorUnits: Int64?
    var status: String
    var balanceVersion: Int
    var balanceUpdatedAt: Date

    init(
        name: String,
        currencyCode: String,
        details: String? = nil,
        targetAmountMinorUnits: Int64? = nil,
        status: String = "active",
        now: Date = .now
    ) {
        self.id = UUID()
        self.name = name
        self.currencyCode = currencyCode
        self.currentBalanceMinorUnits = 0
        self.details = details
        self.targetAmountMinorUnits = targetAmountMinorUnits
        self.status = status
        self.balanceVersion = 1
        self.balanceUpdatedAt = now
    }
}

@Model
final class PlanningV2 {
    @Attribute(.unique) var id: UUID
    var name: String
    var status: String
    var type: String?
    var totalBudgetMinorUnits: Int64?
    var startDate: Date?
    var endDate: Date?
    var createdAt: Date
    var updatedAt: Date

    init(name: String, status: String = "open", now: Date = .now) {
        self.id = UUID()
        self.name = name
        self.status = status
        self.createdAt = now
        self.updatedAt = now
    }
}

@Model
final class PlanningItemTypeV2 {
    @Attribute(.unique) var id: UUID
    var planningID: UUID
    var name: String
    var icon: String?
    var colorIdentifier: String?
    var isCustom: Bool
    var createdAt: Date

    init(id: UUID = UUID(), planningID: UUID, name: String, icon: String? = nil,
         colorIdentifier: String? = nil, isCustom: Bool, createdAt: Date = .now) {
        self.id = id
        self.planningID = planningID
        self.name = name
        self.icon = icon
        self.colorIdentifier = colorIdentifier
        self.isCustom = isCustom
        self.createdAt = createdAt
    }
}

@Model
final class PlanningItemV2 {
    #Index<PlanningItemV2>([\.planningID, \.sortOrder, \.createdAt, \.id], [\.itemTypeID])
    @Attribute(.unique) var id: UUID
    var planningID: UUID
    var itemTypeID: UUID?
    var details: String?
    var icon: String?
    var colorIdentifier: String?
    var sortOrder: Double?
    var createdAt: Date?
    var title: String
    var targetAmountMinorUnits: Int64
    var currencyCode: String
    var status: String

    init(
        planningID: UUID,
        title: String,
        targetAmountMinorUnits: Int64,
        currencyCode: String,
        status: String = "open"
    ) {
        self.id = UUID()
        self.planningID = planningID
        self.title = title
        self.targetAmountMinorUnits = targetAmountMinorUnits
        self.currencyCode = currencyCode
        self.status = status
    }
}

@Model
final class PlanningMovementV2 {
    #Index<PlanningMovementV2>([\.planningID, \.occurredAt, \.effectID], [\.planningItemID, \.occurredAt], [\.accountEffectID], [\.savingEffectID])
    @Attribute(.unique) var effectID: String
    var operationID: String
    var planningID: UUID
    var planningItemID: UUID?
    var amountMinorUnits: Int64
    var currencyCode: String
    var occurredAt: Date
    var title: String?
    var note: String?
    var accountID: UUID?
    var savingID: UUID?
    var accountEffectID: String?
    var savingEffectID: String?
    var kind: String

    init(
        effectID: String,
        operationID: String,
        planningID: UUID,
        planningItemID: UUID? = nil,
        amountMinorUnits: Int64,
        currencyCode: String,
        occurredAt: Date,
        kind: String
    ) {
        self.effectID = effectID
        self.operationID = operationID
        self.planningID = planningID
        self.planningItemID = planningItemID
        self.amountMinorUnits = amountMinorUnits
        self.currencyCode = currencyCode
        self.occurredAt = occurredAt
        self.kind = kind
    }
}

@Model
final class CreditMovementV2 {
    #Index<CreditMovementV2>([\.occurredAt], [\.creditAccountID, \.occurredAt, \.effectID])
    @Attribute(.unique) var effectID: String
    var operationID: String
    var creditAccountID: UUID
    var amountMinorUnits: Int64
    var currencyCode: String
    var kind: String
    var note: String?
    var expenseName: String?
    var expenseCategory: String?
    var occurredAt: Date

    init(
        effectID: String,
        operationID: String,
        creditAccountID: UUID,
        amountMinorUnits: Int64,
        currencyCode: String,
        kind: String,
        note: String? = nil,
        occurredAt: Date
    ) {
        self.effectID = effectID
        self.operationID = operationID
        self.creditAccountID = creditAccountID
        self.amountMinorUnits = amountMinorUnits
        self.currencyCode = currencyCode
        self.kind = kind
        self.note = note
        self.occurredAt = occurredAt
    }
}

@Model
final class SavingMovementV2 {
    #Index<SavingMovementV2>([\.occurredAt], [\.savingAccountID, \.occurredAt, \.effectID])
    @Attribute(.unique) var effectID: String
    var operationID: String
    var savingAccountID: UUID
    var amountMinorUnits: Int64
    var currencyCode: String
    var kind: String
    var note: String?
    var occurredAt: Date

    init(
        effectID: String,
        operationID: String,
        savingAccountID: UUID,
        amountMinorUnits: Int64,
        currencyCode: String,
        kind: String,
        note: String? = nil,
        occurredAt: Date
    ) {
        self.effectID = effectID
        self.operationID = operationID
        self.savingAccountID = savingAccountID
        self.amountMinorUnits = amountMinorUnits
        self.currencyCode = currencyCode
        self.kind = kind
        self.note = note
        self.occurredAt = occurredAt
    }
}

@Model
final class RecurrenceGenerationMarkerV2 {
    @Attribute(.unique) var scopeKey: String
    var lastCompletedPeriodKey: Int?
    var updatedAt: Date

    init(scopeKey: String = "default", lastCompletedPeriodKey: Int? = nil, now: Date = .now) {
        self.scopeKey = scopeKey
        self.lastCompletedPeriodKey = lastCompletedPeriodKey
        self.updatedAt = now
    }
}

@Model
final class PaymentHistoryEntryV2 {
    #Index<PaymentHistoryEntryV2>([\.transactionID], [\.effectID])
    @Attribute(.unique) var id: UUID
    var transactionID: UUID
    var periodKey: Int
    var amountMinorUnits: Int64
    var currencyCode: String
    var paidAt: Date
    var note: String?
    var accountID: UUID?
    // A deleted account intentionally has no live posting to recreate on restore.
    var postingRetired: Bool?
    var operationID: String
    var effectID: String
    var createdAt: Date

    init(
        transactionID: UUID,
        periodKey: Int,
        amountMinorUnits: Int64,
        currencyCode: String,
        paidAt: Date,
        note: String? = nil,
        accountID: UUID? = nil,
        operationID: String,
        effectID: String,
        now: Date = .now
    ) {
        self.id = UUID()
        self.transactionID = transactionID
        self.periodKey = periodKey
        self.amountMinorUnits = amountMinorUnits
        self.currencyCode = currencyCode
        self.paidAt = paidAt
        self.note = note
        self.accountID = accountID
        self.operationID = operationID
        self.effectID = effectID
        self.createdAt = now
    }
}

@Model
final class RecurrenceExclusionV2 {
    @Attribute(.unique) var exclusionIdentity: String
    var id: UUID
    var recurringTransactionID: UUID?
    var transactionID: UUID?
    var periodKey: Int
    var occurrenceKey: String
    var reason: String?
    var status: String
    var createdAt: Date
    var updatedAt: Date

    init(
        exclusionIdentity: String,
        periodKey: Int,
        occurrenceKey: String,
        recurringTransactionID: UUID? = nil,
        transactionID: UUID? = nil,
        reason: String? = nil,
        status: String = "excluded",
        now: Date = .now
    ) {
        self.exclusionIdentity = exclusionIdentity
        self.id = UUID()
        self.recurringTransactionID = recurringTransactionID
        self.transactionID = transactionID
        self.periodKey = periodKey
        self.occurrenceKey = occurrenceKey
        self.reason = reason
        self.status = status
        self.createdAt = now
        self.updatedAt = now
    }
}

@Model
final class AuditLogEntryV2 {
    #Index<AuditLogEntryV2>([\.transactionID], [\.date])
    @Attribute(.unique) var eventIdentity: String
    @Attribute(.unique) var id: UUID
    var date: Date
    var action: String
    var title: String
    var details: String?
    var note: String?
    var amountMinorUnits: Int64?
    var balanceAfterMinorUnits: Int64?
    var accountID: UUID?
    var relatedAccountID: UUID?
    var transactionID: UUID?
    var paymentHistoryID: UUID?
    var creditID: UUID?
    var savingID: UUID?
    var operationID: String?

    init(
        eventIdentity: String,
        date: Date,
        action: String,
        title: String,
        details: String? = nil,
        note: String? = nil,
        amountMinorUnits: Int64? = nil,
        balanceAfterMinorUnits: Int64? = nil,
        accountID: UUID? = nil,
        relatedAccountID: UUID? = nil,
        transactionID: UUID? = nil,
        paymentHistoryID: UUID? = nil,
        creditID: UUID? = nil,
        savingID: UUID? = nil,
        operationID: String? = nil
    ) {
        self.eventIdentity = eventIdentity
        self.id = UUID()
        self.date = date
        self.action = action
        self.title = title
        self.details = details
        self.note = note
        self.amountMinorUnits = amountMinorUnits
        self.balanceAfterMinorUnits = balanceAfterMinorUnits
        self.accountID = accountID
        self.relatedAccountID = relatedAccountID
        self.transactionID = transactionID
        self.paymentHistoryID = paymentHistoryID
        self.creditID = creditID
        self.savingID = savingID
        self.operationID = operationID
    }
}

nonisolated enum V2OccurrenceIdentity {
    static func occurrenceIdentity(stableIdentity: String, occurrenceToken: String) -> String {
        "\(stableIdentity)::\(occurrenceToken)"
    }

    static func occurrenceKey(stableIdentity: String, occurrenceToken: String) -> String {
        occurrenceIdentity(stableIdentity: stableIdentity, occurrenceToken: occurrenceToken)
    }
}
