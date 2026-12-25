//
//  Tests_iOS.swift
//  TrainingLab
//
//  Copyright © 2026 Justus Besser. All rights reserved.
//
//  UI tests for the iOS app, on the running app. Each one checks something a
//  user would notice, not just that a screen opens; launching and every tab
//  are covered on the way. Logic belongs in WorkoutAppTests.
//

import FoundationModels
import XCTest

final class Tests_iOS: XCTestCase {

    private var app: XCUIApplication!

    // Main actor, where XCUIApplication has to be used.
    @MainActor
    override func setUp() async throws {
        try await super.setUp()
        continueAfterFailure = false
        // In landscape, rows further down Settings are off screen.
        XCUIDevice.shared.orientation = .portrait
        app = XCUIApplication()
        // Labels below are the English strings; pin the language so the
        // tests don't depend on the simulator's locale.
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US", "-UITestSkipHealthKit", "-UITestSkipWhatsNew"]
        app.launch()
        declineHealthAccessIfAsked()
    }

    // MARK: - What's New

    /// After an update the sheet appears once; once dismissed it stays away
    /// on the next launch. `-whatsNewSeenVersion 0` fakes an older version for
    /// that single launch (the argument domain only overrides while passed).
    @MainActor
    func testWhatsNewShowsOnlyOnce() throws {
        app.terminate()
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US",
                               "-UITestSkipHealthKit", "-whatsNewSeenVersion", "0"]
        app.launch()
        let title = app.staticTexts["What's New"]
        XCTAssertTrue(title.waitForExistence(timeout: 10), "What's New didn't appear after an update")
        app.buttons["Continue"].tap()
        XCTAssertTrue(title.waitForNonExistence(timeout: 5))

