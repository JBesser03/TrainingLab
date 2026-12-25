//
//  WorkoutLiveActivity.swift
//  TrainingLab
//
//  Copyright © 2026 Justus Besser. All rights reserved.
//
//  Shared between the iOS app and the widget extension — the app builds and
//  publishes the state, the widget renders it, and both need the same type
//  definitions. Keep the imports minimal (no SwiftData, no HealthKit, no
//  UIKit): everything here is compiled into the extension too, and the widget
//  has no business carrying the model layer.
//
//  Membership: "WorkoutApp (iOS)" AND "TrainingLabWidget-iOSExtension".
//  Also home to the Control Center controls' intents and state, for the same
//  reason: the widget shows them, the app runs them.
//

import Foundation
import ActivityKit
import AppIntents
import Combine
import WidgetKit

// MARK: - Activity attributes

struct WorkoutActivityAttributes: ActivityAttributes {

    /// The parts of the session that change while it runs.
    struct ContentState: Codable, Hashable {
        var currentExerciseName: String
        /// `nil` on the last exercise — the Lock Screen then hides the NEXT row.
        var nextExerciseName: String?
        var exerciseIndex: Int
        var totalExercises: Int
        var setIndex: Int
        var totalSets: Int

        var isResting: Bool
        var isPaused: Bool
        /// Instant the session was paused, or `nil` while running. Feeds
        /// `Text(timerInterval:pauseTime:)` so the elapsed clock freezes
        /// instead of ticking on underneath a "Paused" label.
        var pausedAt: Date?

        /// Anchored *end instant* of the current phase rather than a remaining
        /// duration, because `Text(timerInterval:)` then counts down on its own
        /// without any further ActivityKit updates. This matters more than it
        /// looks: the app's `Timer.publish` stops while backgrounded — which is
        /// exactly when the Live Activity is on screen — so a pushed
        /// "secondsRemaining" would visibly freeze.
        ///
        /// `nil` for a rep-based exercise, which has no countdown at all.
        var phaseEndDate: Date?

        /// True only when tapping "Set done" would actually do something:
        /// `completeRepSet` is a no-op for time-based exercises (they advance
        /// on the timer) and while resting.
        var canCompleteSet: Bool

        /// Sets logged so far in this session, across all exercises.
        var loggedSetCount: Int

        /// SF Symbol for the workout's activity type. Must stay an SF Symbol:
        /// the widget has its own asset catalog and cannot see the app's.
        var symbolName: String

        /// The heart-rate zone the watch reports (1 = easiest), nil without
        /// a watch or before watchOS 27. Updated when the zone changes, not
        /// with every heart rate, so the Live Activity isn't redrawn every
        /// few seconds.
        var heartRateZone: Int? = nil
    }

    var workoutName: String
    var startDate: Date
}

// MARK: - Session bridge

/// Lets a Lock Screen button drive `ActiveWorkoutView` without extracting a
/// view model out of that ~1500-line file.
///
/// `ActiveWorkoutView` keeps the entire session in local `@State`, which an
/// intent cannot reach. Instead the view installs its own actions here on
/// appear and clears them when the workout ends, and the intents below call
/// through. Because `LiveActivityIntent.perform()` runs in the *app's*
/// process, the closures it finds are the live ones.
///
/// This type is compiled into the widget too, where nothing ever installs a
/// closure — harmless, and it keeps the intents free of app-only dependencies
/// so they need no compilation-condition tricks.
@MainActor
final class WorkoutLiveSession {

    static let shared = WorkoutLiveSession()

    var onCompleteSet: (() -> Void)?
    var onSkipExercise: (() -> Void)?
    /// Pause / resume for Siri and Shortcuts (`PauseTrainingWorkoutIntent`).
    var onPause: (() -> Void)?
    var onResume: (() -> Void)?

    private init() {}

    /// Both are deliberately silent when nothing is installed — that means the
    /// app was terminated while the Live Activity lingered, and resurrecting a
    /// half-restored session would be worse than doing nothing.
    func completeSet() { onCompleteSet?() }
    func skipExercise() { onSkipExercise?() }
    /// False when no workout is running here.
    func pause() -> Bool { onPause.map { $0(); return true } ?? false }
    func resume() -> Bool { onResume.map { $0(); return true } ?? false }

