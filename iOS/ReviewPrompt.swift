//
//  ReviewPrompt.swift
//  TrainingLab
//
//  Copyright © 2026 Justus Besser. All rights reserved.
//
//  When the summary after a workout asks iOS for the App Store rating
//  prompt. iOS decides whether it really appears (at most three times a
//  year, never when turned off in Settings) and doesn't tell the app, so
//  these rules only keep the app from asking at bad moments.
//

import Foundation
import SwiftData

@MainActor
enum ReviewPrompt {
    /// Saved workouts after which to ask, in order.
    nonisolated static let milestones = [3, 10]
    /// Seconds the summary is shown before asking, so the prompt doesn't
    /// cover the workout's result straight away.
    static let delay: Duration = .seconds(2)

    static let askedVersionKey = "reviewPromptAskedVersion"
    static let askedMilestoneKey = "reviewPromptAskedMilestone"

    /// The milestone to ask for, or nil. Someone past several milestones
    /// gets the first one not asked yet: one ask per version, never two.
    nonisolated static func milestone(savedWorkouts: Int, askedMilestone: Int,
                                      askedVersion: String?, version: String) -> Int? {
        guard askedVersion != version else { return nil }
        return milestones.first { $0 > askedMilestone && $0 <= savedWorkouts }
    }

    /// True when the summary should ask now, and records the ask. Called
    /// once per summary, after `delay`.
    static func take(context: ModelContext,
                     defaults: UserDefaults = .standard,
                     version: String = appVersion,
                     arguments: [String] = ProcessInfo.processInfo.arguments) -> Bool {
        // UI tests and screenshot runs: the prompt would cover what they check.
        guard !arguments.contains("-UITestSkipHealthKit") else { return false }
        // A workout is running (a watch session the summary sits above), or
        // a "Couldn't save" alert is up or on its way.
        guard WorkoutControlState.current == .none, !SaveFailureAlert.isPending else { return false }
        // Workouts done here: an import of years from another app says
        // nothing about this one.
        let prefix = HistoryImport.idPrefix
        let doneHere = FetchDescriptor<FinishedWorkout>(predicate: #Predicate { !$0.id.starts(with: prefix) })
        guard let count = try? context.fetchCount(doneHere),
              let milestone = milestone(savedWorkouts: count,
                                        askedMilestone: defaults.integer(forKey: askedMilestoneKey),
                                        askedVersion: defaults.string(forKey: askedVersionKey),
                                        version: version)
        else { return false }
        defaults.set(milestone, forKey: askedMilestoneKey)
        defaults.set(version, forKey: askedVersionKey)
        return true
    }

    nonisolated static var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
    }
}