        app.terminate()
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US", "-UITestSkipHealthKit"]
        app.launch()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 10))
        XCTAssertFalse(title.waitForExistence(timeout: 3), "What's New appeared a second time")
    }

    // MARK: - Browse tab

    /// Creates a workout by hand. Rows toggle their selection, and the saved
    /// workout holds exactly the exercises still selected — deselecting one
    /// must drop it.
    @MainActor
    func testAddWorkoutManuallySavesSelectedExercises() throws {
        let tabBar = app.tabBars.firstMatch
        XCTAssertTrue(tabBar.waitForExistence(timeout: 5))
        tabBar.buttons["Browse"].tap()
        let addButton = app.buttons["browse.add"]
        XCTAssertTrue(addButton.waitForExistence(timeout: 3))
        addButton.tap()
        let manualItem = app.buttons["Build a workout"]
        XCTAssertTrue(manualItem.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Generate a gym workout"].exists, "'Generate a gym workout' menu item missing")
        manualItem.tap()

        let name = "UITest \(Int.random(in: 1000...9999))"
        let nameField = app.textFields["Name"]
        XCTAssertTrue(nameField.waitForExistence(timeout: 5))
        nameField.tap()
        // Return dismisses the keyboard, which would otherwise cover the lower
        // rows and take their taps.
        nameField.typeText(name + "\n")
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 3), "Keyboard still covers the form")

        // Exercises come from the picker sheet now.
        let addExercises = app.buttons["plannedExercises.add"]
        XCTAssertTrue(addExercises.waitForExistence(timeout: 5), "Add exercises button not found")
        addExercises.tap()
        let rows = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "exercisePicker.row."))
        XCTAssertTrue(rows.element(boundBy: 3).waitForExistence(timeout: 5), "Exercise picker rows not found")
        // Rows fully on screen, addressed by their per-exercise identifier from
        // here on. An index into the query shifts as the list loads and
        // unloads rows, and then points at a different row or none.
        let top = app.navigationBars.firstMatch.frame.maxY + 8
        let bottom = app.frame.maxY - 80
        let ids = rows.allElementsBoundByIndex
            .filter { $0.frame.minY > top && $0.frame.maxY < bottom }
            .map(\.identifier)
        XCTAssertGreaterThanOrEqual(ids.count, 3, "Not enough exercise rows on screen")
        func exerciseName(_ row: XCUIElement) -> String { row.staticTexts.firstMatch.label }
        let first = app.buttons[ids[0]], second = app.buttons[ids[1]], third = app.buttons[ids[2]]
        let (dropped, kept1, kept2) = (exerciseName(first), exerciseName(second), exerciseName(third))

        first.tap()
        second.tap()
        XCTAssertTrue(first.isSelected)
        XCTAssertTrue(second.isSelected)
        first.tap()
        XCTAssertFalse(first.isSelected, "Tapping a selected exercise again should deselect it")
        third.tap()
        app.buttons["Add (2)"].tap()
        XCTAssertTrue(app.staticTexts[kept1].waitForExistence(timeout: 5), "\(kept1) missing from the form")
        app.navigationBars.buttons["Save"].tap()

        // Find the new workout through Browse search and open it.
        let (search, searchButton) = revealBrowseSearch()
        if !search.waitForExistence(timeout: 3), searchButton.exists {
            searchButton.tap()
        }
        XCTAssertTrue(search.waitForExistence(timeout: 5), "Browse search field not found")
        search.tap()
        search.typeText(name + "\n")   // submit, so the keyboard doesn't cover the result
        // A search result row, by its identifier: the new workout also has a
        // card in the Browse rows behind the results, with the same name,
        // which can't be tapped there — and on iOS 27 even asking whether
        // it's hittable fails the test.
        let result = app.buttons.matching(identifier: "browse.searchResult")
            .matching(NSPredicate(format: "label BEGINSWITH %@", name)).firstMatch
        XCTAssertTrue(result.waitForExistence(timeout: 5), "Saved workout not shown in the search results")
        result.tap()

        XCTAssertTrue(app.staticTexts[kept1].waitForExistence(timeout: 5), "\(kept1) missing from the workout")
        XCTAssertTrue(scrollTo(app.staticTexts[kept2]), "\(kept2) missing from the workout")
        XCTAssertFalse(app.staticTexts[dropped].exists, "Deselected \(dropped) was saved anyway")
        saveScreenshot("manual-workout-saved")

        // Delete it again, so runs don't pile up test workouts.
        let edit = app.buttons["Edit Workout"]
        XCTAssertTrue(scrollTo(edit), "Edit Workout button not found")
        edit.tap()
        // A toolbar button now, no longer below every exercise.
        let deleteButtons = app.buttons.matching(NSPredicate(format: "label == %@", "Delete Workout"))
        XCTAssertTrue(deleteButtons.firstMatch.waitForExistence(timeout: 5), "Delete Workout button not found")
        let toolbarButtonFrame = deleteButtons.firstMatch.frame
        deleteButtons.firstMatch.tap()
        // The confirmation dialog adds a second button with the same label.
        // Pick it by position — the two come in a different order on iOS 26
        // and 27.
        let confirmShown = NSPredicate(format: "count > 1")
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: confirmShown, object: deleteButtons)], timeout: 5),
                       .completed, "Delete confirmation didn't appear")
        let confirm = try XCTUnwrap(deleteButtons.allElementsBoundByIndex.first { $0.frame != toolbarButtonFrame },
                                    "Delete confirmation button not found")
        confirm.tap()
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", name)).firstMatch
                        .waitForNonExistence(timeout: 5), "Test workout still listed after deleting it")
    }

    // MARK: - Settings tab

    /// Settings should show every section header from SettingsView.swift.
    /// Catches regressions where a section is accidentally removed.
    @MainActor
    func testSettingsShowsAllSections() throws {
        let tabBar = app.tabBars.firstMatch
        XCTAssertTrue(tabBar.waitForExistence(timeout: 5))
        tabBar.buttons["Settings"].tap()

        let nav = app.navigationBars["Settings"]
        XCTAssertTrue(nav.waitForExistence(timeout: 3), "Settings nav title missing")

        let expectedSectionHeaders = [
            "Appearance", "Notifications", "Workout", "Apple Health", "Apple Watch", "Gym", "Data"
        ]
        for header in expectedSectionHeaders {
            XCTAssertTrue(
                scrollTo(app.staticTexts[header]),
                "Settings section header '\(header)' missing"
            )
        }
    }

    /// Picking a style shows it selected and keeps the choice, even when the
    /// app is closed.
    @MainActor
    func testStyleCanBeChanged() throws {
        let tabBar = app.tabBars.firstMatch
        XCTAssertTrue(tabBar.waitForExistence(timeout: 5))
        tabBar.buttons["Settings"].tap()

        let ocean = app.buttons["settings.theme.ocean"]
        XCTAssertTrue(ocean.waitForExistence(timeout: 3), "Styles missing in Settings")
        ocean.tap()
        XCTAssertTrue(app.buttons["settings.theme.ocean"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["settings.theme.ocean"].isSelected, "Ocean not selected after tapping it")
        XCTAssertFalse(app.buttons["settings.theme.pistachio"].isSelected)
        saveScreenshot("style-ocean")
        app.terminate()
        app.launch()
        XCTAssertTrue(tabBar.waitForExistence(timeout: 10))
        tabBar.buttons["Settings"].tap()
        XCTAssertTrue(ocean.waitForExistence(timeout: 3))
        XCTAssertTrue(ocean.isSelected, "The style wasn't kept")

        // Back to the default, so other tests see the usual style.
        app.buttons["settings.theme.clay"].tap()
        XCTAssertTrue(app.buttons["settings.theme.clay"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["settings.theme.clay"].isSelected)
    }

    /// The bookmark in Browse's toolbar lists every saved workout; removing a
    /// bookmark there keeps the row until the list is left.
    @MainActor
    func testSavedWorkoutsListFromBrowse() throws {
        let tabBar = app.tabBars.firstMatch
        XCTAssertTrue(tabBar.waitForExistence(timeout: 5))
        tabBar.buttons["Browse"].tap()

        let savedButton = app.buttons["browse.saved"]
        XCTAssertTrue(savedButton.waitForExistence(timeout: 3), "No saved workouts button")
        savedButton.tap()
        XCTAssertTrue(app.staticTexts["No saved workouts"].waitForExistence(timeout: 3), "No empty state")
        app.navigationBars.buttons.element(boundBy: 0).tap()

        // Bookmark a card: its bookmark sits in the top trailing corner.
        let card = app.buttons.containing(NSPredicate(format: "label CONTAINS 'Cardio & HIIT'")).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 3), "No HIIT card")
        card.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.15)).tap()

        savedButton.tap()
        let row = app.buttons.matching(identifier: "savedWorkouts.row").firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 3), "The bookmarked workout isn't listed")
        XCTAssertTrue(row.label.contains("Cardio & HIIT"), "Unexpected row: \(row.label)")
        XCTAssertEqual(app.buttons.matching(identifier: "savedWorkouts.row").count, 1)

        // Unbookmark it: the row stays until the list is left.
        row.coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap()
        XCTAssertTrue(app.staticTexts["Saved Workouts"].exists || app.navigationBars["Saved Workouts"].exists)
        XCTAssertTrue(row.exists, "The row vanished right away")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        savedButton.tap()
        XCTAssertTrue(app.staticTexts["No saved workouts"].waitForExistence(timeout: 3), "The bookmark wasn't removed")
    }

    /// A workout's own page bookmarks it too — from anywhere it opens, like
    /// the carousel at the top of Browse — and the saved list follows.
    @MainActor
    func testWorkoutPageBookmarks() throws {
        let tabBar = app.tabBars.firstMatch
        XCTAssertTrue(tabBar.waitForExistence(timeout: 5))
        tabBar.buttons["Browse"].tap()

        let featured = app.buttons.containing(NSPredicate(format: "label CONTAINS 'Upper Body'")).firstMatch
        XCTAssertTrue(featured.waitForExistence(timeout: 3), "No carousel card")
        featured.tap()
        let bookmark = app.buttons["preview.bookmark"]
        XCTAssertTrue(bookmark.waitForExistence(timeout: 3), "No bookmark on the workout page")
        XCTAssertEqual(bookmark.label, "Bookmark")
        bookmark.tap()
        XCTAssertEqual(bookmark.label, "Remove bookmark")
        app.navigationBars.buttons.element(boundBy: 0).tap()

        app.buttons["browse.saved"].tap()
        let row = app.buttons.matching(identifier: "savedWorkouts.row").firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 3), "The bookmarked workout isn't listed")
        XCTAssertTrue(row.label.contains("Upper Body"), "Unexpected row: \(row.label)")

        // Removed on its page, it's gone from the list on coming back.
        row.tap()
        XCTAssertTrue(bookmark.waitForExistence(timeout: 3))
        bookmark.tap()
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.staticTexts["No saved workouts"].waitForExistence(timeout: 3), "The list kept the workout")
    }

    /// The bookmark in the Plans toolbar lists every saved plan; a plan's
    /// own page bookmarks it, even one from the catalog list.
    @MainActor
    func testSavedPlansFromPlansTab() throws {
        let tabBar = app.tabBars.firstMatch
        XCTAssertTrue(tabBar.waitForExistence(timeout: 5))
        tabBar.buttons["Plans"].tap()

        let savedButton = app.buttons["plans.saved"]
        XCTAssertTrue(savedButton.waitForExistence(timeout: 3), "No saved plans button")
        savedButton.tap()
        XCTAssertTrue(app.staticTexts["No saved plans"].waitForExistence(timeout: 3), "No empty state")
        app.navigationBars.buttons.element(boundBy: 0).tap()

        let plan = app.buttons.containing(NSPredicate(format: "label CONTAINS 'Full Body Starter'")).firstMatch
        XCTAssertTrue(plan.waitForExistence(timeout: 3), "No catalog plan")
        plan.tap()
        let bookmark = app.buttons["planPreview.bookmark"]
        XCTAssertTrue(bookmark.waitForExistence(timeout: 3), "No bookmark on the plan page")
        XCTAssertEqual(bookmark.label, "Bookmark")
        bookmark.tap()
        XCTAssertEqual(bookmark.label, "Remove bookmark")

        // A bookmark is kept even when the app is closed right away.
        func relaunchToSavedPlans() {
            app.terminate()
            app.launch()
            XCTAssertTrue(tabBar.waitForExistence(timeout: 10))
            tabBar.buttons["Plans"].tap()
            XCTAssertTrue(savedButton.waitForExistence(timeout: 3))
            savedButton.tap()
        }
        relaunchToSavedPlans()
        let row = app.buttons.matching(identifier: "savedPlans.row").firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 3), "The bookmarked plan isn't listed")
        XCTAssertTrue(row.label.contains("Full Body Starter"), "Unexpected row: \(row.label)")

        // Unbookmark it: the row stays until the list is left.
        row.coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap()
        XCTAssertTrue(row.exists, "The row vanished right away")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        savedButton.tap()
        XCTAssertTrue(app.staticTexts["No saved plans"].waitForExistence(timeout: 3), "The bookmark wasn't removed")
        relaunchToSavedPlans()
        XCTAssertTrue(app.staticTexts["No saved plans"].waitForExistence(timeout: 3), "The removal wasn't kept")
    }

    /// Tapping the "My gym equipment" row should present the equipment
    /// picker sheet (GymEquipmentPickerView). Catches regressions where
    /// the sheet binding gets disconnected.
    @MainActor
    func testGymEquipmentPickerOpens() throws {
        let tabBar = app.tabBars.firstMatch
        XCTAssertTrue(tabBar.waitForExistence(timeout: 5))
        tabBar.buttons["Settings"].tap()

        // The row's label also carries the equipment count ("My gym equipment, 5").
        let gymRow = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "My gym equipment")).firstMatch
        XCTAssertTrue(
            scrollTo(gymRow),
            "'My gym equipment' row missing in Settings"
        )
        gymRow.tap()

        // GymEquipmentPickerView shows "Available equipment" as a section
        // header.
        XCTAssertTrue(
            app.staticTexts["Available equipment"].waitForExistence(timeout: 3),
            "Equipment picker sheet did not present"
        )
    }

    // MARK: - Plans tab

    /// Plans tab renders, groups the catalog by goal, and the level filter
    /// narrows it.
    @MainActor
    func testPlansTabRenders() throws {
        let tabBar = app.tabBars.firstMatch
        XCTAssertTrue(tabBar.waitForExistence(timeout: 5))
        tabBar.buttons["Plans"].tap()

        let nav = app.navigationBars["Plans"]
        XCTAssertTrue(nav.waitForExistence(timeout: 3), "Plans nav title missing")
        XCTAssertTrue(app.staticTexts["Strength & muscle"].waitForExistence(timeout: 5), "Goal groups missing")
        // A row is one button whose label starts with the plan's name; a
        // built-in plan's level is on its own line, not in the name.
        func rows(_ name: String, level: String) -> XCUIElementQuery {
            app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@ AND label CONTAINS %@", name, level))
        }
        XCTAssertTrue(rows("Push Pull Legs", level: "Beginner").firstMatch.waitForExistence(timeout: 5))
        XCTAssertEqual(rows("Push Pull Legs", level: "Beginner").count, 1, "A plan is listed more than once")
        XCTAssertFalse(app.buttons.matching(NSPredicate(format: "label CONTAINS 'Legs — '")).firstMatch.exists,
                       "A plan's name still carries its level")
        saveScreenshot("plans-grouped")

        app.segmentedControls["plans.level"].buttons["Advanced"].tap()
        XCTAssertTrue(rows("Push Pull Legs", level: "Advanced").firstMatch.waitForExistence(timeout: 3))
        XCTAssertFalse(rows("Push Pull Legs", level: "Beginner").firstMatch.exists, "Level filter didn't apply")
        app.segmentedControls["plans.level"].buttons["All levels"].tap()
    }

    // MARK: - Exercise library

    /// An exercise's own screen (from the library) has the ⓘ too, and every
    /// catalog exercise has a how-to.
    @MainActor
    func testExerciseInfoOpensFromLibrary() throws {
        let tabBar = app.tabBars.firstMatch
        XCTAssertTrue(tabBar.waitForExistence(timeout: 5))
        tabBar.buttons["Browse"].tap()
        let library = app.buttons["browse.exerciseLibrary"]
        XCTAssertTrue(library.waitForExistence(timeout: 3))
        library.tap()

        let row = app.buttons.matching(identifier: "exerciseLibrary.row").firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5), "No exercises in the library")
        row.tap()

        let info = app.buttons["exercise.info"]
        XCTAssertTrue(info.waitForExistence(timeout: 5), "No info button on the exercise's screen")
        info.tap()
        XCTAssertTrue(app.staticTexts["How to"].waitForExistence(timeout: 5), "No how-to for a catalog exercise")
        XCTAssertTrue(scrollTo(app.descendants(matching: .any)["exerciseInfo.demo"]), "No demo link")
        saveScreenshot("exercise-info-library")
        app.buttons["Done"].tap()
        XCTAssertTrue(info.waitForExistence(timeout: 5), "Done didn't close the info sheet")
    }

    // MARK: - History tab

    /// A workout saved as the wrong sport — a swim the watch reported as
    /// strength training — can be changed afterwards; the type decides
    /// which weekly goal it counts toward.
    @MainActor
    func testWorkoutTypeCanBeCorrected() throws {
        startCatalogWorkout("Push", level: "Advanced")
        app.buttons["activeWorkout.primary"].tap()
        app.buttons["End workout"].tap()
        app.buttons["End and save"].tap()
        let done = app.buttons["Done"]
        XCTAssertTrue(done.waitForExistence(timeout: 5), "No summary")
        done.tap()

        app.tabBars.firstMatch.buttons["History"].tap()
        let row = app.buttons.containing(NSPredicate(format: "label BEGINSWITH 'Push'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5), "The workout isn't in History")
        row.tap()
        app.buttons["More"].tap()
        app.buttons["Edit"].tap()

        let type = app.buttons["editWorkout.type"]
        XCTAssertTrue(type.waitForExistence(timeout: 3), "No workout type row")
        XCTAssertTrue(type.label.contains("Strength Training"), "Unexpected type: \(type.label)")
        type.tap()
        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 3), "No search in the type list")
        search.tap()
        search.typeText("Swim")
        app.buttons["Swimming"].firstMatch.tap()
        XCTAssertTrue(type.waitForExistence(timeout: 3))
        XCTAssertTrue(type.label.contains("Swimming"), "Type not changed: \(type.label)")
        app.buttons["Save"].tap()
        XCTAssertTrue(app.staticTexts["Swimming"].waitForExistence(timeout: 3), "The workout doesn't show its new type")

        // Leave no history behind.
        app.buttons["More"].tap()
        app.buttons["Delete workout"].tap()
        let confirm = app.buttons["Delete workout"].firstMatch
        XCTAssertTrue(confirm.waitForExistence(timeout: 3))
        confirm.tap()
    }

    // MARK: - Without Apple Intelligence

    /// For You and "Describe a workout" must be fully usable on iPhones
    /// without Apple Intelligence (anything older than the 15 Pro). The DEBUG
    /// launch argument makes the app behave that way even on a Mac or device
    /// that has it. Also covers the no-health-data case by declining HealthKit.
    @MainActor
    func testForYouAndDescribeWorkoutWorkWithoutAppleIntelligence() throws {
        app.terminate()
        app.launchArguments = ["-SimulateNoAppleIntelligence", "YES",
                               "-AppleLanguages", "(en)", "-AppleLocale", "en_US", "-UITestSkipHealthKit", "-UITestSkipWhatsNew"]
        app.launch()
        declineHealthAccessIfAsked()

        let tabBar = app.tabBars.firstMatch
        XCTAssertTrue(tabBar.waitForExistence(timeout: 10))
        tabBar.buttons["For You"].tap()

        // The page must finish loading — nothing may wait on the model.
        let spinner = app.staticTexts["Analyzing your recovery…"]
        let startWorkout = app.buttons["Start workout"]
        XCTAssertTrue(startWorkout.waitForExistence(timeout: 15), "Generated gym workout card never appeared")
        XCTAssertFalse(spinner.exists, "For You is still loading")
        saveScreenshot("foryou-top")

        app.swipeUp()
        saveScreenshot("foryou-scrolled")
        app.swipeDown()

        // Regenerate still produces a workout card without the model.
        let regenerate = app.buttons["Regenerate"]
        XCTAssertTrue(regenerate.waitForExistence(timeout: 5))
        regenerate.tap()
        XCTAssertTrue(startWorkout.waitForExistence(timeout: 15), "No workout after regenerating")

        // "Describe a workout" falls back to the keyword parser — in German too.
        tabBar.buttons["Browse"].tap()
        let plus = app.buttons["browse.add"]
        XCTAssertTrue(plus.waitForExistence(timeout: 3))
        plus.tap()
        let describe = app.buttons["Describe a workout (Beta)"]
        XCTAssertTrue(describe.waitForExistence(timeout: 5))
        describe.tap()

        let field = app.textFields.firstMatch.exists ? app.textFields.firstMatch : app.textViews.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("Oberkörper nur mit Kurzhanteln, 45 Minuten")
        app.buttons["Generate"].tap()

        XCTAssertTrue(app.staticTexts["Upper Body · 45 min"].waitForExistence(timeout: 10),
                      "Keyword parser didn't produce the expected workout")
        saveScreenshot("describe-workout")
        // The note is a footer below the exercises; Form only builds visible rows.
        app.swipeUp()
        let fallbackNote = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS %@", "basic parsing")).firstMatch
        XCTAssertTrue(fallbackNote.exists, "Fallback note missing")

        // A follow-up changes the workout without starting over.
        let change = app.textFields["nlWorkout.change"]
        XCTAssertTrue(change.waitForExistence(timeout: 5), "No follow-up field")
        change.tap()
        change.typeText("shorter\n")
        XCTAssertTrue(app.staticTexts["Upper Body · 30 min"].waitForExistence(timeout: 10),
                      "\"shorter\" didn't shorten the workout")
        saveScreenshot("describe-workout-follow-up")
    }

    /// The ⓘ beside an exercise on the For You card opens that exercise's
    /// info, with a demo link, and Done closes it.
    @MainActor
    func testExerciseInfoOpensFromForYou() throws {
        app.terminate()
        app.launchArguments = ["-SimulateNoAppleIntelligence", "YES",
                               "-AppleLanguages", "(en)", "-AppleLocale", "en_US", "-UITestSkipHealthKit", "-UITestSkipWhatsNew"]
        app.launch()
        declineHealthAccessIfAsked()

        let tabBar = app.tabBars.firstMatch
        XCTAssertTrue(tabBar.waitForExistence(timeout: 10))
        tabBar.buttons["For You"].tap()
        XCTAssertTrue(app.buttons["Start workout"].waitForExistence(timeout: 15), "Generated gym workout card never appeared")

        let name = app.staticTexts.matching(identifier: "forYou.exercise").firstMatch.label
        let info = app.buttons.matching(identifier: "forYou.exerciseInfo").firstMatch
        XCTAssertTrue(scrollTo(info), "No info button on the card's exercises")
        info.tap()
        XCTAssertTrue(app.navigationBars[name].waitForExistence(timeout: 5), "The info sheet isn't about \(name)")
        XCTAssertTrue(scrollTo(app.descendants(matching: .any)["exerciseInfo.demo"]), "No demo link in the info sheet")
        saveScreenshot("exercise-info")
        app.buttons["Done"].tap()
        XCTAssertTrue(app.buttons["Start workout"].waitForExistence(timeout: 5), "Done didn't close the info sheet")
    }

    /// The gym card's type chips swap the workout to another type, and the
    /// recommended chip (labelled ", recommended" for VoiceOver, and named in
    /// a note while another type is chosen) swaps it back. Without
    /// Apple Intelligence the card title is the type's name, so it shows
    /// which type the card holds.
    @MainActor
    func testForYouTypePickerSwitchesWorkout() throws {
        app.terminate()
        app.launchArguments = ["-SimulateNoAppleIntelligence", "YES",
                               "-AppleLanguages", "(en)", "-AppleLocale", "en_US", "-UITestSkipHealthKit", "-UITestSkipWhatsNew"]
        app.launch()
        declineHealthAccessIfAsked()

        let tabBar = app.tabBars.firstMatch
        XCTAssertTrue(tabBar.waitForExistence(timeout: 10))
        tabBar.buttons["For You"].tap()
        XCTAssertTrue(app.buttons["Start workout"].waitForExistence(timeout: 15), "Generated gym workout card never appeared")

        let recommended = app.buttons.matching(NSPredicate(format: "label ENDSWITH %@", ", recommended")).firstMatch
        XCTAssertTrue(scrollTo(recommended), "Type picker missing")
        XCTAssertTrue(recommended.isSelected, "The recommended type should be selected at first")
        let recommendedName = recommended.label.replacingOccurrences(of: ", recommended", with: "")
        let recommendedNote = app.staticTexts["Recommended: \(recommendedName)"]
        XCTAssertFalse(recommendedNote.exists, "The note is only for when another type is chosen")

        // Any other on-screen type; the recommended one carries the suffix,
        // so it never matches a bare name here.
        let other = try XCTUnwrap(["Push", "Pull", "Legs"].map { app.buttons[$0] }.first { $0.exists && $0.isHittable },
                                  "No other type chip on screen")
        let otherName = other.label
        other.tap()
        XCTAssertTrue(app.staticTexts[otherName].waitForExistence(timeout: 5), "Card didn't switch to \(otherName)")
        XCTAssertTrue(app.buttons[otherName].isSelected)
        XCTAssertFalse(recommended.isSelected)
        XCTAssertTrue(recommendedNote.exists, "Missing the note naming the recommended type")
        saveScreenshot("foryou-type-chosen")

        recommended.tap()
        XCTAssertTrue(app.staticTexts[recommendedName].waitForExistence(timeout: 5), "Card didn't switch back to \(recommendedName)")
        XCTAssertTrue(recommended.isSelected)
        XCTAssertTrue(recommendedNote.waitForNonExistence(timeout: 5))
    }

    /// A typed change rebuilds today's gym card ("30 min, no legs"), can be
    /// undone, and one the day types can't follow ("core") offers
    /// "Describe a workout", which opens with the text and builds it.
    @MainActor
    func testForYouChangeTodaysWorkout() throws {
        app.terminate()
        app.launchArguments = ["-SimulateNoAppleIntelligence", "YES",
                               "-AppleLanguages", "(en)", "-AppleLocale", "en_US", "-UITestSkipHealthKit", "-UITestSkipWhatsNew"]
        app.launch()
        declineHealthAccessIfAsked()

        let tabBar = app.tabBars.firstMatch
        XCTAssertTrue(tabBar.waitForExistence(timeout: 10))
        tabBar.buttons["For You"].tap()
        XCTAssertTrue(app.buttons["Start workout"].waitForExistence(timeout: 15), "Generated gym workout card never appeared")

        let field = app.textFields["forYou.changeField"]
        XCTAssertTrue(scrollTo(field), "No change field on the card")
        field.tap()
        field.typeText("30 min, no legs\n")

        let applied = app.staticTexts["“30 min, no legs”"]
        XCTAssertTrue(applied.waitForExistence(timeout: 10), "The change isn't shown on the card")
        app.swipeDown()
        XCTAssertTrue(app.staticTexts["30 min"].waitForExistence(timeout: 5), "The card didn't take the stated length")
        XCTAssertFalse(app.buttons["Legs"].exists, "Leg day is still offered after \"no legs\"")
        XCTAssertFalse(app.buttons["forYou.describeChange"].exists, "\"no legs\" names no area to train")
        saveScreenshot("foryou-changed")

        // A second change adds to the first, relative to the card.
        XCTAssertTrue(scrollTo(field))
        field.tap()
        field.typeText("shorter\n")
        let both = app.staticTexts["“30 min, no legs · shorter”"]
        XCTAssertTrue(both.waitForExistence(timeout: 10), "The second change didn't add to the first")
        app.swipeDown()
        XCTAssertTrue(app.staticTexts["15 min"].waitForExistence(timeout: 5), "\"shorter\" didn't shorten the 30 minutes")

        // Words with nothing to follow change nothing, and say so.
        XCTAssertTrue(scrollTo(field))
        field.tap()
        field.typeText("hmm\n")
        XCTAssertTrue(app.staticTexts["forYou.changeNotice"].waitForExistence(timeout: 10), "No notice for a change with nothing to change")
        XCTAssertTrue(both.exists, "A change with nothing to change replaced the one in effect")

        let clear = app.buttons["forYou.clearChange"]
        XCTAssertTrue(scrollTo(clear))
        clear.tap()
        XCTAssertTrue(applied.waitForNonExistence(timeout: 5), "Undo didn't remove the change")

        // "not <exercise>" takes out that exercise and nothing else.
        let exercises = app.staticTexts.matching(identifier: "forYou.exercise")
        let names = exercises.allElementsBoundByIndex.map(\.label)
        XCTAssertGreaterThanOrEqual(names.count, 4, "Too few exercises on the card: \(names)")
        let named = names[1]
        XCTAssertTrue(scrollTo(field))
        field.tap()
        field.typeText("not \(named)\n")
        XCTAssertTrue(app.staticTexts["“not \(named)”"].waitForExistence(timeout: 10), "The removal isn't shown on the card")
        XCTAssertEqual(exercises.allElementsBoundByIndex.map(\.label), names.filter { $0 != named },
                       "\"not \(named)\" should take out only that exercise")
        saveScreenshot("foryou-change-removed")
        XCTAssertTrue(scrollTo(clear))
        clear.tap()
        XCTAssertTrue(app.staticTexts["“not \(named)”"].waitForNonExistence(timeout: 5), "Undo didn't remove the change")

        XCTAssertTrue(scrollTo(field))
        field.tap()
        field.typeText("core\n")
        let describe = app.buttons["forYou.describeChange"]
        XCTAssertTrue(scrollTo(describe), "No way to describe a workout for an area the day types don't cover")
        saveScreenshot("foryou-change-unmatched")
        describe.tap()
        let draftTitle = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Core · ")).firstMatch
        XCTAssertTrue(draftTitle.waitForExistence(timeout: 10), "\"Describe a workout\" didn't build the core workout")
        saveScreenshot("foryou-change-described")
    }

    /// One tap on a workout's + adds that workout once, and another tap adds it
    /// again. The buttons shared one Form row, so a tap used to fire all of them.
    @MainActor
    func testAddPlanAddsOneWorkoutPerTap() throws {
        let tabBar = app.tabBars.firstMatch
        XCTAssertTrue(tabBar.waitForExistence(timeout: 10))
        tabBar.buttons["Plans"].tap()
        let addPlan = app.buttons["plans.add"]
        XCTAssertTrue(addPlan.waitForExistence(timeout: 10))
        addPlan.tap()
        let build = app.buttons["Build a plan"]
        XCTAssertTrue(build.waitForExistence(timeout: 5), "'Build a plan' menu item missing")
        build.tap()

        let addButtons = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'planEditor.add.'"))
        let first = addButtons.firstMatch
        XCTAssertTrue(first.waitForExistence(timeout: 10), "No workouts to add")
        let firstID = first.identifier
        XCTAssertTrue(scrollTo(first))
        first.tap()

        let removeButtons = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'planEditor.remove.'"))
        XCTAssertTrue(removeButtons.firstMatch.waitForExistence(timeout: 5), "Nothing was added")
        XCTAssertEqual(removeButtons.count, 1, "One tap added \(removeButtons.count) workouts")

        // The same workout can be in a plan twice.
        let workoutID = firstID.replacingOccurrences(of: "planEditor.add.", with: "")
        app.buttons[firstID].tap()
        XCTAssertEqual(removeButtons.count, 2, "The second tap didn't add it again")
        XCTAssertEqual(app.staticTexts["planEditor.count.\(workoutID)"].label, "2×")
        saveScreenshot("plan-added-twice")

        // − removes just one; nothing is saved without Save.
        removeButtons.firstMatch.tap()
        XCTAssertEqual(removeButtons.count, 1)
        removeButtons.firstMatch.tap()
        XCTAssertTrue(removeButtons.firstMatch.waitForNonExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["planEditor.count.\(workoutID)"].exists)
        app.buttons["Cancel"].tap()
    }

    /// Fixed-day reminders: the picked days show as a range on the plan form.
    /// Nothing is saved (Cancel).
    @MainActor
    func testPlanReminderDaysShowAsRange() throws {
        let tabBar = app.tabBars.firstMatch
        XCTAssertTrue(tabBar.waitForExistence(timeout: 10))
        tabBar.buttons["Plans"].tap()
        let addPlan = app.buttons["plans.add"]
        XCTAssertTrue(addPlan.waitForExistence(timeout: 10))
        addPlan.tap()
        let build = app.buttons["Build a plan"]
        XCTAssertTrue(build.waitForExistence(timeout: 5))
        build.tap()

        let chooseInterval = app.buttons["Choose your interval"]
        XCTAssertTrue(scrollTo(chooseInterval), "Interval row missing")
        chooseInterval.tap()
        XCTAssertTrue(app.navigationBars["Choose Interval"].waitForExistence(timeout: 5))
        for day in ["Mo", "Tu"] {
            let button = app.buttons[day]
            XCTAssertTrue(button.waitForExistence(timeout: 5), "No '\(day)' day button")
            button.tap()
        }
        saveScreenshot("plan-reminder-days")
        app.navigationBars["Choose Interval"].buttons.firstMatch.tap()

        let summary = app.buttons["Monday-Tuesday"]
        XCTAssertTrue(scrollTo(summary), "The reminder line doesn't show the picked days")
        app.buttons["Cancel"].tap()
    }

    /// A run has no exercises: no countdown or exercise controls, nothing ends
    /// it on its own, and Finish saves it to the history (removed again here).
    @MainActor
    func testRunHasNoCountdownAndFinishesManually() throws {
        app.terminate()
        // A weekly running goal (stored as JSON data) makes For You offer a run.
        let goals = Data(#"[{"category":"running","targetPerWeek":7}]"#.utf8)
        let goalsHex = goals.map { String(format: "%02x", $0) }.joined()
        app.launchArguments = ["-weeklyGoals", "<\(goalsHex)>", "-appleWatchUsage", "NO",
                               "-SimulateNoAppleIntelligence", "YES",
                               "-AppleLanguages", "(en)", "-AppleLocale", "en_US", "-UITestSkipHealthKit", "-UITestSkipWhatsNew"]
        app.launch()
        declineHealthAccessIfAsked()

        let tabBar = app.tabBars.firstMatch
        XCTAssertTrue(tabBar.waitForExistence(timeout: 10))
        tabBar.buttons["For You"].tap()
        let startRun = app.buttons["Start run"]
        XCTAssertTrue(startRun.waitForExistence(timeout: 15), "Run card never appeared")
        let runTitle = app.staticTexts.matching(NSPredicate(format: "label MATCHES %@", "(Easy|Tempo|Interval) Run( \\(\\d+\\))?")).firstMatch
        XCTAssertTrue(runTitle.exists, "Run name not found")
        let runName = runTitle.label
        XCTAssertTrue(scrollTo(startRun))
        startRun.tap()

        // An outdoor run asks for location the first time. The alert is in the
        // system language; "Don't Allow" is always its last button.
        let locationAlert = XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.firstMatch
        if locationAlert.waitForExistence(timeout: 3) {
            locationAlert.buttons.element(boundBy: locationAlert.buttons.count - 1).tap()
        }

        let finish = app.buttons["Finish workout"]
        XCTAssertTrue(finish.waitForExistence(timeout: 10), "Run screen has no Finish button")
        XCTAssertFalse(app.buttons["Skip exercise"].exists)
        XCTAssertFalse(app.staticTexts["Sets"].exists)
        saveScreenshot("run-started")
        sleep(5)
        XCTAssertTrue(finish.exists, "The run ended on its own")
        saveScreenshot("run-after-5s")

        finish.tap()
        let done = app.buttons["Done"]
        XCTAssertTrue(done.waitForExistence(timeout: 10), "No summary after finishing")
        saveScreenshot("run-summary")
        done.tap()

        tabBar.buttons["History"].tap()
        let entry = app.staticTexts[runName]
        XCTAssertTrue(scrollTo(entry), "\(runName) missing from the history")
        entry.press(forDuration: 1.2)
        let delete = app.buttons["Delete workout"]
        XCTAssertTrue(delete.waitForExistence(timeout: 5))
        delete.tap()
        XCTAssertTrue(entry.waitForNonExistence(timeout: 5), "\(runName) still in the history")
    }


    /// With a weekly swimming goal and no watch, logs a swim from For You's
    /// "Start Swimming" and returns the tab bar.
    @MainActor
    @discardableResult
    private func logSwim(meters: String, checkForm: Bool = false) -> XCUIElement {
        app.terminate()
        let goals = Data(#"[{"category":{"id":"type.46","activityTypes":[46]},"targetPerWeek":7}]"#.utf8)
        let goalsHex = goals.map { String(format: "%02x", $0) }.joined()
        app.launchArguments = ["-weeklyGoals", "<\(goalsHex)>", "-appleWatchUsage", "NO",
                               "-SimulateNoAppleIntelligence", "YES",
                               "-AppleLanguages", "(en)", "-AppleLocale", "en_US", "-UITestSkipHealthKit", "-UITestSkipWhatsNew"]
        app.launch()
        declineHealthAccessIfAsked()

        let tabBar = app.tabBars.firstMatch
        XCTAssertTrue(tabBar.waitForExistence(timeout: 10))
        tabBar.buttons["For You"].tap()
        let start = app.buttons["Start Swimming"]
        XCTAssertTrue(scrollTo(start), "No swimming card")
        start.tap()

        XCTAssertTrue(app.navigationBars["Log a swim"].waitForExistence(timeout: 5), "No swim log form without a watch")
        let distance = app.textFields["swim.distance"]
        distance.tap()
        distance.typeText(meters)
        if checkForm {
            XCTAssertTrue(app.navigationBars["Log a swim"].buttons["Cancel"].exists, "The form can't be closed")
            XCTAssertFalse(app.buttons["Finish workout"].exists, "A swim shouldn't start a timer")
            let lengths = app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "40 lengths")).firstMatch
            XCTAssertTrue(lengths.waitForExistence(timeout: 3), "No lengths for 1,000 m in a 25 m pool")
            saveScreenshot("swim-log")
        }
        if app.toolbars.buttons["Done"].exists { app.toolbars.buttons["Done"].tap() }
        let save = app.buttons["swim.save"]
        XCTAssertTrue(scrollTo(save))
        save.tap()
        XCTAssertTrue(app.navigationBars["Log a swim"].waitForNonExistence(timeout: 10), "The form didn't close after saving")
        return tabBar
    }

    /// History's duration opens where the time went: the total, a chart and
    /// the share per activity; a row narrows everything to that activity.
    @MainActor
    func testTrainingTimeBreakdown() throws {
        let tabBar = logSwim(meters: "800")
        tabBar.buttons["History"].tap()
        let duration = app.buttons["history.duration"]
        XCTAssertTrue(duration.waitForExistence(timeout: 10), "No duration card")
        duration.tap()

        XCTAssertTrue(app.navigationBars["Training time"].waitForExistence(timeout: 5), "The breakdown didn't open")
        XCTAssertTrue(app.descendants(matching: .any)["timeBreakdown.chart"].exists, "No chart")
        let swimming = app.buttons.matching(identifier: "timeBreakdown.share")
            .matching(NSPredicate(format: "label BEGINSWITH %@", "Swimming")).firstMatch
        XCTAssertTrue(scrollTo(swimming), "Swimming isn't in the activity list")
        saveScreenshot("time-breakdown")
        swimming.tap()
        let clear = app.buttons["timeBreakdown.clearFilter"]
        XCTAssertTrue(clear.waitForExistence(timeout: 3), "A row didn't filter")
        XCTAssertTrue(app.staticTexts["Swimming"].firstMatch.exists)
        saveScreenshot("time-breakdown-swimming")
        clear.tap()
        XCTAssertTrue(clear.waitForNonExistence(timeout: 3))
        app.segmentedControls.buttons["All time"].tap()

        app.navigationBars.buttons.element(boundBy: 0).tap()
        let entry = app.staticTexts["Swimming"].firstMatch
        XCTAssertTrue(scrollTo(entry))
        let swims = app.staticTexts.matching(identifier: "Swimming").count
        entry.press(forDuration: 1.2)
        let delete = app.buttons["Delete workout"]
        XCTAssertTrue(delete.waitForExistence(timeout: 5))
        delete.tap()
        let removed = NSPredicate { _, _ in self.app.staticTexts.matching(identifier: "Swimming").count < swims }
        XCTAssertEqual(XCTWaiter.wait(for: [expectation(for: removed, evaluatedWith: nil)], timeout: 5), .completed,
                       "The swim is still in the history")
    }

    /// Without a watch, "Start Swimming" logs a swim instead of timing a
    /// phone next to the pool. The entry shows its distance and pace on the
    /// summary (removed again here).
    @MainActor
    func testSwimIsLoggedWithoutAWatch() throws {
        let tabBar = logSwim(meters: "1000", checkForm: true)

        tabBar.buttons["History"].tap()
        let entry = app.staticTexts["Swimming"].firstMatch
        XCTAssertTrue(scrollTo(entry), "The swim isn't in the history")
        entry.tap()
        let card = app.descendants(matching: .any)["summary.swim"]
        XCTAssertTrue(card.waitForExistence(timeout: 10), "No swim card on the summary")
        XCTAssertTrue(card.label.contains("1,000"), "Unexpected swim card: \(card.label)")
        saveScreenshot("swim-summary")
        if app.buttons["Done"].exists {
            app.buttons["Done"].tap()
        } else {
            app.navigationBars.buttons.element(boundBy: 0).tap()
        }

        XCTAssertTrue(scrollTo(entry))
        let swims = app.staticTexts.matching(identifier: "Swimming").count
        entry.press(forDuration: 1.2)
        let delete = app.buttons["Delete workout"]
        XCTAssertTrue(delete.waitForExistence(timeout: 5))
        delete.tap()
        let removed = NSPredicate { _, _ in self.app.staticTexts.matching(identifier: "Swimming").count < swims }
        XCTAssertEqual(XCTWaiter.wait(for: [expectation(for: removed, evaluatedWith: nil)], timeout: 5), .completed,
                       "The swim is still in the history")
    }

    // MARK: - Gym session flow

    /// With "Use Apple Watch" on but no watch to wake — one not worn is
    /// locked, and the simulator has none — the workout stays open and says
    /// so in place. An alert from the workout's page used to dismiss the
    /// workout to show itself, leaving only the resume bar.
    @MainActor
    func testWatchThatCantBeReachedKeepsTheWorkout() throws {
        startCatalogWorkout("Push", level: "Advanced", watch: true)
        let notice = app.descendants(matching: .any)["activeWorkout.watchIssue"]
        XCTAssertTrue(notice.waitForExistence(timeout: 15), "No notice about the watch")
        XCTAssertTrue(app.buttons["activeWorkout.primary"].exists, "The workout closed when the watch couldn't be reached")
        saveScreenshot("watch-unreachable")
        notice.buttons["Dismiss"].tap()
        XCTAssertTrue(notice.waitForNonExistence(timeout: 3))
        endWithoutSaving()
        XCTAssertFalse(app.staticTexts["Tap to resume"].waitForExistence(timeout: 2), "A resume bar was left behind")
    }

    /// Starts a catalog workout found through Browse search. A built-in
    /// workout's name doesn't carry its level (`CatalogName`), so the result
    /// is picked by its level line too.
    @MainActor
    private func startCatalogWorkout(_ name: String, level: String, watch: Bool = false) {
        app.terminate()
        app.launchArguments = ["-SimulateNoAppleIntelligence", "YES", "-restTimerSeconds", "0", "-appleWatchUsage", watch ? "YES" : "NO",
                               "-AppleLanguages", "(en)", "-AppleLocale", "en_US", "-UITestSkipHealthKit", "-UITestSkipWhatsNew"]
        app.launch()
        let tabBar = app.tabBars.firstMatch
        XCTAssertTrue(tabBar.waitForExistence(timeout: 10))
        tabBar.buttons["Browse"].tap()
        let (field, button) = revealBrowseSearch()
        (field.exists ? field : button).tap()
        app.typeText(name)
        let result = app.buttons.matching(identifier: "browse.searchResult")
            .matching(NSPredicate(format: "label BEGINSWITH %@ AND label CONTAINS %@", name, level)).firstMatch
        XCTAssertTrue(result.waitForExistence(timeout: 5))
        result.tap()
        XCTAssertTrue(app.buttons["preview.start"].waitForExistence(timeout: 5))
        app.buttons["preview.start"].tap()
        XCTAssertTrue(app.buttons["activeWorkout.primary"].waitForExistence(timeout: 5))
    }

    /// Ends the session from the ✕ without saving, so no history is left behind.
    @MainActor
    private func endWithoutSaving() {
        app.buttons["End workout"].tap()
        let discard = app.buttons["End without saving"]
        XCTAssertTrue(discard.waitForExistence(timeout: 3))
        discard.tap()
    }

    /// A drop set can follow an exercise's last working set — the app has
    /// moved on by then, so it's offered on the next exercise — and the last
    /// set of the workout leads to "Finish workout" instead of ending it, so
    /// a final drop set still fits.
    @MainActor
    func testDropSetAfterLastSetAndFinishStep() throws {
        startCatalogWorkout("Push", level: "Advanced")
        let primary = app.buttons["activeWorkout.primary"]
        for _ in 0..<4 { primary.tap() }
        let offer = app.buttons["activeWorkout.dropSetOffer"]
        XCTAssertTrue(offer.waitForExistence(timeout: 3), "No drop-set offer after the last set")
        offer.tap()
        XCTAssertTrue(app.staticTexts["Bench Press"].waitForExistence(timeout: 3))
        XCTAssertTrue(primary.label.contains("Log drop set"), "Not in drop-set mode: \(primary.label)")
        primary.tap()
        XCTAssertTrue(app.staticTexts["Overhead Press"].waitForExistence(timeout: 3),
                      "Not back on the next exercise after the drop set")

        // On to the last exercise, with one set left.
        for _ in 0..<4 { app.buttons["Skip exercise"].tap() }
        for _ in 0..<5 { app.buttons["Fewer sets"].tap() }
        primary.tap()
        XCTAssertTrue(app.staticTexts["All sets done"].waitForExistence(timeout: 3), "No all-done state")
        XCTAssertTrue(primary.label.contains("Finish workout"), "Primary isn't Finish: \(primary.label)")
        app.buttons["activeWorkout.setKind"].tap()
        XCTAssertTrue(primary.label.contains("Log drop set"))
        primary.tap()
        XCTAssertTrue(primary.label.contains("Finish workout"), "A final drop set ended the all-done state")
        endWithoutSaving()
    }

    /// With Apple Intelligence (the iOS 27 Simulator has it), what the request
    /// states is kept as stated, and there's no "basic parsing" note.
    @MainActor
    func testDescribeWorkoutWithAppleIntelligenceKeepsStatedValues() async throws {
        // A new simulator can take a moment until its model is ready.
        for _ in 0..<60 where !SystemLanguageModel.default.isAvailable { try await Task.sleep(for: .seconds(1)) }
        try XCTSkipUnless(SystemLanguageModel.default.isAvailable, "Apple Intelligence isn't available here")
        app.terminate()
        app.launchArguments = ["-SimulateNoAppleIntelligence", "NO",
                               "-AppleLanguages", "(en)", "-AppleLocale", "en_US", "-UITestSkipHealthKit", "-UITestSkipWhatsNew"]
        app.launch()
        let tabBar = app.tabBars.firstMatch
        XCTAssertTrue(tabBar.waitForExistence(timeout: 10))
        tabBar.buttons["Browse"].tap()
        let plus = app.buttons["browse.add"]
        XCTAssertTrue(plus.waitForExistence(timeout: 5))
        plus.tap()
        let describe = app.buttons["Describe a workout (Beta)"]
        XCTAssertTrue(describe.waitForExistence(timeout: 5))
        describe.tap()
        let field = app.textFields.firstMatch.exists ? app.textFields.firstMatch : app.textViews.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("45 min upper body, dumbbells only")
        app.buttons["Generate"].tap()
        XCTAssertTrue(app.staticTexts["Upper Body · 45 min"].waitForExistence(timeout: 30))
        app.swipeUp()
        let fallbackNote = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS %@", "basic parsing")).firstMatch
        XCTAssertFalse(fallbackNote.exists, "Shows the no-Apple-Intelligence note although it's available")
        app.buttons["Cancel"].tap()
    }

    /// "Start <workout>" from Siri or Shortcuts (stood in for by a launch
    /// argument) opens that workout and starts it, as its Start button does.
    @MainActor
    func testStartWorkoutIntentStartsTheWorkout() throws {
        app.terminate()
        app.launchArguments = ["-SimulateNoAppleIntelligence", "YES", "-appleWatchUsage", "NO",
                               "-AppleLanguages", "(en)", "-AppleLocale", "en_US", "-UITestSkipHealthKit", "-UITestSkipWhatsNew",
                               "-UITestStartWorkout", "seed-workout-push-beginner"]
        app.launch()
        XCTAssertTrue(app.buttons["activeWorkout.primary"].waitForExistence(timeout: 15),
                      "The workout didn't start")
        saveScreenshot("intent-started-workout")
        endWithoutSaving()
    }

    /// A timed set of a strength workout (a plank) waits for "Start set"
    /// instead of counting down the moment it appears.
    @MainActor
    func testTimedSetStartsOnTap() throws {
        startCatalogWorkout("Core", level: "Intermediate")
        app.buttons["activeWorkout.overview"].tap()
        let plankRow = app.buttons["sessionOverview.row.seed-exercise-plank"]
        if !plankRow.waitForExistence(timeout: 3) {
            app.buttons["Add exercise"].tap()
            let search = app.searchFields.firstMatch
            XCTAssertTrue(search.waitForExistence(timeout: 3))
            search.tap()
            search.typeText("Plank")
            let row = app.buttons["exercisePicker.row.seed-exercise-plank"]
            XCTAssertTrue(row.waitForExistence(timeout: 3))
            row.tap()
            XCTAssertTrue(plankRow.waitForExistence(timeout: 3))
        }
        plankRow.tap()
        let primary = app.buttons["activeWorkout.primary"]
        XCTAssertTrue(primary.waitForExistence(timeout: 3))
        XCTAssertTrue(primary.label.contains("Start set"), "No Start set: \(primary.label)")
        // The hold is adjustable before the set starts: 45 s for a plank
        // without a length of its own; tapping the time lets you type one.
        let hold = app.descendants(matching: .any)["activeWorkout.hold"]
        XCTAssertTrue(hold.waitForExistence(timeout: 3), "No hold stepper")
        XCTAssertTrue(hold.label.contains("45"), "Unexpected hold: \(hold.label)")
        hold.tap()
        let entry = app.alerts.textFields.firstMatch
        XCTAssertTrue(entry.waitForExistence(timeout: 3), "No seconds entry")
        // Empty, with "45" as its placeholder: typing replaces it.
        XCTAssertEqual(entry.placeholderValue, "45")
        entry.typeText("50")
        app.alerts.buttons["Set"].tap()
        XCTAssertTrue(hold.label.contains("50"), "The hold didn't change: \(hold.label)")
        sleep(2)
        XCTAssertTrue(primary.label.contains("Start set"), "The timed set started by itself")
        primary.tap()
        XCTAssertFalse(primary.label.contains("Start set"), "Start set didn't start it")
        let remaining = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Remaining'")).firstMatch
        XCTAssertTrue(remaining.waitForExistence(timeout: 3), "No countdown")
        let before = remaining.label
        // Held a moment: a 0-second hold isn't a set.
        sleep(2)
        XCTAssertNotEqual(remaining.label, before, "The countdown doesn't tick")
        primary.tap()
        XCTAssertTrue(app.buttons["Edit last set"].waitForExistence(timeout: 3), "The timed set wasn't logged")
        endWithoutSaving()
    }

    /// The Browse search field and the button it can show as instead. The
    /// field may render as a button until expanded, depending on the iOS
    /// version, and iOS 26+ keeps it hidden until the list is pulled down —
    /// the gesture a user makes to reveal it.
    @MainActor
    private func revealBrowseSearch() -> (field: XCUIElement, button: XCUIElement) {
        let field = app.searchFields["Search for Workouts"]
        let button = app.buttons["Search for Workouts"]
        if !field.waitForExistence(timeout: 2) && !button.exists {
            app.swipeDown()
        }
        return (field, button)
    }

    /// Form rows below the fold aren't built until scrolled into view, so
    /// swipe up until the element is on screen. Ten swipes: Settings grew,
    /// and under load a swipe scrolls less.
    @MainActor @discardableResult
    private func scrollTo(_ element: XCUIElement, maxSwipes: Int = 10) -> Bool {
        if element.waitForExistence(timeout: 2), element.isHittable { return true }
        for _ in 0..<maxSwipes {
            app.swipeUp()
            if element.exists, element.isHittable { return true }
        }
        return false
    }

    /// Taps "Don't Allow" on the HealthKit sheet if one still appears. The
    /// launch request is skipped via -UITestSkipHealthKit, so this is only a
    /// fallback. The sheet is system-rendered in the device language, so match
    /// its stable identifier rather than the label.
    @MainActor
    private func declineHealthAccessIfAsked() {
        let button = app.buttons["UIA.Health.DoNotAllow.Button"]
        if button.waitForExistence(timeout: 2), button.isHittable {
            button.tap()
        }
    }

    /// Attaches a screenshot to the result, and also writes it to
    /// `$SCREENSHOT_DIR` when set (pass `TEST_RUNNER_SCREENSHOT_DIR` to xcodebuild).
    @MainActor
    private func saveScreenshot(_ name: String) {
        let shot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: shot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        if let dir = ProcessInfo.processInfo.environment["SCREENSHOT_DIR"] {
            try? shot.pngRepresentation.write(to: URL(fileURLWithPath: dir).appendingPathComponent("\(name).png"))
        }
    }
}

