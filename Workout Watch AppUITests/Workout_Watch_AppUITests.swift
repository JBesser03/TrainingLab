//
//  Workout_Watch_AppUITests.swift
//  TrainingLab
//
//  Copyright © 2026 Justus Besser. All rights reserved.
//
//  UI tests for the watch app. Drive the running app via XCUIApplication —
//  cover the workout-list landing screen and the Health row that asks for
//  HealthKit access while it's missing.
//

import XCTest

final class Workout_Watch_AppUITests: XCTestCase {

    private var app: XCUIApplication!

    // Main actor, where XCUIApplication has to be used.
    @MainActor
    override func setUp() async throws {
        try await super.setUp()
        continueAfterFailure = false
        app = XCUIApplication()
        // Labels below are the English strings; pin the language so the tests
        // don't depend on the simulator's locale.
        // The system's Health sheet would cover the app and take the swipes.
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US", "-UITestSkipHealthKit"]
        app.launch()
    }

    /// Moves through the list until the element is on screen, then back up.
    /// The list only keeps rows near the screen, and a swipe can run from its
    /// top to its end, so this drags less than a screen and stops there.
    @MainActor @discardableResult
    private func scrollTo(_ element: XCUIElement, maxDrags: Int = 8) -> Bool {
        if element.waitForExistence(timeout: 2) { return true }
        let upper = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.35))
        let lower = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.85))
        for (start, end) in [(lower, upper), (upper, lower)] {
            for _ in 0..<maxDrags {
                start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.2)
                if element.waitForExistence(timeout: 1) { return true }
            }
        }
        return false
    }

    // MARK: - Launch / landing screen

    /// Every quick-start sport is listed, on a watch that has nothing from
    /// the iPhone yet.
    @MainActor
    func testStartNewWorkoutSectionHasAllRows() throws {
        XCTAssertTrue(app.staticTexts["Workouts"].waitForExistence(timeout: 5))

        let expectedRows = ["HIIT", "Running", "Cycling", "Strength", "Swimming", "Walking", "Yoga"]
        for label in expectedRows {
            XCTAssertTrue(
                scrollTo(app.staticTexts[label]),
                "Start-new-workout row '\(label)' is missing"
            )
        }
    }

    // MARK: - Health section

    /// While workout access is missing, a "Health" section offers to ask for
    /// it — the implicit prompt can be skipped when the iPhone launches the
    /// app in the background. Once access is granted the section is hidden,
    /// and the UI test can't read HealthKit to tell the two apart, so it skips.
    @MainActor
    func testHealthAccessSectionIsVisible() throws {
        XCTAssertTrue(app.staticTexts["Workouts"].waitForExistence(timeout: 5))
        guard scrollTo(app.staticTexts["Health"]) else {
            throw XCTSkip("Health access is already granted on this simulator, so the Health section is hidden")
        }
        let allow = app.buttons["Allow access"]
        let deniedHint = app.staticTexts
            .matching(NSPredicate(format: "label BEGINSWITH %@", "HealthKit access is off")).firstMatch
        XCTAssertTrue(
            scrollTo(allow) || deniedHint.exists,
            "Health section shows neither 'Allow access' nor the hint for denied access"
        )
    }

}
