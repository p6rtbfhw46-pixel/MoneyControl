import Foundation
import SwiftData

@MainActor
final class RecurringTransactionServiceV2 {
    private let context: ModelContext
    private let calendar: Calendar

    init(context: ModelContext, calendar: Calendar = .autoupdatingCurrent) {
        self.context = context
        self.calendar = calendar
    }

    func create(
        startsAt: Date,
        endsAt: Date?,
        frequency: String,
        occurrenceDay: Int?,
        occurrenceWeekday: Int?,
        description: String,
        amountMinorUnits: Int64,
        currencyCode: String,
        kind: String,
        category: String?,
        accountID: UUID?,
        budgetPeriodRule: String?
    ) throws -> RecurringTransactionV2 {
        guard amountMinorUnits > 0 else { throw RecurringTransactionServiceV2Error.invalidAmount }
        let stableIdentity = "recurring::\(UUID().uuidString.lowercased())"
        let recurring = RecurringTransactionV2(
            stableIdentity: stableIdentity,
            revisionID: "\(stableIdentity)::revision:1",
            startsAt: startsAt,
            endsAt: endsAt,
            frequency: frequency,
            occurrenceDay: occurrenceDay,
            occurrenceWeekday: occurrenceWeekday,
            descriptionText: description,
            amountMinorUnits: amountMinorUnits,
            currencyCode: currencyCode,
            minorUnitScale: 2,
            kind: kind,
            category: category,
            accountID: accountID,
            budgetPeriodRule: budgetPeriodRule
        )
        context.insert(recurring)
        try save()
        try RecurrenceGenerationServiceV2(context: context, calendar: calendar).ensureCurrentWindow()
        return recurring
    }

    func update(
        id: UUID,
        description: String,
        amountMinorUnits: Int64,
        frequency: String,
        occurrenceDay: Int?,
        occurrenceWeekday: Int?,
        endsAt: Date?,
        kind: String,
        category: String?
    ) throws {
        guard let recurring = try recurring(id: id) else {
            throw RecurringTransactionServiceV2Error.notFound(id)
        }
        guard amountMinorUnits > 0 else { throw RecurringTransactionServiceV2Error.invalidAmount }

        recurring.descriptionText = description
        recurring.amountMinorUnits = amountMinorUnits
        recurring.frequency = frequency
        recurring.occurrenceDay = occurrenceDay
        recurring.occurrenceWeekday = occurrenceWeekday
        recurring.endsAt = endsAt
        recurring.kind = kind
        recurring.category = category
        recurring.revisionID = "\(recurring.stableIdentity)::revision:\(Int(Date().timeIntervalSince1970))"
        recurring.updatedAt = .now

        try save()
        try RecurrenceGenerationServiceV2(context: context, calendar: calendar).ensureCurrentWindow()
    }

    func deactivate(id: UUID) throws {
        guard let recurring = try recurring(id: id) else {
            throw RecurringTransactionServiceV2Error.notFound(id)
        }
        recurring.status = "inactive"
        recurring.updatedAt = .now
        try save()
    }

    private func recurring(id: UUID) throws -> RecurringTransactionV2? {
        var descriptor = FetchDescriptor<RecurringTransactionV2>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    private func save() throws {
        do { try context.save() }
        catch { context.rollback(); throw error }
    }
}

enum RecurringTransactionServiceV2Error: Error, Equatable {
    case invalidAmount
    case notFound(UUID)
}
