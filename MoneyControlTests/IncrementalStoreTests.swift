import Foundation
import SwiftData
import Testing
@testable import MoneyControl

@MainActor
struct IncrementalStoreTests {
    private func makeContainer() throws -> ModelContainer {
        try ModelContainer(for: MoneyTransaction.self, ExpensePayment.self, RecurrenceExclusion.self,
            MonthlyProjection.self, ProjectionWindowState.self, SpendAccount.self, AccountMovement.self, CreditAccount.self,
            CreditMovement.self, SavingAccount.self, SavingMovement.self,
            PlanningItem.self, PlanningMovement.self, PaymentHistoryEntry.self, AuditLogEntry.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true))
    }

    @Test func saveMoveReverseAndRollback() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let observer = LedgerMaintenance(context: context)
        defer { withExtendedLifetime(observer) {} }
        let first = SpendAccount(name: "A", initialBalance: 100)
        let second = SpendAccount(name: "B", initialBalance: 50)
        let entry = AccountMovement(accountID: first.id, type: "adjustment", amount: -30, note: "")
        let credit = CreditAccount(name: "C", type: "card", initialDebt: 80)
        let saving = SavingAccount(name: "S", initialAmount: 10)
        let payment = CreditMovement(creditID: credit.id, date: Date(), type: "payment", amount: 25, note: "")
        let deposit = SavingMovement(savingID: saving.id, date: Date(), type: "deposit", amount: 25, note: "")
        context.insert(first)
        context.insert(second)
        context.insert(entry)
        context.insert(credit)
        context.insert(saving)
        context.insert(payment)
        context.insert(deposit)
        try context.save()
        #expect(first.persistedBalance == 70)
        #expect(credit.persistedBalance == 55)
        #expect(saving.persistedBalance == 35)
        entry.accountID = second.id
        try context.save()
        #expect(first.persistedBalance == 100)
        #expect(second.persistedBalance == 20)
        entry.amount = 99
        #expect(second.currentBalance(with: [entry]) == 149)
        context.rollback()
        #expect(second.currentBalance(with: [entry]) == 20)
        context.delete(entry)
        context.delete(payment)
        context.delete(deposit)
        try context.save()
        #expect(second.persistedBalance == 50)
        #expect(credit.persistedBalance == 80)
        #expect(saving.persistedBalance == 10)
    }

    @Test func monthlyParityAndSelectiveInvalidation() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let observer = LedgerMaintenance(context: context)
        defer { withExtendedLifetime(observer) {} }
        let start = Date.monthStart(month: 8, year: 2026)
        let month = start.nextMonthStart
        let weekly = MoneyTransaction(title: "W", day: 1, monthStart: month, amount: 20,
            kind: TransactionKind.expense.rawValue, recurrenceType: RecurrenceType.weekly.rawValue)
        let income = MoneyTransaction(title: "I", day: 1, monthStart: start, amount: 900,
            kind: TransactionKind.income.rawValue, budgetAllocationType: BudgetAllocation.nextMonth.rawValue)
        let days = weekly.occurrenceDays(in: month)
        let partial = ExpensePayment(transactionID: weekly.id, monthStart: month, amountPaid: 5, occurrenceDay: days[0])
        let skip = RecurrenceExclusion(transactionID: weekly.id, monthStart: month, occurrenceDay: days[1])
        context.insert(weekly)
        context.insert(income)
        context.insert(partial)
        context.insert(skip)
        try context.save()
        let projection = try MonthlyStore.materialize(month, in: context)
        _ = try MonthlyStore.materialize(start, in: context)
        try context.save()
        #expect(projection.summary.income == 900)
        #expect(projection.summary.unpaidExpenses == Double(days.count - 1) * 20 - 5)
        let rows = try projection.occurrences()
        #expect(rows.count == days.count - 1)
        #expect(Set(rows.map(\.day)).count == rows.count)
        #expect(rows.first?.paid == 5)
        partial.amountPaid = 12
        try context.save()
        #expect(try MonthlyStore.lookup(month, in: context) == nil)
        #expect(try MonthlyStore.lookup(start, in: context) != nil)
        let revised = try MonthlyStore.materialize(month, in: context)
        #expect(revised.summary.unpaidExpenses == Double(days.count - 1) * 20 - 12)
        try context.save()
        context.insert(RecurrenceExclusion(transactionID: income.id, monthStart: start))
        try context.save()
        #expect(try MonthlyStore.lookup(month, in: context) == nil)
        #expect(try MonthlyStore.materialize(month, in: context).summary.income == 0)
    }
    @Test func planningAndTransferAreCountedOnce() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let observer = LedgerMaintenance(context: context)
        defer { withExtendedLifetime(observer) {} }
        let first = SpendAccount(name: "A", initialBalance: 200)
        let second = SpendAccount(name: "B", initialBalance: 0)
        let item = PlanningItem(planningId: UUID(), name: "P", plannedAmount: 100)
        context.insert(item)
        context.insert(first)
        context.insert(second)
        let outgoing = AccountMovement(accountID: first.id, relatedAccountID: second.id,
            type: "transfer", amount: -40, note: "")
        let incoming = AccountMovement(accountID: second.id, relatedAccountID: first.id,
            type: "transfer", amount: 40, note: "")
        context.insert(outgoing)
        context.insert(incoming)
        try context.save()
        #expect(first.persistedBalance == 160)
        #expect(second.persistedBalance == 40)
        let date = Date.monthStart(month: 8, year: 2026)
        let draft = PlanningMovementDraft(item: item, planning: nil, movement: nil, title: "P",
            amount: 30, date: date, note: "", affectMode: .account, accountID: first.id, savingID: nil)
        PlanningMovementWriter.save(draft, modelContext: context, spendAccounts: [first, second],
            accountMovements: [outgoing, incoming], savingAccounts: [], savingMovements: [])
        try context.save()
        #expect(first.persistedBalance == 130)
        #expect(try context.fetchCount(FetchDescriptor<PlanningMovement>()) == 1)
        #expect(try context.fetchCount(FetchDescriptor<PaymentHistoryEntry>()) == 1)
        let summary = try MonthlyStore.materialize(date, in: context).summary
        #expect(summary.expenses == 30)
        #expect(summary.unpaidExpenses == 0)
    }

    @Test func historicalScaleAndStablePages() throws {
        for size in [250, 1500] {
            let container = try makeContainer()
            let context = container.mainContext
            let observer = LedgerMaintenance(context: context)
            defer { withExtendedLifetime(observer) {} }
            let account = SpendAccount(name: "A", initialBalance: 0)
            context.insert(account)
            let base = Date.monthStart(month: 1, year: 2020)
            for i in 0..<size {
                let date = Calendar.current.date(byAdding: .month, value: i % 60, to: base)!
                context.insert(AccountMovement(accountID: account.id, date: date, type: "adjustment", amount: 1, note: ""))
                context.insert(MoneyTransaction(title: "E", day: 1, monthStart: date, amount: 2,
                    kind: TransactionKind.expense.rawValue))
            }
            try context.save()
            let clock = ContinuousClock()
            let startup = try clock.measure { try PersistedBalanceMaintenance.reconcileAll(in: context) }
            let switchMonth = try clock.measure {
                for index in 0..<12 {
                    let date = Calendar.current.date(byAdding: .month, value: index, to: base)!
                    let projection = try MonthlyStore.materialize(date, in: context)
                    #expect(projection.expenses == Double((size + 59 - index) / 60) * 2)
                }
                try context.save()
            }
            let cached = try clock.measure {
                for index in 0..<12 {
                    let date = Calendar.current.date(byAdding: .month, value: index, to: base)!
                    _ = try MonthlyStore.materialize(date, in: context)
                }
            }
            let save = try clock.measure {
                context.insert(AccountMovement(accountID: account.id, type: "adjustment", amount: 1, note: ""))
                try context.save()
            }
            print("SpendWise rows=\(size) reconcile=\(startup) cold12=\(switchMonth) warm12=\(cached) save=\(save)")
            #expect(account.persistedBalance == Double(size + 1))
            var previous: [UUID] = []
            for limit in stride(from: 100, through: size + 100, by: 100) {
                let query = AccountHistoryPage.descriptor(account.id, limit: limit)
                let ids = try context.fetch(query).prefix(limit).map(\.id)
                #expect(ids.starts(with: previous))
                previous = ids
            }
            #expect(Set(previous).count == size + 1)
        }
    }
    @Test func reopenDiskStoreAndMoveRecurringSeries() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("regression.store")
        func open() throws -> ModelContainer {
            try ModelContainer(for: MoneyTransaction.self, ExpensePayment.self, RecurrenceExclusion.self,
                MonthlyProjection.self, ProjectionWindowState.self, SpendAccount.self, AccountMovement.self, CreditAccount.self,
                CreditMovement.self, SavingAccount.self, SavingMovement.self,
                configurations: ModelConfiguration(url: url, cloudKitDatabase: .none))
        }
        let month = Date.monthStart(month: 1, year: 2026)
        let next = month.nextMonthStart
        let target = next.nextMonthStart
        do {
            let container = try open()
            let context = container.mainContext
            let observer = LedgerMaintenance(context: context)
            defer { withExtendedLifetime(observer) {} }
            let salary = MoneyTransaction(title: "Salary", day: 1, monthStart: month, amount: 25,
                kind: TransactionKind.income.rawValue, repeatsEveryMonth: true,
                budgetAllocationType: BudgetAllocation.custom.rawValue, budgetMonthStart: target)
            context.insert(salary)
            context.insert(RecurrenceExclusion(transactionID: salary.id, monthStart: next))
            let owner = SpendAccount(name: "A", initialBalance: 50)
            context.insert(owner)
            for _ in 0..<110 {
                context.insert(AccountMovement(accountID: owner.id, date: month, type: "adjustment", amount: 1, note: ""))
            }
            try context.save()
            for date in [month, next, target] { _ = try MonthlyStore.materialize(date, in: context) }
            try context.save()
        }
        let reopened = try open()
        let context = reopened.mainContext
        let observer = LedgerMaintenance(context: context)
        defer { withExtendedLifetime(observer) {} }
        let owner = try #require(context.fetch(FetchDescriptor<SpendAccount>()).first)
        #expect(owner.persistedBalance == 160)
        let first = try context.fetch(AccountHistoryPage.descriptor(owner.id, limit: 100))
        let all = try context.fetch(AccountHistoryPage.descriptor(owner.id, limit: 200))
        #expect(first.count == 101)
        #expect(all.map(\.id).starts(with: first.map(\.id)))
        #expect(try MonthlyStore.lookup(target, in: context)?.income == 50)
        let salary = try #require(context.fetch(FetchDescriptor<MoneyTransaction>()).first)
        salary.monthStart = target
        salary.budgetAllocationType = BudgetAllocation.currentMonth.rawValue
        try context.save()
        #expect(try MonthlyStore.lookup(month, in: context) == nil)
        #expect(try MonthlyStore.lookup(target, in: context) == nil)
        #expect(try MonthlyStore.materialize(target, in: context).income == 25)
        try context.save()
        context.delete(salary)
        try context.save()
        #expect(try MonthlyStore.materialize(target, in: context).income == 0)
    }
}

