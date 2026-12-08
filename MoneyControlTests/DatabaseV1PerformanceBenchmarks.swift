import Foundation
import SwiftData
import Testing
@testable import MoneyControl

@MainActor
struct DatabaseV1PerformanceBenchmarks {
    private static let selectedMonth = Date.monthStart(month: 8, year: 2026)
    private static let selectedMonthTransactionCount = 200
    private static let repetitions = 10

    @Test("V1 benchmark — 1.000 movimentos")
    func benchmark1000() throws {
        try runBenchmark(transactionCount: 1_000)
    }

    @Test("V1 benchmark — 10.000 movimentos")
    func benchmark10000() throws {
        try runBenchmark(transactionCount: 10_000)
    }

    @Test("V1 benchmark — 50.000 movimentos")
    func benchmark50000() throws {
        try runBenchmark(transactionCount: 50_000)
    }

    @Test("V1 benchmark — 100.000 movimentos")
    func benchmark100000() throws {
        try runBenchmark(transactionCount: 100_000)
    }

    private func runBenchmark(transactionCount: Int) throws {
        let fixture = try V1BenchmarkFixture(
            transactionCount: transactionCount,
            selectedMonth: Self.selectedMonth,
            selectedMonthTransactionCount: Self.selectedMonthTransactionCount
        )

        let globalQuery = try measure(repetitions: Self.repetitions) {
            _ = try fixture.fetchAllCollections()
        }
        let periodQuery = try measure(repetitions: Self.repetitions) {
            _ = try fixture.fetchSelectedMonthTransactions()
        }
        let calculation = try measure(repetitions: Self.repetitions) {
            let collections = try fixture.fetchAllCollections()
            let service = MoneyCalculationService(
                transactions: collections.transactions,
                payments: collections.payments,
                exclusions: collections.exclusions
            )
            _ = service.monthSummary(in: Self.selectedMonth)
            _ = service.annualBalancePoints(
                in: (-11...0).compactMap {
                    Calendar.current.date(byAdding: .month, value: $0, to: Self.selectedMonth)
                }
            )
        }
        let balanceQuery = try measure(repetitions: Self.repetitions) {
            let accounts = try fixture.context.fetch(FetchDescriptor<SpendAccount>())
            let movements = try fixture.context.fetch(FetchDescriptor<AccountMovement>())
            _ = accounts.reduce(0.0) { total, account in
                total + account.balance(with: movements)
            }
        }
        let paymentWrite = try measure(repetitions: Self.repetitions) {
            try fixture.recordBenchmarkPayment()
        }

        print(
            """
            [V1-BENCHMARK] dataset=\(transactionCount)             selectedMonthTransactions=\(Self.selectedMonthTransactionCount)             totalEntities=\(fixture.entityCount)             repetitions=\(Self.repetitions)             globalFetch=\(globalQuery.csv)             periodFetch=\(periodQuery.csv)             calculation=\(calculation.csv)             balanceQuery=\(balanceQuery.csv)             paymentWrite=\(paymentWrite.csv)
            """
        )
    }

    private func measure(
        repetitions: Int,
        operation: () throws -> Void
    ) throws -> BenchmarkStatistics {
        var samples: [TimeInterval] = []
        samples.reserveCapacity(repetitions)

        for _ in 0..<repetitions {
            let start = Date()
            try operation()
            samples.append(Date().timeIntervalSince(start) * 1_000)
        }

        return BenchmarkStatistics(samples: samples)
    }
}

private struct BenchmarkStatistics {
    let medianMilliseconds: Double
    let p95Milliseconds: Double
    let standardDeviationMilliseconds: Double

    init(samples: [Double]) {
        let sorted = samples.sorted()
        medianMilliseconds = Self.percentile(sorted, 0.50)
        p95Milliseconds = Self.percentile(sorted, 0.95)
        let mean = sorted.reduce(0, +) / Double(sorted.count)
        let variance = sorted.reduce(0) { partial, sample in
            partial + pow(sample - mean, 2)
        } / Double(sorted.count)
        standardDeviationMilliseconds = sqrt(variance)
    }

    var csv: String {
        String(
            format: "%.3f/%.3f/%.3f",
            medianMilliseconds,
            p95Milliseconds,
            standardDeviationMilliseconds
        )
    }

