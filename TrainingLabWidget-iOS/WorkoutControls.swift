//
//  WorkoutControls.swift
//  TrainingLab
//
//  Copyright © 2026 Justus Besser. All rights reserved.
//
//  Control Center, Lock Screen and Action button controls: open today's
//  workouts, and pause or resume the running one. The intents and the
//  switch's state live in WorkoutLiveActivity.swift, which the app compiles
//  too: the app runs the intents.
//

import AppIntents
import SwiftUI
import WidgetKit

/// Opens TrainingLab on For You's workouts for today.
struct TodaysWorkoutControl: ControlWidget {
    static let kind = "TodaysWorkoutControl"

    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: Self.kind) {
            ControlWidgetButton(action: OpenTodaysWorkoutIntent()) {
                Label(NSLocalizedString("Today's Workout", comment: "Control Center: open today's workouts"),
                      systemImage: "figure.strengthtraining.traditional")
            }
        }
        .displayName(LocalizedStringResource("Today's Workout", comment: "Control Center: open today's workouts"))
        .description(LocalizedStringResource("Opens today's workouts in TrainingLab.",
                                             comment: "Control Center: description of the Today's Workout control"))
    }
}

/// On while the workout runs; tapping pauses or resumes it.
struct WorkoutPauseControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: WorkoutControlState.kind, provider: Provider()) { state in
            ControlWidgetToggle(isOn: state == .running, action: ToggleWorkoutPauseIntent()) {
                Label(NSLocalizedString("Workout", comment: "Control Center: title of the pause/resume control"),
                      systemImage: "figure.run")
            } valueLabel: { isOn in
                Label(Self.status(of: state, isOn: isOn), systemImage: isOn ? "pause.fill" : "play.fill")
            }
        }
        .displayName(LocalizedStringResource("Pause Workout", comment: "Control Center: name of the pause/resume control"))
        .description(LocalizedStringResource("Pauses or resumes the workout running in TrainingLab.",
                                             comment: "Control Center: description of the pause/resume control"))
    }

    /// `isOn` rather than `state` for running and paused: the switch flips
    /// at the tap, before the app has written the new state.
    static func status(of state: WorkoutControlState, isOn: Bool) -> String {
        if state == .none, !isOn {
            return NSLocalizedString("No workout", comment: "Control Center: no workout is running")
        }
        return isOn ? NSLocalizedString("Active", comment: "Control Center: the workout is running")
                    : NSLocalizedString("Paused", comment: "Control Center: the workout is paused")
    }

    struct Provider: ControlValueProvider {
        var previewValue: WorkoutControlState { .running }

        func currentValue() async throws -> WorkoutControlState { .current }
    }
}