extension IncrementalStoreTests {
    @Test func automaticPaymentsCatchUpWithoutDuplicates() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let month = Date.monthStart(month: 8, year: 2026)
        let item = MoneyTransaction(title: "W", day: 1, monthStart: month, amount: 30,
            kind: TransactionKind.expense.rawValue, recurrenceType: RecurrenceType.weekly.rawValue,
            autoMarkPaidOnDay: true)
        context.insert(item)
        let days = item.occurrenceDays(in: month)
        context.insert(ExpensePayment(transactionID: item.id, monthStart: month, amountPaid: 12, occurrenceDay: days[0]))
        context.insert(RecurrenceExclusion(transactionID: item.id, monthStart: month, occurrenceDay: days[1]))
        try context.save()
        let now = month.date(day: days[2])
        let due = try MonthlyStore.duePayments(through: now, in: context)
        #expect(due.map(\.amount) == [18, 30])
        #expect(due.map(\.occurrenceDay) == [days[0], days[2]])
        for payment in due {
            context.insert(ExpensePayment(transactionID: item.id, monthStart: month,
                amountPaid: payment.amount, occurrenceDay: payment.occurrenceDay))
        }
        try context.save()
        #expect(try MonthlyStore.duePayments(through: now, in: context).isEmpty)
        let later = try MonthlyStore.duePayments(through: month.nextMonthStart.date(day: 1), in: context)
        #expect(later.filter { $0.month == month }.count == days.count - 3)
    }
}

