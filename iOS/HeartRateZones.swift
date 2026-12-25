//
//  HeartRateZones.swift
//  TrainingLab
//
//  Copyright © 2026 Justus Besser. All rights reserved.
//
//  Time a workout spent in each heart-rate zone, from HealthKit (iOS 27):
//  the zones the user set in the Health app, or the ones the system
//  calculates. Shown on the workout summary and used for training load,
//  where it gives sessions nobody rated an effort from the heart rate itself.
//

import Foundation
import HealthKit
import SwiftUI

// MARK: - Model

/// Time spent in each heart-rate zone of one workout, zone 1 the easiest.
struct HeartRateZoneTimes: Equatable {
    struct Zone: Equatable {
        /// 1-based, in order.
        let number: Int
        /// Bounds in bpm; the first zone has no lower one, the last no upper one.
        let lowerBPM: Double?
        let upperBPM: Double?
        let seconds: TimeInterval
    }

    let zones: [Zone]

    var totalSeconds: TimeInterval { zones.reduce(0) { $0 + $1.seconds } }

    /// Less heart-rate data than this isn't a session's effort.
    static let minimumSeconds: TimeInterval = 5 * 60

    /// Effort on `LoadSession`'s 1…10 scale: each zone's effort weighted by
    /// the time spent in it. Nil without enough heart-rate data.
    var effort: Double? {
        let total = totalSeconds
        guard total >= Self.minimumSeconds, !zones.isEmpty else { return nil }
        return zones.reduce(0) { $0 + Self.effort(ofZone: $1.number, count: zones.count) * $1.seconds } / total
    }

    /// The lowest zone counts as 2 (an easy walk), the highest as 9 (near
    /// maximal), the ones between evenly spaced. Zone counts differ between
    /// configurations (HealthKit allows 3…9), so it goes by position.
    static func effort(ofZone number: Int, count: Int) -> Double {
        guard count > 1 else { return 5 }
        let position = Double(min(max(number, 1), count) - 1) / Double(count - 1)
        return 2 + 7 * position
    }
}

/// A HealthKit workout's zone times, for training load.
struct ZoneSession {
    let start: Date
    let end: Date
    let zones: HeartRateZoneTimes
}

// MARK: - HealthKit

enum HeartRateZoneReader {

    /// The zone times of the HealthKit workout recorded during `start…end`
    /// (by the watch, or another app alongside). Nil before iOS 27, or when
    /// that workout has no heart-rate zones.
    static func times(start: Date, end: Date, healthStore: HKHealthStore = .shared) async -> HeartRateZoneTimes? {
        guard #available(iOS 27, *) else { return nil }
        let sessions = await zoneSessions(from: start, to: end, healthStore: healthStore)
        return sessions
            .filter { TrainingLoad.overlapsMostly($0.start, $0.end, start, end) }
            .max { overlap($0, start, end) < overlap($1, start, end) }?
            .zones
    }

    /// Zone times of every HealthKit workout overlapping `start…end`. Empty
    /// before iOS 27.
    static func sessions(from start: Date, to end: Date, healthStore: HKHealthStore = .shared) async -> [ZoneSession] {
        guard #available(iOS 27, *) else { return [] }
        return await zoneSessions(from: start, to: end, healthStore: healthStore)
    }

    @available(iOS 27, *)
    private static func zoneSessions(from start: Date, to end: Date, healthStore: HKHealthStore) async -> [ZoneSession] {
        guard end > start else { return [] }
        let predicate = HKQuery.predicateForSamples(withStart: start, end: end, options: [])
        let workouts: [HKWorkout] = await withCheckedContinuation { continuation in
            let query = HKSampleQuery(sampleType: .workoutType(), predicate: predicate,
                                      limit: HKObjectQueryNoLimit, sortDescriptors: nil) { _, samples, _ in
                continuation.resume(returning: samples as? [HKWorkout] ?? [])
            }
            healthStore.execute(query)
        }
        return workouts.compactMap { workout in
            guard let group = workout.zoneGroup(for: HKQuantityType(.heartRate)) else { return nil }
            let times = zoneTimes(from: group)
            return times.zones.isEmpty ? nil : ZoneSession(start: workout.startDate, end: workout.endDate, zones: times)
        }
    }

    @available(iOS 27, *)
    static func zoneTimes(from group: HKWorkoutZoneGroup) -> HeartRateZoneTimes {
        let bpm = HKUnit.count().unitDivided(by: .minute())
        let zones = group.configuration.zones.sorted { $0.index < $1.index }
        let seconds = Dictionary(group.zoneDurations.map { ($0.zone.index, $0.duration) }, uniquingKeysWith: +)
        return HeartRateZoneTimes(zones: zones.enumerated().map { position, zone in
            HeartRateZoneTimes.Zone(number: position + 1,
                                    lowerBPM: zone.minimum?.doubleValue(for: bpm),
                                    upperBPM: zone.maximum?.doubleValue(for: bpm),
                                    seconds: seconds[zone.index] ?? 0)
        })
    }

    private static func overlap(_ session: ZoneSession, _ start: Date, _ end: Date) -> TimeInterval {
        min(session.end, end).timeIntervalSince(max(session.start, start))
    }
}

// MARK: - Summary card

/// Time in each heart-rate zone, on the workout summary. The summary loads
/// the times (`HeartRateZoneReader`): a card that starts out empty would
/// never run a task of its own.
struct HeartRateZonesCard: View {
    let times: HeartRateZoneTimes

    var body: some View {
        content(times)
            .card()
            .padding(.horizontal)
    }

    private func content(_ times: HeartRateZoneTimes) -> some View {
        let longest = times.zones.map(\.seconds).max() ?? 1
        return VStack(alignment: .leading, spacing: Spacing.s) {
            Label(NSLocalizedString("Heart rate zones", comment: "Summary: time in each heart rate zone"),
                  systemImage: "heart.text.square")
                .font(.subheadline.weight(.semibold))
            ForEach(times.zones, id: \.number) { zone in
                HStack(spacing: 10) {
                    Text("Z\(zone.number)")
                        .font(.caption.weight(.semibold).monospacedDigit())
                        .frame(width: 26, alignment: .leading)
                    GeometryReader { geometry in
                        Capsule()
                            .fill(Theme.accent.opacity(barOpacity(zone, of: times.zones.count)))
                            .frame(width: barWidth(zone.seconds, longest: longest, available: geometry.size.width))
                    }
                    .frame(height: 10)
                    Text(String(format: NSLocalizedString("%d min", comment: "Workout card: duration in minutes"),
                                Int((zone.seconds / 60).rounded())))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .frame(width: 52, alignment: .trailing)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(String(format: NSLocalizedString("Zone %1$d: %2$d minutes", comment: "Accessibility: time in one heart rate zone"),
                                                zone.number, Int((zone.seconds / 60).rounded()))))
            }
        }
    }

    /// Harder zones in a stronger accent.
    private func barOpacity(_ zone: HeartRateZoneTimes.Zone, of count: Int) -> Double {
        0.35 + 0.65 * Double(zone.number) / Double(max(count, 1))
    }

    private func barWidth(_ seconds: TimeInterval, longest: TimeInterval, available: CGFloat) -> CGFloat {
        max(4, available * CGFloat(seconds / max(longest, 1)))
    }
}
