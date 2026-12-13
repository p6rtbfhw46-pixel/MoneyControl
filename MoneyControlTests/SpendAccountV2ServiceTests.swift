import Foundation
import SwiftData
import Testing
@testable import MoneyControl

@MainActor
struct SpendAccountV2ServiceTests {
    @Test
    func olderAccountHistoryLoadsInStablePages() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let account = SpendAccountV2(name: "Conta", currencyCode: "EUR", minorUnitScale: 2)
        context.insert(account)
        for index in 0..<204 {
            let effect = String(format: "entry-%03d", index)
            context.insert(AccountMovementV2(effectID: effect, operationID: effect, effectRole: "adjustment",
                accountID: account.id, amountMinorUnits: 1, currencyCode: "EUR", occurredAt: Date(timeIntervalSince1970: 0),
                kind: "adjustment"))
        }
        try context.save()
        let model = SpendAccountDetailV2ViewModel(context: context, accountID: account.id)
        model.reload()
        #expect(model.movements.count == 100)
        model.loadMoreIfNeeded(after: "entry-099")
        #expect(model.movements.count == 200)
        model.loadMoreIfNeeded(after: "entry-199")
        model.loadMoreIfNeeded(after: "entry-203")
        #expect(model.movements.count == 204)
        #expect(Set(model.movements.map(\.id)).count == 204)
    }

    @Test
    func initialAccountIsCreatedInMinorUnitsAndRepeatedOnboardingIsIdempotent() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let service = SpendAccountV2Service(context: context)
        let firstDate = Date(timeIntervalSince1970: 100)
        let value = MoneyV2Value(
            legacyDouble: 10.50,
            currencyCode: "EUR",
            minorUnitScale: 2
        )

        let first = try service.createInitialPrimaryAccountIfNeeded(
            name: "Conta corrente",
            currencyCode: value.currencyCode,
            minorUnitScale: value.minorUnitScale,
            initialBalance: value,
            now: firstDate
        )
        let second = try service.createInitialPrimaryAccountIfNeeded(
            name: "Outro nome",
            currencyCode: value.currencyCode,
            minorUnitScale: value.minorUnitScale,
            initialBalance: MoneyV2Value(
                minorUnits: 99_00,
                currencyCode: value.currencyCode,
                minorUnitScale: value.minorUnitScale
            ),
            now: firstDate.addingTimeInterval(60)
        )

        #expect(first.id == second.id)
        #expect(second.name == "Conta corrente")
        #expect(second.initialBalanceMinorUnits == 1_050)
        #expect(second.currentBalanceMinorUnits == 1_050)
        #expect(second.isPrimary)
        #expect(try context.fetch(FetchDescriptor<SpendAccountV2>()).count == 1)
    }

    @Test
    func accountEditorMetadataAndSecondaryAccountsArePersistedInV2() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let service = SpendAccountV2Service(context: context)
        let value = MoneyV2Value(minorUnits: 2_500, currencyCode: "EUR", minorUnitScale: 2)

        let primary = try service.createAccount(
            name: "Principal", currencyCode: "EUR", minorUnitScale: 2,
            iconName: "house.fill", colorName: "green", initialBalance: value, isPrimary: true
        )
        let secondary = try service.createAccount(
            name: "Poupança", currencyCode: "EUR", minorUnitScale: 2,
            iconName: "leaf.fill", colorName: "blue", initialBalance: value, isPrimary: false
        )
        try service.updateAccount(
            id: secondary.id, name: "Reserva", iconName: "star.fill", colorName: "purple",
            isPrimary: true, operationID: "account-update-1"
        )

        #expect(primary.isPrimary == false)
        #expect(secondary.name == "Reserva")
        #expect(secondary.iconName == "star.fill")
        #expect(secondary.colorName == "purple")
        #expect(secondary.isPrimary)
        #expect(try context.fetch(FetchDescriptor<SpendAccountV2>()).count == 2)
    }

    @Test
    func customAccountIconSurvivesPrimaryChangeAndBackupAndCanBeCleared() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let service = SpendAccountV2Service(context: context)
        let icon = AccountBrand(name: "Test", domain: "example.com", url: "https://example.com/icon")
        let row = try service.createAccount(name: "Teste", currencyCode: "EUR", minorUnitScale: 2,
            iconName: "wallet.pass", colorName: "blue", initialBalance: MoneyV2Value(minorUnits: 12500,
                currencyCode: "EUR", minorUnitScale: 2), isPrimary: false, brand: icon)
        let id = row.id
        #expect(row.isPrimary && row.brand == icon)
        try service.updateAccount(id: id, name: "Banco", iconName: "house.fill", colorName: "blue",
            isPrimary: true, operationID: "rename")
        let backup = SpendWiseV2BackupService(context: context)
        try backup.importData(backup.exportData())
        let reopened = ModelContext(container)
        let account = try #require(try SpendAccountV2Repository(context: reopened).account(id: id))
        #expect(account.name == "Banco" && account.brand == icon)
        #expect(account.currentBalanceMinorUnits == 12500)
        try SpendAccountV2Service(context: reopened).updateAccount(id: id, name: "Banco", iconName: "house.fill",
            colorName: "blue", isPrimary: true, operationID: "clear", brand: AccountBrand())
        #expect(account.brand == AccountBrand())
        #expect(account.currentBalanceMinorUnits == 12500)
    }

    @Test
    func accountDetailViewModelScopesV2MovementsAndTotals() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let service = SpendAccountV2Service(context: context)
        let account = try service.createAccount(
            name: "Principal", currencyCode: "EUR", minorUnitScale: 2,
            iconName: "wallet.pass", colorName: "blue",
            initialBalance: MoneyV2Value(minorUnits: 10_000, currencyCode: "EUR", minorUnitScale: 2),
            isPrimary: true
        )
        context.insert(AccountMovementV2(
            effectID: "account-in", operationID: "account-in-op", effectRole: "income",
            accountID: account.id, amountMinorUnits: 2_000, currencyCode: "EUR",
            occurredAt: .now, kind: "income"
        ))
        context.insert(AccountMovementV2(
            effectID: "account-out", operationID: "account-out-op", effectRole: "expense",
            accountID: account.id, amountMinorUnits: -700, currencyCode: "EUR",
            occurredAt: .now, kind: "expense"
        ))
        try context.save()

        let viewModel = SpendAccountDetailV2ViewModel(context: context, accountID: account.id)
        viewModel.reload()
        #expect(viewModel.visibleMovements.count == 2)
        #expect(viewModel.positiveTotalMinorUnits == 2_000)
        #expect(viewModel.negativeTotalMinorUnits == 700)
        #expect(viewModel.row?.iconName == "wallet.pass")
    }

    @Test
    func balanceAdjustmentUpdatesAccountAndIsIdempotent() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let service = SpendAccountV2Service(context: context)
        let account = try service.createAccount(
            name: "Principal", currencyCode: "EUR", minorUnitScale: 2,
            iconName: "wallet.pass", colorName: "blue",
            initialBalance: MoneyV2Value(minorUnits: 10_000, currencyCode: "EUR", minorUnitScale: 2),
            isPrimary: true
        )

        try service.adjustBalance(accountID: account.id, differenceMinorUnits: -1_250, operationID: "adjustment-1", note: "Correção")
        try service.adjustBalance(accountID: account.id, differenceMinorUnits: -1_250, operationID: "adjustment-1", note: "Correção")

        #expect(account.currentBalanceMinorUnits == 8_750)
        #expect(try context.fetch(FetchDescriptor<AccountMovementV2>()).count == 1)
        let audit = try context.fetch(FetchDescriptor<AuditLogEntryV2>())
        #expect(audit.count == 2)
        #expect(audit.filter { $0.action == "accountCreated" && $0.accountID == account.id }.count == 1)
        #expect(audit.filter { $0.action == "accountBalanceAdjusted" && $0.operationID == "adjustment-1" }.count == 1)
    }

    @Test
    func deletingAccountRejectsNonZeroBalanceAndRelatedTransfers() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let service = SpendAccountV2Service(context: context)
        let primary = try service.createAccount(
            name: "Principal", currencyCode: "EUR", minorUnitScale: 2,
            iconName: "wallet.pass", colorName: "blue",
            initialBalance: MoneyV2Value(minorUnits: 0, currencyCode: "EUR", minorUnitScale: 2),
            isPrimary: true
        )
        let secondary = try service.createAccount(
            name: "Secundária", currencyCode: "EUR", minorUnitScale: 2,
            iconName: "wallet.pass", colorName: "blue",
            initialBalance: MoneyV2Value(minorUnits: 1_000, currencyCode: "EUR", minorUnitScale: 2),
            isPrimary: false
        )

        #expect(throws: SpendAccountV2ServiceError.accountHasBalance) {
            try service.deleteAccount(id: secondary.id, operationID: "delete-non-zero")
        }

        secondary.currentBalanceMinorUnits = 0
        context.insert(AccountMovementV2(
            effectID: "transfer-credit",
            operationID: "transfer-op",
            effectRole: "transferCredit",
            accountID: primary.id,
            relatedAccountID: secondary.id,
            amountMinorUnits: 100,
            currencyCode: "EUR",
            occurredAt: .now,
            kind: "transfer"
        ))
        try context.save()

        #expect(throws: SpendAccountV2ServiceError.accountHasRelatedTransfers) {
            try service.deleteAccount(id: secondary.id, operationID: "delete-related")
        }
    }

    @Test
    func deletingSecondaryAccountRemovesItsMovementsAndKeepsPrimaryProtected() throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let service = SpendAccountV2Service(context: context)
        let primary = try service.createAccount(name: "Principal", currencyCode: "EUR", minorUnitScale: 2, iconName: "wallet.pass", colorName: "blue", initialBalance: MoneyV2Value(minorUnits: 0, currencyCode: "EUR", minorUnitScale: 2), isPrimary: true)
        let secondary = try service.createAccount(name: "Secundária", currencyCode: "EUR", minorUnitScale: 2, iconName: "wallet.pass", colorName: "blue", initialBalance: MoneyV2Value(minorUnits: 0, currencyCode: "EUR", minorUnitScale: 2), isPrimary: false)
        context.insert(AccountMovementV2(effectID: "delete-movement", operationID: "delete-op", effectRole: "adjustment", accountID: secondary.id, amountMinorUnits: 0, currencyCode: "EUR", occurredAt: .now, kind: "adjustment"))
        try context.save()

        try service.deleteAccount(id: secondary.id, operationID: "delete-account")
        #expect(try context.fetch(FetchDescriptor<SpendAccountV2>()).map(\.id) == [primary.id])
        #expect(try context.fetch(FetchDescriptor<AccountMovementV2>()).isEmpty)
        #expect(throws: SpendAccountV2ServiceError.primaryAccountCannotBeDeleted) {
            try service.deleteAccount(id: primary.id, operationID: "delete-primary")
        }
    }
}