extension IncrementalStoreTests {
    @Test func historyQueriesPreserveFiltersAcrossPageBoundaries() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let owner = UUID()
        let other = UUID()
        let date = Date.monthStart(month: 8, year: 2026)
        var selected: [UUID] = []
        for i in 0..<260 {
            let id = i == 259 ? other : owner
            let day = i == 258 ? date.nextMonthStart : date
            let credit = CreditMovement(creditID: id, date: day, type: "payment", amount: 1, note: "")
            context.insert(credit)
            if i.isMultiple(of: 2) { selected.append(credit.id) }
            context.insert(SavingMovement(savingID: id, date: day, type: "deposit", amount: 1, note: ""))
            context.insert(PlanningMovement(planningId: other, itemId: id, date: day, title: "P",
                amount: 1, note: "", affectModeRawValue: PlanningMovementAffectMode.planningOnly.rawValue))
        }
        try context.save()
        func verify<Row: PersistentModel>(_ request: FetchDescriptor<Row>, expected: Int) throws {
            let all = try context.fetch(request)
            #expect(all.count == expected)
            var page = request
            page.fetchLimit = 101
            let first = try context.fetch(page)
            #expect(first.count == 101)
            #expect(all.prefix(101).map(\.persistentModelID) == first.map(\.persistentModelID))
            page.fetchOffset = 100
            #expect(try context.fetch(page).first?.persistentModelID == first.last?.persistentModelID)
        }
        try verify(LedgerHistoryQueries.credit(owner, month: date, matching: nil), expected: 258)
        try verify(LedgerHistoryQueries.credit(owner, month: date, matching: selected), expected: 129)
        try verify(LedgerHistoryQueries.savings(owner, month: date), expected: 258)
        try verify(LedgerHistoryQueries.planning(owner), expected: 259)
    }
}

