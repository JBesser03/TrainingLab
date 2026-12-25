//
//  EffortHealthWriter.swift
//  TrainingLab
//
//  Copyright © 2026 Justus Besser. All rights reserved.
//
//  The summary's 1–10 "How hard was it?" rating, written to Apple Health as
//  the workout's effort (`workoutEffortScore`), where the Fitness app and
//  other apps show it. Only on workouts TrainingLab itself recorded, on the
//  iPhone or the watch: another app's workout keeps its own rating.
//

import Foundation
import HealthKit
import SwiftData

enum EffortHealthWriter {
    /// What a write needs, copied off the model for the background.
    struct Rating: Sendable, Equatable {
        let sessionID: String
        let start: Date
        let end: Date
        let effort: Int
    }

    /// A Health workout to choose from: its times, and whether TrainingLab
    /// recorded it.
    struct Candidate: Equatable {
        let start: Date
        let end: Date
        let isOwn: Bool
    }

    /// Ratings already in Health, by session id, so the catch-up doesn't
    /// write them again.
    static let writtenKey = "effortWrittenToHealth"
    /// The Health sample each of those went into, by session id, so a
    /// changed rating replaces it. Kept here rather than read back from
    /// Health, which would need read access to effort too.
    static let samplesKey = "effortSamplesInHealth"
    /// How far back the catch-up looks. A watch workout reaches the
    /// iPhone's Health within minutes; this covers a phone left closed.
    static let catchUpWindow: TimeInterval = 3 * 24 * 3600
    /// How far the Health workout's start may be from the session's.
    static let startTolerance: TimeInterval = 10 * 60
    /// When to try after a rating: a short wait first, so tapping through
    /// the scale writes only the last value, then twice more for a watch
    /// workout that hasn't synced to the iPhone yet.
    static let attemptDelays: [Duration] = [.seconds(2), .seconds(30), .seconds(90)]

    /// The latest rating per session; an attempt for an older one stops.
    @MainActor private static var latest: [String: Int] = [:]

    // MARK: - Rules

    /// The candidate the rating belongs to: TrainingLab's own, starting near
    /// the session, overlapping it the most.
    static func match(_ candidates: [Candidate], start: Date, end: Date) -> Int? {
        func overlap(_ candidate: Candidate) -> TimeInterval {
            max(min(candidate.end, end).timeIntervalSince(max(candidate.start, start)), 0)
        }
        return candidates.indices
            .filter { candidates[$0].isOwn
                && abs(candidates[$0].start.timeIntervalSince(start)) <= startTolerance
                && overlap(candidates[$0]) > 0 }
            .max { overlap(candidates[$0]) < overlap(candidates[$1]) }
    }

    /// The ratings from the catch-up window that Health doesn't have yet.
    static func pending(_ ratings: [Rating], written: [String: Int], now: Date) -> [Rating] {
        ratings.filter { now.timeIntervalSince($0.end) <= catchUpWindow && written[$0.sessionID] != $0.effort }
    }

    // MARK: - Writing

    /// Writes a rating the user just gave, retrying while a watch workout
    /// is still on its way to the iPhone.
    @MainActor
    static func save(_ session: FinishedWorkout) {
        guard let effort = session.perceivedEffort, isAuthorized else { return }
        let rating = Rating(sessionID: session.id, start: session.startDate, end: session.endDate, effort: effort)
        latest[rating.sessionID] = effort
        BackgroundWork.run("Save effort to Health") {
            for delay in attemptDelays {
                try? await Task.sleep(for: delay)
                guard await latest[rating.sessionID] == rating.effort else { return }
                if let sample = await write(rating, replacing: await writtenSample(for: rating.sessionID)) {
                    await markWritten(rating, sample: sample)
                    return
                }
            }
        }
    }

