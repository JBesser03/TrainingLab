//
//  ActivityManager.swift
//  TrainingLab
//
//  Created by Justus Besser on 22.08.25.
//  Copyright © 2025 Justus Besser. All rights reserved.
//

import Foundation
import HealthKit
import Combine

// MARK: - Activity Manager

/// Fetches HealthKit activity summary data for displaying activity rings.
@MainActor
class ActivityManager: ObservableObject {

    // MARK: - Published Properties

    /// Today's rings; nil when Health has none for today.
    @Published private(set) var activitySummary: HKActivitySummary?

    // MARK: - Private Properties

    private let healthStore: HKHealthStore
    /// The day `activitySummary` was loaded for.
    private var loadedDay: Date?

    // MARK: - Initialization

    init(healthStore: HKHealthStore = .shared) {
        self.healthStore = healthStore
    }

    // MARK: - Fetching

    func fetchActivityRings(now: Date = .now) {
        dropEarlierDay(now: now)

        let calendar = Calendar.current
        var startComponents = calendar.dateComponents([.year, .month, .day], from: now)
        startComponents.calendar = calendar

        let predicate = HKQuery.predicateForActivitySummary(with: startComponents)

        let query = HKActivitySummaryQuery(predicate: predicate) { [weak self] _, summaries, error in
            Task { @MainActor in
                self?.finish(summaries: summaries, error: error, now: now)
            }
        }

        healthStore.execute(query)
    }

    /// Takes the query's answer. No summary means no rings yet today, so
    /// none are shown. After an error (Health is locked, access was never
    /// asked) nothing is known, and rings already loaded today stay.
    func finish(summaries: [HKActivitySummary]?, error: Error?, now: Date) {
        dropEarlierDay(now: now)
        if let error, (error as? HKError)?.code != .errorNoData {
            appLogError("Loading the activity rings failed: \(error)")
            return
        }
        activitySummary = summaries?.first
        loadedDay = activitySummary == nil ? nil : Calendar.current.startOfDay(for: now)
    }

    /// Rings from before midnight aren't today's.
    private func dropEarlierDay(now: Date) {
        guard let loadedDay, loadedDay != Calendar.current.startOfDay(for: now) else { return }
        activitySummary = nil
        self.loadedDay = nil
    }
}
