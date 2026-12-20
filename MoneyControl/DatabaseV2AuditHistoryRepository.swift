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

    func totalMagnitude(startDate: Date, endDateExclusive: Date, scale: Int) throws -> Decimal {
        var descriptor = FetchDescriptor<AuditLogEntryV2>(predicate: #Predicate {
            $0.date >= startDate && $0.date < endDateExclusive
        })
        descriptor.propertiesToFetch = [\.amountMinorUnits]
        var total = Decimal.zero
        try context.enumerate(descriptor, batchSize: 200) { entry in
            let value = MoneyV2Value(minorUnits: entry.amountMinorUnits ?? 0,
                                     currencyCode: AppPreferences.selectedCurrencyCode, minorUnitScale: scale)
            total += abs(value.decimalValue)
        }
        return total
    }

    func rows(startDate: Date, endDateExclusive: Date, limit: Int = 500, offset: Int = 0) throws -> [AuditHistoryV2Row] {
        var descriptor = FetchDescriptor<AuditLogEntryV2>(
            predicate: #Predicate { entry in
                entry.date >= startDate && entry.date < endDateExclusive
            },
            sortBy: [SortDescriptor(\AuditLogEntryV2.date, order: .reverse), SortDescriptor(\.title), SortDescriptor(\.id)]
        )
        descriptor.fetchLimit = max(limit, 1)
        descriptor.fetchOffset = max(offset, 0)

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

// The audit log also contains edits and plans. Only surviving postings belong in Analytics.
@MainActor
struct MovementHistoryV2Repository {
    let context: ModelContext

    struct Cursor {
        var offsets = [0, 0, 0, 0]
    }

    struct Page {
        var lines: [AnalyticsHistoryLine]
        var next: Cursor?
        var total: Decimal?
    }

