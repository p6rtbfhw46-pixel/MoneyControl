import Foundation
import SwiftData

struct AuditHistoryV2Row: Identifiable, Equatable {
    let id: UUID
    let date: Date
    let action: String
    let title: String
    let details: String
    let amountMinorUnits: Int64
    let balanceAfterMinorUnits: Int64?
}

@MainActor
final class AuditHistoryV2Repository {
    private let context: ModelContext

    init(context: ModelContext) {
        self.context = context
    }

    func rows(startDate: Date, endDateExclusive: Date, limit: Int = 500) throws -> [AuditHistoryV2Row] {
        var descriptor = FetchDescriptor<AuditLogEntryV2>(
            predicate: #Predicate { entry in
                entry.date >= startDate && entry.date < endDateExclusive
            },
            sortBy: [SortDescriptor(\AuditLogEntryV2.date, order: .reverse)]
        )
        descriptor.fetchLimit = max(limit, 1)

        return try context.fetch(descriptor).map { entry in
            AuditHistoryV2Row(
                id: entry.id,
                date: entry.date,
                action: entry.action,
                title: entry.title,
                details: [entry.details, entry.note]
                    .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
                    .filter { !$0.isEmpty }
                    .joined(separator: "\n"),
                amountMinorUnits: entry.amountMinorUnits ?? 0,
                balanceAfterMinorUnits: entry.balanceAfterMinorUnits
            )
        }
    }
}