/// The check-in, warm-up weights and long-term charts on the demo history.
/// `TEST_RUNNER_FEATURE_LANG` runs them in another language, and
/// `TEST_RUNNER_FEATURE_DIR` writes a picture of each screen there.
final class TrainingFeatureTests: XCTestCase {

    private var app: XCUIApplication!

    @MainActor
    private func launch(_ extra: [String] = []) {
        continueAfterFailure = false
        let language = ProcessInfo.processInfo.environment["FEATURE_LANG"] ?? "en"
        app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(\(language))", "-AppleLocale", language == "en" ? "en_US" : "\(language)_\(language.uppercased())",
                               "-UITestSkipHealthKit", "-UITestSkipWhatsNew", "-UITestSeedDemoData",
                               "-SimulateNoAppleIntelligence", "YES"] + extra
        app.launch()
    }

    @MainActor
    private func save(_ name: String) {
        guard let dir = ProcessInfo.processInfo.environment["FEATURE_DIR"] else { return }
        Thread.sleep(forTimeInterval: 1.5)
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: dir).appendingPathComponent("\(name).png"))
    }

    /// Scrolls until `element` can be tapped.
    @MainActor
    private func reveal(_ element: XCUIElement) {
        for _ in 0..<8 where !(element.exists && element.isHittable) { app.swipeUp(velocity: .slow) }
        XCTAssertTrue(element.exists, "Not found: \(element)")
    }

    /// The demo history has a push day today, so its muscles still need rest.
    @MainActor
    func testMuscleRecoveryListsTiredMuscles() throws {
        launch()
        XCTAssertTrue(app.buttons["forYou.startWorkout"].waitForExistence(timeout: 20))
        save("muscles-1-plan")
        let showAll = app.buttons["muscleRecovery.showAll"]
        reveal(showAll)
        save("muscles-2-card")
        showAll.tap()
        save("muscles-3-all")
        // "Push" again on the same day: the workout says what it changed.
        let push = app.buttons["forYou.split.push"]
        for _ in 0..<8 where !(push.exists && push.isHittable) { app.swipeDown() }
        XCTAssertTrue(push.waitForExistence(timeout: 3), "No Push in the type picker")
        push.tap()
        XCTAssertTrue(app.descendants(matching: .any)["forYou.muscleNote"].firstMatch.waitForExistence(timeout: 5))
        save("muscles-4-adapted")
    }

    /// Accepting the lighter week changes today's workout and keeps the
    /// weights; ending it early asks first.
    @MainActor
    func testEasierWeekStartsAndEnds() throws {
        var arguments = ["-UITestSuggestEasierWeek"]
        if let size = ProcessInfo.processInfo.environment["FEATURE_TEXT_SIZE"] {
            arguments += ["-UIPreferredContentSizeCategoryName", size]
        }
        launch(arguments)
        let start = app.buttons["easierWeek.start"]
        XCTAssertTrue(start.waitForExistence(timeout: 20))
        save("easier-1-suggested")
        reveal(start)
        start.tap()
        let end = app.buttons["easierWeek.end"]
        XCTAssertTrue(end.waitForExistence(timeout: 5))
        XCTAssertFalse(start.exists)
        save("easier-2-active")

        let workout = app.buttons["forYou.startWorkout"]
        let saveButton = app.buttons["forYou.save"]
        reveal(saveButton)
        // Clear of the tab bar, which covers it when it's only just visible.
        app.swipeUp(velocity: .slow)
        saveButton.tap()
        XCTAssertTrue(["Saved with your usual sets", "Mit deinen üblichen Sätzen gespeichert"].contains(saveButton.label), saveButton.label)
        save("easier-2b-saved")
        for _ in 0..<8 where !(workout.exists && workout.isHittable) { app.swipeDown(velocity: .slow) }
        workout.tap()
        XCTAssertTrue(app.buttons["activeWorkout.primary"].waitForExistence(timeout: 10))
        let hint = app.descendants(matching: .any)["activeWorkout.progression"].firstMatch
        XCTAssertTrue(hint.waitForExistence(timeout: 5))
        XCTAssertTrue(["Easier week: same as last time", "Leichtere Woche: wie beim letzten Mal"].contains(hint.label), hint.label)
        save("easier-3-workout")
        app.buttons.matching(NSPredicate(format: "label IN %@", ["End workout", "Workout beenden"])).firstMatch.tap()
        let discard = app.buttons.matching(NSPredicate(format: "label IN %@", ["End without saving", "Beenden ohne Speichern"])).firstMatch
        XCTAssertTrue(discard.waitForExistence(timeout: 3))
        discard.tap()

        XCTAssertTrue(workout.waitForExistence(timeout: 10))
        for _ in 0..<8 where !(end.exists && end.isHittable) { app.swipeDown() }
        end.tap()
        let confirm = app.buttons.matching(NSPredicate(format: "label IN %@", ["End easier week", "Leichtere Woche beenden"])).firstMatch
        XCTAssertTrue(confirm.waitForExistence(timeout: 3))
        save("easier-4-confirm")
        confirm.tap()
        XCTAssertTrue(end.waitForNonExistence(timeout: 5))
    }

    /// The sheet says what the score rests on: every source is listed with
    /// and without Health data, and what Health provides reads differently.
    @MainActor
    func testDataQualityShowsEverySource() throws {
        var labels: [String: [String]] = [:]
        for (mock, name) in [("YES", "full"), ("NO", "empty")] {
            launch(["-debug.useMockHealthData", mock])
            XCTAssertTrue(app.buttons["forYou.startWorkout"].waitForExistence(timeout: 20))
            let open = app.buttons["forYou.data"]
            reveal(open)
            app.swipeUp(velocity: .slow)
            save("data-\(name)-1-card")
            open.tap()
            for source in ["hrv", "restingHeartRate", "sleep", "trainingLoad", "checkIn"] {
                let row = app.descendants(matching: .any)["dataQuality.\(source)"].firstMatch
                XCTAssertTrue(row.waitForExistence(timeout: 5), source)
                labels[source, default: []].append(row.label)
            }
            labels["confidence", default: []].append(app.descendants(matching: .any)["dataQuality.confidence"].firstMatch.label)
            save("data-\(name)-2-sheet")
            app.buttons["dataQuality.done"].tap()
            XCTAssertTrue(open.waitForExistence(timeout: 5))
            app.terminate()
        }
        for source in ["hrv", "restingHeartRate", "sleep", "confidence"] {
            let shown = labels[source] ?? []
            XCTAssertEqual(Set(shown).count, 2, "\(source) reads the same without Health data: \(shown)")
        }
    }

    /// Without Health data the check-in alone gives a score.
    @MainActor
    func testCheckInGivesAScore() throws {
        launch(["-debug.useMockHealthData", "NO"])
        XCTAssertTrue(app.buttons["forYou.startWorkout"].waitForExistence(timeout: 20))
        let open = app.buttons["forYou.checkIn"]
        reveal(open)
        let score = app.descendants(matching: .any)["forYou.score"].firstMatch
        XCTAssertFalse(score.exists, "There's a score before any data")
        save("checkin-1-card")
        open.tap()
        let saveButton = app.buttons["checkIn.save"]
        XCTAssertTrue(saveButton.waitForExistence(timeout: 5))
        for question in ["sleep", "freshness", "energy"] {
            let answer = app.buttons["checkIn.\(question).3"]
            reveal(answer)
            answer.tap()
        }
        save("checkin-2-sheet")
        XCTAssertTrue(saveButton.isEnabled)
        saveButton.tap()
        XCTAssertTrue(app.buttons["forYou.startWorkout"].waitForExistence(timeout: 20))
        reveal(open)
        XCTAssertTrue(score.waitForExistence(timeout: 5), "No score after the check-in")
        save("checkin-3-scored")
    }

    /// The warm-up's weight goes in and out; the working weight stays.
    @MainActor
    func testWarmupKeepsTheWorkingWeight() throws {
        launch(["-debug.useMockHealthData", "YES"])
        let start = app.buttons["forYou.startWorkout"]
        XCTAssertTrue(start.waitForExistence(timeout: 20))
        start.tap()
        let primary = app.buttons["activeWorkout.primary"]
        XCTAssertTrue(primary.waitForExistence(timeout: 10))
        let weight = app.descendants(matching: .any)["activeWorkout.weight"].firstMatch
        let ramp = app.staticTexts["activeWorkout.warmupRamp"]
        let kind = app.buttons["activeWorkout.setKind"]
        XCTAssertTrue(kind.waitForExistence(timeout: 5))
        let working = weight.label
        kind.tap()
        XCTAssertTrue(ramp.waitForExistence(timeout: 3), "No warm-up ramp for \(working)")
        let first = weight.label
        XCTAssertNotEqual(first, working)
        save("warmup")
        kind.tap()
        XCTAssertEqual(weight.label, working, "Switching the warm-up off lost the working weight")
        kind.tap()
        primary.tap()
        XCTAssertEqual(weight.label, working, "Logging the warm-up lost the working weight")
        kind.tap()
        XCTAssertNotEqual(weight.label, first, "The second warm-up isn't heavier")
        // The session would come back as a resume banner in later tests.
        app.buttons.matching(NSPredicate(format: "label IN %@", ["End workout", "Workout beenden"])).firstMatch.tap()
        let discard = app.buttons.matching(NSPredicate(format: "label IN %@", ["End without saving", "Beenden ohne Speichern"])).firstMatch
        XCTAssertTrue(discard.waitForExistence(timeout: 3))
        discard.tap()
    }

    /// A tapped muscle is the one charted, and the training load follows
    /// further down.
    @MainActor
    func testProgressShowsMusclesAndLoad() throws {
        launch(["-debug.useMockHealthData", "YES"])
        XCTAssertTrue(app.buttons["forYou.startWorkout"].waitForExistence(timeout: 20))
        let history = app.tabBars.buttons.element(boundBy: 3)
        history.tap()
        let progress = app.buttons["history.progress"]
        // A tap while For You is still animating in can get lost.
        if !progress.waitForExistence(timeout: 4) { history.tap() }
        XCTAssertTrue(progress.waitForExistence(timeout: 10))
        progress.tap()
        // Which muscles are listed first depends on the weekday.
        let muscle = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "progress.muscle.")).firstMatch
        reveal(muscle)
        muscle.tap()
        XCTAssertTrue(muscle.isSelected, "Tapping a muscle didn't choose it")
        // The list only keeps the rows on screen.
        var showsLoad = false
        for page in 1...6 {
            save("progress-\(page)")
            showsLoad = showsLoad || app.descendants(matching: .any)["progress.load"].firstMatch.exists
            app.swipeUp(velocity: .slow)
        }
        XCTAssertTrue(showsLoad, "No weekly training load")
    }

    /// The sample Strong export, as if shared to the app: one name to check,
    /// the rest matched, and a second import that finds nothing new.
    @MainActor
    func testImportsAStrongExport() throws {
        let sample = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("WorkoutAppTests/Fixtures/strong-sample.csv").path
        let arguments = ["-debug.useMockHealthData", "YES", "-UITestImportFile", sample]
        launch(arguments)

        let confirm = app.buttons["import.save"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 20))
        save("import-1-sheet")
        guard confirm.isEnabled else {
            throw XCTSkip("The sample is already in this simulator's history; erase it to test the import")
        }
        app.buttons.matching(identifier: "import.exercise").firstMatch.tap()
        save("import-2-menu")
        app.buttons.matching(NSPredicate(format: "label IN %@", ["Machine Chest Press", "Brustpresse Maschine", "Brustpresse"])).firstMatch.tap()
        save("import-3-chosen")
        confirm.tap()
        let done = app.alerts.buttons.firstMatch
        XCTAssertTrue(done.waitForExistence(timeout: 10), "No result after the import")
        save("import-4-done")
        done.tap()
        XCTAssertTrue(confirm.waitForNonExistence(timeout: 5))
        app.terminate()
        launch(arguments)
        XCTAssertTrue(confirm.waitForExistence(timeout: 20))
        XCTAssertFalse(confirm.isEnabled, "A second import would add the workouts again")
        save("import-5-again")
    }

    /// A file that isn't an export says so instead of opening the import.
    @MainActor
    func testSharedFileThatIsNoExportIsRefused() throws {
        launch(["-debug.useMockHealthData", "YES", "-UITestImportFile", #filePath])
        XCTAssertTrue(app.alerts.firstMatch.waitForExistence(timeout: 20))
        save("import-6-refused")
        app.alerts.buttons.firstMatch.tap()
        XCTAssertFalse(app.buttons["import.save"].exists)
    }
}