    /// Writes the recent ratings Health is missing: given before the
    /// workout synced, or before Health access was granted.
    @MainActor
    static func catchUp(context: ModelContext) async {
        // Off the main thread: this runs whenever the app is opened, and the
        // question waits for the Health service.
        guard await Task.detached(operation: { isAuthorized }).value else { return }
        let since = Date.now.addingTimeInterval(-catchUpWindow)
        let descriptor = FetchDescriptor<FinishedWorkout>(predicate: #Predicate { $0.endDate >= since })
        let ratings = ((try? context.fetch(descriptor)) ?? []).compactMap { session in
            session.perceivedEffort.map {
                Rating(sessionID: session.id, start: session.startDate, end: session.endDate, effort: $0)
            }
        }
        // Forget sessions past the window, so the lists stay small.
        let recent = Set(ratings.map(\.sessionID))
        let defaults = UserDefaults.standard
        let written = (defaults.dictionary(forKey: writtenKey) as? [String: Int] ?? [:]).filter { recent.contains($0.key) }
        defaults.set(written, forKey: writtenKey)
        defaults.set((defaults.dictionary(forKey: samplesKey) as? [String: String] ?? [:]).filter { recent.contains($0.key) },
                     forKey: samplesKey)

        for rating in pending(ratings, written: written, now: .now) {
            if let sample = await write(rating, replacing: writtenSample(for: rating.sessionID)) {
                markWritten(rating, sample: sample)
            }
        }
    }

    @MainActor
    private static func writtenSample(for sessionID: String) -> UUID? {
        (UserDefaults.standard.dictionary(forKey: samplesKey) as? [String: String])?[sessionID].flatMap(UUID.init(uuidString:))
    }

    @MainActor
    private static func markWritten(_ rating: Rating, sample: UUID) {
        let defaults = UserDefaults.standard
        var written = defaults.dictionary(forKey: writtenKey) as? [String: Int] ?? [:]
        written[rating.sessionID] = rating.effort
        defaults.set(written, forKey: writtenKey)
        var samples = defaults.dictionary(forKey: samplesKey) as? [String: String] ?? [:]
        samples[rating.sessionID] = sample.uuidString
        defaults.set(samples, forKey: samplesKey)
    }

    private static var effortType: HKQuantityType { HKQuantityType(.workoutEffortScore) }

    private static var isAuthorized: Bool {
        HKHealthStore.isHealthDataAvailable()
            && HKHealthStore.shared.authorizationStatus(for: effortType) == .sharingAuthorized
    }

    /// Puts the rating on the session's Health workout, in place of the
    /// sample `earlier` this app wrote for it before. The new sample's id, or
    /// nil when there's no such workout yet, or Health refused.
    private static func write(_ rating: Rating, replacing earlier: UUID?,
                              store: HKHealthStore = .shared) async -> UUID? {
        let window = HKQuery.predicateForSamples(withStart: rating.start.addingTimeInterval(-startTolerance),
                                                 end: rating.end.addingTimeInterval(startTolerance), options: [])
        let workouts: [HKWorkout] = await samples(of: .workoutType(), matching: window, in: store)
        let ownBundle = Bundle.main.bundleIdentifier ?? "-"
        let candidates = workouts.map {
            Candidate(start: $0.startDate, end: $0.endDate,
                      isOwn: $0.sourceRevision.source.bundleIdentifier.hasPrefix(ownBundle))
        }
        guard let index = match(candidates, start: rating.start, end: rating.end) else { return nil }
        let workout = workouts[index]

        // Deleting what this app saved needs only write access.
        if let earlier {
            do { _ = try await store.deleteObjects(of: effortType, predicate: HKQuery.predicateForObject(with: earlier)) }
            catch { appLog("Removing the earlier effort from Health failed: \(error)") }
        }

        let sample = HKQuantitySample(type: effortType,
                                      quantity: HKQuantity(unit: .appleEffortScore(), doubleValue: Double(rating.effort)),
                                      start: workout.startDate, end: workout.endDate)
        do {
            _ = try await store.relateWorkoutEffortSample(sample, with: workout, activity: nil)
            return sample.uuid
        } catch {
            appLogError("Saving the effort to Health failed: \(error)")
            return nil
        }
    }

    private static func samples<T: HKSample>(of type: HKSampleType, matching predicate: NSPredicate,
                                             in store: HKHealthStore) async -> [T] {
        await withCheckedContinuation { continuation in
            let query = HKSampleQuery(sampleType: type, predicate: predicate,
                                      limit: HKObjectQueryNoLimit, sortDescriptors: nil) { _, samples, _ in
                continuation.resume(returning: samples as? [T] ?? [])
            }
            store.execute(query)
        }
    }
}
