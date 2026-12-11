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