    func clear() {
        onCompleteSet = nil
        onSkipExercise = nil
        onPause = nil
        onResume = nil
        WorkoutControlState.publish(.none)
    }
}

// MARK: - Control Center

/// What the Control Center's pause/resume switch shows. The app writes it
/// to the App Group whenever its workout starts, pauses, resumes or ends;
/// the widget extension reads it for the switch.
enum WorkoutControlState: String, Sendable {
    /// No workout running in the app.
    case none
    case running
    case paused

    static let kind = "WorkoutPauseControl"
    private static let defaultsKey = "workoutControlState"

    private static var defaults: UserDefaults? { UserDefaults(suiteName: WeeklyGoalsSnapshot.appGroup) }

    static var current: WorkoutControlState {
        defaults?.string(forKey: defaultsKey).flatMap(WorkoutControlState.init(rawValue:)) ?? .none
    }

    /// Saves `state` and refreshes the switch; nothing when it's unchanged,
    /// since the view calls this on every Lock Screen update.
    static func publish(_ state: WorkoutControlState) {
        guard state != current else { return }
        defaults?.set(state.rawValue, forKey: defaultsKey)
        ControlCenter.shared.reloadControls(ofKind: kind)
    }
}

/// Pauses or resumes the running workout from Control Center: the switch is
/// on while it runs. A `LiveActivityIntent` like the Lock Screen buttons, so
/// it runs in the app's process, where `WorkoutLiveSession` has the view's
/// actions.
struct ToggleWorkoutPauseIntent: SetValueIntent, LiveActivityIntent {
    static var title: LocalizedStringResource { "Pause or Resume Workout" }
    static var description: IntentDescription {
        IntentDescription("Pauses the running workout, or resumes the paused one.")
    }
    /// Control Center only: Shortcuts already has Pause and Resume.
    static let isDiscoverable = false

    /// On: the workout runs.
    @Parameter(title: "Running")
    var value: Bool

    init() {}

    @MainActor
    func perform() async throws -> some IntentResult {
        let session = WorkoutLiveSession.shared
        if !(value ? session.resume() : session.pause()) {
            // Nothing installed the actions, so nothing runs here (the app was
            // closed mid-workout): the switch shouldn't claim otherwise.
            WorkoutControlState.publish(.none)
            ControlCenter.shared.reloadControls(ofKind: WorkoutControlState.kind)
        }
        return .result()
    }
}

/// Opens the app on For You, where today's workouts wait with their Start
/// buttons — the Control Center button's action.
struct OpenTodaysWorkoutIntent: AppIntent {
    static var title: LocalizedStringResource { "Open Today's Workout" }
    static var description: IntentDescription {
        IntentDescription("Opens TrainingLab on today's suggested workouts.")
    }
    static let supportedModes: IntentModes = .foreground
    static let isDiscoverable = false

    init() {}

    @MainActor
    func perform() async throws -> some IntentResult {
        AppOpenRequest.shared.showsToday = true
        return .result()
    }
}

/// Hands "show For You" from an intent to `TabBarView`. Compiled into the
/// widget too, where nothing observes it.
@MainActor
final class AppOpenRequest: ObservableObject {
    static let shared = AppOpenRequest()
    @Published var showsToday = false
    private init() {}
}

// MARK: - Intents

/// `LiveActivityIntent`, not a plain `AppIntent`: that is what makes `perform()`
/// run in the app's process instead of the widget extension's, so it can reach
/// `WorkoutLiveSession`'s installed closures.
struct CompleteSetIntent: LiveActivityIntent {

    static var title: LocalizedStringResource { "Complete set" }
    static var description: IntentDescription {
        IntentDescription("Logs the current set and moves on to the next one.")
    }

    init() {}

    func perform() async throws -> some IntentResult {
        await WorkoutLiveSession.shared.completeSet()
        return .result()
    }
}

struct SkipExerciseIntent: LiveActivityIntent {

    static var title: LocalizedStringResource { "Skip exercise" }
    static var description: IntentDescription {
        IntentDescription("Jumps to the next exercise in the workout.")
    }

    init() {}

    func perform() async throws -> some IntentResult {
        await WorkoutLiveSession.shared.skipExercise()
        return .result()
    }
}