    private static func percentile(_ values: [Double], _ percentile: Double) -> Double {
        guard let first = values.first, let last = values.last else { return 0 }
        guard values.count > 1 else { return first }
        let position = percentile * Double(values.count - 1)
        let lower = Int(position.rounded(.down))
        let upper = Int(position.rounded(.up))
        if lower == upper { return values[lower] }
        let fraction = position - Double(lower)
        return values[lower] + (values[upper] - values[lower]) * fraction
    }
}

@MainActor
private final class V1BenchmarkFixture {
    struct Collections {
        let transactions: [MoneyTransaction]
        let payments: [ExpensePayment]
        let exclusions: [RecurrenceExclusion]
    }

    let container: ModelContainer
    let context: ModelContext
    let selectedMonth: Date
    let selectedMonthTransactionCount: Int
    let entityCount: Int
    private let benchmarkTransactionID: UUID
    private let benchmarkAccountID: UUID

    init(
        transactionCount: Int,
        selectedMonth: Date,
        selectedMonthTransactionCount: Int
    ) throws {
        self.selectedMonth = selectedMonth
        self.selectedMonthTransactionCount = selectedMonthTransactionCount

        let schema = Schema([
            MoneyTransaction.self,
            ExpensePayment.self,
            PaymentHistoryEntry.self,
            RecurrenceExclusion.self,
            CreditAccount.self,
            CreditMovement.self,
            SavingAccount.self,
            SavingMovement.self,
            SpendAccount.self,
            AccountMovement.self,
            AuditLogEntry.self,
            Planning.self,
            PlanningItemType.self,
            PlanningItem.self,
            PlanningMovement.self,
        ])
        let configuration = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: true,
            cloudKitDatabase: .none
        )
        container = try ModelContainer(for: schema, configurations: [configuration])
        context = ModelContext(container)
        context.autosaveEnabled = false

        let account = SpendAccount(
            name: "[BENCHMARK] Principal",
            initialBalance: 5_000,
            isPrimary: true,
            createdAt: selectedMonth
        )
        benchmarkAccountID = account.id
        context.insert(account)

        let credit = CreditAccount(
            name: "[BENCHMARK] Crédito",
            type: "creditCard",
            initialDebt: 2_000,
            createdAt: selectedMonth
        )
        context.insert(credit)

        let saving = SavingAccount(
            name: "[BENCHMARK] Poupança",
            initialAmount: 1_000,
            createdAt: selectedMonth
        )
        context.insert(saving)

        let planning = Planning(
            name: "[BENCHMARK] Planeamento",
            type: "project",
            totalBudget: 10_000,
            startDate: selectedMonth,
            endDate: selectedMonth
        )
        context.insert(planning)

        let itemType = PlanningItemType(
            name: "[BENCHMARK] Tipo",
            planningId: planning.id,
            createdAt: selectedMonth
        )
        context.insert(itemType)

        let planningItem = PlanningItem(
            planningId: planning.id,
            itemTypeId: itemType.id,
            name: "[BENCHMARK] Item",
            plannedAmount: 500,
            createdAt: selectedMonth
        )
        context.insert(planningItem)

        var insertedEntities = 6
        var benchmarkTransactionID = UUID()

