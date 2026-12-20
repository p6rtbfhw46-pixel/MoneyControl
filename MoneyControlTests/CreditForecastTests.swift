import Foundation
import SwiftData
import Testing
@testable import MoneyControl

@MainActor struct CreditForecastTests {
    typealias F = CreditForecast
    let a = UUID(), b = UUID(), c = UUID()

    @Test func januaryToJuly() async throws {
        let margins: [Int64] = [47440,30640,32440,46440,47440,0,256440]
        let budgets = (0..<16).map { i in
            F.Budget(key: V2PeriodKey(rawValue: 202601).addingMonths(i).rawValue,
                     income: 11200 + (i < 7 ? margins[i] : 0), due: [a:11200])
        }
        let forecast = F(loans: [.init(id: a, name: "A", debt: 169100)], budgets: budgets)
        let comparison = try await forecast.compare(.init(selected: [a]))
        let result = try #require(comparison)
        let months = result.accelerated.months
        #expect(months.map(\.remainder) == margins)
        #expect(months.last?.budget.key == 202607)
        #expect(months.last?.unused == 24510)
        #expect(months.last?.balance == 0)
        #expect(result.normal.totals[nil]?.duration == 16)
        #expect(result.normal.totals[nil]?.afterYear == 34700)
        #expect(result.normal.months.last?.payments.first?.regular == 1100)
        for id: UUID? in [a, nil] {
            let summary = try #require(result.accelerated.totals[id])
            #expect(summary.duration == 7)
            #expect(summary.regular == 78400)
            #expect(summary.extra == 90700)
            #expect(summary.afterYear == 0)
            #expect(summary.extra == result.years.first?.extra)
            #expect(summary.regular == result.years.first?.regular)
        }
    }

    @Test func allocation() throws {
        let loans = [F.Loan(id:a,name:"A",debt:2000), .init(id:b,name:"B",debt:10000), .init(id:c,name:"C",debt:20000)]
        let forecast = F(loans: loans, budgets: [.init(key:202612,income:60000)])
        #expect(try forecast.simulate(.init(selected: [])) == nil)
        for (strategy, expected) in [(F.Strategy.equal,[2000,6500,6500] as [Int64]),
                                     (.smallest,[2000,10000,3000]),(.largest,[0,0,15000])] {
            let run = try forecast.simulate(.init(selected:[a,b,c],strategy:strategy))
            #expect(run?.months.first?.payments.map(\.extra) == expected)
        }
        let pair = try forecast.simulate(.init(selected:[a,c]))
        #expect(pair?.months.first?.payments.map(\.extra) == [2000,0,13000])
        #expect(pair?.totals[nil]?.initial == 22000)
    }

    @Test func freedPaymentsAndExcludedMonths() throws {
        let start = V2PeriodKey(rawValue:202612)
        let budgets = (0..<14).map { F.Budget(key:start.addingMonths($0).rawValue,income:71200,due:[a:11200]) }
        let f = F(loans:[.init(id:a,name:"A",debt:67200),.init(id:b,name:"B",debt:900000)],budgets:budgets)
        let run = try f.simulate(.init(selected:[b],excluded:[12]))
        let m = try #require(run?.months)
        #expect(m[0].payments[0].regular == 11200)
        #expect(m[0].available == 0 && m[12].available == 0)
        #expect(m[1].budget.key == 202701)
        #expect(m[5].available == 15000)
        #expect(m[6].remainder == 71200)
        #expect(m[6].available == 17800)
        #expect(m[6].payments[0].regular == 0)
    }

    @Test func releasedInstalmentIncreasesSurplusOnlyOnce() throws {
        let loans = [F.Loan(id: a, name: "A", debt: 10000), .init(id: b, name: "B", debt: 100000)]
        let budgets = [202601, 202602].map {
            F.Budget(key: $0, income: 40000, due: [a: 10000, b: 10000])
        }
        let forecast = F(loans: loans, budgets: budgets)
        for percent in [25, 100] {
            let run = try forecast.simulate(.init(selected: [a, b], percent: percent))
            let months = try #require(run?.months)
            #expect(months.map(\.remainder) == [20000, 30000])
            #expect(months[1].released == 10000)
            #expect(months[1].payments[1].regular == 10000)
            #expect(months[1].payments[1].extra == (percent == 100 ? 30000 : 7500))
        }
    }

    @Test func negativeAndRounding() throws {
        let f = F(loans:[.init(id:a,name:"A",debt:100),.init(id:b,name:"B",debt:100)],
                  budgets:[.init(key:202601,expenses:500),.init(key:202602,income:2),
                           .init(key:202603,income:6),.init(key:202604,income:12)])
        let run = try f.simulate(.init(selected:[a,b]))
        #expect(run?.months.first?.remainder == -500)
        #expect(run?.months.map(\.available) == [0,0,2,3])
        #expect(run?.months.last?.balance == 195)
        #expect(run?.totals[nil]?.duration == nil)
    }

