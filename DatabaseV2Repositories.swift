import Foundation
import SwiftData

@MainActor
final class MonthlyPeriodV2Repository {
    private let context: ModelContext

    init(context: ModelContext) {
        self.context = context
    }

    func period(periodKey: Int) throws -> MonthlyPeriodV2? {
        var descriptor = FetchDescriptor<MonthlyPeriodV2>(
            predicate: #Predicate { $0.periodKey == periodKey }
        )
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    func periodOrCreate(periodKey: Int, year: Int, month: Int) throws -> MonthlyPeriodV2 {
        if let existing = try period(periodKey: periodKey) {
            return existing
        }

        let newPeriod = MonthlyPeriodV2(periodKey: periodKey, year: year, month: month)
        context.insert(newPeriod)
        return newPeriod
    }
}

@MainActor
final class MonthlyTransactionV2Repository {
    private let context: ModelContext

    init(context: ModelContext) {
        self.context = context
    }

    func transactions(
        periodKey: Int,
        limit: Int = 200,
        offset: Int = 0
    ) throws -> [MonthlyTransactionV2] {
        var descriptor = FetchDescriptor<MonthlyTransactionV2>(
            predicate: #Predicate { $0.periodKey == periodKey },
            sortBy: [SortDescriptor(\.scheduledDate), SortDescriptor(\.id)]
        )
        descriptor.fetchLimit = max(1, limit)
        descriptor.fetchOffset = max(0, offset)
        return try context.fetch(descriptor)
    }

    func transaction(occurrenceIdentity: String) throws -> MonthlyTransactionV2? {
        var descriptor = FetchDescriptor<MonthlyTransactionV2>(
            predicate: #Predicate { $0.occurrenceIdentity == occurrenceIdentity }
        )
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    func insert(_ transaction: MonthlyTransactionV2) {
        context.insert(transaction)
    }
}

@MainActor
final class MonthlySummaryV2Repository {
    private let context: ModelContext

    init(context: ModelContext) {
        self.context = context
    }

    func summary(periodKey: Int) throws -> MonthlySummaryV2? {
        var descriptor = FetchDescriptor<MonthlySummaryV2>(
            predicate: #Predicate { $0.periodKey == periodKey }
        )
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    func summaryOrCreate(periodKey: Int, periodID: UUID) throws -> MonthlySummaryV2 {
        if let existing = try summary(periodKey: periodKey) {
            return existing
        }

        let newSummary = MonthlySummaryV2(periodKey: periodKey, periodID: periodID)
        context.insert(newSummary)
        return newSummary
    }
}

@MainActor
final class DatabaseV2RepositoryContext {
    private let context: ModelContext
    let periods: MonthlyPeriodV2Repository
    let transactions: MonthlyTransactionV2Repository
    let summaries: MonthlySummaryV2Repository

    init(context: ModelContext) {
        self.context = context
        self.periods = MonthlyPeriodV2Repository(context: context)
        self.transactions = MonthlyTransactionV2Repository(context: context)
        self.summaries = MonthlySummaryV2Repository(context: context)
    }

    func save() throws {
        try context.save()
    }
}
