import Foundation
import SwiftData
import Testing
@testable import MoneyControl

@MainActor
struct DatabaseV2TransferServiceTests {
    @Test
    func transferUsesSharedOperationIDAndTwoEffectsIdempotently() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let source = SpendAccountV2(
            name: "Source",
            currencyCode: "EUR",
            minorUnitScale: 2,
            initialBalanceMinorUnits: 2000
        )
        let destination = SpendAccountV2(
            name: "Destination",
            currencyCode: "EUR",
            minorUnitScale: 2,
            initialBalanceMinorUnits: 500
        )
        context.insert(source)
        context.insert(destination)
        try context.save()

        let service = TransferServiceV2(context: context)
        try service.transfer(
            amountMinorUnits: 750,
            from: source.id,
            to: destination.id,
            operationID: "transfer-1"
        )
        try service.transfer(
            amountMinorUnits: 750,
            from: source.id,
            to: destination.id,
            operationID: "transfer-1"
        )

        let movements = try context.fetch(FetchDescriptor<AccountMovementV2>())
        #expect(source.currentBalanceMinorUnits == 1250)
        #expect(destination.currentBalanceMinorUnits == 1250)
        #expect(movements.count == 2)
        #expect(Set(movements.map { $0.operationID }) == ["transfer-1"])
        #expect(Set(movements.map { $0.effectRole }) == ["transferDebit", "transferCredit"])
        let debit = movements.first { $0.effectRole == "transferDebit" }
        let credit = movements.first { $0.effectRole == "transferCredit" }
        #expect(debit?.relatedAccountID == destination.id)
        #expect(credit?.relatedAccountID == source.id)
        #expect(debit?.effectID == "transfer-1::debit")
        #expect(credit?.effectID == "transfer-1::credit")
    }
}
