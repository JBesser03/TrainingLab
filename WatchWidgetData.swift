//
//  WatchWidgetData.swift
//  TrainingLab
//
//  Copyright © 2026 Justus Besser. All rights reserved.
//
//  What the watch widgets show besides the weekly goals: the next workout of
//  each plan in progress. The watch app writes it into the watch's App Group
//  container whenever the iPhone sends its workout list (`WatchLibrary`); the
//  widget extension only reads it. Compiled into the watch app and the watch
//  widget extension.
//
//  The goals come the same way, in `WeeklyGoalsSnapshot`'s file: the iPhone
//  sends its snapshot and the watch app saves it in the watch's container.
//

import Foundation
import HealthKit

/// One plan in progress, with the workout to do next.
struct WatchPlanProgress: Codable, Equatable, Identifiable {
    var id: String
    var planName: String
    var workoutName: String
    /// Workouts of the plan done, and in all.
    var done: Int
    var total: Int
    var symbolName: String

    var fraction: Double { total > 0 ? min(Double(done) / Double(total), 1) : 0 }

    static let widgetKind = "WatchNextWorkout"
    static let goalsWidgetKind = "WatchWeeklyGoals"

    /// The plans as the widget reads them: an empty list when there's no plan
    /// in progress, nil before the iPhone has sent anything.
    static var fileURL: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: WeeklyGoalsSnapshot.appGroup)?
            .appendingPathComponent("WatchPlanProgress.json")
    }

    static func load(from url: URL? = fileURL) -> [WatchPlanProgress]? {
        guard let url, let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode([WatchPlanProgress].self, from: data)
    }

    /// Saves `plans`; false when nothing changed, so the caller doesn't
    /// spend a widget reload on it.
    @discardableResult
    static func save(_ plans: [WatchPlanProgress], to url: URL? = fileURL) -> Bool {
        guard let url, load(from: url) != plans, let data = try? JSONEncoder().encode(plans) else { return false }
        return (try? data.write(to: url, options: .atomic)) != nil
    }

    /// The symbol of a sport, as the watch's workout list shows it.
    static func symbolName(activityType: UInt) -> String {
        switch HKWorkoutActivityType(rawValue: activityType) {
        case .traditionalStrengthTraining, .functionalStrengthTraining: return "dumbbell.fill"
        case .highIntensityIntervalTraining: return "flame.fill"
        case .running: return "figure.run"
        case .cycling: return "figure.outdoor.cycle"
        case .swimming: return "figure.pool.swim"
        case .yoga: return "figure.yoga"
        case .coreTraining: return "figure.core.training"
        default: return "figure.mixed.cardio"
        }
    }
}
