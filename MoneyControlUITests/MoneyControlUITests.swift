//
//  MoneyControlUITests.swift
//  MoneyControlUITests
//
//  Created by Paulo Gaio on 29/07/2026.
//

import XCTest

final class MoneyControlUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false

        app = XCUIApplication()
        app.launchArguments = [
            "-currentAccountPaymentFilter", "all", "-currentAccountIncomeFilter", "all",
            "-SpendWiseIsolatedStore", "-DisableAutomaticTutorials",
            "-hasSeenOnboarding", "YES",
            "-hasCompletedInitialSetup", "YES",
            "-appLockEnabled", "NO",
            "-AppleLanguages", "(en)",
            "-AppleLocale", "en_US"
        ]
    }

    override func tearDownWithError() throws {
        app.terminate()
        app = nil
    }

    @MainActor
    private func openTutorial(_ id: String, portuguese: Bool = false) throws {
        if portuguese {
            let language = try XCTUnwrap(app.launchArguments.firstIndex(of: "-AppleLanguages"))
            let locale = try XCTUnwrap(app.launchArguments.firstIndex(of: "-AppleLocale"))
            app.launchArguments[language + 1] = "(pt-PT)"
            app.launchArguments[locale + 1] = "pt_PT"
        }
        app.launchArguments += ["-launchPaymentReminderEnabled", "NO"]
        if id.hasPrefix("planning") {
            try launchPlanningFixture()
        } else {
            try launchPaymentFixture()
        }
        let settings = app.buttons[portuguese ? "Configurações" : "Settings"].firstMatch
        XCTAssertTrue(settings.waitForExistence(timeout: 5))
        settings.tap()
        let menu = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", portuguese ? "Tutoriais" : "Tutorials")).firstMatch
        XCTAssertTrue(menu.waitForExistence(timeout: 5))
        menu.tap()
        let row = app.buttons["tutorial." + id].firstMatch
        XCTAssertTrue(app.navigationBars[portuguese ? "Tutoriais" : "Tutorials"].waitForExistence(timeout: 5))
        for _ in 0..<4 where !row.exists || !row.isHittable { app.swipeUp() }
        XCTAssertTrue(row.isHittable, id)
        if portuguese { captureGuide("Tutoriais") }
        row.tap()
    }

    @MainActor
    private func captureGuide(_ title: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = title
        shot.lifetime = .keepAlways
        add(shot)
    }

    @MainActor
    private func checkStep(_ index: Int, of count: Int, portuguese: Bool = false) {
        let step = element(identifier: "tutorial.step")
        if !step.exists { XCTAssertTrue(step.waitForExistence(timeout: 6)) }
        let label = portuguese ? "Passo \(index) de \(count)" : "Step \(index) of \(count)"
        if step.label != label { XCTAssertTrue(step.wait(for: \.label, toEqual: label, timeout: 4), step.label) }
    }

    @MainActor
    func testTutorialFirstSteps() throws {
        try openTutorial("firstSteps", portuguese: true)
        try finishAccountIntroduction(portuguese: true)
        XCTAssertTrue(app.staticTexts["Comece pelas recorrências"].firstMatch.exists)
        captureGuide("Configurar recorrências")
        app.buttons["tutorial.later"].firstMatch.tap()
        XCTAssertTrue(app.buttons["tutorial.later"].firstMatch.waitForNonExistence(timeout: 4))
        XCTAssertFalse(app.buttons["recurring.add"].exists)
    }

    @MainActor
    private func finishAccountIntroduction(portuguese: Bool) throws {
        for index in 1...5 {
            checkStep(index, of: 5, portuguese: portuguese)
            if portuguese { captureGuide("Visita \(index)") }
            element(identifier: "tutorial.next").tap()
        }
        XCTAssertTrue(app.buttons["tutorial.configureRecurring"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Save"].exists)
    }

    @MainActor
    func testTutorialExpense() throws {
        try openTutorial("newExpense")
        for index in 1...6 {
            checkStep(index, of: 6)
            if index == 1 || index == 6 { captureGuide("Expense \(index)") }
            element(identifier: "tutorial.next").tap()
        }
        XCTAssertTrue(element(identifier: "tutorial.step").waitForNonExistence(timeout: 4))
    }

    @MainActor
    func testPortugueseRecurringGuide() throws {
        try openTutorial("automateMonth", portuguese: true)
        checkStep(1, of: 5, portuguese: true)
        XCTAssertTrue(app.staticTexts["Total mensal de despesas recorrentes"].firstMatch.exists)
        XCTAssertTrue(app.staticTexts["Automatize o seu mês"].firstMatch.exists)
        captureGuide("Recurring summary PT")
    }

    @MainActor
    func testTutorialRecurring() throws {
        try openTutorial("automateMonth")
        checkStep(1, of: 5)
        XCTAssertTrue(app.staticTexts["Monthly recurring expenses"].firstMatch.exists)
        XCTAssertTrue(app.staticTexts["Automate your month"].firstMatch.exists)
        captureGuide("Recurring summary EN")
        for index in 1...5 {
            checkStep(index, of: 5)
            if index == 4 { captureGuide("Recurring") }
            if index == 3 { app.buttons["recurring.add"].firstMatch.tap() }
            else { element(identifier: "tutorial.next").tap() }
        }
        XCTAssertTrue(element(identifier: "tutorial.step").waitForNonExistence(timeout: 4))
    }

    @MainActor
    private func completeTutorial(_ id: String, steps: Int) throws {
        try openTutorial(id)
        for index in 1...steps {
            checkStep(index, of: steps)
            if index == 1 { captureGuide(id) }
            if id == "firstPayment" && index == 1 {
                app.buttons["Quick actions"].firstMatch.tap()
            } else {
                element(identifier: "tutorial.next").tap()
            }
        }
        XCTAssertTrue(element(identifier: "tutorial.step").waitForNonExistence(timeout: 4))
    }

    @MainActor
    func testTutorialInsights() throws {
        try completeTutorial("financialInsights", steps: 2)
    }

    @MainActor
    func testTutorialMonthYear() throws {
        try completeTutorial("monthYear", steps: 2)
    }

    @MainActor
    func testTutorialPayment() throws {
        try completeTutorial("firstPayment", steps: 2)
    }

    @MainActor
    func testTutorialAccounts() throws {
        try completeTutorial("multipleAccounts", steps: 2)
    }

    @MainActor
    func testTutorialSaving() throws {
        try completeTutorial("growSavings", steps: 3)
    }

    @MainActor
    func testTutorialCredit() throws {
        try completeTutorial("manageDebt", steps: 3)
    }

    @MainActor
    func testTutorialPlanning() throws {
        try completeTutorial("planFuture", steps: 1)
    }

    @MainActor
    func testTutorialPlanningItems() throws {
        try completeTutorial("planningDetail", steps: 2)
    }

    @MainActor
    func testTutorialPlanningMovement() throws {
        try completeTutorial("planningMovement", steps: 3)
    }

    @MainActor
    func testLaunchesMainInterface() throws {
        app.launch()

        XCTAssertTrue(
            element(identifier: "app.main").waitForExistence(timeout: 10),
            "The main interface should appear after launch."
        )
        XCTAssertEqual(app.state, .runningForeground)
    }

    @MainActor
    func testFreshSetupCreatesFirstAccountWithOpeningBalance() throws {
        app.launchArguments = ["-SpendWiseIsolatedStore", "-appLockEnabled", "NO", "-notificationsEnabled", "NO",
            "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launchEnvironment["SPENDWISE_SETUP_SUITE"] = UUID().uuidString
        app.launch()
        let start = app.buttons["Get started"]
        XCTAssertTrue(start.waitForExistence(timeout: 10))
        start.tap()
        let next = app.buttons["Continue"]
        XCTAssertTrue(next.waitForExistence(timeout: 5))
        next.tap()
        let field = app.textFields["0.00"].firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("125")
        app.buttons["OK"].firstMatch.tap()
        app.buttons["Open SpendWise"].tap()
        let result = XCTAttachment(screenshot: app.screenshot())
        result.name = "First installation"
        result.lifetime = .keepAlways
        add(result)
        XCTAssertTrue(element(identifier: "app.main").waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label ENDSWITH %@", "125.00"))
            .firstMatch.waitForExistence(timeout: 5))
        try finishAccountIntroduction(portuguese: false)
        XCTAssertTrue(app.staticTexts["Start with recurring transactions"].firstMatch.exists)
        captureGuide("Recurring invitation EN")
        app.buttons["tutorial.configureRecurring"].firstMatch.tap()
        checkStep(1, of: 5)
        XCTAssertTrue(app.buttons["recurring.add"].firstMatch.exists)
        app.buttons["Skip tutorial"].firstMatch.tap()
        app.buttons["OK"].firstMatch.tap()
        app.terminate()
        app.launch()
        XCTAssertTrue(element(identifier: "app.main").waitForExistence(timeout: 10))
        XCTAssertFalse(element(identifier: "tutorial.step").waitForExistence(timeout: 2))
    }

    @MainActor
    private func enableFreshGuides() {
        app.launchArguments.removeAll { $0 == "-DisableAutomaticTutorials" }
        app.launchArguments += ["-notificationsEnabled", "NO", "-launchPaymentReminderEnabled", "NO"]
        app.launchEnvironment["SPENDWISE_SETUP_SUITE"] = UUID().uuidString
    }

    @MainActor
    private func skipGuide(_ count: Int) {
        checkStep(1, of: count)
        app.buttons["Skip tutorial"].firstMatch.tap()
        XCTAssertTrue(element(identifier: "tutorial.step").waitForNonExistence(timeout: 4))
    }

    @MainActor
    func testAutomaticGuidesOnlyOnFirstVisit() throws {
        enableFreshGuides()
        try launchPaymentFixture()
        let step = element(identifier: "tutorial.step")
        skipGuide(5)
        XCTAssertFalse(app.buttons["tutorial.configureRecurring"].exists)
        for visit in 1...2 {
            app.buttons["Add"].firstMatch.tap()
            app.buttons["Expense"].firstMatch.tap()
            if visit == 1 { skipGuide(6) }
            else { XCTAssertFalse(step.waitForExistence(timeout: 2)) }
            app.buttons["Cancel"].firstMatch.tap()
        }
        app.buttons["current.flexible"].firstMatch.tap()
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Flexible insurance")).firstMatch.tap()
        app.buttons["Pay"].firstMatch.tap()
        skipGuide(2)
        app.buttons["Cancel"].firstMatch.tap()
        app.tabBars.firstMatch.buttons.element(boundBy: 1).tap()
        app.buttons["Month and Year Analysis"].firstMatch.tap()
        skipGuide(2)
        app.buttons["Insights"].firstMatch.tap()
        skipGuide(2)
        app.tabBars.firstMatch.buttons.element(boundBy: 0).tap()
        skipGuide(2)
        app.tabBars.firstMatch.buttons.element(boundBy: 2).tap()
        app.buttons.containing(.staticText, identifier: "Recurring").firstMatch.tap()
        skipGuide(5)
        app.terminate()
        app.launch()
        XCTAssertTrue(element(identifier: "app.main").waitForExistence(timeout: 10))
        XCTAssertFalse(step.waitForExistence(timeout: 2))
    }

    @MainActor
    func testAutomaticManagementGuides() throws {
        enableFreshGuides()
        try launchPlanningFixture()
        skipGuide(5)
        app.tabBars.firstMatch.buttons.element(boundBy: 2).tap()
        func open(_ name: String) {
            let card = app.buttons.containing(.staticText, identifier: name).firstMatch
            for _ in 0..<4 where !card.exists || !card.isHittable { app.swipeUp() }
            card.tap()
        }
        for (area, action) in [("Savings", "Add Saving"), ("Credits", "Add Credit")] {
            open(area)
            app.buttons[action].firstMatch.tap()
            skipGuide(3)
            app.buttons["Cancel"].firstMatch.tap()
            app.navigationBars.firstMatch.buttons.element(boundBy: 0).tap()
        }
        open("Planning")
        skipGuide(1)
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Test trip")).firstMatch.tap()
        skipGuide(2)
        let hotel = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Test hotel")).firstMatch
        if !hotel.isHittable { app.swipeUp() }
        hotel.tap()
        let details = app.buttons["Budget / Movements"].firstMatch
        if !details.isHittable { app.swipeUp() }
        details.tap()
        let add = app.buttons["Add movement"].firstMatch
        if !add.isHittable { app.swipeUp() }
        add.tap()
        skipGuide(3)
    }

    @MainActor
    func testEditingAndDeletingReceivedIncomeAfterRestore() throws {
        let calendar = Calendar.current
        let now = Date()
        let components = calendar.dateComponents([.year, .month], from: now)
        let year = try XCTUnwrap(components.year)
        let month = try XCTUnwrap(components.month)
        let key = String(year * 100 + month)
        let date = ISO8601DateFormatter().string(from: now)
        let accountID = UUID().uuidString
        let periodID = UUID().uuidString
        let receiptID = UUID().uuidString
        let records: [[String: Any]] = [
            ["type": "period", "fields": ["id": periodID, "periodKey": key, "year": String(year), "month": String(month)]],
            ["type": "spendAccount", "fields": ["id": accountID, "name": "Test account", "currency": "EUR",
                "scale": "2", "initial": "500", "current": "10500", "primary": "true"]],
            ["type": "transaction", "fields": ["id": receiptID, "periodID": periodID, "periodKey": key,
                "occurrenceIdentity": "test-salary", "occurrenceKey": "test-salary", "scheduledDate": date,
                "kind": "income", "status": "paid", "description": "Test salary", "currency": "EUR",
                "scheduledAmount": "10000", "paidAmount": "10000", "accountID": accountID]]
        ]
        let data = try JSONSerialization.data(withJSONObject: [
            "format": "spendwise-v2-backup", "version": 1, "createdAt": date, "records": records
        ])
        app.launchEnvironment["SPENDWISE_UI_BACKUP"] = String(decoding: data, as: UTF8.self)
        app.launch()
        let receipt = app.buttons.matching(NSPredicate(format: "label CONTAINS %@ AND label CONTAINS %@", "Test salary", "Received")).firstMatch
        XCTAssertTrue(receipt.waitForExistence(timeout: 10))
        let list = XCTAttachment(screenshot: app.screenshot())
        list.name = "Received salary"
        list.lifetime = .keepAlways
        add(list)
        receipt.tap()
        let edit = app.buttons["Edit"].firstMatch
        XCTAssertTrue(edit.waitForExistence(timeout: 5))
        edit.tap()
        XCTAssertTrue(app.buttons["Cancel"].waitForExistence(timeout: 5))
        let editor = XCTAttachment(screenshot: app.screenshot())
        editor.name = "Received salary editor"
        editor.lifetime = .keepAlways
        add(editor)
        let clear = app.buttons["Clear"].firstMatch
        for _ in 0..<4 where !clear.isHittable { app.swipeUp() }
        XCTAssertTrue(clear.isHittable)
        clear.tap()
        let input = app.textFields["0,00"].firstMatch
        input.tap()
        input.typeText("125")
        XCTAssertEqual(input.value as? String, "125")
        let confirm = app.buttons["Confirm"].firstMatch
        XCTAssertTrue(confirm.isHittable)
        confirm.tap()
        XCTAssertTrue(receipt.waitForExistence(timeout: 8))
        let edited = app.buttons.matching(NSPredicate(format: "label CONTAINS %@ AND label CONTAINS %@ AND label CONTAINS %@", "Test salary", "Received", "125.00")).firstMatch
        XCTAssertTrue(edited.waitForExistence(timeout: 6), receipt.label)
        XCTAssertTrue(receipt.label.contains("125.00"), receipt.label)
        func balance(_ amount: String) -> XCUIElement {
            app.staticTexts.matching(NSPredicate(format: "label ENDSWITH %@", amount)).firstMatch
        }
        XCTAssertTrue(balance("130.00").waitForExistence(timeout: 5))
        let delete = app.buttons["Delete"].firstMatch
        if !delete.exists { receipt.tap() }
        delete.tap()
        app.alerts.buttons["Delete"].tap()
        XCTAssertTrue(app.staticTexts["Add expenses or income for this month."].firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(balance("5.00").waitForExistence(timeout: 5))
    }

    @MainActor
    func testLaunchNoticeSeparatesLastMonthAndTodayAndSkipsFlexibleExpenses() throws {
        let calendar = Calendar.current
        let now = Date()
        let previous = try XCTUnwrap(calendar.date(byAdding: .month, value: -1, to: now))
        let formatter = ISO8601DateFormatter()
        let account = UUID().uuidString
        var records: [[String: Any]] = [
            ["type": "spendAccount", "fields": ["id": account, "name": "Account", "currency": "EUR",
                "scale": "2", "initial": "10000", "current": "10000", "primary": "true"]]
        ]
        for (date, names) in [(previous, ["Last month rent"]), (now, ["Due today bill", "Flexible envelope"])] {
            let year = calendar.component(.year, from: date)
            let month = calendar.component(.month, from: date)
            let key = String(year * 100 + month)
            let period = UUID().uuidString
            records.append(["type": "period", "fields": ["id": period, "periodKey": key, "year": String(year), "month": String(month)]])
            for name in names {
                records.append(["type": "transaction", "fields": ["id": UUID().uuidString, "periodID": period,
                    "periodKey": key, "occurrenceIdentity": name, "occurrenceKey": name, "scheduledDate": formatter.string(from: date),
                    "kind": "expense", "status": "projected", "description": name, "currency": "EUR", "scheduledAmount": "2500",
                    "accountID": account, "wholeMonthExpense": String(name == "Flexible envelope")]])
            }
        }
        let data = try JSONSerialization.data(withJSONObject: [
            "format": "spendwise-v2-backup", "version": 1, "createdAt": formatter.string(from: now), "records": records
        ])
        app.launchEnvironment["SPENDWISE_UI_BACKUP"] = String(decoding: data, as: UTF8.self)
        app.launchArguments += ["-launchPaymentReminderEnabled", "YES", "-overdueExpenseNoticeSuppressedAt", "0"]
        app.launch()
        XCTAssertTrue(app.navigationBars["Expenses to pay"].waitForExistence(timeout: 10))
        let message = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "There are unpaid expenses from last month:")).firstMatch
        XCTAssertTrue(message.exists)
        XCTAssertTrue(message.label.contains("Last month rent"))
        XCTAssertTrue(message.label.contains("There are expenses due today that are still unpaid:"))
        XCTAssertTrue(message.label.contains("Due today bill"))
        XCTAssertFalse(message.label.contains("Flexible envelope"))
    }

    @MainActor
    func testSettledCreditFilterAndMonthlyVariationAfterRestore() throws {
        let date = ISO8601DateFormatter().string(from: Date())
        let id = UUID().uuidString
        let credit = ["id": id, "name": "Test card", "details": "Lisbon", "status": "settled", "currency": "EUR",
                      "current": "10500", "limit": "20000", "updatedAt": date]
        let opening = ["accountID": id, "effectID": "initial", "operationID": "initial", "kind": "openingBalance",
                       "currency": "EUR", "amount": "10000", "date": date]
        let purchase = ["accountID": id, "effectID": "extra", "operationID": "extra", "kind": "purchase",
                       "currency": "EUR", "amount": "500", "date": date]
        let data = try JSONSerialization.data(withJSONObject: [
            "format": "spendwise-v2-backup", "version": 1, "createdAt": date,
            "records": [["type": "creditAccount", "fields": credit], ["type": "creditMovement", "fields": opening],
                        ["type": "creditMovement", "fields": purchase]]
        ])
        app.launchEnvironment["SPENDWISE_UI_BACKUP"] = String(decoding: data, as: UTF8.self)
        app.launch()
        XCTAssertTrue(element(identifier: "app.main").waitForExistence(timeout: 10))
        app.tabBars.firstMatch.buttons.element(boundBy: 2).tap()
        let card = app.buttons.containing(.staticText, identifier: "Credits").firstMatch
        for _ in 0..<4 where !card.exists || !card.isHittable { app.swipeUp() }
        card.tap()
        XCTAssertTrue(app.staticTexts["You do not have any credits registered yet."].waitForExistence(timeout: 5))
        app.switches["Show settled"].firstMatch.tap()
        let trip = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Test card - Lisbon")).firstMatch
        XCTAssertTrue(trip.waitForExistence(timeout: 5))
        XCTAssertTrue(trip.label.contains("105.00") && trip.label.contains("200.00"), trip.label)
        XCTAssertTrue(trip.label.contains("↑ $5.00"), trip.label)
        trip.tap()
        XCTAssertTrue(app.navigationBars["Test card - Lisbon"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Month summary"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Debt evolution"].exists)
        let movements = app.buttons["Movements"].firstMatch
        for _ in 0..<3 where !movements.isHittable { app.swipeUp() }
        movements.tap()
        XCTAssertTrue(app.navigationBars["Add movement"].waitForExistence(timeout: 5))
        app.buttons["Cancel"].firstMatch.tap()
        app.buttons["OK"].firstMatch.tap()
        app.buttons["Add Credit"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["New Credit"].waitForExistence(timeout: 5))
        let description = app.textFields["Description"].firstMatch
        description.tap()
        description.typeText("Zero")
        app.navigationBars.buttons["Save"].firstMatch.tap()
        let newCard = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Credit Card - Zero")).firstMatch
        XCTAssertTrue(newCard.waitForExistence(timeout: 6))
        XCTAssertTrue(newCard.label.contains("0.00"), newCard.label)
        newCard.tap()
        app.buttons["credit.detail.actions"].firstMatch.tap()
        app.buttons["Edit Credit"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Edit Credit"].waitForExistence(timeout: 5))
        XCTAssertEqual(description.value as? String, "Zero")
        description.tap()
        description.typeText(" Edited")
        app.navigationBars.buttons["Save"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Credit Card - Zero Edited"].waitForExistence(timeout: 6))
    }

    @MainActor
    func testClosedSavingFilterAndMonthlyVariationAfterRestore() throws {
        let date = ISO8601DateFormatter().string(from: Date())
        let id = UUID().uuidString
        let saving = ["id": id, "name": "Test trip", "details": "Lisbon", "status": "closed", "currency": "EUR",
                      "current": "10500", "target": "20000", "updatedAt": date]
        let opening = ["accountID": id, "effectID": "initial", "operationID": "initial", "kind": "openingBalance",
                       "currency": "EUR", "amount": "10000", "date": date]
        let deposit = ["accountID": id, "effectID": "extra", "operationID": "extra", "kind": "deposit",
                       "currency": "EUR", "amount": "500", "date": date]
        let data = try JSONSerialization.data(withJSONObject: [
            "format": "spendwise-v2-backup", "version": 1, "createdAt": date,
            "records": [["type": "savingAccount", "fields": saving], ["type": "savingMovement", "fields": opening],
                        ["type": "savingMovement", "fields": deposit]]
        ])
        app.launchEnvironment["SPENDWISE_UI_BACKUP"] = String(decoding: data, as: UTF8.self)
        app.launch()
        XCTAssertTrue(element(identifier: "app.main").waitForExistence(timeout: 10))
        app.tabBars.firstMatch.buttons.element(boundBy: 2).tap()
        let card = app.buttons.containing(.staticText, identifier: "Savings").firstMatch
        for _ in 0..<4 where !card.exists || !card.isHittable { app.swipeUp() }
        card.tap()
        XCTAssertTrue(app.staticTexts["You do not have any savings registered yet."].waitForExistence(timeout: 5))
        app.switches["Show closed"].firstMatch.tap()
        let trip = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Test trip - Lisbon")).firstMatch
        XCTAssertTrue(trip.waitForExistence(timeout: 5))
        XCTAssertTrue(trip.label.contains("105.00") && trip.label.contains("200.00"), trip.label)
        XCTAssertTrue(trip.label.contains("↑ $5.00"), trip.label)
        trip.tap()
        XCTAssertTrue(app.navigationBars["Test trip - Lisbon"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Month summary"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Saving evolution"].exists)
        let movements = app.buttons["Movements"].firstMatch
        for _ in 0..<3 where !movements.isHittable { app.swipeUp() }
        XCTAssertTrue(app.staticTexts["Saving deposit"].exists)
        movements.tap()
        XCTAssertTrue(app.navigationBars["Add movement"].waitForExistence(timeout: 5))
        XCTAssertTrue(element(identifier: "savingMovement.balancePreview").exists)
        app.navigationBars["Add movement"].buttons["Cancel"].tap()
        app.navigationBars["Test trip - Lisbon"].buttons["OK"].tap()
        app.buttons["Add Saving"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["New Saving"].waitForExistence(timeout: 5))
        app.navigationBars["New Saving"].buttons["Cancel"].tap()
    }

    @MainActor
    private func launchPlanningFixture() throws {
        let date = ISO8601DateFormatter().string(from: Date())
        let plan = ["id": UUID().uuidString, "name": "Test trip", "type": "travel", "budget": "20000",
                    "status": "active", "createdAt": date, "updatedAt": date]
        let item = ["id": UUID().uuidString, "planningID": try XCTUnwrap(plan["id"]),
                    "title": "Test hotel", "target": "10000", "currency": "EUR", "sort": "0"]
        let entry = ["effectID": "booking", "operationID": "booking", "planningID": try XCTUnwrap(plan["id"]),
                     "planningItemID": try XCTUnwrap(item["id"]), "title": "Test booking", "amount": "4500",
                     "currency": "EUR", "date": date, "kind": "planningOnly"]
        let data = try JSONSerialization.data(withJSONObject: [
            "format": "spendwise-v2-backup", "version": 1, "createdAt": date,
            "records": [["type": "planning", "fields": plan], ["type": "planningItem", "fields": item],
                        ["type": "planningMovement", "fields": entry]]
        ])
        app.launchEnvironment["SPENDWISE_UI_BACKUP"] = String(decoding: data, as: UTF8.self)
        app.launch()
        XCTAssertTrue(element(identifier: "app.main").waitForExistence(timeout: 10))
    }

    @MainActor
    func testRestoredPlanningOpensOriginalEditorAndDeletesFromManagement() throws {
        try launchPlanningFixture()
        let shortcut = app.buttons["Test trip"].firstMatch
        XCTAssertTrue(shortcut.waitForExistence(timeout: 5))
        let filter = app.buttons["Filters"].firstMatch
        XCTAssertLessThanOrEqual(filter.frame.maxY + 8, app.tabBars.firstMatch.frame.minY)
        XCTAssertEqual(shortcut.frame.width, filter.frame.width, accuracy: 1)
        captureGuide("Planning shortcuts")
        app.tabBars.firstMatch.buttons.element(boundBy: 2).tap()
        let card = app.buttons.containing(.staticText, identifier: "Planning").firstMatch
        for _ in 0..<4 where !card.exists || !card.isHittable { app.swipeUp() }
        XCTAssertTrue(card.isHittable)
        card.tap()
        let trip = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Test trip")).firstMatch
        XCTAssertTrue(trip.waitForExistence(timeout: 5))
        XCTAssertTrue(trip.label.contains("200.00"), trip.label)
        trip.tap()
        XCTAssertTrue(app.navigationBars["Test trip"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Unplanned"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Completed movements"].exists)
        let hotel = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Test hotel")).firstMatch
        XCTAssertTrue(hotel.waitForExistence(timeout: 5))
        XCTAssertTrue(hotel.label.contains("45.00"), hotel.label)
        if !hotel.isHittable { app.swipeUp() }
        hotel.tap()
        let details = app.buttons["Budget / Movements"].firstMatch
        if !details.isHittable { app.swipeUp() }
        details.tap()
        XCTAssertTrue(app.staticTexts["Test booking"].waitForExistence(timeout: 5))
        let add = app.buttons["Add movement"].firstMatch
        if !add.isHittable { app.swipeUp() }
        add.tap()
        XCTAssertTrue(app.navigationBars["New movement"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Affect SpendWise"].exists)
        app.navigationBars["New movement"].buttons["Cancel"].tap()
        app.navigationBars["Test hotel"].buttons.element(boundBy: 0).tap()
        app.navigationBars["Test trip"].buttons.element(boundBy: 0).tap()
        XCTAssertTrue(trip.waitForExistence(timeout: 5))
        trip.press(forDuration: 1)
        app.buttons["Edit"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Edit planning"].waitForExistence(timeout: 5))
        app.buttons["Renovation"].firstMatch.tap()
        app.buttons["Save"].firstMatch.tap()
        let updated = app.buttons.matching(NSPredicate(format: "label CONTAINS %@ AND label CONTAINS %@", "Test trip", "Renovation")).firstMatch
        XCTAssertTrue(updated.waitForExistence(timeout: 5))
        XCTAssertTrue(updated.label.contains("200.00"), updated.label)
        trip.press(forDuration: 1)
        app.buttons["Delete"].firstMatch.tap()
        app.alerts.buttons["Delete"].tap()
        XCTAssertTrue(app.staticTexts["No planning yet"].waitForExistence(timeout: 5))
    }

    @MainActor
    private func launchPaymentFixture(scheduleOnFirst: Bool = false, includeAssets: Bool = false, extraBills: Int = 0, pendingIncome: Bool = false) throws {
        let calendar = Calendar.current
        let time = pendingIncome ? try XCTUnwrap(calendar.date(byAdding: .month, value: 1, to: Date())) : Date()
        let date = ISO8601DateFormatter().string(from: time)
        let year = calendar.component(.year, from: time)
        let month = calendar.component(.month, from: time)
        let key = String(year * 100 + month)
        let period = UUID().uuidString
        let account = UUID().uuidString
        var records: [[String: Any]] = [
            ["type": "period", "fields": ["id": period, "periodKey": key, "year": String(year), "month": String(month)]],
            ["type": "spendAccount", "fields": ["id": account, "name": "First bank", "currency": "EUR",
                "scale": "2", "initial": "30000", "current": "30000", "primary": "true"]],
            ["type": "spendAccount", "fields": ["id": UUID().uuidString, "name": "Other bank", "currency": "EUR",
                "scale": "2", "initial": "0", "current": "0", "primary": "false"]],
            ["type": "transaction", "fields": ["id": UUID().uuidString, "periodID": period, "periodKey": key,
                "accountID": account, "occurrenceIdentity": "flex", "occurrenceKey": "flex",
                "scheduledDate": scheduleOnFirst ? ISO8601DateFormatter().string(from: calendar.dateInterval(of: .month, for: time)!.start) : date,
                "kind": "expense", "status": "projected", "description": "Flexible insurance", "currency": "EUR",
                "scheduledAmount": "10000", "wholeMonthExpense": "true"]]
        ]
        if pendingIncome {
            records.append(["type": "transaction", "fields": ["id": UUID().uuidString, "periodID": period, "periodKey": key,
                "accountID": account, "occurrenceIdentity": "pending", "occurrenceKey": "pending", "scheduledDate": date,
                "kind": "income", "status": "projected", "description": "Bonus pending", "incomeDescription": "Bonus pending",
                "currency": "EUR", "scheduledAmount": "12000"]])
        }
        for index in 0..<extraBills {
            let identity = "calendar-\(index)"
            records.append(["type": "transaction", "fields": ["id": UUID().uuidString, "periodID": period, "periodKey": key,
                "accountID": account, "occurrenceIdentity": identity, "occurrenceKey": identity,
                "scheduledDate": date, "kind": "expense", "status": "projected", "description": "Bill \(index)",
                "currency": "EUR", "scheduledAmount": String(100 + index)]])
        }
        if includeAssets {
            for (type, amount) in [("saving", "8500"), ("credit", "4200")] {
                let id = UUID().uuidString
                records.append(["type": type + "Account", "fields": ["id": id, "name": type, "status": "active",
                    "currency": "EUR", "current": amount, "updatedAt": date]])
                records.append(["type": type + "Movement", "fields": ["accountID": id, "effectID": type,
                    "operationID": type, "kind": "openingBalance", "currency": "EUR", "amount": amount, "date": date]])
            }
        }
        let data = try JSONSerialization.data(withJSONObject: [
            "format": "spendwise-v2-backup", "version": 1, "createdAt": date, "records": records
        ])
        app.launchEnvironment["SPENDWISE_UI_BACKUP"] = String(decoding: data, as: UTF8.self)
        app.launch()
        XCTAssertTrue(element(identifier: "app.main").waitForExistence(timeout: 10))
    }

    @MainActor
    func testPastSalaryStartsNextMonthButSimulatesJanuary() throws {
        try XCTSkipIf(Calendar.current.component(.day, from: Date()) == 1, "No earlier day this month")
        try launchPaymentFixture()
        let tabs = app.tabBars.firstMatch.buttons
        tabs.element(boundBy: 2).tap()
        app.buttons.containing(.staticText, identifier: "Recurring").firstMatch.tap()
        app.buttons["recurring.add"].firstMatch.tap()
        app.buttons["recurring.action.QuickActionReceita"].firstMatch.tap()
        let recurrence = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Monthly - ")).firstMatch
        XCTAssertTrue(recurrence.waitForExistence(timeout: 5))
        recurrence.tap()
        app.buttons["Outro dia"].firstMatch.tap()
        app.buttons["1"].firstMatch.tap()
        app.buttons["OK"].firstMatch.tap()
        let field = app.textFields["0,00"].firstMatch
        field.tap()
        field.typeText("765")
        app.buttons["Save"].firstMatch.tap()
        XCTAssertTrue(field.waitForNonExistence(timeout: 5))
        tabs.element(boundBy: 0).tap()
        XCTAssertFalse(app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Salário")).firstMatch.exists)
        XCTAssertTrue(app.staticTexts["$300.00"].firstMatch.waitForExistence(timeout: 4))
        tabs.element(boundBy: 1).tap()
        app.buttons["Insights"].firstMatch.tap()
        app.buttons["View calculation details"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["January"].firstMatch.waitForExistence(timeout: 4))
        XCTAssertTrue(app.staticTexts["$765.00"].firstMatch.exists)
    }

    @MainActor
    func testPortugueseRemainingSpend() throws {
        app.launchArguments = app.launchArguments.map { $0 == "(en)" ? "(pt-PT)" : ($0 == "en_US" ? "pt_PT" : $0) }
        try launchAnnualFixture()
        let budget = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Ainda pode gastar")).firstMatch
        XCTAssertTrue(budget.waitForExistence(timeout: 10))
        XCTAssertTrue(budget.label.contains("234,56"), budget.label)
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = "Ainda pode gastar"
        screenshot.lifetime = .keepAlways
        add(screenshot)
    }

    @MainActor
    func testPortugueseMonthSelectorLabel() throws {
        app.launchArguments = app.launchArguments.map { $0 == "(en)" ? "(pt-PT)" : ($0 == "en_US" ? "pt_PT" : $0) }
        try launchAnnualFixture()
        XCTAssertTrue(element(identifier: "app.main").waitForExistence(timeout: 10))
        app.tabBars.firstMatch.buttons.element(boundBy: 1).tap()
        XCTAssertFalse(app.buttons["Ver todos"].exists)
        XCTAssertFalse(app.staticTexts["Resumo rápido"].exists)
        let all = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Simulação de reforço")).firstMatch
        let overview = XCTAttachment(screenshot: app.screenshot())
        overview.name = "Visão Geral"
        overview.lifetime = .keepAlways
        add(overview)
        for _ in 0..<3 where !all.isHittable { app.swipeUp() }
        all.tap()
        let months = app.buttons["Configurar Meses considerados"].firstMatch
        XCTAssertTrue(months.waitForExistence(timeout: 5))
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "Configurar Meses considerados"
        shot.lifetime = .keepAlways
        add(shot)
        months.tap()
        let january = app.buttons.matching(NSPredicate(format: "label BEGINSWITH[c] %@ AND label CONTAINS %@", "Jan", "incluído na simulação")).firstMatch
        XCTAssertTrue(january.waitForExistence(timeout: 3))
        months.tap()
        XCTAssertTrue(january.waitForNonExistence(timeout: 3))
    }

    @MainActor
    private func launchAnnualFixture(payoffExample: Bool = false, twoLoans: Bool = false, savingsGoal: Bool = false) throws {
        app.launchEnvironment["SPENDWISE_SETUP_SUITE"] = UUID().uuidString
        let now = Date()
        let calendar = Calendar.current
        let formatter = ISO8601DateFormatter()
        let date = formatter.string(from: now)
        let year = calendar.component(.year, from: now)
        let month = calendar.component(.month, from: now)
        let key = String(year * 100 + month)
        let period = UUID().uuidString
        let account = UUID().uuidString
        let credit = UUID().uuidString
        let future = try XCTUnwrap(calendar.date(from: DateComponents(year: year + 1, month: 1, day: 1)))
        let debt = payoffExample ? "169100" : "600000"
        var records: [[String: Any]] = [
            ["type": "creditAccount", "fields": ["id": credit, "name": payoffExample ? "Cartão de Crédito" : "Test loan", "status": "active",
                "currency": "EUR", "current": debt, "updatedAt": date]],
            ["type": "creditMovement", "fields": ["accountID": credit, "effectID": "initial",
                "operationID": "initial", "kind": "openingBalance", "currency": "EUR", "amount": debt, "date": date]],
            ["type": "period", "fields": ["id": period, "periodKey": key, "year": String(year), "month": String(month)]],
            ["type": "spendAccount", "fields": ["id": account, "name": "Bank", "currency": "EUR",
                "scale": "2", "initial": "50000", "current": "48000", "primary": "true"]],
            ["type": "transaction", "fields": ["id": UUID().uuidString, "periodID": period, "periodKey": key,
                "accountID": account, "occurrenceIdentity": "budget", "occurrenceKey": "budget", "scheduledDate": date,
                "kind": "expense", "status": "partiallyPaid", "description": "Travel budget",
                "expenseName": "Viagens e férias", "currency": "EUR", "scheduledAmount": "125456", "paidAmount": "2000"]]
        ]
        if savingsGoal {
            let saving = UUID().uuidString
            records.append(["type": "savingAccount", "fields": ["id": saving, "name": "Trip", "details": "Lisbon",
                "status": "active", "currency": "EUR", "current": "10000", "target": "90000", "updatedAt": date]])
            records.append(["type": "savingMovement", "fields": ["accountID": saving, "effectID": "initial-trip",
                "operationID": "initial-trip", "kind": "openingBalance", "currency": "EUR", "amount": "10000", "date": date]])
        }
        if twoLoans {
            let second = UUID().uuidString
            records.append(["type": "creditAccount", "fields": ["id": second, "name": "Test loan", "details": "  Visa Revolut para despesas de viagem  ", "status": "active",
                "currency": "EUR", "current": "320000", "updatedAt": date]])
            records.append(["type": "creditMovement", "fields": ["accountID": second, "effectID": "initial-second",
                "operationID": "initial-second", "kind": "openingBalance", "currency": "EUR", "amount": "320000", "date": date]])
            records.append(["type": "recurring", "fields": ["id": UUID().uuidString, "stableIdentity": "second-payment",
                "revisionID": "1", "startsAt": formatter.string(from: future), "frequency": "monthly", "occurrenceDay": "1",
                "description": "Second payment", "kind": "expense", "amount": "8000", "currency": "EUR", "creditID": second,
                "scale": "2", "accountID": account, "status": "active", "createdAt": date]])
        }
        for kind in ["income", "expense"] {
            var fields = ["id": UUID().uuidString, "stableIdentity": kind, "revisionID": "1",
                          "startsAt": formatter.string(from: future), "frequency": "monthly", "occurrenceDay": "1",
                          "description": kind, "kind": kind, "amount": payoffExample ? "11200" : (kind == "income" ? "95000" : "15000"),
                          "currency": "EUR", "scale": "2", "accountID": account, "status": "active", "createdAt": date]
            if kind == "expense" { fields["creditID"] = credit }
            records.append(["type": "recurring", "fields": fields])
        }
        if payoffExample {
            // The old annual average gave four months even though the surplus only arrives in December.
            let december = try XCTUnwrap(calendar.date(from: DateComponents(year: year + 1, month: 12, day: 1)))
            records.append(["type": "recurring", "fields": ["id": UUID().uuidString, "stableIdentity": "bonus",
                "revisionID": "1", "startsAt": formatter.string(from: december), "frequency": "annual",
                "occurrenceDay": "1", "description": "Prémio", "kind": "income", "amount": "1600000",
                "currency": "EUR", "scale": "2", "accountID": account, "status": "active", "createdAt": date]])
        }
        let data = try JSONSerialization.data(withJSONObject: [
            "format": "spendwise-v2-backup", "version": 1, "createdAt": date, "records": records
        ])
        app.launchEnvironment["SPENDWISE_UI_BACKUP"] = String(decoding: data, as: UTF8.self)
        app.launchArguments += ["-launchPaymentReminderEnabled", "NO"]
        app.launch()
    }

    @MainActor
    private func launchWithSubscriptions() throws {
        let date = ISO8601DateFormatter().string(from: Date())
        let credit = UUID().uuidString
        let bank = UUID().uuidString
        var records: [[String: Any]] = [
            ["type": "spendAccount", "fields": ["id": bank, "name": "Bank", "currency": "EUR",
                "scale": "2", "initial": "50000", "current": "50000", "primary": "true"]],
            ["type": "creditAccount", "fields": ["id": credit, "name": "Test card", "status": "active",
                "currency": "EUR", "current": "3500", "updatedAt": date]],
            ["type": "creditMovement", "fields": ["accountID": credit, "effectID": "credit-entry::market",
                "operationID": "market", "kind": "debtIncrease", "amount": "3500", "date": date,
                "currency": "EUR", "note": "Market", "expenseCategory": "needs", "expenseName": "Supermercado"]]
        ]
        for (name, frequency, type) in [("Streaming", "monthly", "Subscrições"), ("Music", "annual", "Subscriptions"),
                                        ("Other subscription", "monthly", "Eating out")] {
            let fields = ["id": UUID().uuidString, "stableIdentity": name, "revisionID": "1",
                          "startsAt": date, "frequency": frequency, "occurrenceDay": String(Calendar.current.component(.day, from: Date())),
                          "description": name, "kind": "expense", "amount": "1250", "category": "wants",
                          "expenseName": type, "currency": "EUR", "scale": "2", "accountID": bank,
                          "status": "active", "createdAt": date]
            records.append(["type": "recurring", "fields": fields])
        }
        let data = try JSONSerialization.data(withJSONObject: [
            "format": "spendwise-v2-backup", "version": 1, "createdAt": date, "records": records
        ])
        app.launchEnvironment["SPENDWISE_UI_BACKUP"] = String(decoding: data, as: UTF8.self)
        app.launchArguments += ["-launchPaymentReminderEnabled", "NO"]
        app.launch()
    }

    @MainActor
    func testCurrencyAndClosedSavingsOverview() throws {
        app.launchArguments += ["-selectedCurrencyCode", "USD", "-launchPaymentReminderEnabled", "NO"]
        let date = ISO8601DateFormatter().string(from: Date())
        var records: [[String: Any]] = [
            ["type": "spendAccount", "fields": ["id": UUID().uuidString, "name": "Primary", "currency": "USD",
                "scale": "2", "initial": "0", "current": "0", "primary": "true"]]
        ]
        for (name, code, units, status) in [("Travel", "EUR", "10000", "active"),
                                             ("Car", "USD", "5000", "active"), ("Old", "USD", "4000", "closed")] {
            let id = UUID().uuidString
            records.append(["type": "savingAccount", "fields": ["id": id, "name": name, "status": status,
                "currency": code, "current": units, "updatedAt": date]])
            records.append(["type": "savingMovement", "fields": ["accountID": id, "effectID": name,
                "operationID": name, "kind": "openingBalance", "currency": code, "amount": units, "date": date]])
        }
        let data = try JSONSerialization.data(withJSONObject: [
            "format": "spendwise-v2-backup", "version": 1, "createdAt": date, "records": records
        ])
        app.launchEnvironment["SPENDWISE_UI_BACKUP"] = String(decoding: data, as: UTF8.self)
        app.launch()
        XCTAssertTrue(element(identifier: "app.main").waitForExistence(timeout: 10))
        if UIDevice.current.userInterfaceIdiom == .pad {
            element(identifier: "management.sidebar").buttons["Overview"].firstMatch.tap()
        } else {
            app.tabBars.firstMatch.buttons.element(boundBy: 1).tap()
        }
        let dollar = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "$50.00")).firstMatch
        XCTAssertTrue(dollar.waitForExistence(timeout: 6))
        let biggest = app.buttons["analytics.largestSaving"].firstMatch
        XCTAssertTrue(biggest.waitForExistence(timeout: 5))
        XCTAssertTrue(biggest.label.contains("Largest savings balance"), biggest.label)
        XCTAssertFalse(app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "-$0.00")).firstMatch.exists)
        let euro = app.staticTexts["€100.00"].firstMatch
        for _ in 0..<4 where !euro.isHittable { app.swipeUp() }
        captureGuide("Currency groups")
        XCTAssertTrue(euro.exists)
        XCTAssertFalse(app.staticTexts["$190.00"].exists)
    }

    @MainActor
    func testSubscriptionEquivalents() throws {
        try launchWithSubscriptions()
        XCTAssertTrue(element(identifier: "app.main").waitForExistence(timeout: 10))
        if UIDevice.current.userInterfaceIdiom == .pad {
            element(identifier: "management.sidebar").buttons["Summaries"].firstMatch.tap()
        } else {
            app.tabBars.firstMatch.buttons.element(boundBy: 1).tap()
            app.buttons["Insights"].firstMatch.tap()
        }
        let all = app.segmentedControls.buttons["All"].firstMatch
        for _ in 0..<4 where !all.isHittable { app.swipeUp() }
        all.tap()
        if UIDevice.current.userInterfaceIdiom != .pad { app.swipeUp() }
        captureGuide("Subscriptions annual")
        XCTAssertTrue(app.staticTexts["$162.50"].firstMatch.waitForExistence(timeout: 4))
        XCTAssertTrue(app.staticTexts["$13.54"].firstMatch.exists)
    }

    @MainActor
    func testEnglishSettingsLabels() throws {
        try launchPaymentFixture()
        let settings = app.buttons["Settings"].firstMatch
        XCTAssertTrue(settings.waitForExistence(timeout: 6))
        settings.tap()
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Preferences")).firstMatch.tap()
        captureGuide("Preferences EN")
        XCTAssertTrue(app.switches.matching(NSPredicate(format: "label CONTAINS %@", "Notifications")).firstMatch.waitForExistence(timeout: 3))
    }

    @MainActor
    func testPrivacyAndBackupEN() throws { try checkPrivacyLabels(pt: false) }

    @MainActor
    func testPrivacyAndBackupPT() throws { try checkPrivacyLabels(pt: true) }

    @MainActor
    private func checkPrivacyLabels(pt: Bool) throws {
        if pt {
            app.launchArguments = app.launchArguments.map { $0 == "(en)" ? "(pt-PT)" : ($0 == "en_US" ? "pt_PT" : $0) }
        }
        try launchPaymentFixture()
        let settings = app.buttons[pt ? "Configurações" : "Settings"].firstMatch
        XCTAssertTrue(settings.waitForExistence(timeout: 8))
        settings.tap()
        let title = pt ? "Dados e privacidade" : "Data and privacy"
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@", title)).firstMatch.tap()
        let lock = pt ? "Bloquear app com código" : "Lock app with passcode"
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS %@", lock)).firstMatch.waitForExistence(timeout: 5))
        let export = app.buttons[pt ? "Exportar backup" : "Export backup"].firstMatch
        for _ in 0..<3 where !export.isHittable { app.swipeUp() }
        export.tap()
        let alert = app.alerts.firstMatch
        XCTAssertTrue(alert.staticTexts[pt ? "Encriptar backup" : "Encrypt backup"].waitForExistence(timeout: 5))
        XCTAssertEqual(alert.secureTextFields.count, 2)
        captureGuide(pt ? "Segurança PT" : "Security EN")
        alert.buttons[pt ? "Cancelar" : "Cancel"].tap()
    }

    @MainActor
    func testPortugueseSubscriptionAndRecurringLabels() throws {
        let language = try XCTUnwrap(app.launchArguments.firstIndex(of: "-AppleLanguages"))
        let locale = try XCTUnwrap(app.launchArguments.firstIndex(of: "-AppleLocale"))
        app.launchArguments[language + 1] = "(pt-PT)"
        app.launchArguments[locale + 1] = "pt_PT"
        try launchWithSubscriptions()
        XCTAssertTrue(element(identifier: "app.main").waitForExistence(timeout: 10))
        app.tabBars.firstMatch.buttons.element(boundBy: 1).tap()
        app.buttons["Insights"].firstMatch.tap()
        let all = app.segmentedControls.buttons["Todos"].firstMatch
        for _ in 0..<4 where !all.exists || !all.isHittable { app.swipeUp() }
        let day = Calendar.current.component(.day, from: Date())
        let monthly = app.staticTexts["Mensal - Dia \(day)"]
        XCTAssertTrue(monthly.waitForExistence(timeout: 5))
        all.tap()
        let month = Date.now.formatted(.dateTime.month(.wide).locale(Locale(identifier: "pt_PT")))
        let annual = app.staticTexts.matching(NSPredicate(format: "label ==[c] %@", "Anual - Dia \(day) - \(month)")).firstMatch
        XCTAssertTrue(annual.waitForExistence(timeout: 5))
        XCTAssertTrue(monthly.exists)
        app.swipeUp()
        let insights = XCTAttachment(screenshot: app.screenshot())
        insights.name = "Subscrições PT"
        insights.lifetime = .keepAlways
        add(insights)
        app.swipeDown()
        app.tabBars.firstMatch.buttons.element(boundBy: 2).tap()
        app.buttons.containing(.staticText, identifier: "Recorrentes").firstMatch.tap()
        for (name, type) in [("Streaming", "Subscrições"), ("Music", "Subscrições"),
                             ("Other subscription", "Refeições fora de casa")] {
            let card = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", name)).firstMatch
            XCTAssertTrue(card.waitForExistence(timeout: 5), name)
            XCTAssertTrue(card.label.contains("Dia ") && card.label.contains(type), card.label)
        }
        let recurring = XCTAttachment(screenshot: app.screenshot())
        recurring.name = "Recorrentes PT"
        recurring.lifetime = .keepAlways
        add(recurring)
    }

    @MainActor
    func testCreditUsageAndUnpaidSubscriptionsInAnalytics() throws {
        try launchWithSubscriptions()
        XCTAssertTrue(element(identifier: "app.main").waitForExistence(timeout: 10))
        app.tabBars.firstMatch.buttons.element(boundBy: 1).tap()
        let analysisTab = app.buttons["Month and Year Analysis"].firstMatch
        XCTAssertTrue(analysisTab.waitForExistence(timeout: 6))
        analysisTab.tap()
        let groceries = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Food: supermarket groceries")).firstMatch
        XCTAssertTrue(groceries.waitForExistence(timeout: 5))
        XCTAssertTrue(groceries.label.contains("Paid $35.00"), groceries.label)
        groceries.tap()
        XCTAssertTrue(app.staticTexts["Market · Test card"].firstMatch.waitForExistence(timeout: 5))
        app.buttons["OK"].firstMatch.tap()
        app.buttons["Insights"].firstMatch.tap()
        let all = app.segmentedControls.buttons["All"].firstMatch
        for _ in 0..<4 where !all.exists || !all.isHittable { app.swipeUp() }
        XCTAssertTrue(app.staticTexts["Streaming"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Monthly - Day \(Calendar.current.component(.day, from: Date()))"].firstMatch.exists)
        XCTAssertFalse(app.staticTexts["Music"].exists)
        all.tap()
        XCTAssertTrue(app.staticTexts["Music"].firstMatch.waitForExistence(timeout: 4))
        XCTAssertTrue(app.staticTexts["Streaming"].exists)
        XCTAssertFalse(app.staticTexts["Other subscription"].exists)
    }

    @MainActor
    func testExpenseTypeTotalsAndYearNavigation() throws {
        let now = Date()
        let calendar = Calendar.current
        let year = calendar.component(.year, from: now)
        let month = calendar.component(.month, from: now)
        let formatter = ISO8601DateFormatter()
        let account = UUID().uuidString
        var records: [[String: Any]] = [
            ["type": "spendAccount", "fields": ["id": account, "name": "Bank", "currency": "EUR",
                "scale": "2", "initial": "50000", "current": "48500", "primary": "true"]]
        ]
        for y in [year - 2, year] {
            let key = String(y * 100 + month)
            let period = UUID().uuidString
            let date = try XCTUnwrap(calendar.date(from: DateComponents(year: y, month: month, day: 1)))
            records.append(["type": "period", "fields": ["id": period, "periodKey": key,
                            "year": String(y), "month": String(month)]])
            let bills = y == year ? [("Music", "1000", "paid"), ("Film", "500", "partiallyPaid"), ("News", "0", "projected")] : [("Archive", "0", "projected")]
            for (title, paid, status) in bills {
                let fields = ["id": UUID().uuidString, "periodID": period, "periodKey": key,
                    "accountID": account, "occurrenceIdentity": title, "occurrenceKey": title,
                    "scheduledDate": formatter.string(from: date), "kind": "expense", "status": status,
                    "description": title, "expenseName": "Subscriptions", "category": "wants",
                    "currency": "EUR", "scheduledAmount": "1000", "paidAmount": paid]
                records.append(["type": "transaction", "fields": fields])
            }
        }
        let data = try JSONSerialization.data(withJSONObject: [
            "format": "spendwise-v2-backup", "version": 1, "createdAt": formatter.string(from: now), "records": records
        ])
        app.launchEnvironment["SPENDWISE_UI_BACKUP"] = String(decoding: data, as: UTF8.self)
        app.launchArguments += ["-launchPaymentReminderEnabled", "NO"]
        app.launch()
        XCTAssertTrue(element(identifier: "app.main").waitForExistence(timeout: 10))
        app.tabBars.firstMatch.buttons.element(boundBy: 1).tap()
        let analysisTab = app.buttons["Month and Year Analysis"].firstMatch
        XCTAssertTrue(analysisTab.waitForExistence(timeout: 6))
        analysisTab.tap()
        let groups = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Subscriptions"))
        let group = groups.firstMatch
        XCTAssertTrue(group.waitForExistence(timeout: 5))
        XCTAssertEqual(groups.count, 1)
        for text in ["$30.00", "Paid $15.00", "To pay $15.00"] { XCTAssertTrue(group.label.contains(text), group.label) }
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "Monthly expense groups"
        shot.lifetime = .keepAlways
        add(shot)
        group.tap()
        for name in ["Music", "Film", "News"] { XCTAssertTrue(app.staticTexts[name].firstMatch.waitForExistence(timeout: 4)) }
        app.buttons["OK"].firstMatch.tap()
        app.segmentedControls.buttons["Year"].firstMatch.tap()
        let back = app.buttons["analytics.previousPeriod"].firstMatch
        let forward = app.buttons["analytics.nextPeriod"].firstMatch
        XCTAssertTrue(app.staticTexts[String(year)].firstMatch.waitForExistence(timeout: 5))
        back.tap()
        XCTAssertTrue(app.staticTexts[String(year - 2)].firstMatch.waitForExistence(timeout: 4))
        XCTAssertFalse(back.isEnabled)
        XCTAssertTrue(group.label.contains("$10.00"), group.label)
        forward.tap()
        XCTAssertTrue(app.staticTexts[String(year)].firstMatch.waitForExistence(timeout: 4))
        XCTAssertTrue(group.label.contains("$30.00"), group.label)
        app.segmentedControls.buttons["Month"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts[String(year)].firstMatch.waitForNonExistence(timeout: 5))
    }

    @MainActor
    func testPadCreditForecastPT() throws { try checkPadCreditForecast(pt: true) }

    @MainActor
    func testPadCreditForecastEN() throws { try checkPadCreditForecast(pt: false) }

    @MainActor
    private func checkPadCreditForecast(pt: Bool) throws {
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .pad)
        XCUIDevice.shared.orientation = .portrait
        if pt {
            app.launchArguments = app.launchArguments.map { $0 == "(en)" ? "(pt-PT)" : ($0 == "en_US" ? "pt_PT" : $0) }
        }
        let lang = pt ? "PT" : "EN"
        try launchAnnualFixture(twoLoans: true)
        let sidebar = element(identifier: "management.sidebar")
        XCTAssertTrue(sidebar.waitForExistence(timeout: 8))
        sidebar.buttons[pt ? "Visão Geral" : "Overview"].firstMatch.tap()
        let card = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", pt ? "Simulação de amortização" : "Payoff simulation")).firstMatch
        func scroll(_ up: Bool) {
            let from = app.coordinate(withNormalizedOffset: CGVector(dx: 0.75, dy: up ? 0.78 : 0.36))
            let to = app.coordinate(withNormalizedOffset: CGVector(dx: 0.75, dy: up ? 0.36 : 0.78))
            from.press(forDuration: 0.1, thenDragTo: to, withVelocity: .slow, thenHoldForDuration: 0.1)
        }
        for _ in 0..<4 where !card.isHittable { scroll(true) }
        card.tap()
        let details = app.buttons["forecast.details"].firstMatch
        XCTAssertTrue(details.waitForExistence(timeout: 10))
        XCTAssertTrue(details.label.contains(pt ? "Ver detalhes da simulação" : "View simulation details"), details.label)
        captureGuide(lang + " overview")
        let loans = app.buttons[pt ? "Créditos (2/2)" : "Loans (2/2)"].firstMatch
        loans.tap()
        captureGuide(lang + " loans")
        loans.tap()
        let range = app.staticTexts["forecast.range"].firstMatch
        for _ in 0..<4 where !range.isHittable || range.frame.midY > app.frame.height * 0.56 { scroll(true) }
        XCTAssertTrue(range.isHittable)
        captureGuide(lang + " chart")
        for _ in 0..<4 where !details.isHittable { scroll(false) }
        details.tap()
        let year = Calendar.current.component(.year, from: Date()) + 1
        let section = app.buttons["forecast.year.\(year)"].firstMatch
        XCTAssertTrue(section.waitForExistence(timeout: 5))
        captureGuide(lang + " paid")
        section.tap()
        let january = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", pt ? "Janeiro" : "January")).firstMatch
        XCTAssertTrue(january.waitForExistence(timeout: 5))
        XCTAssertTrue(String(describing: january.value).contains(pt ? "Reforço" : "Extra payment"))
        january.tap()
        let formula = app.buttons[pt ? "Como foi calculado?" : "How is this calculated?"].firstMatch
        for _ in 0..<3 where !formula.isHittable { app.swipeUp() }
        let paymentName = app.staticTexts.matching(NSPredicate(format: "identifier == %@ AND label == %@", "forecast.paymentLoan", "Test loan · Visa Revolut para despesas de viagem")).firstMatch
        XCTAssertTrue(paymentName.waitForExistence(timeout: 4))
        captureGuide(lang + " month")
        formula.tap()
        let remainder = element(identifier: "forecast.remainder")
        for _ in 0..<2 where !remainder.exists { app.swipeUp() }
        XCTAssertTrue(String(describing: remainder.value).contains(pt ? "720,00" : "720.00"))
        let calculationName = app.staticTexts.matching(NSPredicate(format: "identifier == %@ AND label == %@", "forecast.calculationLoan", "Test loan · Visa Revolut para despesas de viagem")).firstMatch
        XCTAssertTrue(calculationName.waitForExistence(timeout: 4))
        captureGuide(lang + " calculation")
    }

    @MainActor
    func testCreditPreferencesAfterRelaunch() throws {
        try launchAnnualFixture(twoLoans: true)
        func openForecast() {
            XCTAssertTrue(element(identifier: "app.main").waitForExistence(timeout: 10))
            app.tabBars.firstMatch.buttons.element(boundBy: 1).tap()
            let card = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Payoff simulation")).firstMatch
            for _ in 0..<4 where !card.isHittable { app.swipeUp() }
            card.tap()
            XCTAssertTrue(app.buttons["forecast.details"].firstMatch.waitForExistence(timeout: 8))
        }
        openForecast()
        app.segmentedControls.buttons["75%"].firstMatch.tap()
        let loans = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Loans (")).firstMatch
        loans.tap()
        XCTAssertFalse(app.buttons["Select all"].exists)
        XCTAssertFalse(app.buttons["Deselect all"].exists)
        let first = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "forecast.loan.")).firstMatch
        let identifier = first.identifier
        first.tap()
        XCTAssertTrue(app.buttons["Loans (1/2)"].firstMatch.waitForExistence(timeout: 4))
        loans.tap()
        XCTAssertTrue(first.waitForNonExistence(timeout: 4))
        let months = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Months (")).firstMatch
        months.tap()
        let january = app.buttons["Jan included in the simulation"].firstMatch
        XCTAssertTrue(january.waitForExistence(timeout: 4))
        january.tap()
        XCTAssertTrue(app.buttons["Months (11/12)"].firstMatch.waitForExistence(timeout: 4))
        XCTAssertFalse(app.buttons["Include all"].exists)
        months.tap()
        XCTAssertTrue(app.buttons["Feb included in the simulation"].firstMatch.waitForNonExistence(timeout: 4))
        let strategy = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Allocation ·")).firstMatch
        strategy.tap()
        let largest = app.buttons["Largest debt"].firstMatch
        XCTAssertTrue(largest.waitForExistence(timeout: 4))
        largest.tap()
        XCTAssertTrue(app.buttons["Allocation · Largest debt"].firstMatch.waitForExistence(timeout: 4))
        strategy.tap()
        app.terminate()
        app.launch()
        openForecast()
        XCTAssertTrue(app.segmentedControls.buttons["75%"].firstMatch.isSelected)
        XCTAssertEqual(strategy.label, "Allocation · Largest debt")
        XCTAssertEqual(months.label, "Months (11/12)")
        XCTAssertEqual(loans.label, "Loans (1/2)")
        loans.tap()
        XCTAssertTrue(app.buttons[identifier].firstMatch.exists)
        XCTAssertFalse(app.buttons[identifier].firstMatch.isSelected)
    }

    @MainActor
    func testForecastPaidLoanNamesPT() throws {
        app.launchArguments = app.launchArguments.map { $0 == "(en)" ? "(pt-PT)" : ($0 == "en_US" ? "pt_PT" : $0) }
        try launchAnnualFixture(twoLoans: true)
        XCTAssertTrue(element(identifier: "app.main").waitForExistence(timeout: 10))
        app.tabBars.firstMatch.buttons.element(boundBy: 1).tap()
        let card = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Simulação de amortização")).firstMatch
        for _ in 0..<4 where !card.isHittable { app.swipeUp() }
        card.tap()
        let details = app.buttons["forecast.details"].firstMatch
        XCTAssertTrue(details.waitForExistence(timeout: 8))
        details.tap()
        let paid = app.descendants(matching: .any).matching(NSPredicate(format: "identifier == %@ AND label CONTAINS %@", "forecast.paidLoan", "Visa Revolut")).firstMatch
        for _ in 0..<3 where !paid.isHittable { app.swipeUp() }
        XCTAssertTrue(paid.exists)
        XCTAssertTrue(paid.label.contains("Liquidado") && paid.label.contains("Test loan"), paid.label)
        captureGuide("Créditos liquidados")
    }

    @MainActor
    func testCreditChartContinuousScrolling() throws {
        try launchAnnualFixture(twoLoans: true)
        XCTAssertTrue(element(identifier: "app.main").waitForExistence(timeout: 10))
        app.tabBars.firstMatch.buttons.element(boundBy: 1).tap()
        let card = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Payoff simulation")).firstMatch
        for _ in 0..<4 where !card.isHittable { app.swipeUp() }
        card.tap()
        let loans = app.buttons["Loans (2/2)"].firstMatch
        XCTAssertTrue(loans.waitForExistence(timeout: 8))
        loans.tap()
        let namedLoan = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Test loan · Visa Revolut para despesas de viagem")).firstMatch
        XCTAssertTrue(namedLoan.waitForExistence(timeout: 4))
        captureGuide("Loan colors")
        loans.tap()
        let range = app.staticTexts["forecast.range"].firstMatch
        for _ in 0..<5 where !range.isHittable || range.frame.midY > app.frame.height * 0.6 { app.swipeUp() }
        XCTAssertTrue(range.isHittable)
        let first = range.label
        let focus = app.staticTexts["forecast.focus"].firstMatch
        let initialMonth = focus.label
        range.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).withOffset(CGVector(dx: 55, dy: 115)).tap()
        XCTAssertNotEqual(focus.label, initialMonth)
        for name in ["Test loan · Visa Revolut para despesas de viagem", "Test loan"] {
            XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label == %@", name)).count >= 2)
        }
        captureGuide("Two loans chart")
        let middle = range.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        middle.withOffset(CGVector(dx: 80, dy: 115)).press(forDuration: 0.1,
            thenDragTo: middle.withOffset(CGVector(dx: -5, dy: 115)), withVelocity: .slow, thenHoldForDuration: 0.3)
        let moved = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label != %@", first), object: range)
        XCTAssertEqual(XCTWaiter.wait(for: [moved], timeout: 5), .completed)
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US")
        formatter.dateFormat = "MMMM yyyy"
        let starts = (1..<12).compactMap { Calendar.current.date(byAdding: .month, value: $0, to: Date()) }
        XCTAssertTrue(starts.contains { range.label.hasPrefix(formatter.string(from: $0)) }, range.label)
        captureGuide("Two loans after a short drag")
    }

    @MainActor
    func testMonthlyCreditPayoffExample() throws {
        app.launchArguments = app.launchArguments.map { $0 == "(en)" ? "(pt-PT)" : ($0 == "en_US" ? "pt_PT" : $0) }
        try launchAnnualFixture(payoffExample: true)
        XCTAssertTrue(element(identifier: "app.main").waitForExistence(timeout: 10))
        app.tabBars.firstMatch.buttons.element(boundBy: 1).tap()
        let card = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Simulação de amortização")).firstMatch
        for _ in 0..<4 where !card.isHittable { app.swipeUp() }
        card.tap()
        let details = app.buttons["forecast.details"].firstMatch
        XCTAssertTrue(details.waitForExistence(timeout: 10))
        let estimate = app.staticTexts["forecast.term"].firstMatch
        XCTAssertTrue(estimate.waitForExistence(timeout: 5))
        let original = estimate.label
        XCTAssertTrue(original.localizedCaseInsensitiveContains("dezembro"), original)
        captureGuide("Amortização mensal")
        let distribution = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Distribuição ·")).firstMatch
        distribution.tap()
        app.buttons["Menor dívida"].firstMatch.tap()
        distribution.tap()
        let range = app.staticTexts["forecast.range"].firstMatch
        for _ in 0..<4 where !range.isHittable { app.swipeUp() }
        XCTAssertTrue(range.exists)
        let firstPage = range.label
        captureGuide("Evolução da dívida")
        app.buttons["Mês seguinte"].firstMatch.tap()
        XCTAssertNotEqual(range.label, firstPage)
        app.buttons["Mês anterior"].firstMatch.tap()
        XCTAssertEqual(range.label, firstPage)
        for _ in 0..<4 where !distribution.isHittable { app.swipeDown() }
        let months = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Meses (")).firstMatch
        months.tap()
        let december = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Dez")).firstMatch
        XCTAssertTrue(december.waitForExistence(timeout: 4))
        december.tap()
        let changed = XCTNSPredicateExpectation(predicate: NSPredicate(format:"exists == true AND label != %@",original),object:estimate)
        XCTAssertEqual(XCTWaiter.wait(for:[changed],timeout:6),.completed)
        XCTAssertTrue(estimate.label.localizedCaseInsensitiveContains("abril"), estimate.label)
        months.tap()
        let loans = app.buttons.matching(NSPredicate(format:"label CONTAINS %@", "Créditos (")).firstMatch
        loans.tap()
        XCTAssertFalse(app.buttons["Desmarcar todos"].exists)
        XCTAssertFalse(app.buttons["Selecionar todos"].exists)
        app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "forecast.loan.")).firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Selecione pelo menos um crédito."].waitForExistence(timeout:4))
        XCTAssertFalse(details.exists)
    }

    @MainActor
    func testSavingsGoalAndSavedSettings() throws {
        func openSimulation() {
            XCTAssertTrue(element(identifier: "app.main").waitForExistence(timeout: 10))
            app.tabBars.firstMatch.buttons.element(boundBy: 1).tap()
            let shortcut = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Savings contribution simulation")).firstMatch
            for _ in 0..<3 where !shortcut.isHittable { app.swipeUp() }
            shortcut.tap()
        }
        try launchAnnualFixture(savingsGoal: true)
        openSimulation()
        app.buttons["savings.destination"].firstMatch.tap()
        app.buttons["Trip · Lisbon"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Goal reached in April"].firstMatch.waitForExistence(timeout: 4))
        app.segmentedControls.buttons["50%"].firstMatch.tap()
        let months = app.buttons["Configure included months"].firstMatch
        months.tap()
        app.buttons["Jan included in the simulation"].firstMatch.tap()
        months.tap()
        let march = app.staticTexts["Goal reached in March"].firstMatch
        XCTAssertTrue(march.waitForExistence(timeout: 4))
        captureGuide("Savings goal")
        app.terminate()
        app.launch()
        openSimulation()
        XCTAssertTrue(march.waitForExistence(timeout: 4))
        XCTAssertTrue(app.staticTexts["Amount applied during the year: $4,400.00"].firstMatch.exists)
    }

    @MainActor
    func testHypotheticalYearAndRemainingSpend() throws {
        try launchAnnualFixture()
        let budget = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Travel budget")).firstMatch
        XCTAssertTrue(budget.waitForExistence(timeout: 10))
        XCTAssertTrue(budget.label.contains("Can still spend") && budget.label.contains("1,234.56"), budget.label)
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = "Remaining spend"
        screenshot.lifetime = .keepAlways
        add(screenshot)
        app.tabBars.firstMatch.buttons.element(boundBy: 1).tap()
        app.buttons["Insights"].firstMatch.tap()
        app.buttons["View calculation details"].firstMatch.tap()
        func checkJanuary() {
            XCTAssertTrue(app.staticTexts["January"].firstMatch.waitForExistence(timeout: 5))
            XCTAssertTrue(app.staticTexts["$950.00"].firstMatch.exists)
            XCTAssertTrue(app.staticTexts["$150.00"].firstMatch.exists)
            XCTAssertTrue(app.staticTexts["$800.00"].firstMatch.exists)
        }
        checkJanuary()
        app.buttons["Done"].firstMatch.tap()
        app.buttons["Overview"].firstMatch.tap()
        XCTAssertFalse(app.buttons["See all"].exists)
        XCTAssertFalse(app.staticTexts["Quick summary"].exists)
        let all = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Savings contribution simulation")).firstMatch
        for _ in 0..<3 where !all.isHittable { app.swipeUp() }
        all.tap()
        app.buttons["View simulation details"].firstMatch.tap()
        checkJanuary()
        app.buttons["Done"].firstMatch.tap()
        let annual = app.staticTexts["Amount applied during the year: $2,400.00"].firstMatch
        XCTAssertTrue(annual.waitForExistence(timeout: 5))
        let months = app.buttons["Configure included months"].firstMatch
        let january = app.buttons["Jan included in the simulation"].firstMatch
        XCTAssertFalse(january.exists)
        months.tap()
        XCTAssertTrue(january.waitForExistence(timeout: 3))
        january.tap()
        XCTAssertTrue(app.staticTexts["Amount applied during the year: $2,200.00"].firstMatch.waitForExistence(timeout: 3))
        app.buttons["Include all"].firstMatch.tap()
        months.tap()
        XCTAssertTrue(january.waitForNonExistence(timeout: 3))
        XCTAssertTrue(annual.exists)
        app.buttons["Overview"].firstMatch.tap()
        let payoff = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Payoff simulation")).firstMatch
        for _ in 0..<3 where !payoff.isHittable { app.swipeUp() }
        payoff.tap()
        let details = app.buttons["forecast.details"].firstMatch
        XCTAssertTrue(details.waitForExistence(timeout: 8))
        for _ in 0..<4 where !details.isHittable { app.swipeUp() }
        details.tap()
        XCTAssertTrue(app.navigationBars["Payoff simulation"].waitForExistence(timeout: 4))
        let year = Calendar.current.component(.year, from: Date()) + 1
        let section = app.buttons["forecast.year.\(year)"].firstMatch
        XCTAssertTrue(section.waitForExistence(timeout: 4))
        section.tap()
        let januaryDetail = app.buttons["January \(year)"].firstMatch
        for _ in 0..<3 where !januaryDetail.isHittable { app.swipeUp() }
        XCTAssertTrue(String(describing: januaryDetail.value).contains("200.00"))
        januaryDetail.tap()
        let formula = app.buttons["How is this calculated?"].firstMatch
        for _ in 0..<2 where !formula.isHittable { app.swipeUp() }
        captureGuide("Monthly extra payment")
        formula.tap()
        let remainder = element(identifier: "forecast.remainder")
        for _ in 0..<2 where !remainder.exists { app.swipeUp() }
        XCTAssertEqual(remainder.value as? String, "$800.00")
    }

    @MainActor
    func testAnalyticsLinksOpenTheMatchingManagementDetails() throws {
        let date = ISO8601DateFormatter().string(from: Date())
        var records: [[String: Any]] = []
        for (type, name, amount) in [("saving", "Travel", "78000"), ("saving", "Repair", "4000"),
                                      ("credit", "Mortgage", "600000"), ("credit", "Small card", "3000")] {
            let id = UUID().uuidString
            records.append(["type": type + "Account", "fields": ["id": id, "name": name, "status": "active",
                "currency": "EUR", "current": amount, "updatedAt": date]])
            records.append(["type": type + "Movement", "fields": ["accountID": id, "effectID": id, "operationID": id,
                "kind": "openingBalance", "currency": "EUR", "amount": amount, "date": date]])
        }
        let bank = UUID().uuidString
        records.append(["type": "spendAccount", "fields": ["id": bank, "name": "Bank", "currency": "EUR",
            "scale": "2", "initial": "50000", "current": "50000", "primary": "true"]])
        records.append(["type": "recurring", "fields": ["id": UUID().uuidString, "stableIdentity": "salary",
            "revisionID": "1", "startsAt": date, "frequency": "monthly", "occurrenceDay": "28", "description": "Salary",
            "kind": "income", "amount": "50000", "currency": "EUR", "scale": "2", "accountID": bank, "status": "active"]])
        let data = try JSONSerialization.data(withJSONObject: [
            "format": "spendwise-v2-backup", "version": 1, "createdAt": date, "records": records
        ])
        app.launchEnvironment["SPENDWISE_UI_BACKUP"] = String(decoding: data, as: UTF8.self)
        app.launch()
        XCTAssertTrue(element(identifier: "app.main").waitForExistence(timeout: 10))
        let tabs = app.tabBars.firstMatch.buttons
        for (shortcut, name, parent, direct) in [
            ("analytics.largestSaving", "Travel", "Savings", true),
            ("analytics.largestCredit", "Mortgage", "Credits", true),
            ("Savings contribution simulation", "Repair", "Savings", false),
            ("Payoff simulation", "Small card", "Credits", false)
        ] {
            tabs.element(boundBy: 1).tap()
            let button = direct ? app.buttons[shortcut].firstMatch :
                app.buttons.matching(NSPredicate(format: "label CONTAINS %@", shortcut)).firstMatch
            XCTAssertTrue(button.waitForExistence(timeout: 6), shortcut)
            for _ in 0..<3 where !button.isHittable { app.swipeUp() }
            button.tap()
            if !direct {
                let row = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", name)).firstMatch
                for _ in 0..<5 where !row.isHittable { app.swipeUp() }
                XCTAssertTrue(row.waitForExistence(timeout: 4), name)
                row.tap()
            }
            XCTAssertTrue(app.navigationBars[name].waitForExistence(timeout: 6), name)
            app.navigationBars.buttons["OK"].firstMatch.tap()
            let detailRow = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", name)).firstMatch
            XCTAssertTrue(detailRow.waitForExistence(timeout: 5), parent)
            if tabs.count < 3 { app.swipeDown() }
            let management = app.tabBars.firstMatch.buttons["Management"].firstMatch
            XCTAssertTrue(management.waitForExistence(timeout: 5))
            XCTAssertTrue(management.isSelected)
        }
    }

    @MainActor
    func testUnpaidBreakdownOnFirstTap() throws {
        app.launchArguments += ["-notificationsEnabled", "NO"]
        try launchAnnualFixture()
        let card = app.staticTexts["Left to pay this month"].firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 10))
        card.tap()
        XCTAssertTrue(app.navigationBars["Payable"].waitForExistence(timeout: 5))
        let paid = app.staticTexts["Paid: $20.00"].firstMatch
        let populated = paid.waitForExistence(timeout: 4)
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "Unpaid breakdown"
        shot.lifetime = .keepAlways
        add(shot)
        XCTAssertTrue(populated)
        XCTAssertTrue(app.staticTexts["Expected: $1,254.56"].firstMatch.exists)
        XCTAssertTrue(app.staticTexts["Detailed total: $1,234.56"].firstMatch.exists)
    }

    @MainActor
    func testRemainingCardFollowsForecastWindow() throws {
        app.launchArguments += ["-notificationsEnabled", "NO", "-launchPaymentReminderEnabled", "NO"]
        try launchPaymentFixture()
        let card = app.staticTexts["Still available this month"].firstMatch
        let unpaid = app.staticTexts["Left to pay this month"].firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 5))
        for (direction, offset) in [("left", -1), ("right", 0), ("right", 1), ("right", 2), ("right", 3), ("left", 2)] {
            app.buttons["chevron." + direction].firstMatch.tap()
            if (0...2).contains(offset) {
                XCTAssertTrue(card.waitForExistence(timeout: 4))
            } else {
                XCTAssertTrue(card.waitForNonExistence(timeout: 4))
                XCTAssertTrue(unpaid.exists)
                if offset == 3 { captureGuide("Outside forecast") }
            }
        }
    }

    @MainActor
    func testUnpaidBreakdownFollowsSelectedMonth() throws {
        app.launchArguments = app.launchArguments.map { $0 == "(en)" ? "(pt-PT)" : ($0 == "en_US" ? "pt_PT" : $0) }
        app.launchArguments += ["-notificationsEnabled", "NO", "-launchPaymentReminderEnabled", "NO"]
        try launchPaymentFixture()
        let card = app.staticTexts["Ainda por Pagar"].firstMatch
        let sheet = app.navigationBars["Por pagar"].firstMatch
        for (index, offset) in [0, 1, 0].enumerated() {
            XCTAssertTrue(card.waitForExistence(timeout: 5))
            card.tap()
            XCTAssertTrue(sheet.waitForExistence(timeout: 5))
            if offset == 0 {
                if index == 0 {
                    let shot = XCTAttachment(screenshot: app.screenshot())
                    shot.name = "Ainda por Pagar"
                    shot.lifetime = .keepAlways
                    add(shot)
                }
                XCTAssertTrue(app.staticTexts["Flexible insurance"].firstMatch.waitForExistence(timeout: 4))
                XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Total detalhado' AND label CONTAINS '100,00'")).firstMatch.exists)
            } else {
                XCTAssertTrue(app.staticTexts["Sem despesas por pagar"].firstMatch.waitForExistence(timeout: 4))
            }
            sheet.buttons["OK"].tap()
            XCTAssertTrue(sheet.waitForNonExistence(timeout: 4))
            if index == 2 { break }
            app.buttons[offset == 0 ? "chevron.right" : "chevron.left"].firstMatch.tap()
        }
    }

    @MainActor
    func testQuickMenuPaymentAndMovementHistory() throws {
        try launchPaymentFixture()
        let add = app.buttons["Add"].firstMatch
        add.tap()
        XCTAssertTrue(app.buttons["Expense"].firstMatch.waitForExistence(timeout: 4))
        XCTAssertTrue(app.buttons["Income"].firstMatch.exists)
        XCTAssertFalse(app.buttons["Read receipt"].exists)
        add.tap()
        XCTAssertTrue(app.buttons["Expense"].firstMatch.waitForNonExistence(timeout: 4))
        app.buttons["current.flexible"].firstMatch.tap()
        let bill = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Flexible insurance")).firstMatch
        XCTAssertTrue(bill.waitForExistence(timeout: 4))
        bill.tap()
        app.buttons["Pay"].firstMatch.tap()
        let quick = app.buttons["Quick actions"].firstMatch
        XCTAssertTrue(quick.waitForExistence(timeout: 4))
        quick.tap()
        let checkbox = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Close including this payment")).firstMatch
        XCTAssertTrue(checkbox.waitForExistence(timeout: 4))
        quick.tap()
        XCTAssertTrue(checkbox.waitForNonExistence(timeout: 4))
        let field = app.textFields["0,00"].firstMatch
        field.tap()
        field.typeText("20")
        app.buttons["Confirm"].firstMatch.tap()
        XCTAssertTrue(field.waitForNonExistence(timeout: 5))
        app.tabBars.firstMatch.buttons.element(boundBy: 1).tap()
        let history = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Movement history")).firstMatch
        for _ in 0..<3 where !history.isHittable { app.swipeUp() }
        history.tap()
        let row = app.staticTexts.matching(NSPredicate(format: "label == %@", "Flexible insurance · First bank"))
        XCTAssertTrue(row.firstMatch.waitForExistence(timeout: 5))
        XCTAssertEqual(row.count, 1)
        XCTAssertTrue(app.staticTexts["Payment registered"].firstMatch.exists)
        XCTAssertFalse(app.staticTexts["Account updated"].firstMatch.exists)
    }

    @MainActor
    func testEvolutionCurrentValueAndDaySelection() throws {
        try launchPaymentFixture(includeAssets: true)
        app.tabBars.firstMatch.buttons.element(boundBy: 1).tap()
        let analysisTab = app.buttons["Month and Year Analysis"].firstMatch
        XCTAssertTrue(analysisTab.waitForExistence(timeout: 6))
        analysisTab.tap()
        let balance = app.buttons["evolution.kind.balance"].firstMatch
        for _ in 0..<4 where !balance.isHittable { app.swipeUp() }
        XCTAssertFalse(app.buttons["Load chart"].firstMatch.exists)
        let amount = app.staticTexts["evolution.amount"].firstMatch
        XCTAssertTrue(amount.waitForExistence(timeout: 6))
        XCTAssertTrue(amount.label.contains("300.00"), amount.label)
        for (kind, expected) in [("savings", "85.00"), ("credits", "42.00"), ("balance", "300.00")] {
            app.buttons["evolution.kind.\(kind)"].firstMatch.tap()
            XCTAssertTrue(amount.waitForExistence(timeout: 3))
            XCTAssertTrue(amount.label.contains(expected), amount.label)
        }
        XCTAssertTrue(app.staticTexts["Forecast"].firstMatch.exists)
        let date = app.staticTexts["evolution.date"].firstMatch
        for _ in 0..<2 where amount.frame.maxY > app.frame.maxY - 240 { app.swipeUp() }
        let original = date.label
        amount.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .withOffset(CGVector(dx: 0, dy: 105)).tap()
        XCTAssertNotEqual(date.label, original)
        let chart = XCTAttachment(screenshot: app.screenshot())
        chart.name = "Evolution"
        chart.lifetime = .keepAlways
        add(chart)
    }

    @MainActor
    func testCollapsedFlexiblePaymentRemainder() throws {
        try launchPaymentFixture(scheduleOnFirst: true)
        let header = app.buttons["current.flexible"].firstMatch
        let bill = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Flexible insurance")).firstMatch
        XCTAssertTrue(header.waitForExistence(timeout: 5))
        XCTAssertFalse(bill.exists)
        header.tap()
        XCTAssertTrue(bill.waitForExistence(timeout: 3))
        header.tap()
        XCTAssertTrue(bill.waitForNonExistence(timeout: 3))
        header.tap()
        bill.tap()
        app.buttons["Pay"].firstMatch.tap()
        let footer = app.staticTexts["amount.footer"].firstMatch
        XCTAssertTrue(footer.waitForExistence(timeout: 5))
        XCTAssertTrue(footer.wait(for: \.label, toEqual: "$100.00", timeout: 4), footer.label)
        let field = app.textFields["0,00"].firstMatch
        field.tap()
        field.typeText("20")
        XCTAssertTrue(footer.wait(for: \.label, toEqual: "$80.00", timeout: 4), footer.label)
        app.buttons["Clear"].firstMatch.tap()
        XCTAssertTrue(footer.wait(for: \.label, toEqual: "$100.00", timeout: 4), footer.label)
        field.tap()
        field.typeText("100")
        XCTAssertEqual(Set(footer.label.filter(\.isNumber)), Set("0"), footer.label)
        app.buttons["Clear"].firstMatch.tap()
        field.tap()
        field.typeText("20")
        app.buttons["Confirm"].firstMatch.tap()
        XCTAssertTrue(footer.waitForNonExistence(timeout: 5))
        let pay = app.buttons["Pay"].firstMatch
        if !bill.exists { header.tap() }
        if !pay.exists { bill.tap() }
        pay.tap()
        XCTAssertTrue(footer.waitForExistence(timeout: 5))
        let today = Date.now.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted, locale: Locale(identifier: "en_US")))
        XCTAssertTrue(app.staticTexts[today].firstMatch.waitForExistence(timeout: 3), app.staticTexts.allElementsBoundByIndex.map(\.label).description)
        XCTAssertTrue(footer.wait(for: \.label, toEqual: "$80.00", timeout: 4), footer.label)
        field.tap()
        field.typeText("15")
        XCTAssertTrue(footer.wait(for: \.label, toEqual: "$65.00", timeout: 4), footer.label)
    }

    @MainActor
    func testNextBudgetIncomeRemainsLabelledInCurrentAccount() throws {
        app.launchArguments = app.launchArguments.map { $0 == "(en)" ? "(pt-PT)" : ($0 == "en_US" ? "pt_PT" : $0) }
        let now = Date()
        let calendar = Calendar.current
        let date = ISO8601DateFormatter().string(from: now)
        let year = calendar.component(.year, from: now)
        let month = calendar.component(.month, from: now)
        let key = String(year * 100 + month)
        let next = String(month == 12 ? (year + 1) * 100 + 1 : year * 100 + month + 1)
        let period = UUID().uuidString
        let account = UUID().uuidString
        var records: [[String: Any]] = [
            ["type": "period", "fields": ["id": period, "periodKey": key, "year": String(year), "month": String(month)]],
            ["type": "spendAccount", "fields": ["id": account, "name": "Banco", "currency": "EUR",
                "scale": "2", "initial": "0", "current": "0", "primary": "true"]]
        ]
        for (name, budget) in [("Salário reservado", next), ("Prémio deste mês", key)] {
            let id = UUID().uuidString
            records.append(["type": "transaction", "fields": ["id": id, "periodID": period, "periodKey": key,
                "accountID": account, "occurrenceIdentity": id, "occurrenceKey": id, "scheduledDate": date,
                "kind": "income", "status": "projected", "description": name, "currency": "EUR",
                "scheduledAmount": "15000", "budgetPeriodKey": budget]])
        }
        let data = try JSONSerialization.data(withJSONObject: [
            "format": "spendwise-v2-backup", "version": 1, "createdAt": date, "records": records
        ])
        app.launchEnvironment["SPENDWISE_UI_BACKUP"] = String(decoding: data, as: UTF8.self)
        app.launch()
        let reserved = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Salário reservado")).firstMatch
        let current = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Prémio deste mês")).firstMatch
        XCTAssertTrue(reserved.waitForExistence(timeout: 10))
        let label = "Apenas no orçamento do mês seguinte"
        XCTAssertTrue(reserved.label.contains(label), reserved.label)
        XCTAssertTrue(current.waitForExistence(timeout: 4))
        XCTAssertFalse(current.label.contains(label), current.label)
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "Receita reservada"
        shot.lifetime = .keepAlways
        add(shot)
    }

    @MainActor
    func testScheduleRepaymentPreview() throws {
        try launchPaymentFixture(includeAssets: true)
        app.buttons["Add"].firstMatch.tap()
        app.buttons["Expense"].firstMatch.tap()
        let field = app.textFields["0,00"].firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("12")
        if app.buttons["OK"].firstMatch.isHittable { app.buttons["OK"].firstMatch.tap() }
        let category = app.buttons["20% Payments and Savings"].firstMatch
        for _ in 0..<4 where !category.isHittable { app.swipeUp() }
        category.tap()
        app.buttons["Debt repayment"].firstMatch.tap()
        let credit = app.buttons["transaction.linkedCredit"].firstMatch
        for _ in 0..<3 where !credit.isHittable { app.swipeUp() }
        credit.tap()
        app.buttons["credit"].firstMatch.tap()
        let preview = element(identifier: "transaction.remainingDebt")
        XCTAssertTrue(preview.waitForExistence(timeout: 5))
        XCTAssertTrue(preview.label.contains("30.00"), preview.label)
    }

    @MainActor
    func testPadMoveMoneyFromSavingPT() throws {
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .pad)
        app.launchArguments = app.launchArguments.map { $0 == "(en)" ? "(pt-PT)" : ($0 == "en_US" ? "pt_PT" : $0) }
        try launchPaymentFixture(includeAssets: true)
        let sidebar = element(identifier: "management.sidebar")
        sidebar.buttons["Poupanças"].firstMatch.tap()
        let move = app.buttons["Mover dinheiro"].firstMatch
        XCTAssertTrue(move.waitForExistence(timeout: 5))
        move.tap()
        let from = app.scrollViews["transfer.from"].firstMatch
        let to = app.scrollViews["transfer.to"].firstMatch
        XCTAssertTrue(from.waitForExistence(timeout: 4))
        XCTAssertTrue(to.exists)
        captureGuide("Transferência iPad")
        app.buttons["Trocar contas"].firstMatch.tap()
        XCTAssertTrue(to.buttons.matching(NSPredicate(format: "label CONTAINS %@ AND selected == true", "saving")).firstMatch.waitForExistence(timeout: 4))
        app.buttons["Cancelar"].firstMatch.tap()
        sidebar.buttons["Ver contas"].firstMatch.tap()
        XCTAssertTrue(move.waitForExistence(timeout: 5))
        move.tap()
        let picker = app.segmentedControls["transfer.to.type"].firstMatch
        XCTAssertTrue(picker.waitForExistence(timeout: 4))
        picker.buttons["Poupanças"].firstMatch.tap()
        XCTAssertTrue(to.buttons.matching(NSPredicate(format: "label CONTAINS %@ AND selected == true", "saving")).firstMatch.waitForExistence(timeout: 4))
    }

    @MainActor
    func testSingleAccountCanTransferToSaving() throws {
        let date = ISO8601DateFormatter().string(from: Date())
        let bank = UUID().uuidString
        let trip = UUID().uuidString
        let records = [
            ["type": "spendAccount", "fields": ["id": bank, "name": "First bank", "currency": "EUR",
                 "initial": "30000", "current": "30000", "scale": "2", "primary": "true"]],
            ["type": "savingAccount", "fields": ["id": trip, "name": "Trip", "details": "Lisbon",
                 "current": "0", "currency": "EUR", "status": "active", "updatedAt": date]]
        ] as [[String: Any]]
        let data = try JSONSerialization.data(withJSONObject: [
            "format": "spendwise-v2-backup", "version": 1, "createdAt": date, "records": records
        ])
        app.launchEnvironment["SPENDWISE_UI_BACKUP"] = String(decoding: data, as: UTF8.self)
        app.launch()
        XCTAssertTrue(element(identifier: "app.main").waitForExistence(timeout: 10))
        app.tabBars.firstMatch.buttons.element(boundBy: 2).tap()
        app.buttons.containing(.staticText, identifier: "Accounts").firstMatch.tap()
        let move = app.buttons["Move money"].firstMatch
        XCTAssertTrue(move.waitForExistence(timeout: 5))
        XCTAssertTrue(move.isEnabled)
        move.tap()
        let destination = app.scrollViews["transfer.to"].firstMatch
        let tripCard = destination.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Lisbon")).firstMatch
        XCTAssertTrue(tripCard.waitForExistence(timeout: 4))
        let field = app.textFields["0,00"].firstMatch
        field.tap()
        field.typeText("30")
        app.buttons["Confirm"].firstMatch.tap()
        XCTAssertTrue(move.waitForExistence(timeout: 5))
        move.tap()
        XCTAssertTrue(tripCard.waitForExistence(timeout: 4))
        XCTAssertTrue(tripCard.label.contains("30.00"), tripCard.label)
    }

    @MainActor
    func testTransfersFromSavingsAndAccounts() throws {
        try launchPaymentFixture(includeAssets: true)
        app.tabBars.firstMatch.buttons.element(boundBy: 2).tap()
        let card = app.buttons.containing(.staticText, identifier: "Savings").firstMatch
        for _ in 0..<4 where !card.isHittable { app.swipeUp() }
        card.tap()
        let move = app.buttons["Move money"].firstMatch
        XCTAssertTrue(move.waitForExistence(timeout: 5))
        move.tap()
        let from = app.scrollViews["transfer.from"].firstMatch
        let to = app.scrollViews["transfer.to"].firstMatch
        func has(_ strip: XCUIElement, _ name: String) -> Bool {
            strip.buttons.matching(NSPredicate(format: "label CONTAINS %@ AND selected == true", name)).firstMatch.waitForExistence(timeout: 4)
        }
        XCTAssertTrue(has(from, "saving"))
        XCTAssertTrue(has(to, "First bank"))
        captureGuide("Saving to account")
        let field = app.textFields["0,00"].firstMatch
        field.tap()
        field.typeText("20")
        app.buttons["Confirm"].firstMatch.tap()
        XCTAssertTrue(move.waitForExistence(timeout: 5))
        move.tap()
        XCTAssertTrue(has(from, "65.00"))
        XCTAssertTrue(has(to, "320.00"))
        app.buttons["Swap accounts"].firstMatch.tap()
        XCTAssertTrue(has(to, "saving"))
        XCTAssertTrue(has(from, "First bank"))
        field.tap()
        field.typeText("10")
        app.buttons["Confirm"].firstMatch.tap()
        XCTAssertTrue(move.waitForExistence(timeout: 5))
        move.tap()
        XCTAssertTrue(has(from, "75.00"))
        XCTAssertTrue(has(to, "310.00"))
    }

    @MainActor
    func testPendingIncomeKeepsExpensesVisible() throws {
        app.launchArguments += ["-currentAccountPaymentFilter", "all", "-currentAccountIncomeFilter", "all",
                                "-launchPaymentReminderEnabled", "NO"]
        try launchPaymentFixture(extraBills: 1, pendingIncome: true)
        app.buttons["chevron.right"].firstMatch.tap()
        let bill = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Bill 0")).firstMatch
        XCTAssertTrue(bill.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Bonus pending")).firstMatch.waitForExistence(timeout: 4))
        app.buttons["Filters"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars.buttons["OK"].firstMatch.waitForExistence(timeout: 5))
        captureGuide("Current account filters")
        app.buttons["Pending"].firstMatch.tap()
        app.navigationBars.buttons["OK"].firstMatch.tap()
        XCTAssertTrue(bill.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Bonus pending")).firstMatch.waitForExistence(timeout: 4))
        app.buttons["Filters"].firstMatch.tap()
        app.buttons["Unpaid"].firstMatch.tap()
        app.navigationBars.buttons["OK"].firstMatch.tap()
        XCTAssertTrue(bill.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Bonus pending")).firstMatch.waitForExistence(timeout: 4))
    }

    @MainActor
    func testMoveMoneyButtonsShareValidation() throws {
        try launchPaymentFixture()
        app.tabBars.firstMatch.buttons.element(boundBy: 2).tap()
        app.buttons.containing(.staticText, identifier: "Accounts").firstMatch.tap()
        let move = app.buttons["Move money"].firstMatch
        XCTAssertTrue(move.waitForExistence(timeout: 5))
        move.tap()
        let save = app.navigationBars.buttons["Save"].firstMatch
        XCTAssertTrue(save.waitForExistence(timeout: 5))
        XCTAssertTrue(app.navigationBars.buttons["Cancel"].exists)
        let swap = app.buttons["Swap accounts"].firstMatch
        XCTAssertTrue(swap.waitForExistence(timeout: 5))
        let from = app.scrollViews["transfer.from"].firstMatch
        let to = app.scrollViews["transfer.to"].firstMatch
        XCTAssertTrue(from.exists && to.exists)
        func selected(_ strip: XCUIElement, _ name: String) -> Bool {
            strip.buttons.matching(NSPredicate(format: "label CONTAINS %@ AND selected == true", name)).firstMatch.waitForExistence(timeout: 3)
        }
        XCTAssertTrue(selected(from, "First bank"))
        XCTAssertTrue(selected(to, "Other bank"))
        swap.tap()
        XCTAssertTrue(selected(from, "Other bank"))
        XCTAssertTrue(selected(to, "First bank"))
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "Move money"
        shot.lifetime = .keepAlways
        add(shot)
        swap.tap()
        let warning = app.staticTexts["Enter a valid amount."].firstMatch
        for action in [save, app.buttons["Confirm"].firstMatch] {
            action.tap()
            XCTAssertTrue(warning.waitForExistence(timeout: 3))
            warning.tap()
            XCTAssertTrue(warning.waitForNonExistence(timeout: 3))
        }
        let field = app.textFields["0,00"].firstMatch
        field.tap()
        field.typeText("20")
        app.buttons["Confirm"].firstMatch.tap()
        XCTAssertTrue(move.waitForExistence(timeout: 5))
    }

    @MainActor
    func testCurrentAccountOrderingAndDefault() throws {
        try checkAccountOrder(paid: true)
    }

    @MainActor
    func testCurrentAccountOrderIncludesTodayAndOverdue() throws {
        try checkAccountOrder(paid: false)
    }

    @MainActor
    func testFuturePaymentsNearestAndFarthest() throws {
        try checkAccountOrder(paid: false, future: true)
    }

    @MainActor
    private func checkAccountOrder(paid: Bool, future: Bool = false) throws {
        let now = Date()
        let calendar = Calendar.current
        let date = ISO8601DateFormatter()
        let year = calendar.component(.year, from: now)
        let month = calendar.component(.month, from: now)
        let key = String(year * 100 + month)
        let period = UUID().uuidString
        let account = UUID().uuidString
        var records: [[String: Any]] = [
            ["type": "period", "fields": ["id": period, "periodKey": key, "year": String(year), "month": String(month)]],
            ["type": "spendAccount", "fields": ["id": account, "name": "Bank", "currency": "EUR",
                "scale": "2", "initial": "10000", "current": "7000", "primary": "true"]]
        ]
        let today = calendar.component(.day, from: now)
        let end = try XCTUnwrap(calendar.range(of: .day, in: .month, for: now)?.count)
        if future { try XCTSkipIf(today + 2 > end, "Two future dates required in the current month") }
        let pinned = !paid && !future
        let days = future ? [today + 1, end] : paid ? (today > 2 ? [1, 2] : [3, 4]) : [today == 1 ? 2 : 1, today]
        for (index, title) in ["Zulu order", "Alpha order"].enumerated() {
            let day = try XCTUnwrap(calendar.date(from: DateComponents(year: year, month: month, day: days[index])))
            let value = String((index + 1) * 1000)
            let fields = ["id": UUID().uuidString, "periodID": period, "periodKey": key, "accountID": account,
                          "occurrenceIdentity": title, "occurrenceKey": title, "scheduledDate": date.string(from: day),
                          "kind": "expense", "status": paid ? "paid" : "projected", "description": title, "currency": "EUR",
                          "scheduledAmount": value, "paidAmount": paid ? value : "0"]
            records.append(["type": "transaction", "fields": fields])
        }
        let data = try JSONSerialization.data(withJSONObject: [
            "format": "spendwise-v2-backup", "version": 1, "createdAt": date.string(from: now), "records": records
        ])
        app.launchEnvironment["SPENDWISE_UI_BACKUP"] = String(decoding: data, as: UTF8.self)
        app.launchArguments += ["-launchPaymentReminderEnabled", "NO", "-currentAccountSortOrder", "currentPaymentStatusOrder"]
        app.launch()
        let zulu = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Zulu order")).firstMatch
        let alpha = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Alpha order")).firstMatch
        XCTAssertTrue(zulu.waitForExistence(timeout: 10))
        XCTAssertTrue(alpha.waitForExistence(timeout: 5))
        let alphaCloser = pinned || (paid && today > 2)
        XCTAssertEqual(alpha.frame.minY < zulu.frame.minY, pinned)
        for (option, alphaFirst) in [("Unpaid and paid — newest first", alphaCloser),
                                     ("Newest unpaid first — Oldest paid first", pinned),
                                     ("Date — oldest first", pinned || !alphaCloser), ("Date — newest first", alphaCloser),
                                     ("Amount — lowest first", pinned), ("Amount — highest first", true),
                                     ("Free text — A to Z", true), ("Restore default", pinned)] {
            app.buttons["Filters"].firstMatch.tap()
            let choice = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", option)).firstMatch
            app.swipeUp()
            for _ in 0..<4 where !choice.isHittable { app.swipeUp() }
            choice.tap()
            app.navigationBars.buttons["OK"].firstMatch.tap()
            XCTAssertTrue(alpha.waitForExistence(timeout: 5))
            let order = NSPredicate { _, _ in
                MainActor.assumeIsolated { (alpha.frame.minY < zulu.frame.minY) == alphaFirst }
            }
            let settled = XCTNSPredicateExpectation(predicate: order, object: nil)
            XCTAssertEqual(XCTWaiter.wait(for: [settled], timeout: 5), .completed, option)
        }
    }

    @MainActor
    func testAnnualExpenseChangesMonthAndReopensFlexible() throws {
        try checkFlexibleMonth(frequency: "annual", title: "Annual")
    }

    @MainActor
    func testSemiannualExpenseChangesMonthAndReopensFlexible() throws {
        try checkFlexibleMonth(frequency: "semiannual", title: "Semiannual")
    }

    @MainActor
    private func checkFlexibleMonth(frequency: String, title: String) throws {
        let calendar = Calendar.current
        let december = try XCTUnwrap(calendar.date(from: DateComponents(
            year: calendar.component(.year, from: Date()) + 1, month: 12, day: 1)))
        let formatter = ISO8601DateFormatter()
        let date = formatter.string(from: Date())
        let bank = ["id": UUID().uuidString, "name": "Test account", "currency": "EUR",
                    "scale": "2", "initial": "0", "current": "0", "primary": "true"]
        let series = ["id": UUID().uuidString, "stableIdentity": "annual-test", "revisionID": "1",
                      "startsAt": formatter.string(from: december), "frequency": frequency, "occurrenceDay": "1",
                      "description": "Annual insurance", "kind": "expense", "category": "needs",
                      "expenseName": "Insurance", "amount": "12000", "currency": "EUR", "scale": "2",
                      "accountID": bank["id"]!, "status": "active", "createdAt": date]
        let records: [[String: Any]] = [["type": "spendAccount", "fields": bank], ["type": "recurring", "fields": series]]
        let data = try JSONSerialization.data(withJSONObject: [
            "format": "spendwise-v2-backup", "version": 1, "createdAt": date, "records": records
        ])
        app.launchEnvironment["SPENDWISE_UI_BACKUP"] = String(decoding: data, as: UTF8.self)
        app.launch()
        XCTAssertTrue(element(identifier: "app.main").waitForExistence(timeout: 10))
        app.tabBars.firstMatch.buttons.element(boundBy: 2).tap()
        app.buttons.containing(.staticText, identifier: "Recurring").firstMatch.tap()
        func button(_ text: String) -> XCUIElement {
            app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", text)).firstMatch
        }
        func edit() {
            let item = button("Annual insurance")
            XCTAssertTrue(item.waitForExistence(timeout: 5))
            item.tap()
            button("Edit").tap()
            if app.alerts.firstMatch.waitForExistence(timeout: 1) { app.alerts.buttons["Continue"].tap() }
        }
        let card = button("Annual insurance")
        XCTAssertTrue(card.waitForExistence(timeout: 5))
        XCTAssertTrue(card.label.contains("December"), card.label)
        XCTAssertEqual(card.label.contains("June"), frequency == "semiannual", card.label)
        XCTAssertFalse(card.label.contains(String(calendar.component(.year, from: december))), card.label)
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = title
        screenshot.lifetime = .keepAlways
        add(screenshot)
        edit()
        let original = button(title + " - December - 1")
        XCTAssertTrue(original.waitForExistence(timeout: 5))
        for _ in 0..<3 where !original.isHittable { app.swipeUp() }
        original.tap()
        button("February").tap()
        button("Flexible no day").tap()
        app.buttons["OK"].firstMatch.tap()
        let changed = button(title + " - February - Flexible no day")
        XCTAssertTrue(changed.waitForExistence(timeout: 5))
        app.buttons["Save"].firstMatch.tap()
        XCTAssertTrue(changed.waitForNonExistence(timeout: 5))
        edit()
        XCTAssertTrue(changed.waitForExistence(timeout: 5))
    }

    @MainActor
    func testRecurringAssetPickersShowDetailsAndSharePosition() throws {
        let date = ISO8601DateFormatter().string(from: Date())
        var records: [[String: Any]] = []
        for (type, name, details) in [("savingAccount", "Trip", "Porto"), ("savingAccount", "Trip", "Lisbon"),
                                      ("creditAccount", "Card", "One"), ("creditAccount", "Card", "Two")] {
            let id = UUID().uuidString
            let fields = ["id": id, "name": name, "details": details, "currency": "EUR",
                          "status": "active", "current": details == "Two" ? "12500" : "0", "updatedAt": date]
            records.append(["type": type, "fields": fields])
            if details == "Two" {
                records.append(["type": "creditMovement", "fields": ["accountID": id, "effectID": "initial",
                    "operationID": "initial", "kind": "openingBalance", "currency": "EUR", "amount": "12500", "date": date]])
            }
        }
        let data = try JSONSerialization.data(withJSONObject: [
            "format": "spendwise-v2-backup", "version": 1, "createdAt": date, "records": records
        ])
        app.launchEnvironment["SPENDWISE_UI_BACKUP"] = String(decoding: data, as: UTF8.self)
        app.launch()
        XCTAssertTrue(element(identifier: "app.main").waitForExistence(timeout: 10))
        app.tabBars.firstMatch.buttons.element(boundBy: 2).tap()
        let card = app.buttons.containing(.staticText, identifier: "Recurring").firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 5))
        card.tap()
        app.buttons["recurring.add"].firstMatch.tap()
        app.buttons["recurring.action.QuickActionDespesa"].firstMatch.tap()
        let amount = app.textFields["0,00"].firstMatch
        XCTAssertTrue(amount.waitForExistence(timeout: 5))
        amount.tap()
        amount.typeText("25")
        if app.buttons["OK"].firstMatch.isHittable { app.buttons["OK"].firstMatch.tap() }
        let category = app.buttons["20% Payments and Savings"].firstMatch
        for _ in 0..<4 where !category.isHittable { app.swipeUp() }
        category.tap()
        app.buttons["Savings"].firstMatch.tap()
        let saving = app.buttons["transaction.linkedSaving"].firstMatch
        for _ in 0..<2 where !saving.isHittable { app.swipeUp() }
        let savingsY = saving.frame.midY
        saving.tap()
        XCTAssertTrue(app.buttons["Trip - Porto"].waitForExistence(timeout: 5))
        app.buttons["Trip - Lisbon"].tap()
        app.buttons["Debt repayment"].firstMatch.tap()
        let credit = app.buttons["transaction.linkedCredit"].firstMatch
        XCTAssertTrue(credit.waitForExistence(timeout: 5))
        XCTAssertFalse(saving.exists)
        XCTAssertEqual(credit.frame.midY, savingsY, accuracy: 3)
        credit.tap()
        XCTAssertTrue(app.buttons["Card - One"].waitForExistence(timeout: 5))
        app.buttons["Card - Two"].tap()
        XCTAssertTrue(credit.label.contains("Card - Two") || (credit.value as? String)?.contains("Card - Two") == true)
        let preview = element(identifier: "transaction.remainingDebt")
        XCTAssertTrue(preview.waitForExistence(timeout: 4))
        for _ in 0..<2 where !preview.isHittable { app.swipeUp() }
        XCTAssertTrue(preview.label.contains("100.00"), preview.label)
        captureGuide("Scheduled debt payment")
    }

    @MainActor
    func testAccountBrandPickerAndEditFromManagement() throws {
        let date = ISO8601DateFormatter().string(from: Date())
        let bank = ["id": UUID().uuidString, "name": "Test account", "currency": "EUR",
                    "scale": "2", "initial": "500", "current": "500", "primary": "true"]
        let data = try JSONSerialization.data(withJSONObject: [
            "format": "spendwise-v2-backup", "version": 1, "createdAt": date,
            "records": [["type": "spendAccount", "fields": bank]]
        ])
        app.launchEnvironment["SPENDWISE_UI_BACKUP"] = String(decoding: data, as: UTF8.self)
        app.launch()
        XCTAssertTrue(element(identifier: "app.main").waitForExistence(timeout: 10))
        app.tabBars.firstMatch.buttons.element(boundBy: 2).tap()
        let card = app.buttons.containing(.staticText, identifier: "Accounts").firstMatch
        for _ in 0..<4 where !card.exists || !card.isHittable { app.swipeUp() }
        card.tap()
        let add = app.buttons["Add Account"].firstMatch
        XCTAssertTrue(add.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Add"].firstMatch.exists)
        for _ in 0..<3 where !add.isHittable { app.swipeUp() }
        add.tap()
        XCTAssertTrue(app.navigationBars["New Account"].waitForExistence(timeout: 5))
        let custom = app.buttons["Personalizar ícone"].firstMatch
        XCTAssertTrue(custom.waitForExistence(timeout: 5))
        custom.tap()
        XCTAssertTrue(app.textFields["Escreva o nome da marca ou site"].firstMatch.waitForExistence(timeout: 5))
        app.buttons["Cancel"].firstMatch.tap()
        let entry = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Test account")).firstMatch
        XCTAssertTrue(entry.waitForExistence(timeout: 5))
        entry.tap()
        app.buttons["Edit account"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Edit Account"].waitForExistence(timeout: 5))
        XCTAssertTrue(custom.waitForExistence(timeout: 5))
        XCTAssertFalse(app.textFields["SF Symbol"].exists)
        let field = app.textFields["Account name"].firstMatch
        XCTAssertEqual(field.value as? String, "Test account")
        field.tap()
        field.typeText(" Edited")
        app.navigationBars.buttons["Save"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Test account Edited"].firstMatch.waitForExistence(timeout: 6))
    }

    @MainActor
    private func launchSidebar(extraBills: Int = 0) throws -> XCUIElement {
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .pad)
        XCUIDevice.shared.orientation = .portrait
        app.launchArguments += ["-notificationsEnabled", "NO", "-launchPaymentReminderEnabled", "NO"]
        try launchPaymentFixture(extraBills: extraBills)
        let sidebar = element(identifier: "management.sidebar")
        XCTAssertTrue(sidebar.waitForExistence(timeout: 5))
        return sidebar
    }

    @MainActor
    func testSidebarAreasAndActions() throws {
        let sidebar = try launchSidebar()
        defer { XCUIDevice.shared.orientation = .portrait }
        let accounts = sidebar.buttons["View accounts"].firstMatch
        XCTAssertTrue(accounts.waitForExistence(timeout: 5))
        XCTAssertGreaterThan(accounts.frame.minY, sidebar.staticTexts["Summary"].firstMatch.frame.maxY)
        let savings = sidebar.buttons["Savings"].firstMatch
        XCTAssertGreaterThan(savings.frame.minY, accounts.frame.maxY)
        XCTAssertLessThan(savings.frame.maxY, sidebar.buttons["Overview"].firstMatch.frame.minY)
        accounts.tap()
        XCTAssertTrue(app.navigationBars["Accounts"].waitForExistence(timeout: 5))
        captureGuide("Accounts iPad")
        let plus = element(identifier: "sidebar.current.add")
        plus.tap()
        let expense = app.buttons["Expense"].firstMatch
        XCTAssertTrue(expense.waitForExistence(timeout: 4))
        XCTAssertLessThan(abs(expense.frame.midX - plus.frame.midX), 300)
        captureGuide("Current actions")
        expense.tap()
        XCTAssertTrue(app.staticTexts["Schedule new expense"].firstMatch.waitForExistence(timeout: 5))
        app.buttons["Cancel"].firstMatch.tap()
        let planning = sidebar.buttons["View plans"].firstMatch
        for _ in 0..<4 where !planning.isHittable { sidebar.swipeUp() }
        planning.tap()
        XCTAssertTrue(app.buttons["New planning"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(element(identifier: "banner.planning").waitForExistence(timeout: 4))
        XCTAssertFalse(app.navigationBars.buttons["New planning"].firstMatch.exists)
        captureGuide("Planning iPad")
        sidebar.buttons["New planning"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["New planning"].waitForExistence(timeout: 5))
        app.buttons["Cancel"].firstMatch.tap()
        let recurring = element(identifier: "sidebar.recurring.add")
        for _ in 0..<3 where !recurring.isHittable { sidebar.swipeDown() }
        recurring.tap()
        let income = element(identifier: "sidebar.recurring.income")
        XCTAssertTrue(income.waitForExistence(timeout: 4))
        captureGuide("Recurring actions")
        income.tap()
        XCTAssertTrue(app.staticTexts["Schedule New Recurring Income"].firstMatch.waitForExistence(timeout: 5))
    }

    @MainActor
    func testAreaBannerSizes() throws {
        try checkAreaBanners(portuguese: false)
    }

    @MainActor
    func testPortugueseAreaBanners() throws {
        try checkAreaBanners(portuguese: true)
    }

    @MainActor
    private func checkAreaBanners(portuguese: Bool) throws {
        if portuguese {
            app.launchArguments = app.launchArguments.map { $0 == "(en)" ? "(pt-PT)" : ($0 == "en_US" ? "pt_PT" : $0) }
        }
        app.launchArguments += ["-notificationsEnabled", "NO", "-launchPaymentReminderEnabled", "NO"]
        try launchPaymentFixture()
        let pad = UIDevice.current.userInterfaceIdiom == .pad
        let sidebar = element(identifier: "management.sidebar")
        let current = element(identifier: "banner.currentAccount")
        XCTAssertTrue(current.waitForExistence(timeout: 5))
        XCTAssertTrue(current.label.hasPrefix(portuguese ? "Conta Corrente. Acompanhe" : "Current Account. Track"), current.label)
        let reference = current.frame
        XCTAssertGreaterThan(reference.height, 60)
        let hide = app.buttons[portuguese ? "Ocultar cartões da conta corrente" : "Hide current account cards"].firstMatch
        let show = app.buttons[portuguese ? "Mostrar cartões da conta corrente" : "Show current account cards"].firstMatch
        XCTAssertTrue(hide.isHittable)
        hide.tap()
        XCTAssertTrue(show.waitForExistence(timeout: 3))
        show.tap()
        XCTAssertTrue(hide.waitForExistence(timeout: 3))
        let language = portuguese ? "PT" : "EN"
        captureGuide(language + " Banner current")
        func check(_ name: String) {
            let banner = element(identifier: "banner." + name)
            XCTAssertTrue(banner.waitForExistence(timeout: 5))
            let titles = portuguese
                ? ["analytics": "Análise", "recurring": "Despesas e Receitas Recorrentes", "accounts": "Contas",
                   "credits": "Créditos", "savings": "Poupanças", "planning": "Planeamentos"]
                : ["analytics": "Analysis", "recurring": "Recurring Expenses and Income", "accounts": "Accounts",
                   "credits": "Credits", "savings": "Savings", "planning": "Planning"]
            if let title = titles[name] {
                XCTAssertTrue(banner.label.hasPrefix(title + ". "), banner.label)
            }
            captureGuide(language + " Banner " + name)
            XCTAssertEqual(banner.frame.width, reference.width, accuracy: 2, name)
            XCTAssertEqual(banner.frame.height, reference.height, accuracy: 2, name)
        }
        if pad {
            sidebar.buttons[portuguese ? "Visão Geral" : "Overview"].firstMatch.tap()
        } else {
            app.tabBars.firstMatch.buttons.element(boundBy: 1).tap()
        }
        check("analytics")
        if !pad {
            app.tabBars.firstMatch.buttons.element(boundBy: 2).tap()
            check("management")
        }
        for (name, en, pt) in [("recurring", "Recurring", "Recorrentes"), ("accounts", "Accounts", "Contas"),
                               ("savings", "Savings", "Poupanças"), ("credits", "Credits", "Créditos"),
                               ("planning", "Planning", "Planeamentos")] {
            let title = portuguese ? pt : en
            if pad {
                let labels = portuguese
                    ? ["recurring": "Despesas", "accounts": "Ver contas", "planning": "Ver planeamentos"]
                    : ["recurring": "Expenses", "accounts": "View accounts", "planning": "View plans"]
                let button = sidebar.buttons[labels[name] ?? title].firstMatch
                for _ in 0..<3 where !button.isHittable { sidebar.swipeUp() }
                button.tap()
            } else {
                let card = app.buttons.containing(.staticText, identifier: title).firstMatch
                for _ in 0..<3 where !card.isHittable { app.swipeUp() }
                card.tap()
            }
            check(name)
            if !pad && name != "planning" {
                app.navigationBars.firstMatch.buttons.element(boundBy: 0).tap()
                XCTAssertTrue(element(identifier: "banner." + name).waitForNonExistence(timeout: 4))
            }
        }
    }

    @MainActor
    func testPlanningCreationDirectlyFromSidebar() throws {
        let sidebar = try launchSidebar()
        let add = sidebar.buttons["New planning"].firstMatch
        for _ in 0..<4 where !add.isHittable { sidebar.swipeUp() }
        add.tap()
        XCTAssertTrue(app.navigationBars["New planning"].waitForExistence(timeout: 5))
        app.buttons["Cancel"].firstMatch.tap()
        XCTAssertTrue(element(identifier: "banner.planning").waitForExistence(timeout: 4))
        XCTAssertFalse(app.navigationBars.buttons["New planning"].firstMatch.exists)
    }

    @MainActor
    func testPortuguesePlanningBannerOnPad() throws {
        app.launchArguments = app.launchArguments.map { $0 == "(en)" ? "(pt-PT)" : ($0 == "en_US" ? "pt_PT" : $0) }
        let sidebar = try launchSidebar()
        defer { XCUIDevice.shared.orientation = .portrait }
        let planning = sidebar.buttons["Ver planeamentos"].firstMatch
        for _ in 0..<4 where !planning.isHittable { sidebar.swipeUp() }
        planning.tap()
        let banner = element(identifier: "banner.planning")
        XCTAssertTrue(banner.waitForExistence(timeout: 5))
        XCTAssertTrue(banner.label.contains("Planeamentos"), banner.label)
        captureGuide("Planeamentos PT")
    }

    @MainActor
    func testSidebarCalendarOverflow() throws {
        let sidebar = try launchSidebar(extraBills: 12)
        defer { XCUIDevice.shared.orientation = .portrait }
        sidebar.buttons["Calendar"].firstMatch.tap()
        let grid = app.scrollViews["calendar.grid"].firstMatch
        let day = Calendar.current.component(.day, from: Date())
        let more = grid.buttons["calendar.more.\(day)"].firstMatch
        XCTAssertTrue(grid.waitForExistence(timeout: 5))
        for _ in 0..<4 where !more.isHittable { grid.swipeUp() }
        XCTAssertEqual(more.label, "+4")
        captureGuide("Calendar icons")
        more.tap()
        XCTAssertTrue(app.staticTexts["13 transactions"].firstMatch.waitForExistence(timeout: 5))
        captureGuide("Calendar overflow")
    }

    @MainActor
    func testSidebarCalendar() throws {
        let sidebar = try launchSidebar()
        defer { XCUIDevice.shared.orientation = .portrait }
        sidebar.buttons["Calendar"].firstMatch.tap()
        let grid = app.scrollViews["calendar.grid"].firstMatch
        XCTAssertTrue(grid.waitForExistence(timeout: 5))
        let bill = grid.buttons["Flexible insurance"].firstMatch
        for _ in 0..<4 where !bill.isHittable { grid.swipeUp() }
        XCTAssertTrue(bill.isHittable)
        captureGuide("Calendar iPad")
        bill.tap()
        let pay = app.buttons["Pay"].firstMatch
        XCTAssertTrue(pay.waitForExistence(timeout: 4))
        captureGuide("Calendar transaction")
        pay.tap()
        XCTAssertTrue(app.navigationBars["Pay"].waitForExistence(timeout: 5))
        app.buttons["Cancel"].firstMatch.tap()
        let day = Calendar.current.component(.day, from: Date())
        grid.buttons["calendar.day.\(day)"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["1 transaction"].firstMatch.waitForExistence(timeout: 5))
        captureGuide("Calendar day")
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS %@ AND label != %@", "Flexible insurance", "Flexible insurance")).firstMatch
        row.tap()
        app.buttons["Edit"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Edit Expense"].firstMatch.waitForExistence(timeout: 5))
    }

    @MainActor
    func testOpensAccountsFromManagement() throws {
        let isPad = UIDevice.current.userInterfaceIdiom == .pad
        if isPad { XCUIDevice.shared.orientation = .portrait }
        defer { if isPad { XCUIDevice.shared.orientation = .portrait } }
        app.launch()
        XCTAssertTrue(element(identifier: "app.main").waitForExistence(timeout: 10))
        dismissLaunchNoticeIfNeeded()

        if isPad {
            let sidebar = app.descendants(matching: .any)["management.sidebar"].firstMatch
            let accounts = sidebar.buttons["View accounts"].firstMatch
            for _ in 0..<4 where !accounts.isHittable { sidebar.swipeUp() }
            XCTAssertTrue(accounts.isHittable)
            accounts.tap()
            XCTAssertTrue(app.navigationBars["Accounts"].waitForExistence(timeout: 5))
            return
        }

        let tabBar = app.tabBars.firstMatch
        XCTAssertTrue(tabBar.waitForExistence(timeout: 5))
        XCTAssertGreaterThanOrEqual(tabBar.buttons.count, 3)

        let managementTab = tabBar.buttons.element(boundBy: 2)
        XCTAssertTrue(managementTab.exists)
        managementTab.tap()

        let accountsCard = app.buttons
            .containing(.staticText, identifier: "Accounts")
            .firstMatch
        if !accountsCard.waitForExistence(timeout: 2) {
            app.swipeUp()
        }
        XCTAssertTrue(accountsCard.waitForExistence(timeout: 5))
        accountsCard.tap()

        XCTAssertTrue(
            app.navigationBars["Accounts"].waitForExistence(timeout: 5),
            "Selecting Accounts from Management should open the accounts screen."
        )
    }

    @MainActor
    func testLaunchPerformance() throws {
        measure(metrics: [XCTApplicationLaunchMetric()]) {
            app.launch()
            app.terminate()
        }
    }

    @MainActor
    func testPopulatedLaunchAndScroll() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["SPENDWISE_UI_FIXTURES"] == "1")
        for count in [1_000, 10_000, 50_000, 100_000, 500_000] {
            app.launchEnvironment["SPENDWISE_UI_FIXTURE"] = String(count)
            app.launchArguments += ["-launchPaymentReminderEnabled", "NO"]
            for _ in 0..<5 {
                let start = ProcessInfo.processInfo.systemUptime
                app.launch()
                XCTAssertTrue(element(identifier: "app.main").waitForExistence(timeout: 30))
                let ready = ProcessInfo.processInfo.systemUptime
                dismissLaunchNoticeIfNeeded()
                let tab = app.tabBars.firstMatch.buttons.element(boundBy: 0)
                if tab.exists { tab.tap() }
                let scrollStart = ProcessInfo.processInfo.systemUptime
                app.swipeUp()
                app.swipeDown()
                let end = ProcessInfo.processInfo.systemUptime
                print("SWV2_UI \(count) \(ready - start) \(end - scrollStart)")
                app.terminate()
            }
        }
    }

    @MainActor
    func testScrollPerformanceWithLargeHistory() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["SPENDWISE_UI_FIXTURES"] == "1")
        app.launchEnvironment["SPENDWISE_UI_FIXTURE"] = "500000"
        app.launchArguments += ["-launchPaymentReminderEnabled", "NO"]
        app.launch()
        XCTAssertTrue(element(identifier: "app.main").waitForExistence(timeout: 30))
        measure(metrics: [XCTOSSignpostMetric.scrollingAndDecelerationMetric, XCTHitchMetric(application: app)]) {
            app.swipeUp()
            app.swipeDown()
        }
    }

    private func dismissLaunchNoticeIfNeeded() {
        let overdueNotice = app.navigationBars["Expenses to pay"]
        guard overdueNotice.waitForExistence(timeout: 2) else { return }

        app.buttons["OK"].tap()
        XCTAssertFalse(overdueNotice.waitForExistence(timeout: 2))
    }

    private func element(identifier: String) -> XCUIElement {
        app.descendants(matching: .any)[identifier].firstMatch
    }
}
