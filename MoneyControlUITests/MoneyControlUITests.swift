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
            "-SpendWiseIsolatedStore",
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
    func testLaunchesMainInterface() throws {
        app.launch()

        XCTAssertTrue(
            element(identifier: "app.main").waitForExistence(timeout: 10),
            "The main interface should appear after launch."
        )
        XCTAssertEqual(app.state, .runningForeground)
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
        XCTAssertTrue(receipt.wait(for: \.label, toEqual: receipt.label.replacingOccurrences(of: "100.00", with: "125.00"), timeout: 5))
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