    func page(from start: Date, until end: Date, scale: Int, after cursor: Cursor? = nil,
              limit: Int = 100, currency: String? = nil) throws -> Page {
        let size = max(limit, 1)
        let banks = Dictionary(uniqueKeysWithValues: try context.fetch(FetchDescriptor<SpendAccountV2>()).map { ($0.id, $0.name) })
        let savings = Dictionary(uniqueKeysWithValues: try context.fetch(FetchDescriptor<SavingAccountV2>()).map { ($0.id, $0.name) })
        let credits = Dictionary(uniqueKeysWithValues: try context.fetch(FetchDescriptor<CreditAccountV2>()).map { ($0.id, $0.name) })
        var withdrawals = FetchDescriptor<MonthlyTransactionV2>(predicate: #Predicate {
            $0.scheduledDate >= start && $0.scheduledDate < end && $0.kind == "income" && $0.linkedSavingID != nil && $0.paidOrReceivedAmountMinorUnits > 0
        })
        withdrawals.propertiesToFetch = [\.occurrenceIdentity]
        let received = Set(try context.fetch(withdrawals).map(\.occurrenceIdentity))
        var candidates: [(source: Int, offset: Int, line: AnalyticsHistoryLine)] = []
        var total = Decimal.zero
        func value(_ units: Int64) -> Decimal {
            MoneyV2Value(minorUnits: units, currencyCode: AppPreferences.selectedCurrencyCode, minorUnitScale: scale).decimalValue
        }
        func line(_ id: String, _ date: Date, _ name: String, _ type: String, _ note: String?, _ units: Int64,
                  _ action: AuditLogAction) -> AnalyticsHistoryLine {
            let amount = NSDecimalNumber(decimal: value(units)).doubleValue
            return AnalyticsHistoryLine(id: id, date: date, name: name, type: type, note: note ?? "",
                amount: amount, amountText: amount.currencyText, amountColor: amount >= 0 ? AppPalette.positive : AppPalette.primary,
                icon: action.iconName, tint: action.tint)
        }
        // Keep only one page per source. Later pages resume at the last consumed raw row.
        func collect<T: PersistentModel>(_ source: Int, _ query: FetchDescriptor<T>, units: (T) -> Int64?,
                                         render: (T) -> AnalyticsHistoryLine) throws {
            var descriptor = query
            var count = 0
            var offset = cursor?.offsets[source] ?? 0
            func consume(_ row: T) {
                offset += 1
                guard let amount = units(row), amount != 0 else { return }
                if cursor == nil { total += abs(value(amount)) }
                if count <= size {
                    candidates.append((source, offset, render(row)))
                    count += 1
                }
            }
            if cursor == nil {
                try context.enumerate(descriptor, batchSize: 200) { consume($0) }
                return
            }
            descriptor.fetchLimit = 200
            while count <= size {
                descriptor.fetchOffset = offset
                let batch = try context.fetch(descriptor)
                for row in batch {
                    consume(row)
                    if count > size { return }
                }
                if batch.count < 200 { break }
            }
        }
        var transactionByLine: [String: UUID] = [:]
        try collect(0, FetchDescriptor<AccountMovementV2>(predicate: #Predicate {
            $0.occurredAt >= start && $0.occurredAt < end && $0.effectRole != "transferCredit" && $0.effectRole != "creditAdvance"
        }, sortBy: [SortDescriptor(\.occurredAt, order: .reverse), SortDescriptor(\.effectID)]),
        units: { currency == nil || $0.currencyCode == currency ? $0.amountMinorUnits : nil }) { row in
            transactionByLine["bank-" + row.effectID] = row.transactionID
            let action: AuditLogAction
            switch row.effectRole {
            case "transferDebit": action = .accountTransfer
            case "balanceAdjustment": action = .accountBalanceAdjusted
            case "income": action = .incomeCreated
            default: action = .expensePaymentCreated
            }
            let name = [banks[row.accountID], row.relatedAccountID.flatMap { banks[$0] }].compactMap { $0 }.joined(separator: " → ")
            return line("bank-" + row.effectID, row.occurredAt, name, row.effectRole == "income" ? AppStrings.text(.received) : action.title,
                        row.note, row.amountMinorUnits, action)
        }
        try collect(1, FetchDescriptor<SavingMovementV2>(predicate: #Predicate {
            $0.occurredAt >= start && $0.occurredAt < end && $0.kind != "openingBalance" && $0.kind != "transferIn"
        }, sortBy: [SortDescriptor(\.occurredAt, order: .reverse), SortDescriptor(\.effectID)]),
        units: { (currency != nil && $0.currencyCode != currency) || $0.effectID.hasPrefix("linked::") || received.contains("saving-income::" + $0.effectID) ? nil : $0.amountMinorUnits }) { row in
            if row.kind == "transferOut" {
                return line("saving-" + row.effectID, row.occurredAt, savings[row.savingAccountID] ?? SavingsStrings.text(.saving),
                            AuditLogAction.accountTransfer.title, row.note, row.amountMinorUnits, .accountTransfer)
            }
            return line("saving-" + row.effectID, row.occurredAt, savings[row.savingAccountID] ?? SavingsStrings.text(.saving),
                 SavingMovementKind(rawValue: row.kind)?.title ?? SavingsStrings.text(.saving), row.note, row.amountMinorUnits, .savingMovementCreated)
        }
        try collect(2, FetchDescriptor<CreditMovementV2>(predicate: #Predicate {
            $0.occurredAt >= start && $0.occurredAt < end && $0.kind != "openingBalance"
        }, sortBy: [SortDescriptor(\.occurredAt, order: .reverse), SortDescriptor(\.effectID)]),
        units: { (currency != nil && $0.currencyCode != currency) || $0.effectID.hasPrefix("linked::") ? nil : $0.amountMinorUnits }) { row in
            line("credit-" + row.effectID, row.occurredAt, credits[row.creditAccountID] ?? CreditStrings.text(.credit),
                 CreditMovementKind(rawValue: row.kind)?.title ?? CreditStrings.text(.credit), row.note ?? row.expenseName,
                 -row.amountMinorUnits, .creditMovementCreated)
        }
        // The source posting is removed with a deleted account. Its original
        // transfer audit event remains, including the route and operation ID.
        let transfer = AuditLogAction.accountTransfer.rawValue
        var incoming = Set<String>()
        if let currency {
            var bankCredits = FetchDescriptor<AccountMovementV2>(predicate: #Predicate {
                $0.occurredAt >= start && $0.occurredAt < end && $0.currencyCode == currency && $0.effectRole == "transferCredit"
            })
            bankCredits.propertiesToFetch = [\.operationID]
            var savingCredits = FetchDescriptor<SavingMovementV2>(predicate: #Predicate {
                $0.occurredAt >= start && $0.occurredAt < end && $0.currencyCode == currency && $0.kind == "transferIn"
            })
            savingCredits.propertiesToFetch = [\.operationID]
            incoming.formUnion(try context.fetch(bankCredits).map(\.operationID))
            incoming.formUnion(try context.fetch(savingCredits).map(\.operationID))
        }
        try collect(3, FetchDescriptor<AuditLogEntryV2>(predicate: #Predicate {
            $0.date >= start && $0.date < end && $0.action == transfer && $0.savingID != nil
        }, sortBy: [SortDescriptor(\.date, order: .reverse), SortDescriptor(\.eventIdentity)]),
        units: { event in
            guard event.eventIdentity.hasPrefix("transfer::"), let saving = event.savingID,
                  let amount = event.amountMinorUnits, amount > 0 else { return nil }
            if currency != nil && !incoming.contains(event.operationID ?? "") { return nil }
            let missing = event.accountID.map { banks[$0] == nil } ?? (savings[saving] == nil)
            return missing ? -amount : nil
        }) { event in
            line("archived-" + event.eventIdentity, event.date, event.details ?? event.title,
                 AuditLogAction.accountTransfer.title, event.note, -(event.amountMinorUnits ?? 0), .accountTransfer)
        }
        candidates.sort {
            if $0.line.date != $1.line.date { return $0.line.date > $1.line.date }
            if $0.source != $1.source { return $0.source < $1.source }
            return $0.offset < $1.offset
        }
        let selected = candidates.prefix(size)
        var next = cursor ?? Cursor()
        for item in selected { next.offsets[item.source] = item.offset }
        var lines = selected.map(\.line)
        let transactionIDs = lines.compactMap { transactionByLine[$0.id] }
        if !transactionIDs.isEmpty {
            var query = FetchDescriptor<MonthlyTransactionV2>(predicate: #Predicate { transactionIDs.contains($0.id) })
            query.propertiesToFetch = [\.id, \.descriptionText, \.expenseName]
            let titles = Dictionary(uniqueKeysWithValues: try context.fetch(query).map {
                ($0.id, $0.descriptionText.isEmpty ? ($0.expenseName ?? "") : $0.descriptionText)
            })
            for index in lines.indices {
                if let id = transactionByLine[lines[index].id], let title = titles[id], !title.isEmpty {
                    lines[index].name = title + " · " + lines[index].name
                }
            }
        }
        return Page(lines: lines, next: candidates.count > size ? next : nil, total: cursor == nil ? total : nil)
    }
}