        for index in 0..<transactionCount {
            let isInSelectedMonth = index < selectedMonthTransactionCount
            let monthOffset = isInSelectedMonth ? 0 : -((index % 48) + 1)
            let month = Calendar.current.date(
                byAdding: .month,
                value: monthOffset,
                to: selectedMonth
            ) ?? selectedMonth
            let isIncome = index % 5 == 0
            let amount = isIncome
                ? 300 + Double(index % 1_700)
                : 5 + Double(index % 450)
            let day = (index % 27) + 1
            let transaction = MoneyTransaction(
                title: "[BENCHMARK] \(isIncome ? "Income" : "Expense") \(index)",
                day: day,
                monthStart: month,
                amount: amount,
                kind: isIncome ? TransactionKind.income.rawValue : TransactionKind.expense.rawValue,
                repeatsEveryMonth: index % 37 == 0,
                isPaid: true,
                expenseCategory: isIncome ? nil : ExpenseCategory.needs.rawValue,
                expenseName: isIncome ? nil : "[BENCHMARK] Expense",
                incomeDescription: isIncome ? "[BENCHMARK] Income" : nil,
                recurrenceType: index % 37 == 0 ? RecurrenceType.monthly.rawValue : nil,
                accountID: benchmarkAccountID
            )
            if index == 0 {
                benchmarkTransactionID = transaction.id
            }
            context.insert(transaction)
            insertedEntities += 1

            let date = month.date(day: day)
            if isIncome || index % 2 == 0 {
                context.insert(AccountMovement(
                    accountID: benchmarkAccountID,
                    transactionID: transaction.id,
                    date: date,
                    type: isIncome
                        ? AccountMovementKind.income.rawValue
                        : AccountMovementKind.expensePayment.rawValue,
                    amount: isIncome ? amount : min(amount, amount * 0.8),
                    note: "[BENCHMARK]"
                ))
                insertedEntities += 1
            }

            if !isIncome && index % 2 == 0 {
                let paidAmount = min(amount, amount * 0.8)
                context.insert(ExpensePayment(
                    transactionID: transaction.id,
                    monthStart: month,
                    amountPaid: paidAmount
                ))
                context.insert(PaymentHistoryEntry(
                    transactionID: transaction.id,
                    monthStart: month,
                    amount: paidAmount,
                    paidAt: date,
                    note: "[BENCHMARK]",
                    accountID: benchmarkAccountID
                ))
                insertedEntities += 2
            }

            if index % 10 == 0 {
                context.insert(AuditLogEntry(
                    date: date,
                    action: "benchmark",
                    title: "[BENCHMARK]",
                    amount: amount,
                    balanceAfter: 5_000,
                    accountID: benchmarkAccountID,
                    transactionID: transaction.id
                ))
                insertedEntities += 1
            }

            if index % 100 == 0 {
                context.insert(CreditMovement(
                    creditID: credit.id,
                    date: date,
                    type: "purchase",
                    amount: amount,
                    note: "[BENCHMARK]",
                    linkedTransactionID: transaction.id,
                    linkedTransactionMonthStart: month,
                    linkedTransactionOccurrenceDay: day
                ))
                context.insert(SavingMovement(
                    savingID: saving.id,
                    date: date,
                    type: "deposit",
                    amount: amount,
                    note: "[BENCHMARK]",
                    linkedTransactionID: transaction.id,
                    linkedTransactionMonthStart: month,
                    linkedTransactionOccurrenceDay: day
                ))
                context.insert(PlanningMovement(
                    planningId: planning.id,
                    itemId: planningItem.id,
                    date: date,
                    title: "[BENCHMARK]",
                    amount: amount,
                    note: "[BENCHMARK]",
                    linkedAccountID: benchmarkAccountID
                ))
                insertedEntities += 3
            }
        }

        try context.save()
        self.entityCount = insertedEntities
        self.benchmarkTransactionID = benchmarkTransactionID
    }

    func fetchAllCollections() throws -> Collections {
        Collections(
            transactions: try context.fetch(FetchDescriptor<MoneyTransaction>()),
            payments: try context.fetch(FetchDescriptor<ExpensePayment>()),
            exclusions: try context.fetch(FetchDescriptor<RecurrenceExclusion>()),
        )
    }

    func fetchSelectedMonthTransactions() throws -> [MoneyTransaction] {
        let predicate = #Predicate<MoneyTransaction> { transaction in
            transaction.monthStart == selectedMonth
        }
        var descriptor = FetchDescriptor<MoneyTransaction>(predicate: predicate)
        descriptor.fetchLimit = selectedMonthTransactionCount
        descriptor.sortBy = [SortDescriptor(\MoneyTransaction.day)]
        return try context.fetch(descriptor)
    }

    func recordBenchmarkPayment() throws {
        let paymentAmount = 1.0
        context.insert(ExpensePayment(
            transactionID: benchmarkTransactionID,
            monthStart: selectedMonth,
            amountPaid: paymentAmount
        ))
        let history = PaymentHistoryEntry(
            transactionID: benchmarkTransactionID,
            monthStart: selectedMonth,
            amount: paymentAmount,
            paidAt: selectedMonth,
            note: "[BENCHMARK]",
            accountID: benchmarkAccountID
        )
        context.insert(history)
        context.insert(AccountMovement(
            accountID: benchmarkAccountID,
            transactionID: benchmarkTransactionID,
            paymentHistoryID: history.id,
            date: selectedMonth,
            type: AccountMovementKind.expensePayment.rawValue,
            amount: paymentAmount,
            note: "[BENCHMARK]"
        ))
        try context.save()
    }
}
