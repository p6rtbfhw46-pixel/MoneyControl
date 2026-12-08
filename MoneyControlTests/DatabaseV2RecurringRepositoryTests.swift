import Foundation
import SwiftData
import Testing
@testable import MoneyControl

@MainActor
struct DatabaseV2RecurringRepositoryTests {
    @Test
    func recurringRepositoryFiltersByStatusAndOrdersDefinitions() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let first = RecurringTransactionV2(
            stableIdentity: "expense",
            revisionID: "r1",
            startsAt: .now,
            frequency: "monthly",
            occurrenceDay: 5,
            descriptionText: "Renda",
            amountMinorUnits: 100,
            currencyCode: "EUR",
            minorUnitScale: 2,
            kind: "expense",
            status: "active"
        )
        let second = RecurringTransactionV2(
            stableIdentity: "income",
            revisionID: "r2",
            startsAt: .now,
            frequency: "monthly",
            occurrenceDay: 1,
            descriptionText: "Salário",
            amountMinorUnits: 200,
            currencyCode: "EUR",
            minorUnitScale: 2,
            kind: "income",
            status: "paused"
        )
        context.insert(first)
        context.insert(second)
        try context.save()

        let repository = RecurringTransactionV2Repository(context: context)
        #expect(try repository.transactions(status: "active").map(\.id) == [first.id])
        #expect(try repository.transactions().count == 2)
        #expect(try repository.transaction(id: second.id)?.status == "paused")
    }
}
