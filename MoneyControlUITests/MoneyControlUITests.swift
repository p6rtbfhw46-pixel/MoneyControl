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
    private func launchPaymentFixture(scheduleOnFirst: Bool = false, includeAssets: Bool = false) throws {
        let time = Date()
        let calendar = Calendar.current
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
    private func launchAnnualFixture() throws {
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
        var records: [[String: Any]] = [
            ["type": "creditAccount", "fields": ["id": credit, "name": "Test loan", "status": "active",
                "currency": "EUR", "current": "600000", "updatedAt": date]],
            ["type": "creditMovement", "fields": ["accountID": credit, "effectID": "initial",
                "operationID": "initial", "kind": "openingBalance", "currency": "EUR", "amount": "600000", "date": date]],
            ["type": "period", "fields": ["id": period, "periodKey": key, "year": String(year), "month": String(month)]],
            ["type": "spendAccount", "fields": ["id": account, "name": "Bank", "currency": "EUR",
                "scale": "2", "initial": "50000", "current": "48000", "primary": "true"]],
            ["type": "transaction", "fields": ["id": UUID().uuidString, "periodID": period, "periodKey": key,
                "accountID": account, "occurrenceIdentity": "budget", "occurrenceKey": "budget", "scheduledDate": date,
                "kind": "expense", "status": "partiallyPaid", "description": "Travel budget",
                "expenseName": "Viagens e férias", "currency": "EUR", "scheduledAmount": "125456", "paidAmount": "2000"]]
        ]
        for kind in ["income", "expense"] {
            var fields = ["id": UUID().uuidString, "stableIdentity": kind, "revisionID": "1",
                          "startsAt": formatter.string(from: future), "frequency": "monthly", "occurrenceDay": "1",
                          "description": kind, "kind": kind, "amount": kind == "income" ? "95000" : "15000",
                          "currency": "EUR", "scale": "2", "accountID": account, "status": "active", "createdAt": date]
            if kind == "expense" { fields["creditID"] = credit }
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
        all.tap()
        for frequency in ["Mensal", "Anual"] {
            let subtitle = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "\(frequency) - Dia ")).firstMatch
            XCTAssertTrue(subtitle.waitForExistence(timeout: 5), frequency)
        }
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
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "Monthly - Day ")).firstMatch.exists)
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
        let planned = app.staticTexts["Planned recurring payments: $1,800.00"].firstMatch
        for _ in 0..<5 where !planned.exists || !planned.isHittable { app.swipeUp() }
        XCTAssertTrue(planned.exists)
        XCTAssertTrue(app.staticTexts["Simulated additional payment: $2,400.00"].firstMatch.exists)
        let info = app.buttons.matching(identifier: "View simulation details").allElementsBoundByIndex
        let creditInfo = try XCTUnwrap(info.last)
        creditInfo.tap()
        XCTAssertTrue(app.navigationBars["Payoff simulation"].waitForExistence(timeout: 4))
        checkJanuary()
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
            let fields = ["id": UUID().uuidString, "name": name, "details": details, "currency": "EUR",
                          "status": "active", "current": "0", "updatedAt": date]
            records.append(["type": type, "fields": fields])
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
    func testOpensAccountsFromManagement() throws {
        let isPad = UIDevice.current.userInterfaceIdiom == .pad
        if isPad { XCUIDevice.shared.orientation = .landscapeLeft }
        defer { if isPad { XCUIDevice.shared.orientation = .portrait } }
        app.launch()
        XCTAssertTrue(element(identifier: "app.main").waitForExistence(timeout: 10))
        dismissLaunchNoticeIfNeeded()

        if isPad {
            let sidebar = app.descendants(matching: .any)["management.sidebar"].firstMatch
            let accounts = sidebar.buttons["Accounts"].firstMatch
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
