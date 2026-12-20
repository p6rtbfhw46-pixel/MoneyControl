import Foundation
import Observation
import SwiftData

/// V2 read model for the current-account screen.
/// It consumes only the selected period, its persisted summary, and referenced balances.
@MainActor
@Observable
final class CurrentAccountV2ViewModel {
    private let context: ModelContext
    private let repository: CurrentAccountV2Repository

    private var pageSize = 200
    private var nextOffset = 0
    private var selectedKind: String?
    private var selectedStatus: String?
    private var summaryFilter: CurrentAccountV2Filter?
    private var listIndex: CurrentAccountV2Repository.ListIndex?
    private var listOrder: CurrentAccountSortOrder?
    private var listFilter = CurrentAccountV2Filter()
    var expenseTypes: [ExpenseTypePoint] { listIndex?.expenseTypes ?? [] }
    private(set) var filteredUnpaidExpenses: Double?

    private(set) var periodKey: Int?
    private(set) var snapshot: CurrentAccountV2Snapshot?
    private(set) var remainingCalculation: MonthRemainingCalculation?
    private(set) var presentation: CurrentAccountV2DisplayState?
    private(set) var isLoading = false
    private(set) var lastError: Error?

    init(context: ModelContext) {
        self.context = context
        self.repository = CurrentAccountV2Repository(context: context)
    }

    func reload(
        periodKey: Int,
        transactionLimit: Int = 200,
        transactionOffset: Int = 0,
        kind: String? = nil,
        status: String? = nil,
        summaryFilter: CurrentAccountV2Filter? = nil,
        order: CurrentAccountSortOrder? = nil,
        filter: CurrentAccountV2Filter? = nil
    ) {
        let filter = filter ?? CurrentAccountV2Filter()
        isLoading = true
        lastError = nil

        do {
            listOrder = order
            listFilter = filter
            listIndex = try order.map {
                try repository.listIndex(periodKey: periodKey, kind: kind, status: status, order: $0, filter: filter)
            }
            snapshot = try repository.load(
                periodKey: periodKey,
                transactionLimit: transactionLimit,
                transactionOffset: transactionOffset,
                kind: kind,
                status: status, listIndex: listIndex
            )
            self.summaryFilter = summaryFilter
            let scope = snapshot?.currencyScope
            let unpaidFilter = scope == nil ? summaryFilter : (summaryFilter ?? .init())
            let unpaid = try unpaidFilter.map { try repository.unpaidExpenses(periodKey: periodKey, filter: $0, currency: scope) }
            let account = snapshot?.accountBalances.first
            filteredUnpaidExpenses = unpaid.map {
                NSDecimalNumber(decimal: MoneyV2Value(minorUnits: $0, currencyCode: account?.currencyCode ?? "EUR",
                    minorUnitScale: account?.minorUnitScale ?? 2).decimalValue).doubleValue
            }
            remainingCalculation = try snapshot.flatMap {
                try repository.remainingCalculation(for: $0, filter: summaryFilter, filteredUnpaid: unpaid)
            }
            pageSize = max(1, transactionLimit)
            nextOffset = max(0, transactionOffset) + (snapshot?.transactions.count ?? 0)
            selectedKind = kind
            selectedStatus = status
            self.periodKey = periodKey
            let scale = snapshot?.accountBalances.first?.minorUnitScale ?? 2
            presentation = snapshot.map { CurrentAccountV2DisplayState(snapshot: $0, minorUnitScale: scale) }
        } catch {
            filteredUnpaidExpenses = nil
            remainingCalculation = nil
            snapshot = nil
            presentation = nil
            lastError = error
        }

        isLoading = false
    }

    func loadNextPage() {
        guard let current = snapshot, nextOffset < current.matchingTransactionCount else { return }
        do {
            let page = try repository.load(periodKey: current.periodKey, transactionLimit: pageSize,
                transactionOffset: nextOffset, kind: selectedKind, status: selectedStatus, listIndex: listIndex)
            nextOffset = page.transactions.isEmpty ? page.matchingTransactionCount : nextOffset + page.transactions.count
            let existing = Set(current.transactions.map(\.id))
            let combined = CurrentAccountV2Snapshot(periodKey: page.periodKey,
                transactions: current.transactions + page.transactions.filter { !existing.contains($0.id) },
                matchingTransactionCount: page.matchingTransactionCount, summary: page.summary,
                accountBalances: page.accountBalances)
            snapshot = combined
            presentation = CurrentAccountV2DisplayState(snapshot: combined, minorUnitScale: page.accountBalances.first?.minorUnitScale ?? 2)
        } catch {
            lastError = error
        }
    }

