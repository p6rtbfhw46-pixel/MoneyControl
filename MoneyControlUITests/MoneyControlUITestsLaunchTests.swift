//
//  MoneyControlUITestsLaunchTests.swift
//  MoneyControlUITests
//
//  Created by Paulo Gaio on 29/07/2026.
//

import XCTest

final class MoneyControlUITestsLaunchTests: XCTestCase {

    override class var runsForEachTargetApplicationUIConfiguration: Bool {
        true
    }

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testLaunch() throws {
        let app = XCUIApplication()
        app.launchArguments = [
            "-SpendWiseIsolatedStore", "-DisableAutomaticTutorials",
            "-hasSeenOnboarding", "YES",
            "-hasCompletedInitialSetup", "YES",
            "-appLockEnabled", "NO",
            "-AppleLanguages", "(en)",
            "-AppleLocale", "en_US"
        ]
        app.launch()

        let emptyMonth = app.staticTexts["Add expenses or income for this month."].firstMatch
        XCTAssertTrue(emptyMonth.waitForExistence(timeout: 10))

        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "Launch Screen"
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