    @Test func longHorizon() async throws {
        let loans = (0..<40).map { F.Loan(id:UUID(),name:String($0),debt:10000000) }
        let budgets = (0..<605).map { F.Budget(key:V2PeriodKey(rawValue:202612).addingMonths($0).rawValue,income:4000) }
        let clock = ContinuousClock()
        let start = clock.now
        let result = try await F(loans:loans,budgets:budgets).compare(.init(selected:Set(loans.map(\.id))))
        print("CreditForecast 40 x 600", start.duration(to:clock.now))
        #expect(result?.accelerated.months.count == 600)
        #expect(result?.accelerated.totals[nil]?.duration == nil)
        #expect(result?.accelerated.totals[nil]?.extra == 600000)
    }

    @Test func delayedBonusAndFinalInstalment() throws {
        let start = V2PeriodKey(rawValue: 202601)
        let budgets = (0..<16).map { offset in
            F.Budget(key: start.addingMonths(offset).rawValue,
                     income: offset == 11 ? 1611200 : 11200, due: [a: 11200])
        }
        let forecast = F(loans: [.init(id: a, name: "Card", debt: 169100)], budgets: budgets)
        let paid = try forecast.simulate(.init(selected: [a]))
        #expect(paid?.totals[nil]?.duration == 12)
        #expect(paid?.totals[nil]?.regular == 134400)
        #expect(paid?.totals[nil]?.extra == 34700)
        let excluded = try forecast.simulate(.init(selected: [a], excluded: [12]))
        #expect(excluded?.totals[nil]?.duration == 16)
        #expect(excluded?.months[11].payments.first?.regular == 11200)
    }

    @Test func multiYearReconciliation() async throws {
        let start = V2PeriodKey(rawValue: 202611)
        let loans = [F.Loan(id: a, name: "A", debt: 10050), .init(id: b, name: "B", debt: 300000)]
        let budgets = (0..<600).map {
            F.Budget(key: start.addingMonths($0).rawValue, income: 25001, due: [a: 3000, b: 2000])
        }
        let forecast = F(loans: loans, budgets: budgets)
        for strategy in F.Strategy.allCases {
            let comparison = try await forecast.compare(.init(selected: [a, b], excluded: [1], strategy: strategy))
            let result = try #require(comparison)
            let scenario = result.accelerated
            let total = try #require(scenario.totals[nil])
            #expect(total.duration == scenario.months.count)
            #expect(total.duration == scenario.totals[b]?.duration)
            #expect(total.regular + total.extra == total.initial)
            #expect(result.years.reduce(0) { $0 + $1.extra } == total.extra)
            #expect(result.years.reduce(0) { $0 + $1.regular } == total.regular)
            for month in scenario.months {
                #expect(month.unused >= 0)
                #expect(month.payments.allSatisfy { $0.closing >= 0 })
                #expect(month.payments.reduce(0) { $0 + $1.extra } == month.available - month.unused)
                #expect(month.payments.reduce(0) { $0 + $1.closing } == month.balance)
                #expect(month.payments.reduce(0) { $0 + $1.regular } + month.remainder == 25001)
            }
        }
    }