    func loadCalendarMonth(_ key: Int) async {
        while let current = snapshot, current.periodKey == key,
              nextOffset < current.matchingTransactionCount && !Task.isCancelled {
            let previousOffset = nextOffset
            loadNextPage()
            guard nextOffset > previousOffset else { return }
            await Task.yield()
        }
    }

    /// Records a payment through the V2 atomic command service and refreshes the selected period.
    /// The caller must pass the stable V2 transaction and account identifiers.
    @discardableResult
    func recordPayment(
        transactionID: UUID,
        accountID: UUID,
        amountMinorUnits: Int64,
        operationID: String,
        effectID: String,
        occurredAt: Date = .now
    ) -> Bool {
        do {
            try PaymentServiceV2(context: context).recordPayment(
                transactionID: transactionID,
                accountID: accountID,
                amountMinorUnits: amountMinorUnits,
                operationID: operationID,
                effectID: effectID,
                occurredAt: occurredAt
            )
            if let periodKey {
                reload(periodKey: periodKey, transactionLimit: pageSize, kind: selectedKind, status: selectedStatus, summaryFilter: summaryFilter, order: listOrder, filter: listFilter)
            }
            return true
        } catch {
            lastError = error
            return false
        }
    }

    @discardableResult
    func reverseLatestPayment(transactionID: UUID, periodKey: Int) -> Bool {
        do {
            var descriptor = FetchDescriptor<PaymentHistoryEntryV2>(
                predicate: #Predicate {
                    $0.transactionID == transactionID && $0.periodKey == periodKey
                },
                sortBy: [SortDescriptor(\.paidAt, order: .reverse)]
            )
            descriptor.fetchLimit = 1
            guard let history = try context.fetch(descriptor).first else {
                return false
            }
            try MonthlyTransactionServiceV2(context: context).reversePayment(effectID: history.effectID)
            reload(periodKey: periodKey, transactionLimit: pageSize, kind: selectedKind, status: selectedStatus, summaryFilter: summaryFilter, order: listOrder, filter: listFilter)
            return true
        } catch {
            lastError = error
            return false
        }
    }

    @discardableResult
    func deleteTransaction(transactionID: UUID, periodKey: Int) -> Bool {
        do {
            try MonthlyTransactionServiceV2(context: context).delete(transactionID: transactionID)
            reload(periodKey: periodKey, transactionLimit: pageSize, kind: selectedKind, status: selectedStatus, summaryFilter: summaryFilter, order: listOrder, filter: listFilter)
            return true
        } catch {
            lastError = error
            return false
        }
    }

    /// Updates a materialized V2 occurrence by stable UUID. The original UI
    /// should pass this identifier from `CurrentAccountV2DisplayRow` instead
    /// of resolving a V1 transaction by title or date.
    @discardableResult
    func updateTransaction(
        transactionID: UUID,
        description: String,
        amountMinorUnits: Int64,
        kind: String,
        category: String?,
        scheduledDate: Date,
        accountID: UUID?
    ) -> Bool {
        do {
            try MonthlyTransactionServiceV2(context: context).update(
                transactionID: transactionID,
                description: description,
                amountMinorUnits: amountMinorUnits,
                kind: kind,
                category: category,
                scheduledDate: scheduledDate,
                accountID: accountID
            )
            if let periodKey {
                reload(periodKey: periodKey, transactionLimit: pageSize, kind: selectedKind, status: selectedStatus, summaryFilter: summaryFilter, order: listOrder, filter: listFilter)
            }
            return true
        } catch {
            lastError = error
            return false
        }
    }

    func editorRequest(transactionID: UUID) throws -> V2TransactionEditorRequest {
        guard let snapshot = snapshot,
              let transaction = snapshot.transactions.first(where: { $0.id == transactionID }) else {
            throw CurrentAccountV2ViewModelError.transactionNotFound(transactionID)
        }
        let account = snapshot.accountBalances.first(where: { $0.id == transaction.accountID })
        let recurring = try transaction.recurringTransactionID.flatMap { id in
            try fetchRecurringTransaction(id: id)
        }
        return V2TransactionEditorRequest(
            wholeMonthExpense: transaction.isFlexible,
            transactionID: transaction.id,
            recurringTransactionID: recurring?.id,
            mode: transaction.kind.lowercased() == "income" ? .income : .expense,
            periodKey: snapshot.periodKey,
            title: transaction.descriptionText,
            amountMinorUnits: transaction.scheduledAmountMinorUnits,
            paidAmountMinorUnits: transaction.paidOrReceivedAmountMinorUnits,
            budgetPeriodKey: transaction.budgetPeriodKey,
            currencyCode: account?.currencyCode ?? "EUR",
            minorUnitScale: account?.minorUnitScale ?? 2,
            kind: transaction.kind,
            category: transaction.category,
            expenseName: transaction.expenseName,
            incomeDescription: transaction.incomeDescription,
            linkedCreditID: transaction.linkedCreditID,
            linkedSavingID: transaction.linkedSavingID,
            autoMarkPaidOnDay: transaction.autoMarkPaidOnDay,
            customIconBrandName: transaction.customIconBrandName,
            customIconBrandDomain: transaction.customIconBrandDomain,
            customIconURL: transaction.customIconURL,
            scheduledDate: transaction.scheduledDate,
            paymentDate: transaction.scheduledDate,
            accountID: transaction.accountID,
            frequency: recurring?.frequency ?? "monthly",
            occurrenceDay: recurring?.occurrenceDay,
            occurrenceWeekday: recurring?.occurrenceWeekday,
            endsAt: recurring?.endsAt
        )
    }

    func paymentRequest(
        transactionID: UUID,
        accountID: UUID,
        amountMinorUnits: Int64 = 0,
        occurredAt: Date = .now
    ) throws -> V2PaymentEditorRequest {
        guard let snapshot = snapshot,
              let transaction = snapshot.transactions.first(where: { $0.id == transactionID }),
              let account = snapshot.accountBalances.first(where: { $0.id == accountID }) else {
            throw CurrentAccountV2ViewModelError.transactionNotFound(transactionID)
        }
        let remaining = max(0, transaction.scheduledAmountMinorUnits - transaction.paidOrReceivedAmountMinorUnits)
        let initialAmount = amountMinorUnits > 0 ? amountMinorUnits : remaining
        let token = "\(transactionID.uuidString)::\(occurredAt.timeIntervalSince1970)::\(initialAmount)"
        var historyDescriptor = FetchDescriptor<PaymentHistoryEntryV2>(
            predicate: #Predicate { $0.transactionID == transactionID },
            sortBy: [SortDescriptor(\.paidAt, order: .reverse)]
        )
        historyDescriptor.fetchLimit = 1
        let latestEffectID = try context.fetch(historyDescriptor).first?.effectID
        return V2PaymentEditorRequest(
            transactionID: transactionID,
            accountID: accountID,
            operationID: "current-account-payment::\(token)",
            effectID: "payment::\(token)",
            currencyCode: account.currencyCode,
            minorUnitScale: account.minorUnitScale,
            remainingAmountMinorUnits: remaining,
            initialAmountMinorUnits: initialAmount,
            paidAmountMinorUnits: transaction.paidOrReceivedAmountMinorUnits,
            title: transaction.descriptionText,
            expenseName: transaction.expenseName,
            brandIconURL: transaction.customIconURL,
            brandDomain: transaction.customIconBrandDomain,
            savingDestinationName: transaction.linkedSavingName,
            incomeDescription: transaction.incomeDescription,
            scheduledDate: transaction.scheduledDate,
            latestEffectID: latestEffectID
        )
    }

    private func fetchRecurringTransaction(id: UUID) throws -> RecurringTransactionV2? {
        var descriptor = FetchDescriptor<RecurringTransactionV2>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    @discardableResult
    func excludeRecurringTransaction(transactionID: UUID, periodKey: Int, reason: String? = nil) -> Bool {
        do {
            var descriptor = FetchDescriptor<MonthlyTransactionV2>(
                predicate: #Predicate {
                    $0.id == transactionID && $0.periodKey == periodKey
                }
            )
            descriptor.fetchLimit = 1
            guard let transaction = try context.fetch(descriptor).first else {
                return false
            }
            try RecurrenceExclusionServiceV2(context: context).exclude(
                occurrenceIdentity: transaction.occurrenceIdentity,
                periodKey: periodKey,
                recurringTransactionID: transaction.recurringTransactionID,
                transactionID: transaction.id,
                reason: reason
            )
            reload(periodKey: periodKey, transactionLimit: pageSize, kind: selectedKind, status: selectedStatus, summaryFilter: summaryFilter, order: listOrder, filter: listFilter)
            return true
        } catch {
            lastError = error
            return false
        }
    }
}

enum CurrentAccountV2ViewModelError: Error, Equatable {
    case transactionNotFound(UUID)
}