extension IncrementalStoreTests {
    @Test func rollingWindowRepairsAfterAnAbsenceWithoutPostingCash() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let now = Date.monthStart(month: 2, year: 2026)
        let cost = MoneyTransaction(title: "Renewal", day: 28, monthStart: now, amount: 25,
            kind: TransactionKind.expense.rawValue, repeatsEveryMonth: true)
        context.insert(cost)
        try context.save()
        try MonthlyStore.ensureWindow(at: now, in: context)
        #expect(try context.fetchCount(FetchDescriptor<MonthlyProjection>()) == 13)
        let resumed = Calendar.current.date(byAdding: .month, value: 17, to: now)!
        try MonthlyStore.ensureWindow(at: resumed, in: context)
        try MonthlyStore.ensureWindow(at: resumed, in: context)
        let all = try context.fetch(FetchDescriptor<MonthlyProjection>())
        #expect(all.count == 30)
        #expect(Set(all.map(\.month)).count == all.count)
        #expect(all.allSatisfy { $0.expenses == 25 })
        #expect(try context.fetchCount(FetchDescriptor<AccountMovement>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<ExpensePayment>()) == 0)
    }

    @Test func financialUnitRollsBackOnFailureKeepingEarlierEdits() throws {
        enum Rejected: Error { case invalid }
        let container = try makeContainer()
        let context = container.mainContext
        let account = SpendAccount(name: "Cash", initialBalance: 120)
        context.insert(account)
        do {
            try LedgerMaintenance.transaction(in: context) {
                context.insert(AccountMovement(accountID: account.id, type: "expensePayment", amount: -12, note: ""))
                context.insert(ExpensePayment(transactionID: UUID(), monthStart: Date().monthStart, amountPaid: 12))
                throw Rejected.invalid
            }
            Issue.record("Expected failure")
        } catch Rejected.invalid {}
        let check = ModelContext(container)
        #expect(try check.fetchCount(FetchDescriptor<AccountMovement>()) == 0)
        #expect(try check.fetchCount(FetchDescriptor<ExpensePayment>()) == 0)
        #expect(try check.fetch(FetchDescriptor<SpendAccount>()).first?.persistedBalance == 120)
    }
}