    @Test func preferencesTrackOnlyOutstandingLoans() throws {
        let suite = "CreditForecastTests." + UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = CreditForecastPreferences(defaults: defaults)
        let first = F.Loan(id: a, name: "A", debt: 10000)
        let second = F.Loan(id: b, name: "B", debt: 20000)
        let third = F.Loan(id: c, name: "C", debt: 5000)
        #expect(store.restore(loans: [first, second]).selected == [a,b])
        let choices = F.Options(selected: [a], percent: 75, excluded: [2,8], strategy: .largest)
        store.save(choices, loans: [first,second])
        let reopened = CreditForecastPreferences(defaults: try #require(UserDefaults(suiteName: suite)))
        #expect(reopened.restore(loans: [second,first]) == choices)
        #expect(reopened.restore(loans: [second]).selected.isEmpty)
        #expect(reopened.restore(loans: [second,third]).selected == [c])
        reopened.save(.init(selected: []), loans: [second,third])
        #expect(store.restore(loans: [second,third]).selected.isEmpty)
        #expect(store.restore(loans: [third]).selected.isEmpty)
        #expect(store.restore(loans: [second,third]).selected == [b])
    }

    @Test(arguments: [true, false])
    func savedChoicesDoNotPostOrBlockPayments(selected: Bool) async throws {
        let suite = "CreditForecastTests." + UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = CreditForecastPreferences(defaults: defaults)
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let accounts = AssetAccountServiceV2(context: context)
        let loan = try accounts.createCreditAccount(name: "A", initialDebtMinorUnits: 10000, currencyCode: "EUR")
        let other = try accounts.createCreditAccount(name: "B", initialDebtMinorUnits: 20000, currencyCode: "EUR")
        let bank = SpendAccountV2(name: "Bank", currencyCode: "EUR", minorUnitScale: 2, initialBalanceMinorUnits: 50000)
        context.insert(bank)
        try context.save()
        let id = loan.id
        func rows() throws -> [F.Loan] {
            try ModelContext(container).fetch(FetchDescriptor<CreditAccountV2>()).map {
                F.Loan(id: $0.id, name: $0.name, debt: $0.currentBalanceMinorUnits)
            }
        }
        let saved = F.Options(selected: selected ? [id,other.id] : [other.id], percent: 50,
                              excluded: [2,3], strategy: .smallest)
        store.save(saved, loans: try rows())
        try AssetMovementServiceV2(context: context).createCreditEntry(creditID: id, amount: 10000,
            kind: .payment, date: .now, note: "Pending", category: "needs", expenseName: "Card",
            accountID: bank.id, paid: false, operationID: "scheduled")
        let transaction = try #require(try context.fetch(FetchDescriptor<MonthlyTransactionV2>()).first)
        let before = try await F.load(container: container, loans: rows(), now: .now)
        #expect(before.budgets[0].due[id] == 10000)
        _ = try await before.compare(store.restore(loans: before.loans))
        #expect(bank.currentBalanceMinorUnits == 50000)
        #expect(loan.currentBalanceMinorUnits == 10000)
        #expect(try context.fetchCount(FetchDescriptor<AccountMovementV2>()) == 0)
        let payment = PaymentServiceV2(context: context)
        for (index, amount) in [Int64(4000),6000].enumerated() {
            try payment.recordPayment(transactionID: transaction.id, accountID: bank.id, amountMinorUnits: amount,
                                      operationID: "pay-\(index)", effectID: "effect-\(index)")
            let fresh = try await F.load(container: container, loans: rows(), now: .now)
            let restored = store.restore(loans: fresh.loans)
            #expect(restored.percent == 50 && restored.excluded == [2,3] && restored.strategy == .smallest)
            #expect(restored.selected.contains(id) == (selected && index == 0))
            #expect((fresh.budgets[0].due[id] ?? 0) == (index == 0 ? 6000 : 0))
            _ = try await fresh.compare(restored)
            #expect(bank.currentBalanceMinorUnits == (index == 0 ? 46000 : 40000))
            #expect(loan.currentBalanceMinorUnits == (index == 0 ? 6000 : 0))
            #expect(other.currentBalanceMinorUnits == 20000)
        }
        try accounts.deleteCreditAccount(id: id, operationID: "delete-paid")
        let remaining = try rows()
        #expect(remaining.map(\.id) == [other.id])
        #expect(store.restore(loans: remaining).selected == [other.id])
        #expect(try context.fetchCount(FetchDescriptor<AccountMovementV2>()) == 2)
        #expect(try DataIntegrityServiceV2(context: context).reconcileSpendAccount(id: bank.id).isConsistent)
    }

    @Test func virtualCalendar() async throws {
        let container = try SpendWiseV2PreviewContainer.makeInMemory()
        let context = ModelContext(container)
        let now = Date.monthStart(month:12,year:2026)
        func plan(_ frequency: String, _ amount: Int64) -> RecurringTransactionV2 {
            let p = RecurringTransactionV2(stableIdentity:frequency,revisionID:"1",startsAt:now,
                frequency:frequency,descriptionText:"Test",amountMinorUnits:amount,currencyCode:"EUR",
                minorUnitScale:2,kind:"expense")
            context.insert(p)
            return p
        }
        let monthly = plan("monthly",11200)
        monthly.linkedCreditID = a
        let annual = plan("annual",2000)
        annual.endsAt = Date.monthStart(month:1,year:2028)
        let income = plan("quarterly",40000)
        income.kind = "income"
        income.budgetPeriodRule = "nextMonth"
        func row(_ identity: String, _ series: UUID?, _ amount: Int64, _ paid: Int64) {
            context.insert(MonthlyTransactionV2(occurrenceIdentity:identity,periodID:UUID(),periodKey:202612,
                recurringTransactionID:series,occurrenceKey:identity,scheduledDate:now,descriptionText:"Test",
                scheduledAmountMinorUnits:amount,paidOrReceivedAmountMinorUnits:paid,currencyCode:"EUR",
                kind:"expense",status:amount == paid ? "paid" : "partiallyPaid",linkedCreditID: series == nil ? nil : a))
        }
        row("monthly::202612-monthly-slot",monthly.id,11200,200)
        row("once",nil,300,100)
        row("annual::202612-annual-slot",annual.id,2000,2000)
        try context.save()
        let loaded = try await F.load(container:container,loans:[.init(id:a,name:"A",debt:169100)],now:now)
        let months = loaded.budgets
        #expect(months[0].due[a] == 11000)
        #expect(months[0].expenses == 200)
        #expect(months[1].income == 40000 && months[2].income == 0)
        #expect(months[12].expenses == 2000 && months[24].expenses == 0)
        #expect(months[599].due[a] == 11200)
        #expect(try context.fetchCount(FetchDescriptor<MonthlyTransactionV2>()) == 3)
    }
}
