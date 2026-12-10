import SwiftData
import SwiftUI

/// A full report occasionally needs every row (e.g. cumulative evolution).
/// Share fetches within a synchronous render, then release the graph. Pending
/// mutations bypass the cache, including deletes within the same action.
@MainActor
final class ReportReads {
    private var results: [ObjectIdentifier: Any] = [:]
    private var releaseScheduled = false

    func all<Row: PersistentModel>(_ type: Row.Type, in context: ModelContext) throws -> [Row] {
        let key = ObjectIdentifier(type)
        if context.hasChanges {
            results.removeAll()
            return try context.fetch(FetchDescriptor<Row>())
        }
        if let rows = results[key] as? [Row] { return rows }
        let rows = try context.fetch(FetchDescriptor<Row>())
        results[key] = rows
        if !releaseScheduled {
            releaseScheduled = true
            Task { @MainActor in
                results.removeAll()
                releaseScheduled = false
            }
        }
        return rows
    }
}

/// Keep the caller's complete, filtered dataset for totals and editing.
/// Advance only when SwiftUI actually displays the boundary row.
struct PagedRows<Row: Identifiable, Content: View>: View {
    let rows: [Row]
    @ViewBuilder let content: (Row) -> Content
    @State private var limit = 100

    init(_ rows: [Row], @ViewBuilder content: @escaping (Row) -> Content) {
        self.rows = rows
        self.content = content
    }

    var body: some View {
        ForEach(rows.prefix(limit)) { row in
            content(row)
                .task(id: rows.count) {
                    guard !Task.isCancelled, rows.count > limit, rows[limit - 1].id == row.id else { return }
                    limit += 100
                }
        }
    }
}

/// The enclosing screen owns the full aggregate. This query only supplies
/// rows for a history section. A live, growing prefix keeps page boundaries
/// coherent when a movement is inserted, re-dated or deleted during scrolling.
struct LedgerHistoryRows<Row: PersistentModel, Content: View>: View {
    let descriptor: FetchDescriptor<Row>
    @ViewBuilder let content: (Row) -> Content
    @State private var limit = 100

    var body: some View {
        LedgerHistorySlice(descriptor: descriptor, limit: limit,
                           loadMore: { limit += 100 }, content: content)
    }
}

private struct LedgerHistorySlice<Row: PersistentModel, Content: View>: View {
    @Query private var rows: [Row]
    let limit: Int
    let loadMore: () -> Void
    let content: (Row) -> Content

    init(descriptor: FetchDescriptor<Row>, limit: Int, loadMore: @escaping () -> Void,
         @ViewBuilder content: @escaping (Row) -> Content) {
        var request = descriptor
        request.fetchLimit = limit + 1
        _rows = Query(request)
        self.limit = limit
        self.loadMore = loadMore
        self.content = content
    }

    var body: some View {
        ForEach(rows.prefix(limit)) { row in
            content(row)
                .task(id: rows.count) {
                    if !Task.isCancelled && rows.count > limit && rows[limit - 1].persistentModelID == row.persistentModelID {
                        loadMore()
                    }
                }
        }
    }
}

enum LedgerHistoryQueries {
    static func savings(_ owner: UUID, month: Date) -> FetchDescriptor<SavingMovement> {
        let start = month.monthStart
        let end = start.nextMonthStart
        return FetchDescriptor(predicate: #Predicate {
            $0.savingID == owner && $0.date >= start && $0.date < end
        }, sortBy: [SortDescriptor(\.date, order: .reverse), SortDescriptor(\.note), SortDescriptor(\.id)])
    }

    static func credit(_ owner: UUID, month: Date, matching ids: [UUID]?) -> FetchDescriptor<CreditMovement> {
        let start = month.monthStart
        let end = start.nextMonthStart
        let sort = [SortDescriptor(\CreditMovement.date, order: .reverse), SortDescriptor(\.note), SortDescriptor(\.id)]
        if let ids {
            // The domain normalizes user-defined expense names and has an
            // "other" category. Preserve its matching rules for filtered rows.
            return FetchDescriptor(predicate: #Predicate {
                $0.creditID == owner && $0.date >= start && $0.date < end && ids.contains($0.id)
            }, sortBy: sort)
        }
        return FetchDescriptor(predicate: #Predicate {
            $0.creditID == owner && $0.date >= start && $0.date < end
        }, sortBy: sort)
    }

    static func planning(_ item: UUID) -> FetchDescriptor<PlanningMovement> {
        FetchDescriptor(predicate: #Predicate { $0.itemId == item },
            sortBy: [SortDescriptor(\.date, order: .reverse), SortDescriptor(\.title), SortDescriptor(\.id)])
    }
}
