//
//  BodyWeight.swift
//  TrainingLab
//
//  Copyright © 2026 Justus Besser. All rights reserved.
//
//  The user's current body weight: Apple Health's latest reading from the
//  last few months, else what they typed in Settings. A session records it so
//  bodyweight exercises count toward its volume.
//

import Foundation
import HealthKit

enum BodyWeight {

    /// Readings older than this are too stale to count with.
    static let maxAge: TimeInterval = 90 * 86_400

    @MainActor
    static func current() async -> Double? {
        if let fromHealth = await latestFromHealth() { return fromHealth }
        return SettingsManager.shared.bodyWeightKg
    }

    static func latestFromHealth(now: Date = .now) async -> Double? {
        guard HKHealthStore.isHealthDataAvailable() else { return nil }
        let recent = HKQuery.predicateForSamples(withStart: now.addingTimeInterval(-maxAge), end: nil)
        let descriptor = HKSampleQueryDescriptor(
            predicates: [.quantitySample(type: HKQuantityType(.bodyMass), predicate: recent)],
            sortDescriptors: [SortDescriptor(\.endDate, order: .reverse)],
            limit: 1)
        guard let sample = try? await descriptor.result(for: HKHealthStore.shared).first else { return nil }
        return sample.quantity.doubleValue(for: .gramUnit(with: .kilo))
    }

    /// Apple Health's body weight since `start`, one average per day with a
    /// reading, oldest first. A smart scale can log several a day.
    static func dailyAverages(since start: Date, now: Date = .now) async -> [(date: Date, kg: Double)] {
        #if DEBUG
        if DebugHealthData.isEnabled { return DebugHealthData.mockBodyWeights(now: now) }
        #endif
        guard HKHealthStore.isHealthDataAvailable() else { return [] }
        let calendar = Calendar.current
        let descriptor = HKStatisticsCollectionQueryDescriptor(
            predicate: .quantitySample(type: HKQuantityType(.bodyMass),
                                       predicate: HKQuery.predicateForSamples(withStart: start, end: now)),
            options: .discreteAverage,
            anchorDate: calendar.startOfDay(for: start),
            intervalComponents: DateComponents(day: 1))
        guard let collection = try? await descriptor.result(for: HKHealthStore.shared) else { return [] }
        return collection.statistics().compactMap { day in
            day.averageQuantity().map { (date: day.startDate, kg: $0.doubleValue(for: .gramUnit(with: .kilo))) }
        }
    }
}
