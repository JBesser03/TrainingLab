//
//  WorkoutAppTests.swift
//  TrainingLab
//
//  Copyright © 2026 Justus Besser. All rights reserved.
//
//  Unit tests for the iOS app's shared logic — workout state wire format,
//  message classification, and the gym workout generator's pure helpers.
//  Uses Swift Testing per the project's testing convention.
//
//  These tests `@testable import` the iOS app module (`Workout_Multiplatform`),
//  which is why they have to live in a unit-test bundle rather than the
//  existing UI-testing bundle.
//

import Testing
import Foundation
import HealthKit
import ImageIO
import SwiftData
import UIKit
@testable import Workout_Multiplatform
import Evaluations

// MARK: - WatchMessage delivery

@Suite("WatchMessage delivery classification")
struct WatchMessageDeliveryTests {

    /// Discrete state events must round-trip even if the other device is
    /// asleep. They ride `transferUserInfo` in addition to the immediate
    /// sendMessage / applicationContext path.
    @Test func discreteEventsRequireGuaranteedDelivery() {
        let discrete: [WatchMessage] = [
            .workoutStart, .workoutPause, .workoutResume, .workoutEnd,
            .exerciseStart, .workoutJoin
        ]
        for message in discrete {
            #expect(
                message.requiresGuaranteedDelivery,
                "\(message.rawValue) should be guaranteed-delivered"
            )
        }
    }

    /// Continuous / per-tick updates must NOT enqueue a persistent transfer
    /// each time — that would flood `transferUserInfo` and backlog the
    /// guaranteed-delivery queue. Earlier regression: the per-second
    /// `.workoutState` push was queued every tick.
    @Test func continuousEventsDoNotRequireGuaranteedDelivery() {
        let continuous: [WatchMessage] = [
            .workoutState, .timerSync, .healthKitUpdate, .requestSync
        ]
        for message in continuous {
            #expect(
                !message.requiresGuaranteedDelivery,
                "\(message.rawValue) should NOT be guaranteed-delivered"
            )
        }
    }
}

// MARK: - WorkoutState Codable

@Suite("WorkoutState Codable round-trip")
struct WorkoutStateCodableTests {

    /// The whole sync subsystem depends on `WorkoutState` encoding and
    /// decoding cleanly across iOS ↔ watchOS. If anyone ever forgets to
    /// thread a new field through the initializer, this test catches it
    /// before it manifests as silently-dropped sync data on device.
    @Test func roundTripsAllFields() throws {
        let original = WorkoutState(
            workoutId: "workout-id-1",
            workoutName: "Upper Body",
            isActive: true,
            isPaused: false,
            startTime: Date(timeIntervalSince1970: 1_700_000_000),
            currentExerciseId: "exercise-id-7",
            currentExerciseName: "Bench Press",
            currentExerciseIndex: 3,
            totalExercises: 6,
            elapsedTime: 432,
            estimatedCalories: 215.5,
            exerciseStartTime: Date(timeIntervalSince1970: 1_700_000_300),
            exerciseElapsedTime: 90
        )

        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(WorkoutState.self, from: data)

        #expect(decoded.workoutId == original.workoutId)
        #expect(decoded.workoutName == original.workoutName)
        #expect(decoded.isActive == original.isActive)
        #expect(decoded.isPaused == original.isPaused)
        #expect(decoded.startTime == original.startTime)
        #expect(decoded.currentExerciseId == original.currentExerciseId)
        #expect(decoded.currentExerciseName == original.currentExerciseName)
        #expect(decoded.currentExerciseIndex == original.currentExerciseIndex)
        #expect(decoded.totalExercises == original.totalExercises)
        #expect(decoded.elapsedTime == original.elapsedTime)
        #expect(decoded.estimatedCalories == original.estimatedCalories)
        #expect(decoded.exerciseStartTime == original.exerciseStartTime)
        #expect(decoded.exerciseElapsedTime == original.exerciseElapsedTime)
    }

    /// Defaults must produce an "empty / inactive" state — the iOS observer
    /// uses this on workout end to signal teardown to the watch.
    @Test func defaultInitializerIsInactiveAndEmpty() {
        let state = WorkoutState()
        #expect(state.isActive == false)
        #expect(state.isPaused == false)
        #expect(state.workoutId.isEmpty)
        #expect(state.workoutName.isEmpty)
        #expect(state.currentExerciseId == nil)
        #expect(state.currentExerciseName == nil)
        #expect(state.currentExerciseIndex == 0)
        #expect(state.totalExercises == 0)
        #expect(state.elapsedTime == 0)
        #expect(state.estimatedCalories == nil)
    }
}

// MARK: - HealthMetrics Codable

@Suite("HealthMetrics Codable round-trip")
struct HealthMetricsCodableTests {

    @Test func roundTripsAllFields() throws {
        let original = HealthMetrics(
            heartRate: 142,
            activeCalories: 88,
            totalCalories: 120,
            distance: 1500,
            steps: 1800,
            timestamp: Date(timeIntervalSince1970: 1_700_000_500)
        )

        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(HealthMetrics.self, from: data)

        #expect(decoded.heartRate == original.heartRate)
        #expect(decoded.activeCalories == original.activeCalories)
        #expect(decoded.totalCalories == original.totalCalories)
        #expect(decoded.distance == original.distance)
        #expect(decoded.steps == original.steps)
        #expect(decoded.timestamp == original.timestamp)
    }
}

// MARK: - GymSplit metadata

@Suite("GymSplit display + muscle targeting")
struct GymSplitTests {

    /// Push-day muscle priority should lead with chest. If anyone reorders
    /// the targetedMuscleGroups, the generator's bias changes — catch that.
    @Test func pushSplitLeadsWithChest() {
        #expect(GymSplit.push.targetedMuscleGroups.first == WorkoutCategory.chest.rawValue)
        #expect(GymSplit.pull.targetedMuscleGroups.first == WorkoutCategory.back.rawValue)
        #expect(GymSplit.leg.targetedMuscleGroups.first == WorkoutCategory.legs.rawValue)
    }
}

// MARK: - GymExerciseCatalog filtering

@Suite("GymExerciseCatalog equipment filter")
struct GymExerciseCatalogTests {

    /// A user with NO equipment should still get the body-weight exercises
    /// (e.g., dips, plank, calf raise) — they don't require equipment.
    @Test func bodyweightExercisesAlwaysAvailable() {
        let pool = GymExerciseCatalog.exercises(
            forMuscleGroups: [
                WorkoutCategory.arms.rawValue,
                WorkoutCategory.core.rawValue,
                WorkoutCategory.legs.rawValue
            ],
            availableEquipment: []
        )

        // Anything in the pool should require no equipment.
        for definition in pool {
            #expect(
                definition.equipment.isEmpty,
                "\(definition.name) requires equipment but slipped through"
            )
        }
        // At least one should be present (e.g., plank, calf raise, dips).
        #expect(!pool.isEmpty, "No bodyweight exercises returned for empty equipment set")
    }

    /// When the user has all equipment, every catalog exercise matching
    /// the requested muscle group(s) should be returned.
    @Test func allEquipmentReturnsEverything() {
        let allEquipment = Set(GymExerciseCatalog.all.flatMap { $0.equipment })
        let allMuscleGroups = Set(GymExerciseCatalog.all.map { $0.muscleGroup })

        let pool = GymExerciseCatalog.exercises(
            forMuscleGroups: Array(allMuscleGroups),
            availableEquipment: allEquipment
        )

        #expect(pool.count == GymExerciseCatalog.all.count)
    }

    /// Asking only for chest exercises should return only chest exercises.
    @Test func filterRespectsMuscleGroup() {
        let allEquipment = Set(GymExerciseCatalog.all.flatMap { $0.equipment })
        let pool = GymExerciseCatalog.exercises(
            forMuscleGroups: [WorkoutCategory.chest.rawValue],
            availableEquipment: allEquipment
        )

        for definition in pool {
            #expect(definition.muscleGroup == WorkoutCategory.chest.rawValue)
        }
        #expect(!pool.isEmpty, "Catalog has no chest exercises — likely a regression")
    }

    /// Missing equipment must exclude exercises that need it.
    @Test func missingEquipmentExcludesDependentExercises() {
        // Lat pulldown needs the cable machine. Without it, the result
        // must NOT include lat pulldown.
        let pool = GymExerciseCatalog.exercises(
            forMuscleGroups: [WorkoutCategory.back.rawValue],
            availableEquipment: [Equipment.barbells.rawValue]
        )
        let latPulldown = pool.first(where: { $0.id == "seed-exercise-lat-pulldown" })
        #expect(latPulldown == nil, "Lat pulldown surfaced without cable machine")
    }
}

// MARK: - Recovery estimation

@Suite("RecoveryEstimator scoring")
struct RecoveryEstimatorTests {

    private func inputs(hrv: Double? = nil, hrvBase: Double? = nil,
                        rhr: Double? = nil, rhrBase: Double? = nil,
                        sleep: Double? = nil,
                        acute: Double = 0, chronic: Double? = nil) -> RecoveryInputs {
        RecoveryInputs(hrv: hrv, hrvBaseline: hrvBase,
                       restingHR: rhr, restingHRBaseline: rhrBase,
                       sleepHoursLastNight: sleep,
                       acuteLoad: acute, chronicLoad: chronic)
    }

    /// With no HealthKit signals and no load history the score is the neutral
    /// baseline and the "no health data" flag is set so the UI can explain it.
    @Test func noDataYieldsNeutralBaseline() {
        let estimate = RecoveryEstimator.estimate(from: inputs())
        #expect(estimate.score == 75)
        #expect(estimate.band == .ready)
        #expect(estimate.hasHealthData == false)
        #expect(estimate.factors.isEmpty)
    }

    /// Strong signals (HRV above baseline, low resting HR, good sleep, managed
    /// load) push recovery high and into the "ready" band.
    @Test func strongSignalsProduceHighReadyScore() {
        let estimate = RecoveryEstimator.estimate(from: inputs(
            hrv: 80, hrvBase: 50, rhr: 50, rhrBase: 60, sleep: 8.5,
            acute: 20, chronic: 30))
        #expect(estimate.score >= 90)
        #expect(estimate.band == .ready)
        #expect(estimate.hasHealthData)
    }

    /// Poor signals (suppressed HRV, elevated resting HR, short sleep, a load
    /// spike) drive recovery down into the "rest" band without underflowing.
    @Test func poorSignalsProduceLowRestScore() {
        let estimate = RecoveryEstimator.estimate(from: inputs(
            hrv: 30, hrvBase: 60, rhr: 72, rhrBase: 60, sleep: 5,
            acute: 60, chronic: 20))
        #expect(estimate.score < 45)
        #expect(estimate.score >= 0)
        #expect(estimate.band == .rest)
    }

    /// The load ratio is a small signal: even an extreme spike takes off at
    /// most `maxLoadPenalty`, and a mild ramp only a few points.
    @Test func loadSpikeIsCappedSmall() throws {
        let spike = RecoveryEstimator.estimate(from: inputs(acute: 999, chronic: 1))
        let spikeFactor = try #require(spike.factors.first)
        #expect(spikeFactor.impact == -RecoveryEstimator.maxLoadPenalty)
        #expect(spike.score == 75 - Int(RecoveryEstimator.maxLoadPenalty))

        let ramp = RecoveryEstimator.estimate(from: inputs(acute: 140, chronic: 100))
        let rampFactor = try #require(ramp.factors.first)
        #expect(rampFactor.impact < 0 && rampFactor.impact > -5)
    }

    /// The score is always clamped to 0…100 regardless of extreme inputs.
    @Test func scoreStaysWithinBounds() {
        let high = RecoveryEstimator.estimate(from: inputs(hrv: 999, hrvBase: 10, rhr: 30, rhrBase: 90, sleep: 12))
        let low = RecoveryEstimator.estimate(from: inputs(hrv: 1, hrvBase: 200, rhr: 200, rhrBase: 50, sleep: 0, acute: 999, chronic: 1))
        #expect(high.score <= 100)
        #expect(low.score >= 0)
    }
}

// MARK: - Difficulty prediction

@Suite("WorkoutDifficultyPredictor")
struct WorkoutDifficultyPredictorTests {

    /// The same workout must feel harder when the athlete is under-recovered.
    @Test func lowRecoveryRaisesPerceivedDifficulty() {
        let fresh = WorkoutDifficultyPredictor.predict(
            exerciseDifficulties: [2, 2, 2, 2], exerciseCount: 4, setLength: 3,
            durationMinutes: 30, recovery: 0.9, history: [])
        let tired = WorkoutDifficultyPredictor.predict(
            exerciseDifficulties: [2, 2, 2, 2], exerciseCount: 4, setLength: 3,
            durationMinutes: 30, recovery: 0.2, history: [])
        #expect(tired.rating > fresh.rating)
    }

    /// Harder exercises produce a higher rating than easy ones, all else equal.
    @Test func harderExercisesRaiseRating() {
        let easy = WorkoutDifficultyPredictor.predict(
            exerciseDifficulties: [1, 1, 1], exerciseCount: 3, setLength: 3,
            durationMinutes: 25, recovery: 0.7, history: [])
        let hard = WorkoutDifficultyPredictor.predict(
            exerciseDifficulties: [3, 3, 3], exerciseCount: 3, setLength: 3,
            durationMinutes: 25, recovery: 0.7, history: [])
        #expect(hard.rating > easy.rating)
    }

    /// The rating is always within the documented 1…5 range.
    @Test func ratingStaysWithinOneToFive() {
        let extreme = WorkoutDifficultyPredictor.predict(
            exerciseDifficulties: [3, 3, 3, 3, 3, 3], exerciseCount: 6, setLength: 5,
            durationMinutes: 90, recovery: 0.0, history: [])
        #expect(extreme.rating >= 1 && extreme.rating <= 5)
        #expect(!extreme.label.isEmpty)
    }

    /// Rising logged-volume progression makes the same session feel easier than
    /// flat/declining progression.
    @Test func positiveProgressionLowersDifficulty() {
        let base = WorkoutDifficultyPredictor.predict(
            exerciseDifficulties: [2, 2, 2], exerciseCount: 3, setLength: 3,
            durationMinutes: 30, recovery: 0.7, history: [], progression: 0)
        let progressing = WorkoutDifficultyPredictor.predict(
            exerciseDifficulties: [2, 2, 2], exerciseCount: 3, setLength: 3,
            durationMinutes: 30, recovery: 0.7, history: [], progression: 1.0)
        #expect(progressing.rating < base.rating)
    }
}

// MARK: - Sleep interval merge (multi-source double-count fix)

@Suite("Sleep interval merge")
struct SleepMergeTests {

    private func at(_ hours: Double) -> Date {
        Date(timeIntervalSince1970: 1_700_000_000).addingTimeInterval(hours * 3600)
    }

    /// Overlapping samples from different sources covering the same night must
    /// count the night's sleep once — not sum to an impossible total.
    @Test func overlappingSourcesCountOnce() {
        let intervals: [(start: Date, end: Date)] = [
            (at(0), at(8)),   // iPhone estimate: 8 h
            (at(0), at(2)),   // Watch core (overlaps)
            (at(2), at(3)),   // Watch REM (overlaps)
            (at(3), at(8))    // Watch core (overlaps)
        ]
        #expect(abs(RecoveryMetricsProvider.mergedAsleepHours(intervals) - 8.0) < 0.001)
    }

    /// Genuinely separate sleep blocks (e.g. a nap) still add up.
    @Test func disjointBlocksSum() {
        let intervals: [(start: Date, end: Date)] = [(at(0), at(6)), (at(8), at(9))]
        #expect(abs(RecoveryMetricsProvider.mergedAsleepHours(intervals) - 7.0) < 0.001)
    }

    @Test func emptyIsZero() {
        #expect(RecoveryMetricsProvider.mergedAsleepHours([]) == 0)
    }
}

// MARK: - Watch-only workout interval

@Suite("Watch workout interval")
@MainActor
struct WatchWorkoutIntervalTests {

    /// An end message received hours later must not stretch the workout.
    @Test func endComesFromStartPlusElapsed() {
        let start = Date(timeIntervalSince1970: 1_000_000)
        let now = start.addingTimeInterval(3 * 3600)
        let state = WorkoutState(startTime: start, elapsedTime: 1800)
        let interval = iOSWorkoutObserver.watchWorkoutInterval(for: state, now: now)
        #expect(interval.start == start)
        #expect(interval.end == start.addingTimeInterval(1800))
    }

    @Test func missingStartFallsBackToNow() {
        let now = Date(timeIntervalSince1970: 2_000_000)
        let state = WorkoutState(elapsedTime: 600)
        let interval = iOSWorkoutObserver.watchWorkoutInterval(for: state, now: now)
        #expect(interval.end == now)
        #expect(interval.start == now.addingTimeInterval(-600))
    }
}

// MARK: - Phone workout Health write

@Suite("Phone workout energy estimate")
struct PhoneWorkoutEnergyTests {

    @Test func averagesKnownRatesOverDuration() {
        // (0.1 + 0.2) / 2 = 0.15 kcal/s over 10 min; exercises without a rate are ignored.
        let kcal = PhoneWorkoutHealthWriter.estimatedEnergy(caloriesPerSecond: [0.1, 0.2, 0], duration: 600)
        #expect(abs((kcal ?? 0) - 90) < 0.0001)
    }

    @Test func noRatesMeansNoEstimate() {
        #expect(PhoneWorkoutHealthWriter.estimatedEnergy(caloriesPerSecond: [0, 0], duration: 600) == nil)
        #expect(PhoneWorkoutHealthWriter.estimatedEnergy(caloriesPerSecond: [], duration: 600) == nil)
    }

    /// 30 min with a 5 min and a 10 min pause: 15 min of workout.
    @Test func pausesDontCountAsWorkoutTime() {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let end = start.addingTimeInterval(1800)
        let pauses = [DateInterval(start: start.addingTimeInterval(300), duration: 300),
                      DateInterval(start: start.addingTimeInterval(900), duration: 600)]
        #expect(PhoneWorkoutHealthWriter.activeDuration(start: start, end: end, pauses: pauses) == 900)
        #expect(PhoneWorkoutHealthWriter.activeDuration(start: start, end: end, pauses: []) == 1800)
    }

    /// Pauses reaching outside the session are clipped to it, and overlapping
    /// ones count once, so the paused time is never subtracted twice.
    @Test func pausesAreClippedAndMerged() {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let end = start.addingTimeInterval(1000)
        let pauses = [DateInterval(start: start.addingTimeInterval(900), duration: 500),   // runs past the end
                      DateInterval(start: start.addingTimeInterval(100), duration: 200),
                      DateInterval(start: start.addingTimeInterval(200), duration: 200),   // overlaps the one before
                      DateInterval(start: start.addingTimeInterval(-100), duration: 50)]   // before the start
        let normalized = PhoneWorkoutHealthWriter.normalizedPauses(pauses, start: start, end: end)
        #expect(normalized == [DateInterval(start: start.addingTimeInterval(100), duration: 300),
                               DateInterval(start: start.addingTimeInterval(900), duration: 100)])
        #expect(PhoneWorkoutHealthWriter.activeDuration(start: start, end: end, pauses: pauses) == 600)
    }

    /// A session paused for nearly all of it is not a workout worth logging:
    /// the minimum is measured on the active time.
    @Test func pausedTimeDoesntReachTheMinimum() {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let end = start.addingTimeInterval(600)
        let pauses = [DateInterval(start: start.addingTimeInterval(30), end: end)]
        #expect(PhoneWorkoutHealthWriter.activeDuration(start: start, end: end, pauses: pauses)
                < PhoneWorkoutHealthWriter.minimumDuration)
    }
}

// MARK: - Watch status merge

@Suite("Watch status merge")
struct WatchStatusMergeTests {

    /// A periodic watch status sent before an iPhone pause / exercise change
    /// must not undo it; only the watch's session metrics are taken.
    @Test func keepsPhonePauseAndExerciseTakesWatchMetrics() {
        let local = WorkoutState(workoutId: "w", workoutName: "Push", isActive: true, isPaused: true,
                                 currentExerciseName: "Dips", currentExerciseIndex: 2, totalExercises: 4,
                                 elapsedTime: 100)
        let watch = WorkoutState(workoutId: "w", workoutName: "Push", isActive: true, isPaused: false,
                                 currentExerciseName: "Bench", currentExerciseIndex: 1, totalExercises: 4,
                                 elapsedTime: 130, estimatedCalories: 42)
        let merged = WatchConnectivityManager.merging(watchStatus: watch, into: local)
        #expect(merged.isPaused == true)
        #expect(merged.currentExerciseIndex == 2)
        #expect(merged.currentExerciseName == "Dips")
        #expect(merged.elapsedTime == 130)
        #expect(merged.estimatedCalories == 42)
        #expect(merged.isActive)
    }
}

// MARK: - Ended-session filter

@Suite("Ended-session filter")
struct EndedSessionFilterTests {

    private let end = Date(timeIntervalSince1970: 1_000_000)

    /// A status the watch sent just before the iPhone ended the workout
    /// arrived afterwards, and the workout restarted on both devices.
    @Test func runningStateOfTheEndedSessionIsDropped() {
        let state = WorkoutState(workoutId: "w", isActive: true, startTime: end.addingTimeInterval(-600))
        #expect(WatchConnectivityManager.belongsToEndedSession(state, endedAt: end))
    }

    /// Every session of a workout has the same id; one started later is new.
    @Test func laterSessionOfTheSameWorkoutIsKept() {
        let state = WorkoutState(workoutId: "w", isActive: true, startTime: end.addingTimeInterval(60))
        #expect(!WatchConnectivityManager.belongsToEndedSession(state, endedAt: end))
    }

    @Test func endStatesAndWorkoutsThatDidNotEndAreKept() {
        let ended = WorkoutState(workoutId: "w", isActive: false, startTime: end.addingTimeInterval(-600))
        #expect(!WatchConnectivityManager.belongsToEndedSession(ended, endedAt: end))
        let running = WorkoutState(workoutId: "w", isActive: true, startTime: end.addingTimeInterval(-600))
        #expect(!WatchConnectivityManager.belongsToEndedSession(running, endedAt: nil))
    }

    /// Each event arrives up to three times (message, application context,
    /// queued transfer). A late copy of a pause, sent before a resume that was
    /// already applied, paused the workout again.
    @Test func copiesSentBeforeTheLastAppliedStateAreDropped() {
        #expect(WatchConnectivityManager.isOutdated(sentAt: end.addingTimeInterval(-1), lastApplied: end))
        #expect(!WatchConnectivityManager.isOutdated(sentAt: end, lastApplied: end))
        #expect(!WatchConnectivityManager.isOutdated(sentAt: end.addingTimeInterval(1), lastApplied: end))
        // Without times (older versions, or nothing applied yet) nothing is dropped.
        #expect(!WatchConnectivityManager.isOutdated(sentAt: nil, lastApplied: end))
        #expect(!WatchConnectivityManager.isOutdated(sentAt: end, lastApplied: nil))
    }
}

// MARK: - WorkoutState rest fields (watch rest mirroring)

@Suite("WorkoutState rest fields")
struct WorkoutStateRestFieldTests {

    /// The rest fields added for watch rest-period mirroring must round-trip.
    @Test func restFieldsRoundTrip() throws {
        let resting = WorkoutState(isActive: true, isResting: true, restSecondsRemaining: 30)
        let decoded = try JSONDecoder().decode(WorkoutState.self, from: JSONEncoder().encode(resting))
        #expect(decoded.isResting == true)
        #expect(decoded.restSecondsRemaining == 30)
    }

    /// A payload encoded before the rest fields existed (keys absent) must still
    /// decode — that's why the fields are optional. Missing → nil, not a failure.
    @Test func legacyPayloadWithoutRestFieldsDecodes() throws {
        let legacy = """
        {"workoutId":"x","workoutName":"y","isActive":false,"isPaused":false,\
        "currentExerciseIndex":0,"totalExercises":0,"elapsedTime":0,\
        "exerciseElapsedTime":0,"workoutActivityType":63,"workoutLocationType":0}
        """.data(using: .utf8)!
        let decoded = try JSONDecoder().decode(WorkoutState.self, from: legacy)
        #expect(decoded.isResting == nil)
        #expect(decoded.restSecondsRemaining == nil)
        #expect(decoded.discarded == nil)
    }

    /// "End without saving" must reach the other device, or it saves anyway.
    @Test func discardedRoundTrips() throws {
        let end = WorkoutState(workoutId: "x", isActive: false, discarded: true)
        let decoded = try JSONDecoder().decode(WorkoutState.self, from: JSONEncoder().encode(end))
        #expect(decoded.discarded == true)
    }

    /// `updated` keeps everything but the one-shot fields, which each update
    /// sets for itself alone — as the field-by-field rebuilds it replaced did.
    @Test func updatedCarriesStateButNotOneShotFields() {
        let state = WorkoutState(workoutId: "w", workoutName: "Push", isActive: true,
                                 currentExerciseId: "e", currentExerciseName: "Dips",
                                 currentExerciseIndex: 2, totalExercises: 4, elapsedTime: 100,
                                 workoutActivityType: 37, workoutLocationType: 3,
                                 isResting: true, restSecondsRemaining: 30,
                                 discarded: true, currentExerciseReps: 12)
        let paused = state.updated { $0.isPaused = true }
        #expect(paused.isPaused)
        #expect(paused.workoutId == "w" && paused.workoutName == "Push" && paused.isActive)
        #expect(paused.currentExerciseId == "e" && paused.currentExerciseName == "Dips")
        #expect(paused.currentExerciseIndex == 2 && paused.totalExercises == 4 && paused.elapsedTime == 100)
        #expect(paused.workoutActivityType == 37 && paused.workoutLocationType == 3)
        #expect(paused.isResting == true && paused.restSecondsRemaining == 30)
        #expect(paused.discarded == false)
        #expect(paused.currentExerciseReps == nil)
    }

    /// Missing rest fields (a payload from an older build) come out as
    /// `false` / `0`, not nil: the watch reacts to `isResting` changing.
    @Test func updatedNormalizesMissingRestFields() throws {
        let legacy = """
        {"workoutId":"x","workoutName":"y","isActive":true,"isPaused":false,\
        "currentExerciseIndex":0,"totalExercises":0,"elapsedTime":0,\
        "exerciseElapsedTime":0,"workoutActivityType":63,"workoutLocationType":0}
        """.data(using: .utf8)!
        let decoded = try JSONDecoder().decode(WorkoutState.self, from: legacy)
        let resumed = decoded.updated { $0.isPaused = false }
        #expect(resumed.isResting == false)
        #expect(resumed.restSecondsRemaining == 0)
    }
}

// MARK: - WeightUnit conversion / formatting

@Suite("WeightUnit conversion and formatting")
struct WeightUnitTests {

    /// kg is the storage unit, so its conversions are identities.
    @Test func kilogramsAreIdentity() {
        #expect(WeightUnit.kilograms.toKilograms(60) == 60)
        #expect(WeightUnit.kilograms.fromKilograms(60) == 60)
    }

    /// Converting kg → lbs → kg (and back) must round-trip within FP tolerance.
    @Test func poundsRoundTrip() {
        let kg = 82.5
        let lbs = WeightUnit.pounds.fromKilograms(kg)
        #expect(abs(lbs - 181.881) < 0.01)
        let back = WeightUnit.pounds.toKilograms(lbs)
        #expect(abs(back - kg) < 0.0001)
    }

    /// Whole numbers drop the decimal; fractional values keep one place, and the
    /// unit abbreviation is appended.
    @Test func formattingIsClean() {
        #expect(WeightUnit.kilograms.format(kilograms: 60) == "60 kg")
        // In the device's decimal separator: "62,5 kg" in German, Spanish and French.
        let separator = Locale.current.decimalSeparator ?? "."
        #expect(WeightUnit.kilograms.format(kilograms: 62.5) == "62\(separator)5 kg")
    }

    /// A per-set list joins values with a middle dot and a single trailing unit;
    /// an empty list produces no text.
    @Test func setListFormatting() {
        #expect(WeightUnit.kilograms.format(kilogramsList: [60, 65, 65]) == "60 · 65 · 65 kg")
        #expect(WeightUnit.kilograms.format(kilogramsList: []) == "")
    }

    /// A single set combines weight and reps, and degrades gracefully when one is
    /// missing (bodyweight sets show reps only; timed sets with neither are empty).
    @Test func singleSetFormatting() {
        // Reps-only uses the localized "%d reps" string, so compare against the
        // same expansion rather than a hardcoded English literal (tests may run
        // in a non-English locale).
        let eightReps = String(format: NSLocalizedString("%d reps", comment: ""), 8)
        #expect(WeightUnit.kilograms.formatSet(kilograms: 60, reps: 8) == "60 kg × 8")
        #expect(WeightUnit.kilograms.formatSet(kilograms: 60, reps: 0) == "60 kg")
        #expect(WeightUnit.kilograms.formatSet(kilograms: 0, reps: 8) == eightReps)
        #expect(WeightUnit.kilograms.formatSet(kilograms: 0, reps: 0) == "")
    }

    /// A full set list zips weight and reps; a shorter reps array (older records
    /// that logged weight only) still renders each set as weight-only.
    @Test func setListWithReps() {
        #expect(WeightUnit.kilograms.formatSets(kilograms: [60, 65], reps: [8, 6]) == "60 kg × 8 · 65 kg × 6")
        #expect(WeightUnit.kilograms.formatSets(kilograms: [60, 65], reps: []) == "60 kg · 65 kg")
        #expect(WeightUnit.kilograms.formatSets(kilograms: [], reps: []) == "")
    }
}

// MARK: - WorkoutStats (volume + personal records)

@Suite("WorkoutStats aggregations")
struct WorkoutStatsTests {

    /// Volume is Σ (weight × reps) over every set of every exercise.
    @Test func volumeSumsWeightTimesReps() {
        let weights = ["bench": [60.0, 60, 65], "squat": [100.0, 100]]
        let reps = ["bench": [8, 8, 6], "squat": [5, 5]]
        // 60*8 + 60*8 + 65*6 = 1350 ; 100*5 + 100*5 = 1000 ; total 2350
        #expect(WorkoutStats.volumeKilograms(setWeights: weights, setReps: reps) == 2350)
    }

    /// Missing reps (legacy weight-only records) and bodyweight (0 kg) sets add nothing.
    @Test func volumeHandlesMissingRepsAndBodyweight() {
        #expect(WorkoutStats.volumeKilograms(setWeights: ["a": [60, 65]], setReps: [:]) == 0)
        #expect(WorkoutStats.volumeKilograms(setWeights: ["a": [0, 0]], setReps: ["a": [10, 10]]) == 0)
        #expect(WorkoutStats.volumeKilograms(setWeights: [:], setReps: [:]) == 0)
    }

    private func snap(_ id: String, _ t: TimeInterval, _ w: [String: [Double]]) -> WorkoutStats.Snapshot {
        WorkoutStats.Snapshot(id: id, endDate: Date(timeIntervalSince1970: t), setWeights: w)
    }

    /// Beating the best of an earlier session flags a PR for that exercise.
    @Test func prDetectedWhenBeatingEarlierBest() {
        let older = snap("1", 100, ["bench": [60, 60]])
        let current = snap("2", 200, ["bench": [65]])
        #expect(WorkoutStats.personalRecordExerciseIDs(current: current, history: [older, current]) == ["bench"])
    }

    /// A first-ever log (no prior history for the exercise) is not a PR.
    @Test func noPRWithoutPriorHistory() {
        let current = snap("1", 200, ["bench": [65]])
        #expect(WorkoutStats.personalRecordExerciseIDs(current: current, history: [current]).isEmpty)
    }

    /// Equalling or falling short of the previous best is not a PR.
    @Test func noPRWhenNotExceeding() {
        let older = snap("1", 100, ["bench": [70]])
        let current = snap("2", 200, ["bench": [65]])
        #expect(WorkoutStats.personalRecordExerciseIDs(current: current, history: [older, current]).isEmpty)
    }

    /// Only workouts strictly *before* the current one count as history.
    @Test func laterWorkoutsAreNotHistory() {
        let older = snap("1", 100, ["bench": [60]])
        let current = snap("2", 200, ["bench": [65]])
        let future = snap("3", 300, ["bench": [100]])
        #expect(WorkoutStats.personalRecordExerciseIDs(current: current, history: [older, current, future]) == ["bench"])
    }

    /// Bodyweight (0 kg) exercises never register a weight PR.
    @Test func bodyweightIsNotAPR() {
        let older = snap("1", 100, ["pullup": [0]])
        let current = snap("2", 200, ["pullup": [0]])
        #expect(WorkoutStats.personalRecordExerciseIDs(current: current, history: [older, current]).isEmpty)
    }

    /// Last logged weight is the newest session's last positive set for the exercise.
    @Test func lastLoggedWeightPicksNewestSession() {
        let history = [
            snap("1", 100, ["bench": [60, 62]]),
            snap("2", 300, ["bench": [65, 67]]),   // newest
            snap("3", 200, ["bench": [63]]),
        ]
        #expect(WorkoutStats.lastLoggedWeightKg(forExerciseID: "bench", in: history) == 67)
        #expect(WorkoutStats.lastLoggedWeightKg(forExerciseID: "squat", in: history) == nil)
    }

    private func snapVR(_ t: TimeInterval, _ w: [String: [Double]], _ r: [String: [Int]]) -> WorkoutStats.Snapshot {
        WorkoutStats.Snapshot(id: UUID().uuidString, endDate: Date(timeIntervalSince1970: t), setWeights: w, setReps: r)
    }

    /// Progression is positive when recent mean session volume exceeds the prior window.
    @Test func progressionRisesWithVolume() {
        let now = Date(timeIntervalSince1970: 100 * 86_400)
        let day = 86_400.0
        let history = [
            // older window (14–28 days ago): ~600 volume
            snapVR(100 * day - 20 * day, ["a": [50]], ["a": [12]]),   // 600
            // recent window (0–14 days ago): ~1000 volume
            snapVR(100 * day - 5 * day, ["a": [100]], ["a": [10]]),   // 1000
        ]
        #expect(WorkoutStats.progressionScore(history: history, now: now) > 0)
    }

    /// No progression signal without data in both windows.
    @Test func progressionZeroWithoutBothWindows() {
        let now = Date(timeIntervalSince1970: 100 * 86_400)
        let recentOnly = [snapVR(100 * 86_400 - 3 * 86_400, ["a": [100]], ["a": [10]])]
        #expect(WorkoutStats.progressionScore(history: recentOnly, now: now) == 0)
        #expect(WorkoutStats.progressionScore(history: [], now: now) == 0)
    }

    /// Volume series is oldest→newest and drops zero-volume sessions.
    @Test func volumeSeriesSortedAndFiltersEmpty() {
        let history = [
            snapVR(300, ["a": [100]], ["a": [10]]),  // 1000, newest
            snapVR(100, ["a": [50]], ["a": [10]]),   // 500, oldest
            snapVR(200, ["a": [0]], ["a": [10]]),    // 0 → filtered out
        ]
        #expect(WorkoutStats.volumeSeries(from: history).map(\.volumeKg) == [500, 1000])
    }

    /// Per-exercise series uses the max set per session, oldest→newest.
    @Test func bestWeightSeriesPicksMaxPerSession() {
        let history = [
            snapVR(100, ["bench": [60, 65]], [:]),
            snapVR(200, ["bench": [70, 68]], [:]),
            snapVR(150, ["squat": [100]], [:]),
        ]
        #expect(WorkoutStats.bestWeightSeries(forExerciseID: "bench", from: history).map(\.weightKg) == [65, 70])
        #expect(WorkoutStats.bestWeightSeries(forExerciseID: "deadlift", from: history).isEmpty)
    }
}

// MARK: - FinishedWorkout per-set persistence (SwiftData round-trip)

@Suite("FinishedWorkout per-set persistence")
@MainActor
struct FinishedWorkoutPersistenceTests {

    /// In-memory SwiftData context mirroring the app's schema.
    private func makeContext() throws -> ModelContext {
        let container = try ModelContainer(
            for: Exercise.self, Workout.self, Plan.self, FinishedWorkout.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        )
        return ModelContext(container)
    }

    /// Weights and reps survive an encode → save → decode round-trip and stay
    /// index-aligned.
    @Test func setWeightsAndRepsRoundTrip() throws {
        let ctx = try makeContext()
        let fw = FinishedWorkout(endDate: .now, name: "T", startDate: .now,
                                 muscleGroup: 1, exercisesSequenceID: ["bench"])
        ctx.insert(fw)
        fw.setWeights = ["bench": [60, 65, 65]]
        fw.setReps = ["bench": [8, 6, 6]]
        try ctx.save()

        #expect(fw.setWeights["bench"] == [60, 65, 65])
        #expect(fw.setReps["bench"] == [8, 6, 6])
    }

    /// A fresh record (and legacy records with no reps blob) reads back empty
    /// rather than crashing — the reason `setReps` is a separate optional blob.
    @Test func freshRecordHasEmptyPerSetData() throws {
        let ctx = try makeContext()
        let fw = FinishedWorkout(endDate: .now, name: "T", startDate: .now,
                                 muscleGroup: 1, exercisesSequenceID: [])
        ctx.insert(fw)
        #expect(fw.setWeights.isEmpty)
        #expect(fw.setReps.isEmpty)
    }
}

// MARK: - iOSWorkoutObserver watch-end teardown guard

// Serialized: both tests mutate the shared `WatchConnectivityManager.shared`
// state the observer subscribes to. Without this, Swift Testing's default
// parallelism let the `realEnd` test's populated end-state leak into the
// `placeholder` test's observer and flip its `isWorkoutActive` off.
@Suite("iOSWorkoutObserver placeholder-state guard", .serialized)
@MainActor
struct iOSWorkoutObserverWatchEndTests {

    /// The observer mirrors the watch via `WatchConnectivityManager.shared`'s
    /// `receivedWorkoutState`, whose Combine sink hops through
    /// `DispatchQueue.main`. Give that hop a chance to deliver before asserting.
    private func settle() async {
        try? await Task.sleep(for: .milliseconds(100))
    }

    private func makeWorkout(id: String) -> Workout {
        Workout(id: id, infoText: "", isUserGenerated: true, muscleGroup: 1, setLength: 3,
                straightSets: true, difficultyInt: 2, name: "Push", duration: 20,
                exercisesSequenceID: ["e1", "e2"], finishedExercisesSequence: [],
                workoutActivityType: 50, workoutSessionLocation: 2)
    }

    /// Regression: a freshly-woken watch replies to the sync handshake with a
    /// placeholder `WorkoutState()` (isActive=false, empty id/name) before its
    /// own HK session is up. That must NOT tear down an iOS-initiated active
    /// workout — doing so dismissed ActiveWorkoutView the instant the watch
    /// woke, while the system's live workout banner appeared with no way back.
    @Test func placeholderStateDoesNotEndActiveWorkout() async {
        let connectivity = WatchConnectivityManager.shared
        let observer = iOSWorkoutObserver()
        observer.isWorkoutActive = true                     // iOS owns a live workout
        await settle()

        // Placeholder state from the launching watch.
        connectivity.receivedWorkoutState.send(WorkoutState())
        await settle()

        #expect(observer.isWorkoutActive == true)
    }

    /// A genuine watch-driven end always carries the workout's id/name, so it
    /// must still tear the workout down on iOS.
    @Test func realEndStateEndsActiveWorkout() async {
        let connectivity = WatchConnectivityManager.shared
        let observer = iOSWorkoutObserver()
        observer.isWorkoutActive = true
        await settle()

        // Watch stop button: populated id/name, isActive=false.
        connectivity.receivedWorkoutState.send(WorkoutState(
            workoutId: "workout-123",
            workoutName: "Upper Body",
            isActive: false
        ))
        await settle()

        #expect(observer.isWorkoutActive == false)
    }

    /// Regression: the iPhone's own inactive state (e.g. an exercise update
    /// sent from the active workout screen just before the watch start set
    /// `isWorkoutActive`) was read as "the watch ended it", closing the
    /// just-started workout while the watch kept running.
    @Test func localInactiveStateDoesNotEndActiveWorkout() async {
        let connectivity = WatchConnectivityManager.shared
        let observer = iOSWorkoutObserver()
        observer.isWorkoutActive = true
        await settle()

        connectivity.currentWorkoutState = WorkoutState(
            workoutId: "workout-123",
            workoutName: "Upper Body",
            isActive: false
        )
        await settle()

        #expect(observer.isWorkoutActive == true)
        connectivity.currentWorkoutState = WorkoutState()
    }

    /// Before the watch session starts, an exercise update must not build or
    /// send an (inactive) state carrying the workout's id.
    @Test func exerciseUpdateBeforeStartSendsNothing() async {
        let connectivity = WatchConnectivityManager.shared
        connectivity.currentWorkoutState = WorkoutState()
        let observer = iOSWorkoutObserver()
        let workout = Workout(id: "w-1", infoText: "", isUserGenerated: true, muscleGroup: 1, setLength: 3,
                              straightSets: true, difficultyInt: 2, name: "Push", duration: 20,
                              exercisesSequenceID: ["e1"], finishedExercisesSequence: [],
                              workoutActivityType: 50, workoutSessionLocation: 2)

        observer.updateCurrentExercise(workout: workout, index: 0, remainingSeconds: 30)

        #expect(connectivity.currentWorkoutState.workoutId.isEmpty)
    }

    /// A workout started from the watch's list is one of the iPhone's, so the
    /// banner can open it; a watch quick start (random id) is not.
    @Test func watchStartedWorkoutIsFoundOnPhone() async throws {
        let connectivity = WatchConnectivityManager.shared
        let container = try ModelContainer(
            for: Exercise.self, Workout.self, Plan.self, FinishedWorkout.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        )
        let context = ModelContext(container)
        context.insert(makeWorkout(id: "w-2"))
        try context.save()
        let observer = iOSWorkoutObserver()
        observer.configure(modelContext: context)

        connectivity.receivedWorkoutState.send(WorkoutState(workoutId: "w-2", workoutName: "Push",
                                                            isActive: true, startTime: .now))
        await settle()
        #expect(observer.watchStartedWorkoutID == "w-2")

        // Discarded, so nothing is saved to the history.
        connectivity.receivedWorkoutState.send(WorkoutState(workoutId: "w-2", workoutName: "Push",
                                                            isActive: false, discarded: true))
        await settle()
        #expect(observer.watchStartedWorkoutID == nil)

        connectivity.receivedWorkoutState.send(WorkoutState(workoutId: UUID().uuidString, workoutName: "HIIT",
                                                            isActive: true, startTime: .now))
        await settle()
        #expect(observer.isWorkoutActive)
        #expect(observer.watchStartedWorkoutID == nil)
    }

    /// Opening a watch-started workout on the iPhone resumes from the watch's
    /// start time and exercise, and the iPhone drives the session from then on.
    @Test func joiningContinuesTheWatchSession() {
        let connectivity = WatchConnectivityManager.shared
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        connectivity.currentWorkoutState = WorkoutState(workoutId: "w-3", workoutName: "Push", isActive: true,
                                                        startTime: start, currentExerciseIndex: 1,
                                                        totalExercises: 2)
        let observer = iOSWorkoutObserver()

        let snapshot = observer.joinWatchWorkout(makeWorkout(id: "w-3"))

        #expect(snapshot.workoutID == "w-3")
        #expect(snapshot.startDate == start)
        #expect(snapshot.exerciseIndex == 1)
        #expect(snapshot.setCount == 3)
        #expect(connectivity.phoneOwnsWorkout)
        connectivity.phoneOwnsWorkout = false
        connectivity.currentWorkoutState = WorkoutState()
    }
}

// MARK: - Own workouts and plans order

@Suite("Own workouts and plans order")
@MainActor
struct OwnWorkoutsOrderTests {

    private func workout(_ name: String, createdAt: Double?) -> Workout {
        let workout = Workout(infoText: "", isUserGenerated: true, muscleGroup: 1, setLength: 3,
                              straightSets: false, difficultyInt: 2, name: name, duration: 20,
                              exercisesSequenceID: [], finishedExercisesSequence: [],
                              workoutActivityType: 50, workoutSessionLocation: 2)
        workout.index = createdAt
        return workout
    }

    @Test func newWorkoutRecordsWhenItWasCreated() throws {
        let before = Date()
        let createdAt = try #require(Workout(infoText: "", isUserGenerated: true, muscleGroup: 1, setLength: 3,
                                             straightSets: false, difficultyInt: 2, name: "Push", duration: 20,
                                             exercisesSequenceID: [], finishedExercisesSequence: [],
                                             workoutActivityType: 50, workoutSessionLocation: 2).createdAt)
        #expect(createdAt >= before)
        #expect(createdAt <= Date())
    }

    /// Newest first; workouts from before 1.2 (index 0 or 1, or none) go
    /// last, alphabetically.
    @Test func newestFirstThenUndatedByName() {
        let workouts = [workout("Zulu", createdAt: 1), workout("Older", createdAt: 1_700_000_000),
                        workout("Alpha", createdAt: 0), workout("Newest", createdAt: 1_800_000_000),
                        workout("Beta", createdAt: nil)]
        #expect(workouts.sorted(by: Workout.newestFirst).map(\.name) == ["Newest", "Older", "Alpha", "Beta", "Zulu"])
    }

    /// Own plans follow the same rule; plans from before 1.2 have no date.
    @Test func plansNewestFirstThenUndatedByName() {
        func plan(_ name: String, createdAt: Date?) -> Plan {
            let plan = Plan(goal: 100, infoText: "", muscleGroup: 2, name: name, interval: [:], intervalType: "")
            plan.createdAt = createdAt
            return plan
        }
        let fresh = Plan(goal: 100, infoText: "", muscleGroup: 2, name: "Fresh", interval: [:], intervalType: "")
        #expect(fresh.createdAt != nil)

        let plans = [plan("Zulu", createdAt: nil), plan("Older", createdAt: Date(timeIntervalSince1970: 1_700_000_000)),
                     plan("Alpha", createdAt: nil), plan("Newest", createdAt: Date(timeIntervalSince1970: 1_800_000_000))]
        #expect(plans.sorted(by: Plan.newestFirst).map(\.name) == ["Newest", "Older", "Alpha", "Zulu"])
    }
}

// MARK: - ResumeSnapshot persistence

@Suite("ResumeSnapshot Codable")
struct ResumeSnapshotTests {

    /// The whole resume feature depends on this snapshot surviving encode/decode,
    /// since it's persisted to UserDefaults as JSON.
    @Test func roundTripsProgress() throws {
        let snapshot = ResumeSnapshot(
            workoutID: "w1",
            workoutName: "Push Day",
            exerciseIndex: 2,
            setIndex: 1,
            setCount: 4,
            startDate: Date(timeIntervalSince1970: 1_700_000_000),
            loggedWeights: ["bench": [60, 62.5]],
            loggedReps: ["bench": [8, 8]]
        )
        let decoded = try JSONDecoder().decode(ResumeSnapshot.self, from: JSONEncoder().encode(snapshot))
        #expect(decoded == snapshot)
    }

    /// Pauses survive a kill, so a resumed session still leaves them out of Health.
    @Test func roundTripsPauses() throws {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        var snapshot = ResumeSnapshot(workoutID: "w1", workoutName: "Push Day", exerciseIndex: 0, setIndex: 0,
                                      setCount: 3, startDate: start, loggedWeights: [:], loggedReps: [:])
        snapshot.pauseIntervals = [DateInterval(start: start.addingTimeInterval(60), duration: 120)]
        snapshot.pausedAt = start.addingTimeInterval(600)
        let decoded = try JSONDecoder().decode(ResumeSnapshot.self, from: JSONEncoder().encode(snapshot))
        #expect(decoded == snapshot)
    }

    /// A snapshot saved by a version without pause tracking still resumes.
    @Test func decodesSnapshotWithoutPauses() throws {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let old = ResumeSnapshot(workoutID: "w1", workoutName: "Push Day", exerciseIndex: 0, setIndex: 0,
                                 setCount: 3, startDate: start, loggedWeights: [:], loggedReps: [:])
        var json = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(old)) as? [String: Any])
        json.removeValue(forKey: "pauseIntervals")
        json.removeValue(forKey: "pausedAt")
        let decoded = try JSONDecoder().decode(ResumeSnapshot.self, from: JSONSerialization.data(withJSONObject: json))
        #expect(decoded.pauseIntervals == nil && decoded.pausedAt == nil)
        #expect(decoded.workoutID == "w1")
    }
}

// MARK: - Gym catalog completeness

@Suite("GymExerciseCatalog completeness")
struct GymExerciseCatalogCompletenessTests {

    private func def(_ id: String) -> GymExerciseDefinition? {
        GymExerciseCatalog.all.first { $0.id == id }
    }

    /// Common movements users look for must exist under the muscle group they'd
    /// filter by — the regression that hid Bench Press under "Upper Body".
    @Test func hasCommonPressesUnderCorrectGroup() {
        #expect(def("seed-exercise-bench-press")?.muscleGroup == WorkoutCategory.chest.rawValue)
        #expect(def("seed-exercise-machine-chest-press")?.muscleGroup == WorkoutCategory.chest.rawValue)
        #expect(def("seed-exercise-shoulder-press")?.muscleGroup == WorkoutCategory.shoulders.rawValue)
        #expect(def("seed-exercise-incline-dumbbell-press") != nil)
    }

    /// Seed IDs must be unique — a duplicate would collapse two movements into
    /// one Exercise row when materialized (they're matched by id).
    @Test func seedIDsAreUnique() {
        let ids = GymExerciseCatalog.all.map(\.id)
        #expect(Set(ids).count == ids.count)
    }

    /// A symbol is either one of the app's assets or an SF Symbol — a typo in
    /// either would silently fall back to the generic muscle-group icon.
    @Test func everySymbolResolvesToAssetOrSFSymbol() {
        for def in GymExerciseCatalog.all {
            #expect(ExerciseSymbol(name: def.symbol) != nil, "\(def.id): '\(def.symbol)' is neither an asset nor an SF Symbol")
        }
    }

    /// The 50–200 px bitmaps look blurry at the active-workout ring's size, and
    /// the text-glyph SVGs render as a "?" box; neither may be offered again.
    @Test @MainActor func noLowResolutionOrBrokenSymbols() {
        let unusable: Set<String> = ["Pull-UpIcon", "Tricep DipsIcon", "Downward Facing DogIcon",
                                     "burpeesWithPushUpsSymbol", "deadlift", "sprintSymbol"]
        for def in GymExerciseCatalog.all {
            #expect(!unusable.contains(def.symbol), "\(def.id) uses '\(def.symbol)'")
        }
        for symbol in SymbolChangeView(selectedSymbol: .constant("")).exerciseSymbolDictionary.values {
            #expect(!unusable.contains(symbol), "symbol picker offers '\(symbol)'")
        }
    }

    /// Custom exercises may still store the broken asset names; they must show
    /// the SF Symbol the asset was meant to contain, not the "?" box.
    @Test func textGlyphAssetsResolveToTheirSFSymbol() {
        #expect(ExerciseSymbol(name: "deadlift") == .system("figure.strengthtraining.traditional"))
        #expect(ExerciseSymbol(name: "sprintSymbol") == .system("figure.run"))
        #expect(ExerciseSymbol(name: "plankSymbol") == .asset("plankSymbol"))
        #expect(ExerciseSymbol(name: "not Found") == nil)
    }

    /// A count drift here means an entry was accidentally dropped or
    /// duplicated. Seed ids are permanent, so this number only ever grows.
    @Test func catalogHasExpectedSize() {
        #expect(GymExerciseCatalog.all.count == 215)
    }

    /// Names are dedup keys: `deduplicateExercises` groups exercises by
    /// lowercased name, so two catalog entries sharing one would be merged
    /// on every device.
    @Test func seedNamesAreUnique() {
        let names = GymExerciseCatalog.all.map { $0.name.lowercased() }
        #expect(Set(names).count == names.count)
    }

    /// The muscle-group filters shown in the UI must each have something behind
    /// them. Mobility/Flexibility used to be an empty category — the filter was
    /// there, no exercise was ever filed under it.
    @Test func everyBrowsableMuscleGroupHasExercises() {
        let browsable: [WorkoutCategory] = [.fullbody, .upperbody, .arms, .back, .legs, .core,
                                            .chest, .shoulders, .cardio, .hiit, .yoga,
                                            .mobilityFlexibility]
        for group in browsable {
            let groups = group.exerciseFilterGroups
            let matches = GymExerciseCatalog.all.filter { groups.contains($0.muscleGroup) }
            #expect(!matches.isEmpty, "\(group.displayName) has no exercises")
        }
        // "Upper body" shows the chest, back, shoulder and arm work.
        let upper = WorkoutCategory.upperbody.exerciseFilterGroups
        #expect(GymExerciseCatalog.all.filter { upper.contains($0.muscleGroup) }.count >= 60)
    }

    /// The staple barbell lifts every gym-goer searches for must exist, under a
    /// muscle group they'd actually look in.
    @Test func hasTheCoreBarbellLifts() {
        #expect(def("seed-exercise-bench-press")?.muscleGroup == WorkoutCategory.chest.rawValue)
        #expect(def("seed-exercise-back-squat")?.muscleGroup == WorkoutCategory.legs.rawValue)
        #expect(def("seed-exercise-overhead-press")?.muscleGroup == WorkoutCategory.shoulders.rawValue)
        #expect(def("seed-exercise-barbell-row")?.muscleGroup == WorkoutCategory.back.rawValue)
        // The deadlift used to be filed under "Full body", which meant it never
        // appeared on a back or leg day in any generated session.
        #expect(def("seed-exercise-deadlifts")?.muscleGroup == WorkoutCategory.back.rawValue)
    }

    /// Biceps are trained on pull days and triceps on push days, whatever
    /// filter they browse under. Getting this wrong is what put curls on push
    /// day and tricep pushdowns on back day.
    @Test func armWorkIsBucketedByFunctionNotByFilter() {
        for id in ["seed-exercise-bicep-curl", "seed-exercise-hammer-curls",
                   "seed-exercise-barbell-curl", "seed-exercise-preacher-curl"] {
            #expect(def(id)?.bucket == .pull, "\(id) should be pull-day work")
        }
        for id in ["seed-exercise-tricep-pushdown", "seed-exercise-skullcrushers",
                   "seed-exercise-overhead-tricep-extension", "seed-exercise-dips"] {
            #expect(def(id)?.bucket == .push, "\(id) should be push-day work")
        }
        // Rear delts and traps go with the pulling, not the pressing.
        #expect(def("seed-exercise-face-pull")?.bucket == .pull)
        #expect(def("seed-exercise-shrugs")?.bucket == .pull)
    }

    /// Every strength exercise is reachable by some type of day: its bucket
    /// and its muscle group belong to the same split. Good Morning (Back,
    /// legs bucket) and the rear-delt work (Shoulders, pull bucket) weren't —
    /// no generated session could ever pick them.
    @Test func everyStrengthExerciseFitsSomeDay() {
        let strength: Set<TrainingBucket> = [.push, .pull, .legs, .core]
        let unreachable = GymExerciseCatalog.all.filter { def in
            strength.contains(def.bucket) && !GymSplit.allCases.contains { split in
                split.trainingBuckets.contains(def.bucket) && split.targetedMuscleGroups.contains(def.muscleGroup)
            }
        }
        #expect(unreachable.isEmpty, "No day can pick: \(unreachable.map(\.name))")
    }

    /// A day's third main lift used to have one candidate: after a squat and
    /// a hinge, only Hip Thrust was left on leg day; after two presses, only
    /// Dips on push day. Over two weeks both now vary.
    @Test func thirdMainLiftVaries() {
        let all = Set(Equipment.allCases.map(\.rawValue))
        let ready = RecoveryEstimate(score: 85, band: .ready, factors: [], hasHealthData: true)
        let start = Date(timeIntervalSince1970: 1_790_000_000)
        func days(_ split: GymSplit) -> [[String]] {
            (0..<14).compactMap { day in
                PersonalizedWorkoutGenerator(availableEquipment: all, history: [])
                    .generate(recovery: ready, now: start.addingTimeInterval(Double(day) * 86_400), split: split)?
                    .exercises.map(\.id)
            }
        }
        let legs = days(.leg), push = days(.push)
        #expect(legs.count == 14 && push.count == 14)
        // Moderate days and a home setup, where one triceps compound used to win every time.
        let moderate = RecoveryEstimate(score: 60, band: .moderate, factors: [], hasHealthData: true)
        let home = Set([Equipment.dumbbells, .weightBench, .exerciseMat].map(\.rawValue))
        for (equipment, recovery) in [(all, moderate), (home, ready), (home, moderate)] {
            var counts: [String: Int] = [:]
            for day in 0..<14 {
                for id in PersonalizedWorkoutGenerator(availableEquipment: equipment, history: [])
                    .generate(recovery: recovery, now: start.addingTimeInterval(Double(day) * 86_400), split: .push)?
                    .exercises.map(\.id) ?? [] { counts[id, default: 0] += 1 }
            }
            let tricepsCompounds = ["seed-exercise-dips", "seed-exercise-close-grip-bench-press"]
            for id in tricepsCompounds {
                #expect((counts[id] ?? 0) < 10, "\(id) on \(counts[id] ?? 0) of 14 push days (\(recovery.band))")
            }
        }
        let hipThrusts = legs.filter { $0.contains("seed-exercise-hip-thrust") }.count
        #expect(hipThrusts < 10, "Hip Thrust on \(hipThrusts) of 14 leg days")
        let lunges = Set(legs.flatMap { $0 }.filter { GymExerciseCatalog.byID[$0]?.pattern == .lunge })
        #expect(lunges.count >= 2, "Leg days rotate only \(lunges) as lunges")
        let dips = push.filter { $0.contains("seed-exercise-dips") }.count
        #expect(dips < 10, "Dips on \(dips) of 14 push days")
    }

    /// Filed where people look for them and where the work happens.
    @Test func exercisesAreFiledByTheMusclesTheyTrain() {
        for id in ["seed-exercise-sumo-deadlift", "seed-exercise-trap-bar-deadlift", "seed-exercise-good-morning"] {
            #expect(def(id)?.muscleGroup == WorkoutCategory.legs.rawValue, "\(id) is leg work")
            #expect(def(id)?.bucket == .legs, "\(id) belongs on leg day")
        }
        #expect(def("seed-exercise-dead-hang")?.muscleGroup == WorkoutCategory.arms.rawValue)
        #expect(def("seed-exercise-battle-ropes")?.muscleGroup == WorkoutCategory.hiit.rawValue)
        // Pull days reach the rear delts and traps filed under Shoulders.
        #expect(GymSplit.pull.targetedMuscleGroups.contains(WorkoutCategory.shoulders.rawValue))
    }

    /// An exercise that needs a machine, a bar or a bench must say so, or it
    /// leaks into "no equipment" sessions.
    @Test func equipmentDependentExercisesDeclareTheirEquipment() {
        #expect(def("seed-exercise-hyperextension")?.equipment.isEmpty == false)
        #expect(def("seed-exercise-tricep-dips")?.equipment.contains(Equipment.weightBench.rawValue) == true)
        #expect(def("seed-exercise-lat-pulldown")?.equipment.contains(Equipment.cableMaschine.rawValue) == true)
        #expect(def("seed-exercise-pull-ups")?.equipment.contains(Equipment.pullUpBar.rawValue) == true)
    }

    /// Time-based movements must carry no rep target (the workout timer drives
    /// them) and rep-based ones must carry one.
    @Test func repCountsMatchHowTheMovementIsPerformed() {
        for id in ["seed-exercise-plank", "seed-exercise-side-plank", "seed-exercise-wall-sits",
                   "seed-exercise-rowing", "seed-exercise-jump-rope", "seed-exercise-sun-salutation"] {
            #expect(def(id)?.repCount == 0, "\(id) is held for time and should have no rep target")
        }
        for id in ["seed-exercise-bench-press", "seed-exercise-back-squat", "seed-exercise-squats",
                   "seed-exercise-bicep-curl", "seed-exercise-pushups"] {
            #expect((def(id)?.repCount ?? 0) > 0, "\(id) is a rep-based lift and needs a rep target")
        }
    }

    /// Difficulty drives which exercises a tier is allowed to use, so a
    /// mis-rating quietly changes what gets programmed.
    @Test func difficultyRatingsAreInRangeAndSane() {
        for def in GymExerciseCatalog.all {
            #expect((1...3).contains(def.difficultyInt), "\(def.id) has difficulty \(def.difficultyInt)")
        }
        // Push-ups were rated "hard" (3) — harder than the bench press, which
        // excluded them from every beginner session.
        #expect(def("seed-exercise-pushups")?.difficultyInt == 1)
        #expect(def("seed-exercise-goblet-squat")?.difficultyInt == 1)
        #expect(def("seed-exercise-deadlifts")?.difficultyInt == 3)
        #expect(def("seed-exercise-pistol-squat")?.difficultyInt == 3)
    }
}

// MARK: - Template catalog (preset-catalog generator)

@Suite("Template catalog generation")
struct TemplateCatalogGenerationTests {

    private func plan(_ template: CatalogTemplate, _ tier: CatalogTier) -> CatalogWorkoutPlan? {
        CatalogWorkoutBuilder.strengthPlan(template: template, tier: tier)
    }

    /// Every blueprint id must resolve against the catalog. A typo would
    /// otherwise ship a workout silently missing an exercise.
    @Test func everyBlueprintIDResolves() {
        for template in CatalogTemplate.allCases {
            for tier in CatalogTier.allCases {
                let ids = CatalogSessionBlueprints.exerciseIDs(for: template, tier: tier)
                for id in ids {
                    #expect(GymExerciseCatalog.byID[id] != nil,
                            "\(template) \(tier) references unknown exercise \(id)")
                }
                #expect(plan(template, tier) != nil, "\(template) \(tier) produced no plan")
            }
        }
        for tier in YogaMobilityTier.allCases {
            for id in CatalogSessionBlueprints.exerciseIDs(for: tier) {
                #expect(GymExerciseCatalog.byID[id] != nil, "\(tier) references unknown exercise \(id)")
            }
            #expect(CatalogWorkoutBuilder.yogaPlan(tier: tier) != nil, "\(tier) produced no plan")
        }
    }

    /// No session may repeat an exercise, and no session may spend more than
    /// two of its slots on one movement pattern — that's what produced a
    /// "Legs — Advanced" carrying two different calf raises and a "Push —
    /// Advanced" with three curl variations.
    ///
    /// Two is the ceiling rather than one because a compound plus its isolation
    /// is real programming: a flat press and an incline press, or dips followed
    /// by skullcrushers, are not the same exercise twice. Conditioning work is
    /// exempt — a HIIT circuit is four conditioning movements by design.
    @Test func noSessionRepeatsAnExerciseOrOverloadsAPattern() {
        for template in CatalogTemplate.allCases {
            for tier in CatalogTier.allCases {
                guard let exercises = plan(template, tier)?.exercises else { continue }
                let ids = exercises.map(\.id)
                #expect(Set(ids).count == ids.count, "\(template) \(tier) repeats an exercise")

                var tally: [String: Int] = [:]
                for exercise in exercises where exercise.role != .conditioning {
                    tally[String(describing: exercise.pattern), default: 0] += 1
                }
                for (pattern, count) in tally {
                    #expect(count <= 2,
                            "\(template) \(tier) spends \(count) slots on \(pattern)")
                }
            }
        }
    }

    /// A strength session has to start with a real compound. "Push — Advanced"
    /// used to open with a cable crossover and never press anything.
    @Test func everyStrengthSessionIsAnchoredByACompound() {
        let strengthTemplates: [CatalogTemplate] = [.push, .pull, .leg, .fullBodyA, .fullBodyB, .upper]
        for template in strengthTemplates {
            for tier in CatalogTier.allCases {
                guard let exercises = plan(template, tier)?.exercises else { continue }
                #expect(exercises.first?.role == .primary,
                        "\(template) \(tier) opens with \(exercises.first?.name ?? "nothing"), not a compound")
                let compounds = exercises.filter { $0.role <= .secondary }
                #expect(compounds.count >= 2,
                        "\(template) \(tier) has only \(compounds.count) compound movement(s)")
            }
        }
    }

    /// Compounds first, accessory and isolation work after — the order you'd
    /// actually train in, because the heavy lifts are the ones that need you
    /// fresh. The order *within* the compounds is a deliberate design choice
    /// per session (a full-body day alternates squat → press → pull), so this
    /// only asserts the split, not a total ordering.
    @Test func compoundsComeBeforeIsolationWork() {
        for template in CatalogTemplate.allCases {
            for tier in CatalogTier.allCases {
                guard let exercises = plan(template, tier)?.exercises else { continue }
                let lastCompound = exercises.lastIndex { $0.role <= .secondary }
                let firstAccessory = exercises.firstIndex { $0.role > .secondary && $0.role != .conditioning }
                if let lastCompound, let firstAccessory {
                    #expect(lastCompound < firstAccessory,
                            "\(template) \(tier) puts isolation work before a compound: \(exercises.map(\.name))")
                }
            }
        }
    }

    /// A push day must actually press and a pull day must actually pull — the
    /// bug that produced a "Pull — Beginner" of Superman and two curls.
    @Test func splitSessionsTrainTheirOwnBucket() {
        for tier in CatalogTier.allCases {
            let push = plan(.push, tier)?.exercises ?? []
            #expect(push.allSatisfy { $0.bucket == .push },
                    "Push \(tier) contains non-push work: \(push.filter { $0.bucket != .push }.map(\.name))")
            #expect(push.contains { $0.pattern == .horizontalPress || $0.pattern == .verticalPress },
                    "Push \(tier) has no pressing movement")

            let pull = plan(.pull, tier)?.exercises ?? []
            #expect(pull.allSatisfy { $0.bucket == .pull },
                    "Pull \(tier) contains non-pull work: \(pull.filter { $0.bucket != .pull }.map(\.name))")
            #expect(pull.contains { $0.pattern == .horizontalPull || $0.pattern == .verticalPull },
                    "Pull \(tier) has no pulling movement")

            let legs = plan(.leg, tier)?.exercises ?? []
            #expect(legs.allSatisfy { $0.bucket == .legs }, "Legs \(tier) contains non-leg work")
            #expect(legs.contains { $0.pattern == .squat }, "Legs \(tier) has no squatting movement")
        }
        // Legs — Intermediate and Advanced should hinge as well as squat.
        for tier in [CatalogTier.intermediate, .advanced] {
            #expect(plan(.leg, tier)?.exercises.contains { $0.pattern == .hinge } == true,
                    "Legs \(tier) has no hip hinge")
        }
    }

    /// A full-body session covers the body: a squat or hinge, a press and a pull.
    @Test func fullBodySessionsCoverTheMajorPatterns() {
        for template in [CatalogTemplate.fullBodyA, .fullBodyB] {
            for tier in CatalogTier.allCases {
                let exercises = plan(template, tier)?.exercises ?? []
                #expect(exercises.contains { $0.pattern == .squat || $0.pattern == .hinge },
                        "\(template) \(tier) has no squat or hinge")
                #expect(exercises.contains { $0.pattern == .horizontalPress || $0.pattern == .verticalPress },
                        "\(template) \(tier) has no press")
                #expect(exercises.contains { $0.pattern == .horizontalPull || $0.pattern == .verticalPull },
                        "\(template) \(tier) has no pull")
            }
        }
    }

    /// An upper-body session must cover chest, back and shoulders — not just
    /// whichever group happened to sort first.
    @Test func upperBodySessionsCoverChestBackAndShoulders() {
        for tier in CatalogTier.allCases {
            let groups = Set(plan(.upper, tier)?.exercises.map(\.muscleGroup) ?? [])
            #expect(groups.contains(WorkoutCategory.chest.rawValue), "Upper \(tier) skips chest")
            #expect(groups.contains(WorkoutCategory.back.rawValue), "Upper \(tier) skips back")
            #expect(groups.contains(WorkoutCategory.shoulders.rawValue), "Upper \(tier) skips shoulders")
        }
    }

    /// The bodyweight/core/cardio templates promise "no equipment". They must
    /// use nothing beyond a mat or a jump rope — a back extension needs a
    /// roman chair and has no business in a living-room circuit.
    @Test func bodyweightTemplatesUseNoRealEquipment() {
        for template in CatalogTemplate.allCases where template.requiresBodyweightOnly {
            for tier in CatalogTier.allCases {
                for exercise in plan(template, tier)?.exercises ?? [] {
                    let extra = Set(exercise.equipment)
                        .subtracting(CatalogTemplate.bodyweightFriendlyEquipment)
                    #expect(extra.isEmpty,
                            "\(template) \(tier) needs equipment for \(exercise.name)")
                }
            }
        }
    }

    /// A tier must not program movements above its technical level, and each
    /// tier should be harder than the one below it.
    @Test func tiersRespectTheirDifficultyCeiling() {
        for template in CatalogTemplate.allCases {
            var previousAverage = 0.0
            for tier in CatalogTier.allCases {
                let exercises = plan(template, tier)?.exercises ?? []
                for exercise in exercises {
                    #expect(exercise.difficultyInt <= tier.maxDifficulty,
                            "\(template) \(tier) programs \(exercise.name) (difficulty \(exercise.difficultyInt))")
                }
                let average = Double(exercises.map(\.difficultyInt).reduce(0, +)) / Double(max(exercises.count, 1))
                #expect(average >= previousAverage,
                        "\(template) \(tier) is easier than the tier below it")
                previousAverage = average
            }
        }
    }

    /// Exercise count and session length must both grow with the tier.
    @Test func higherTiersAreLongerSessions() {
        for template in CatalogTemplate.allCases {
            let beginner = plan(template, .beginner)
            let advanced = plan(template, .advanced)
            #expect((beginner?.exercises.count ?? 0) >= 4, "\(template) beginner is too thin")
            #expect((advanced?.exercises.count ?? 0) > (beginner?.exercises.count ?? 0),
                    "\(template) advanced isn't bigger than beginner")
            #expect((advanced?.durationMinutes ?? 0) > (beginner?.durationMinutes ?? 0),
                    "\(template) advanced isn't longer than beginner")
        }
    }

    /// Durations have to be believable: six barbell exercises for four sets is
    /// an hour, not the flat 36 minutes the old `count × 6` formula produced.
    @Test func durationsAreRealistic() {
        for template in CatalogTemplate.allCases {
            for tier in CatalogTier.allCases {
                guard let plan = plan(template, tier) else { continue }
                #expect((15...120).contains(plan.durationMinutes),
                        "\(template) \(tier) claims \(plan.durationMinutes) min")
            }
        }
        // A six-exercise, four-set barbell session is a real hour of training.
        #expect((plan(.leg, .advanced)?.durationMinutes ?? 0) >= 55)
    }

    /// Heavy strength work runs as straight sets; only conditioning circuits.
    @Test func onlyConditioningTemplatesAreCircuits() {
        #expect(CatalogWorkoutBuilder.strengthPlan(template: .leg, tier: .advanced)?.straightSets == true)
        #expect(CatalogWorkoutBuilder.strengthPlan(template: .cardioHIIT, tier: .beginner)?.straightSets == false)
        #expect(CatalogWorkoutBuilder.strengthPlan(template: .bodyweightCircuit, tier: .beginner)?.straightSets == false)
    }

    /// The yoga flows and the mobility routine must be distinct sessions, and
    /// the mobility one has to actually be mobility work.
    @Test func yogaAndMobilityTiersAreDistinct() {
        let short = Set(CatalogSessionBlueprints.exerciseIDs(for: .short))
        let full = Set(CatalogSessionBlueprints.exerciseIDs(for: .full))
        let mobility = Set(CatalogSessionBlueprints.exerciseIDs(for: .mobility))

        #expect(short.isSubset(of: full), "The short flow should be a subset of the full one")
        #expect(full.count > short.count)
        #expect(mobility.intersection(full).count <= 1, "Mobility duplicates the yoga flow")

        for id in mobility {
            #expect(GymExerciseCatalog.byID[id]?.role == .mobility, "\(id) isn't mobility work")
        }
        #expect(CatalogWorkoutBuilder.yogaPlan(tier: .mobility)?.muscleGroup
                == WorkoutCategory.mobilityFlexibility.rawValue)
    }

    /// Catalog generation must be reproducible across devices/relaunches — no
    /// `Date()` dependency, unlike the live "For You" generator.
    @Test func strengthPlanGenerationIsDeterministic() {
        for template in CatalogTemplate.allCases {
            for tier in CatalogTier.allCases {
                let first = plan(template, tier)
                let second = plan(template, tier)
                #expect(first?.exercises.map(\.id) == second?.exercises.map(\.id),
                        "\(template) \(tier) picked different exercises on repeat generation")
            }
        }
    }

    /// Workout ids are derived from `rawValue` + tier and are permanent —
    /// changing one orphans every install's seeded content.
    @Test func templateRawValuesAreStable() {
        #expect(Set(CatalogTemplate.allCases.map(\.rawValue)) ==
                ["push", "pull", "leg", "fullBodyA", "fullBodyB", "upper",
                 "bodyweightCircuit", "core", "cardioHIIT"])
        #expect(Set(YogaMobilityTier.allCases.map(\.nameKeyComponent)) == ["Short", "Full", "Mobility"])
    }
}

// MARK: - Template catalog seeding (SwiftData round-trip)

@Suite("Template catalog seeding")
@MainActor
struct TemplateCatalogSeedingTests {

    /// In-memory SwiftData context mirroring the app's schema.
    private func makeContext() throws -> ModelContext {
        let container = try ModelContainer(
            for: Exercise.self, Workout.self, Plan.self, FinishedWorkout.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        )
        return ModelContext(container)
    }

    /// 9 templates × 3 tiers + 3 yoga/mobility flows = 30 workouts, and 12
    /// plans. Re-seeding must be a no-op — `seedTemplateCatalog` reconciles as
    /// well as inserts, and it runs on every launch path, so a second call
    /// must not duplicate anything.
    @Test func seedsExpectedCountAndIsIdempotent() throws {
        let expectedWorkouts = CatalogTemplate.allCases.count * CatalogTier.allCases.count
            + YogaMobilityTier.allCases.count
        let ctx = try makeContext()
        let first = seedTemplateCatalog(modelContext: ctx, existingExercises: [])
        #expect(first.workouts.count == expectedWorkouts)
        #expect(first.plans.count == 12)

        let existingExercises = (try? ctx.fetch(FetchDescriptor<Exercise>())) ?? []
        let second = seedTemplateCatalog(modelContext: ctx, existingExercises: existingExercises)
        #expect(second.workouts.count == expectedWorkouts)
        #expect(second.plans.count == 12)

        #expect(try ctx.fetch(FetchDescriptor<Workout>()).count == expectedWorkouts)
        #expect(try ctx.fetch(FetchDescriptor<Plan>()).count == 12)
        // Reconciling must reuse the exercise rows, not insert a second copy
        // of every movement it touches.
        let exerciseIDs = try ctx.fetch(FetchDescriptor<Exercise>()).map(\.id)
        #expect(Set(exerciseIDs).count == exerciseIDs.count, "re-seeding duplicated exercises")
    }

    /// Every preset runs for its weeks: as many sessions as its schedule
    /// says, its workouts in turn (or climbing its levels), each workout
    /// linked to the plan once — and a second launch keeps the progress.
    @Test func presetPlansRunForWeeks() throws {
        let ctx = try makeContext()
        let plans = seedTemplateCatalog(modelContext: ctx, existingExercises: []).plans
        #expect(Set(plans.map(\.id)) == Set(PresetPlanSchedule.lengths.keys))
        for plan in plans {
            let length = try #require(PresetPlanSchedule.lengths[plan.id])
            let sequence = plan.workoutsSequenceIDs
            #expect(sequence.count == length.sessions, "\(plan.id): \(sequence.count) sessions")
            #expect(sequence.count >= 12, "\(plan.id) is too short to be a training block")
            for workout in plan.workouts ?? [] {
                #expect(workout.plan?.filter { $0.id == plan.id }.count == 1, "\(plan.id) linked twice to \(workout.id)")
            }
        }
        let starter = try #require(plans.first { $0.id == "seed-plan-full-body-starter" })
        let distinct = Array(starter.workoutsSequenceIDs.prefix(2))
        #expect(distinct[0] != distinct[1])
        #expect(starter.workoutsSequenceIDs.enumerated().allSatisfy { $0.element == distinct[$0.offset % 2] },
                "Full body should alternate A and B")
        // The progression plans climb: each level for two weeks, in order.
        let core = try #require(plans.first { $0.id == "seed-plan-core-progression" })
        let levels = core.workoutsSequenceIDs.reduce(into: [String]()) { if $0.last != $1 { $0.append($1) } }
        #expect(levels.count == 3)
        #expect(PresetPlanSchedule.week(ofSession: 6, planID: core.id) == 3)

        // Progress survives the next launch's reconcile.
        starter.finishedWorkoutsSequence = Array(starter.workoutsSequenceIDs.prefix(5))
        let existing = (try? ctx.fetch(FetchDescriptor<Exercise>())) ?? []
        _ = seedTemplateCatalog(modelContext: ctx, existingExercises: existing)
        #expect(starter.finishedWorkoutsSequence.count == 5)
        #expect(starter.firstIncompleteSlot() == 5)
    }

    /// The plan screen scrolls to the next session once it's past the first
    /// two, and not at all when every session is done.
    @Test func planScreenScrollsToTheNextSession() {
        let row = { (done: Int, total: Int) -> [PlanWorkoutRowState] in
            (0..<total).map { $0 < done ? .completed : $0 == done ? .current : .upcoming }
        }
        #expect(PlanPreview.scrollTarget(for: row(0, 24)) == nil)
        #expect(PlanPreview.scrollTarget(for: row(1, 24)) == nil)
        #expect(PlanPreview.scrollTarget(for: row(2, 24)) == 2)
        #expect(PlanPreview.scrollTarget(for: row(17, 24)) == 17)
        #expect(PlanPreview.scrollTarget(for: row(24, 24)) == nil)
    }

    /// Updating the app moves a preset that still has the sequence the app
    /// shipped onto its weeks, but leaves one the user edited alone.
    @Test func updateKeepsEditedPresetSequences() throws {
        let ctx = try makeContext()
        let plans = seedTemplateCatalog(modelContext: ctx, existingExercises: []).plans
        let starter = try #require(plans.first { $0.id == "seed-plan-full-body-starter" })
        let cycle = Array(starter.workoutsSequenceIDs.prefix(2))
        let ppl = try #require(plans.first { $0.id == "seed-plan-ppl-beginner" })
        let edited = Array(ppl.workoutsSequenceIDs.prefix(3).reversed()) + [cycle[0]]

        starter.workoutsSequenceIDs = cycle          // as the previous version shipped it
        starter.finishedWorkoutsSequence = cycle
        ppl.workoutsSequenceIDs = edited             // changed in the plan editor
        let existing = (try? ctx.fetch(FetchDescriptor<Exercise>())) ?? []
        _ = seedTemplateCatalog(modelContext: ctx, existingExercises: existing)

        #expect(starter.workoutsSequenceIDs.count == 24)
        #expect(starter.firstIncompleteSlot() == 2, "the two sessions done stay done")
        #expect(ppl.workoutsSequenceIDs == edited)
    }

    /// Settings → Restore brings the presets back to how the app ships them
    /// without deleting anything: a saved plan keeps its bookmark, progress
    /// and reminders, a custom plan keeps the preset it uses, and the user's
    /// own exercises survive even when no workout uses them yet.
    @Test func restoreResetsPresetsAndKeepsUserState() throws {
        let ctx = try makeContext()
        let plans = seedTemplateCatalog(modelContext: ctx, existingExercises: []).plans
        let workoutCount = try ctx.fetch(FetchDescriptor<Workout>()).count
        let starter = try #require(plans.first { $0.id == "seed-plan-full-body-starter" })
        let ppl = try #require(plans.first { $0.id == "seed-plan-ppl-beginner" })
        let shippedPPL = ppl.workoutsSequenceIDs

        // A saved preset plan in progress, with a reminder.
        let reminder = ["Monday": Date(timeIntervalSince1970: 1_800_000_000)]
        starter.isSaved = true
        starter.finishedWorkoutsSequence = Array(starter.workoutsSequenceIDs.prefix(5))
        starter.interval = reminder
        starter.intervalType = "weekly"
        // A preset sequence edited in the plan editor.
        ppl.workoutsSequenceIDs = Array(shippedPPL.prefix(3).reversed())
        // A custom plan built on a preset workout.
        let presetWorkout = try #require(try ctx.fetch(FetchDescriptor<Workout>()).first { $0.id == shippedPPL[0] })
        let custom = Plan(goal: 100, infoText: "", muscleGroup: 2, name: "Mine", interval: [:], intervalType: "",
                          isUserGenerated: true, workoutsSequenceIDs: [presetWorkout.id])
        ctx.insert(custom)
        presetWorkout.plan?.append(custom)
        // The user's own exercise, not in any workout yet.
        ctx.insert(Exercise(id: "mine", difficultyInt: 2, equipment: [], muscleGroup: 7, name: "My Press"))
        // A preset workout the user deleted.
        let deletedID = starter.workoutsSequenceIDs[1]
        let deleted = try #require(try ctx.fetch(FetchDescriptor<Workout>()).first { $0.id == deletedID })
        ctx.delete(deleted)
        try ctx.save()

        restorePresetContent(modelContext: ctx)

        #expect(starter.isSaved)
        #expect(starter.firstIncompleteSlot() == 5, "progress survives the restore")
        #expect(starter.interval == reminder)
        #expect(starter.intervalType == "weekly")
        #expect(ppl.workoutsSequenceIDs == shippedPPL, "an edited preset returns to the shipped sequence")
        #expect(custom.workouts?.contains { $0.id == presetWorkout.id } == true)
        #expect(try ctx.fetch(FetchDescriptor<Exercise>()).contains { $0.id == "mine" })
        let workouts = try ctx.fetch(FetchDescriptor<Workout>())
        #expect(workouts.count == workoutCount, "the deleted preset is back, nothing duplicated")
        #expect(workouts.contains { $0.id == deletedID })
        #expect(try ctx.fetch(FetchDescriptor<Plan>()).count == 13)
        let exerciseIDs = try ctx.fetch(FetchDescriptor<Exercise>()).map(\.id)
        #expect(Set(exerciseIDs).count == exerciseIDs.count, "restore duplicated exercises")
        // Every catalog movement is in the library again.
        #expect(Set(GymExerciseCatalog.all.map(\.id)).isSubset(of: Set(exerciseIDs)))
    }

    /// Re-seeding over content that has drifted must pull it back to the
    /// blueprint — the whole reason `seedTemplateCatalog` reconciles instead of
    /// only inserting. Without this, a fixed workout would only ever reach
    /// users installing the app for the first time.
    @Test func reseedingRepairsDriftedPresetContent() throws {
        let ctx = try makeContext()
        let first = seedTemplateCatalog(modelContext: ctx, existingExercises: [])

        guard let workout = first.workouts.first(where: { $0.id == "seed-workout-push-advanced" }) else {
            Issue.record("Push — Advanced missing from the seeded catalog")
            return
        }
        let blueprintIDs = workout.exercisesSequenceID
        workout.name = "Something Else"
        workout.duration = 3
        workout.isHidden = true
        workout.exercisesSequenceID = ["seed-exercise-bicep-curl"]

        let existingExercises = (try? ctx.fetch(FetchDescriptor<Exercise>())) ?? []
        seedTemplateCatalog(modelContext: ctx, existingExercises: existingExercises)

        #expect(workout.name == "Push — Advanced")
        #expect(workout.duration > 3)
        #expect(workout.isHidden == false)
        #expect(workout.exercisesSequenceID == blueprintIDs)
    }

    /// A built-in name's level isn't shown — it has its own place — while the
    /// stored name, the key the deduplication groups by, keeps it. Your own
    /// workout's name is shown as typed.
    @Test func catalogNamesShowWithoutTheirLevel() {
        #expect(CatalogName.withoutLevel("Push — Advanced") == "Push")
        #expect(CatalogName.withoutLevel("Push Pull Legs — Beginner") == "Push Pull Legs")
        #expect(CatalogName.withoutLevel("Yoga Flow — Short") == nil)
        let preset = Workout(id: "p", infoText: "", isUserGenerated: false, muscleGroup: 7, setLength: 4, straightSets: true,
                             difficultyInt: 3, name: "Push — Advanced", duration: 60, exercisesSequenceID: [],
                             finishedExercisesSequence: [], workoutActivityType: 50, workoutSessionLocation: 2)
        #expect(preset.displayName == "Push")
        #expect(preset.name == "Push — Advanced")
        // The watch's row shows the level next to the exercise count.
        #expect(WatchWorkoutSummary(workout: preset).name == "Push")
        #expect(WatchWorkoutSummary(workout: preset).level == DifficultyLevel.advanced.name)
        let mine = Workout(id: "m", infoText: "", isUserGenerated: true, muscleGroup: 7, setLength: 4, straightSets: true,
                           difficultyInt: 3, name: "Leg day — Advanced", duration: 60, exercisesSequenceID: [],
                           finishedExercisesSequence: [], workoutActivityType: 50, workoutSessionLocation: 2)
        #expect(mine.displayName == "Leg day — Advanced")
        #expect(WatchWorkoutSummary(workout: mine).level == nil)
    }

    /// A preset workout must never ship with an exercise list that disagrees
    /// with the order the session is meant to be trained in — several views
    /// read `exercisesSequenceID` rather than the relationship.
    @Test func seededWorkoutSequencesMatchTheirExercises() throws {
        let ctx = try makeContext()
        let result = seedTemplateCatalog(modelContext: ctx, existingExercises: [])
        for workout in result.workouts where !workout.isUserGenerated {
            let sequence = workout.exercisesSequenceID
            #expect(!sequence.isEmpty, "\(workout.name) has no exercises")
            #expect(Set(sequence) == Set(workout.exercises?.map(\.id) ?? []),
                    "\(workout.name)'s sequence disagrees with its exercise relationship")
        }
    }

    /// Every seeded plan's `workoutsSequenceIDs` must resolve to workouts that
    /// actually exist and belong to it — the id array is what plan-progress UI
    /// reads directly (`PlanPreview`, `PlansView`, `PlansCards`).
    @Test func everyPlansWorkoutSequenceResolves() throws {
        let ctx = try makeContext()
        let result = seedTemplateCatalog(modelContext: ctx, existingExercises: [])
        let workoutByID = Dictionary(uniqueKeysWithValues: result.workouts.map { ($0.id, $0) })

        for plan in result.plans {
            #expect(!plan.workoutsSequenceIDs.isEmpty, "\(plan.name) has no workouts")
            for id in plan.workoutsSequenceIDs {
                #expect(workoutByID[id] != nil, "\(plan.name) references missing workout \(id)")
            }
        }
    }
}

// MARK: - Plan progress

@Suite("Plan progress")
struct PlanProgressTests {

    @Test func firstIncompleteWorkoutIDSkipsCompletedSlots() {
        let plan = Plan(goal: PlanGoal.muscleBuilding.rawValue, infoText: "", muscleGroup: 1, name: "T",
                        interval: [:], intervalType: "", workoutsSequenceIDs: ["a", "b", "c"],
                        finishedWorkoutsSequence: ["a"])
        #expect(plan.firstIncompleteWorkoutID() == "b")
    }

    @Test func firstIncompleteWorkoutIDIsNilWhenAllComplete() {
        let plan = Plan(goal: PlanGoal.muscleBuilding.rawValue, infoText: "", muscleGroup: 1, name: "T",
                        interval: [:], intervalType: "", workoutsSequenceIDs: ["a", "b"],
                        finishedWorkoutsSequence: ["a", "b"])
        #expect(plan.firstIncompleteWorkoutID() == nil)
    }

    @Test func firstIncompleteWorkoutIDSkipsDeletedWorkouts() {
        let plan = Plan(goal: PlanGoal.muscleBuilding.rawValue, infoText: "", muscleGroup: 1, name: "T",
                        interval: [:], intervalType: "", workoutsSequenceIDs: ["a", "b", "c"],
                        finishedWorkoutsSequence: ["a"])
        #expect(plan.firstIncompleteWorkoutID(existingIDs: ["a", "c"]) == "c")
    }

    @Test func watchCompletionAdvancesOnlyPlansWhereItIsNext() {
        let mine = Plan(goal: PlanGoal.muscleBuilding.rawValue, infoText: "", muscleGroup: 1, name: "Mine",
                        interval: [:], intervalType: "", isUserGenerated: true,
                        workoutsSequenceIDs: ["a", "b"], finishedWorkoutsSequence: [])
        let notNext = Plan(goal: PlanGoal.muscleBuilding.rawValue, infoText: "", muscleGroup: 1, name: "Other",
                           interval: [:], intervalType: "", isUserGenerated: true,
                           workoutsSequenceIDs: ["b", "a"], finishedWorkoutsSequence: [])
        let preset = Plan(goal: PlanGoal.muscleBuilding.rawValue, infoText: "", muscleGroup: 1, name: "Preset",
                          interval: [:], intervalType: "", workoutsSequenceIDs: ["a"], finishedWorkoutsSequence: [])

        let updated = Plan.recordCompletion(ofWorkoutID: "a", in: [mine, notNext, preset])

        #expect(updated.map(\.name) == ["Mine"])
        #expect(mine.finishedWorkoutsSequence == ["a"])
        #expect(mine.firstIncompleteWorkoutID() == "b")
        #expect(notNext.finishedWorkoutsSequence.isEmpty)   // "a" isn't its next workout
        #expect(preset.finishedWorkoutsSequence.isEmpty)    // not the user's plan
    }

    @Test func repeatedWorkoutIsDoneOncePerCompletion() {
        let plan = Plan(goal: PlanGoal.muscleBuilding.rawValue, infoText: "", muscleGroup: 1, name: "T",
                        interval: [:], intervalType: "", isUserGenerated: true,
                        workoutsSequenceIDs: ["a", "b", "a"], finishedWorkoutsSequence: [])

        Plan.recordCompletion(ofWorkoutID: "a", in: [plan])
        #expect(plan.completedSlots == [true, false, false])   // only the first "a"
        #expect(plan.firstIncompleteWorkoutID() == "b")

        Plan.recordCompletion(ofWorkoutID: "b", in: [plan])
        #expect(plan.firstIncompleteSlot() == 2)
        #expect(plan.firstIncompleteWorkoutID() == "a")

        Plan.recordCompletion(ofWorkoutID: "a", in: [plan])
        #expect(plan.completedSlots == [true, true, true])
        #expect(plan.firstIncompleteWorkoutID() == nil)

        plan.undoCompletion(ofWorkoutID: "a")
        #expect(plan.completedSlots == [true, true, false])
    }

    @Test func undoCompletionRemovesOnlyTheLatestEntry() {
        let plan = Plan(goal: PlanGoal.muscleBuilding.rawValue, infoText: "", muscleGroup: 1, name: "T",
                        interval: [:], intervalType: "", isUserGenerated: true,
                        workoutsSequenceIDs: ["a", "b", "a"], finishedWorkoutsSequence: ["a", "b"])
        plan.undoCompletion(ofWorkoutID: "b")
        #expect(plan.finishedWorkoutsSequence == ["a"])
        plan.undoCompletion(ofWorkoutID: "x")   // not recorded: no change
        #expect(plan.finishedWorkoutsSequence == ["a"])
    }

    @Test func removeWorkoutIDDropsSequenceAndProgress() {
        let plan = Plan(goal: PlanGoal.muscleBuilding.rawValue, infoText: "", muscleGroup: 1, name: "T",
                        interval: [:], intervalType: "", workoutsSequenceIDs: ["a", "b", "c"],
                        finishedWorkoutsSequence: ["a", "b"])
        plan.removeWorkoutID("b")
        #expect(plan.workoutsSequenceIDs == ["a", "c"])
        #expect(plan.finishedWorkoutsSequence == ["a"])
        #expect(plan.firstIncompleteWorkoutID() == "c")
    }
}

// MARK: - Watch workout library

@Suite("Watch workout library")
struct WatchLibraryTests {

    private func workout(_ id: String, mine: Bool = false, saved: Bool = false, hidden: Bool = false,
                         group: Int = 1, activity: HKWorkoutActivityType = .functionalStrengthTraining) -> Workout {
        let workout = Workout(id: id, infoText: "", isUserGenerated: mine, muscleGroup: group,
                              setLength: 3, straightSets: false, difficultyInt: 2, name: id, duration: 20,
                              exercisesSequenceID: ["e1", "e2"], finishedExercisesSequence: [],
                              workoutActivityType: Int(activity.rawValue),
                              workoutSessionLocation: HKWorkoutSessionLocationType.indoor.rawValue)
        workout.isSaved = saved   // `Workout.init` ignores its `isSaved` argument
        workout.isHidden = hidden
        return workout
    }

    private func plan(_ name: String, ids: [String], done: [String] = []) -> Plan {
        Plan(goal: PlanGoal.muscleBuilding.rawValue, infoText: "", muscleGroup: 1, name: name,
             interval: [:], intervalType: "", isUserGenerated: true,
             workoutsSequenceIDs: ids, finishedWorkoutsSequence: done)
    }

    @Test func planShowsItsNextWorkoutAndItsWorkoutsStayOutOfOwn() {
        let workouts = [workout("p1", mine: true), workout("p2", mine: true), workout("solo", mine: true)]
        let library = WatchLibrary.make(workouts: workouts, plans: [plan("Plan", ids: ["p1", "p2"], done: ["p1"])])

        #expect(library.plans.count == 1)
        #expect(library.plans.first?.next.id == "p2")
        #expect(library.plans.first?.done == 1)
        #expect(library.plans.first?.total == 2)
        #expect(library.own.map(\.id) == ["solo"])
    }

    @Test func finishedPlanIsNotListed() {
        let library = WatchLibrary.make(workouts: [workout("p1", mine: true)],
                                        plans: [plan("Plan", ids: ["p1"], done: ["p1"])])
        #expect(library.plans.isEmpty)
    }

    @Test func catalogTakesSavedFirstThenOnePerShelf() {
        let workouts = [
            workout("legs1", group: 5), workout("legs2", group: 5),
            workout("upper", group: 2),
            workout("hiit", group: 9),
            workout("run", group: 9, activity: .running),
            workout("yoga", group: 11),
            workout("savedCore", saved: true, group: 6),
            workout("hidden", hidden: true, group: 2),
            workout("mine", mine: true, group: 2),
        ]
        let library = WatchLibrary.make(workouts: workouts, plans: [])

        #expect(library.catalog.map(\.id) == ["savedCore", "upper", "legs1", "hiit", "run", "yoga"])
        #expect(library.catalog.count <= WatchLibrary.maxCatalog)
    }

    @Test func catalogSkipsAPlansNextWorkout() {
        let workouts = [workout("upperA", group: 2), workout("upperB", group: 2)]
        let saved = Plan(goal: PlanGoal.muscleBuilding.rawValue, infoText: "", muscleGroup: 1, name: "Preset",
                         interval: [:], intervalType: "", workoutsSequenceIDs: ["upperA"])
        saved.isSaved = true   // `Plan.init` ignores its `isSaved` argument
        let library = WatchLibrary.make(workouts: workouts, plans: [saved])

        #expect(library.plans.first?.next.id == "upperA")
        #expect(library.catalog.map(\.id) == ["upperB"])
    }

    @Test func libraryRoundTripsThroughJSON() throws {
        let library = WatchLibrary.make(workouts: [workout("p1", mine: true), workout("upper", group: 2)],
                                        plans: [plan("Plan", ids: ["p1"])],
                                        now: Date(timeIntervalSince1970: 1_000))
        let decoded = try JSONDecoder().decode(WatchLibrary.self, from: JSONEncoder().encode(library))
        #expect(decoded == library)
    }
}

// MARK: - Weekly goals

@Suite("Weekly goals")
struct WeeklyGoalsTests {

    private func finished(daysAgo: Int, workoutType: HKWorkoutActivityType, now: Date) -> FinishedWorkout {
        let end = Calendar.current.date(byAdding: .day, value: -daysAgo, to: now) ?? now
        return FinishedWorkout(endDate: end, name: "T", startDate: end.addingTimeInterval(-1800),
                               muscleGroup: 1, workoutType: Int(workoutType.rawValue), exercisesSequenceID: [])
    }

    @Test func categoryMatchesExpectedActivityTypes() {
        let run = FinishedWorkout(endDate: .now, name: "R", startDate: .now, muscleGroup: 1,
                                  workoutType: Int(HKWorkoutActivityType.running.rawValue), exercisesSequenceID: [])
        let strength = FinishedWorkout(endDate: .now, name: "S", startDate: .now, muscleGroup: 1,
                                       workoutType: Int(HKWorkoutActivityType.traditionalStrengthTraining.rawValue), exercisesSequenceID: [])
        #expect(GoalCategory.running.matches(run))
        #expect(!GoalCategory.gym.matches(run))
        #expect(GoalCategory.gym.matches(strength))
        #expect(!GoalCategory.running.matches(strength))
    }

    /// A workout saved as the wrong sport (a swim the watch reported as
    /// strength training) can be changed to any sport, which then decides
    /// its goal; only one "Strength Training" is offered.
    @Test func workoutTypeChoices() {
        for current in [HKWorkoutActivityType.functionalStrengthTraining, .traditionalStrengthTraining, .swimming] {
            let (popular, others) = HKWorkoutActivityType.pickerSections(current: current)
            let all = popular + others
            #expect(all.contains(current), "\(current.rawValue) missing")
            #expect(Set(all).count == all.count, "a type is listed twice")
            #expect(all.filter { $0 == .functionalStrengthTraining || $0 == .traditionalStrengthTraining }.count == 1)
            #expect(all.contains(.swimming) && all.contains(.yoga))
        }
        #expect(HKWorkoutActivityType.pickerSections(current: .functionalStrengthTraining).popular.first == .functionalStrengthTraining)
        #expect(HKWorkoutActivityType.pickerSections(current: .swimming).popular.first == .traditionalStrengthTraining)
        // A type the app doesn't offer, recorded elsewhere, stays listed.
        #expect(HKWorkoutActivityType.pickerSections(current: .cardioDance).others.contains(.cardioDance))

        let swim = FinishedWorkout(endDate: .now, name: "Swim", startDate: .now, muscleGroup: 100,
                                   workoutType: Int(HKWorkoutActivityType.functionalStrengthTraining.rawValue), exercisesSequenceID: [])
        #expect(GoalCategory.gym.matches(swim))
        swim.workoutType = Int(HKWorkoutActivityType.swimming.rawValue)
        #expect(!GoalCategory.gym.matches(swim))
        #expect(GoalCategory.sport(.swimming).matches(swim))
    }

    /// A session from last week (or later) must not count toward this week's
    /// progress — otherwise a goal could look permanently met.
    @Test func completedThisWeekOnlyCountsCurrentWeek() {
        // Anchor "now" to a Wednesday so both a same-week and a >7-day-ago
        // session land unambiguously on opposite sides of the week boundary.
        var components = DateComponents()
        components.year = 2026; components.month = 1; components.weekday = 4 // Wed
        let now = Calendar.current.date(from: components) ?? .now

        let thisWeek = finished(daysAgo: 1, workoutType: .running, now: now)
        let lastWeek = finished(daysAgo: 10, workoutType: .running, now: now)
        #expect(completedThisWeek(.running, history: [thisWeek, lastWeek], now: now) == 1)
    }

    /// Rotates mostly easy runs with a hard one between them, so consecutive
    /// suggestions vary, but low readiness always forces an easy run.
    @Test func runningSessionRotatesByCompletedCount() {
        let ready = RecoveryEstimate(score: 85, band: .ready, factors: [], hasHealthData: true)
        let kinds = (0..<6).map { RunningSessionBuilder.nextSession(completedThisWeek: $0, recovery: ready).kind }
        #expect(kinds == [.easy, .intervals, .easy, .tempo, .easy, .easy])

        let rest = RecoveryEstimate(score: 30, band: .rest, factors: [], hasHealthData: true)
        #expect(RunningSessionBuilder.nextSession(completedThisWeek: 1, recovery: rest).kind == .easy)
    }

    /// Never two hard runs in a row, also across the wrap, and at most two
    /// of every five runs are hard.
    @Test func runningRotationIsMostlyEasy() {
        let rotation = RunningSessionBuilder.rotation
        for (index, kind) in rotation.enumerated() where kind != .easy {
            #expect(rotation[(index + 1) % rotation.count] == .easy)
        }
        #expect(rotation.filter { $0 != .easy }.count * 5 <= rotation.count * 2)
    }

    @Test func runningSessionDurationScalesWithReadiness() {
        let ready = RecoveryEstimate(score: 85, band: .ready, factors: [], hasHealthData: true)
        let moderate = RecoveryEstimate(score: 60, band: .moderate, factors: [], hasHealthData: true)
        let rest = RecoveryEstimate(score: 30, band: .rest, factors: [], hasHealthData: true)

        let readyDuration = RunningSessionBuilder.nextSession(completedThisWeek: 0, recovery: ready).durationMinutes
        let moderateDuration = RunningSessionBuilder.nextSession(completedThisWeek: 0, recovery: moderate).durationMinutes
        let restDuration = RunningSessionBuilder.nextSession(completedThisWeek: 0, recovery: rest).durationMinutes

        #expect(readyDuration > moderateDuration)
        #expect(moderateDuration > restDuration)
    }
}

// MARK: - Weekly goal reminders

/// Covers `GoalReminderPlanner`. Every test injects an explicit `Calendar`
/// with a pinned `firstWeekday` and `timeZone` — without that these assertions
/// would pass or fail depending on the CI runner's locale, and the whole point
/// of threading `calendar` through `completedThisWeek` was to make the
/// scheduler and the UI agree on where the week starts.
@Suite("Weekly goal reminders")
struct WeeklyGoalReminderTests {

    /// Monday-start, UTC — so "day 0 of the week" is unambiguous.
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.firstWeekday = 2 // Monday
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }

    /// 09:00 on Monday 2026-01-05 — a Monday well clear of any year boundary.
    private func monday(hour: Int = 9, calendar: Calendar) -> Date {
        var components = DateComponents()
        components.year = 2026; components.month = 1; components.day = 5
        components.hour = hour; components.minute = 0
        return calendar.date(from: components)!
    }

    private func finished(_ type: HKWorkoutActivityType, at date: Date) -> FinishedWorkout {
        FinishedWorkout(endDate: date, name: "T", startDate: date.addingTimeInterval(-1800),
                        muscleGroup: 1, workoutType: Int(type.rawValue), exercisesSequenceID: [])
    }

    private func plan(goals: [WeeklyGoal], history: [FinishedWorkout] = [], now: Date, hour: Int = 18) -> [PlannedReminder] {
        GoalReminderPlanner.plan(goals: goals, history: history, now: now,
                                 hour: hour, minute: 0, calendar: calendar)
    }

    // MARK: Opting out

    @Test func noRemindersWithoutGoals() {
        let now = monday(calendar: calendar)
        #expect(plan(goals: [], now: now).isEmpty)
    }

    /// Stepping a goal back down to 0 deletes it; it must not be treated as a
    /// target of zero that is trivially "met".
    @Test func zeroTargetIsTreatedAsNoGoal() {
        let now = monday(calendar: calendar)
        #expect(plan(goals: [WeeklyGoal(category: .gym, targetPerWeek: 0)], now: now).isEmpty)
    }

    // MARK: Silence when met

    @Test func onlyWeekStartRemainsOnceGoalsAreMet() {
        let now = monday(calendar: calendar)
        let history = [finished(.running, at: now.addingTimeInterval(-3600)),
                       finished(.running, at: now.addingTimeInterval(-7200))]
        let reminders = plan(goals: [WeeklyGoal(category: .running, targetPerWeek: 2)],
                             history: history, now: now)

        #expect(reminders.map(\.kind) == [.weekStart])
    }

    /// The kickoff repeats forever, which is what guarantees the app gets
    /// opened — and therefore rescheduled — at least once a week.
    @Test func weekStartReminderRepeats() {
        let now = monday(calendar: calendar)
        let reminders = plan(goals: [WeeklyGoal(category: .gym, targetPerWeek: 2)], now: now)
        let weekStart = reminders.first { $0.kind == .weekStart }

        #expect(weekStart?.repeats == true)
        #expect(reminders.filter { $0.repeats }.count == 1)
    }

    // MARK: Pace

    /// Monday 09:00, 2 gym sessions open, 7 usable 18:00 slots left (Monday's
    /// is still ahead). Slack is 5, so the nudge belongs on the 6th slot —
    /// Saturday, the last day on which skipping still leaves room — and
    /// emphatically not today, when there is no risk yet.
    @Test func paceNudgeLandsWhenSlackRunsOut() throws {
        let now = monday(calendar: calendar)
        let reminders = plan(goals: [WeeklyGoal(category: .gym, targetPerWeek: 2)], now: now)
        let pace = try #require(reminders.first { $0.kind == .pace })

        let dayIndex = calendar.dateComponents([.day],
                                               from: calendar.startOfDay(for: now),
                                               to: calendar.startOfDay(for: pace.fireDate)).day
        #expect(dayIndex == 5)
        #expect(calendar.component(.hour, from: pace.fireDate) == 18)
    }

    /// A user who is comfortably ahead of pace should not be interrupted at
    /// all — the pace nudge collapses into the final-day reminder.
    @Test func noSeparatePaceNudgeWhenOneSessionOpenAllWeek() {
        let now = monday(calendar: calendar)
        let reminders = plan(goals: [WeeklyGoal(category: .gym, targetPerWeek: 1)], now: now)

        #expect(!reminders.contains { $0.kind == .pace })
        #expect(reminders.contains { $0.kind == .lastChance })
    }

    /// With as many sessions left as days left, every remaining day counts —
    /// the nudge has to come at the next opportunity. Anchored to Tuesday so
    /// the slot doesn't collide with the Monday kickoff (see below).
    @Test func paceNudgeIsImmediateWhenNoSlackLeft() throws {
        let now = calendar.date(byAdding: .day, value: 1, to: monday(calendar: calendar))!
        let reminders = plan(goals: [WeeklyGoal(category: .gym, targetPerWeek: 6)], now: now)
        let pace = try #require(reminders.first { $0.kind == .pace })

        let dayIndex = calendar.dateComponents([.day],
                                               from: calendar.startOfDay(for: now),
                                               to: calendar.startOfDay(for: pace.fireDate)).day
        #expect(dayIndex == 0)
    }

    /// A pace nudge due on the first weekday at the reminder hour would fire
    /// alongside the repeating kickoff. One notification, not two.
    @Test func paceNudgeOnFirstWeekdayCollapsesIntoTheKickoff() {
        let now = monday(calendar: calendar)
        let reminders = plan(goals: [WeeklyGoal(category: .gym, targetPerWeek: 7)], now: now)

        #expect(!reminders.contains { $0.kind == .pace })
        #expect(reminders.contains { $0.kind == .weekStart })
    }

    // MARK: Last chance

    @Test func lastChanceLandsOnFinalDayOfWeek() throws {
        let now = monday(calendar: calendar)
        let reminders = plan(goals: [WeeklyGoal(category: .gym, targetPerWeek: 2)], now: now)
        let lastChance = try #require(reminders.first { $0.kind == .lastChance })

        // Monday-start week → Sunday is the final day.
        #expect(calendar.component(.weekday, from: lastChance.fireDate) == 1)
    }

    // MARK: Invariants

    @Test func oneShotRemindersAreAlwaysInTheFuture() {
        // Late on the final day, past the reminder hour: every remaining slot
        // for this week is gone.
        let now = calendar.date(byAdding: .day, value: 6, to: monday(hour: 20, calendar: calendar))!
        let reminders = plan(goals: [WeeklyGoal(category: .gym, targetPerWeek: 2)], now: now)

        for reminder in reminders where !reminder.repeats {
            #expect(reminder.fireDate > now)
        }
        #expect(!reminders.contains { $0.kind == .lastChance })
    }

    @Test func identifiersAreNamespacedAwayFromPlanReminders() {
        let now = monday(calendar: calendar)
        let reminders = plan(goals: [WeeklyGoal(category: .gym, targetPerWeek: 3)], now: now)

        #expect(!reminders.isEmpty)
        #expect(reminders.allSatisfy { $0.id.hasPrefix("goalreminder.") })
        // Plan reminders use bare UUIDs, so the namespaces cannot overlap.
        #expect(UUID().uuidString.hasPrefix("goalreminder.") == false)
    }

    @Test func staysWellUnderThePendingRequestLimit() {
        let now = monday(calendar: calendar)
        let reminders = plan(goals: [WeeklyGoal(category: .gym, targetPerWeek: 4),
                                     WeeklyGoal(category: .running, targetPerWeek: 3)],
                             now: now)
        #expect(reminders.count <= 3)
    }

    /// Guards against computing day offsets with `+ 86400`: in a week holding
    /// a DST transition that drifts the fire time by an hour.
    @Test func reminderHourSurvivesADaylightSavingTransition() {
        var berlin = Calendar(identifier: .gregorian)
        berlin.firstWeekday = 2
        berlin.timeZone = TimeZone(identifier: "Europe/Berlin")!

        // Week containing the 2026-03-29 spring-forward transition.
        var components = DateComponents()
        components.year = 2026; components.month = 3; components.day = 23
        components.hour = 9; components.minute = 0
        let now = berlin.date(from: components)!

        let reminders = GoalReminderPlanner.plan(goals: [WeeklyGoal(category: .gym, targetPerWeek: 2)],
                                                 history: [], now: now,
                                                 hour: 18, minute: 0, calendar: berlin)

        for reminder in reminders where !reminder.repeats {
            #expect(berlin.component(.hour, from: reminder.fireDate) == 18)
        }
    }

    /// The scheduler and the goals card must agree on where the week starts,
    /// which is only true because `completedThisWeek` takes a calendar too.
    @Test func weekBoundaryFollowsCalendarFirstWeekday() throws {
        var sundayStart = calendar
        sundayStart.firstWeekday = 1

        let now = monday(calendar: calendar)
        let mondayWeek = try #require(plan(goals: [WeeklyGoal(category: .gym, targetPerWeek: 2)], now: now)
            .first { $0.kind == .lastChance })
        let sundayWeek = try #require(GoalReminderPlanner.plan(goals: [WeeklyGoal(category: .gym, targetPerWeek: 2)],
                                                               history: [], now: now, hour: 18, minute: 0,
                                                               calendar: sundayStart)
            .first { $0.kind == .lastChance })

        // Monday-start → final day Sunday; Sunday-start → final day Saturday.
        #expect(calendar.component(.weekday, from: mondayWeek.fireDate) == 1)
        #expect(sundayStart.component(.weekday, from: sundayWeek.fireDate) == 7)
    }

    // MARK: Preferred hour

    @Test func peakHourPrefersTheBusiestWindow() {
        #expect(GoalReminderPlanner.peakHour(hours: [7, 7, 8, 18, 19, 19, 20]) == 19)
    }

    /// A mean would put 23:00 and 01:00 at midday; the window has to wrap.
    @Test func peakHourWrapsAroundMidnight() {
        #expect(GoalReminderPlanner.peakHour(hours: [23, 23, 0, 0, 1]) == 0)
    }

    @Test func inferredHourFallsBackWithoutEnoughHistory() {
        let now = monday(calendar: calendar)
        let history = (0..<4).map { finished(.running, at: now.addingTimeInterval(TimeInterval(-86_400 * $0))) }
        #expect(GoalReminderPlanner.inferredHour(history: history, now: now, calendar: calendar)
                == GoalReminderPlanner.defaultHour)
    }

    /// A history of dawn sessions must not produce a 04:00 notification.
    @Test func inferredHourIsClampedToWakingHours() {
        let now = monday(calendar: calendar)
        var components = DateComponents()
        components.year = 2026; components.month = 1; components.day = 2
        components.hour = 5; components.minute = 0
        let base = calendar.date(from: components)!

        let history = (0..<8).map { offset -> FinishedWorkout in
            let date = calendar.date(byAdding: .day, value: -offset, to: base)!
            return FinishedWorkout(endDate: date.addingTimeInterval(1800), name: "T", startDate: date,
                                   muscleGroup: 1, workoutType: Int(HKWorkoutActivityType.running.rawValue),
                                   exercisesSequenceID: [])
        }

        let hour = GoalReminderPlanner.inferredHour(history: history, now: now, calendar: calendar)
        #expect(hour >= GoalReminderPlanner.earliestHour)
        #expect(hour <= GoalReminderPlanner.latestHour)
    }
}

// MARK: - Recommendation accuracy fixes

@Suite("Recommendation accuracy")
@MainActor
struct RecommendationAccuracyTests {

    private let now = Date(timeIntervalSince1970: 1_790_000_000)

    private func finished(_ category: WorkoutCategory, hoursAgo: Double) -> FinishedWorkout {
        let end = now.addingTimeInterval(-hoursAgo * 3600)
        return FinishedWorkout(endDate: end, name: "T", startDate: end.addingTimeInterval(-3600),
                               muscleGroup: category.rawValue, exercisesSequenceID: [])
    }

    /// The rotation's pick; a full-body day isn't part of it (it's chosen by
    /// sessions a week, `FullBodyAndPaceTests`).
    private func bestSplit(history: [FinishedWorkout]) -> GymSplit? {
        let lastTrained = PersonalizedWorkoutGenerator.lastTrainedByBucket(history: history)
        return GymSplit.allCases.filter { $0 != .fullBody }.max {
            PersonalizedWorkoutGenerator.freshness(for: $0, lastTrained: lastTrained, now: now)
                < PersonalizedWorkoutGenerator.freshness(for: $1, lastTrained: lastTrained, now: now)
        }
    }

    /// Push yesterday, legs two days ago, pull three days ago → pull is due.
    /// Core never being trained must not drag leg day ahead of it.
    @Test func mostRestedPrimaryBucketWins() {
        let history = [finished(.chest, hoursAgo: 24), finished(.legs, hoursAgo: 48), finished(.back, hoursAgo: 80)]
        #expect(bestSplit(history: history) == .pull)
    }

    /// Legs left out for a week come next, even with core (part of leg day)
    /// trained today. Ranking by the capped score picked pull here.
    @Test func leftOutLegsComeNext() {
        let history = [finished(.core, hoursAgo: 2), finished(.chest, hoursAgo: 30),
                       finished(.back, hoursAgo: 50), finished(.legs, hoursAgo: 170)]
        #expect(bestSplit(history: history) == .leg)
    }

    /// After a Push + Full Body day, neither push type is next — also when
    /// the record only has its exercise ids (watch, iCloud still syncing),
    /// whose muscle group (full body) can't tell push from pull.
    @Test func pushFullBodyIsNotFollowedByPush() throws {
        let all = Set(Equipment.allCases.map(\.rawValue))
        let pool = GymExerciseCatalog.exercises(for: .pushFullbody, availableEquipment: all)
        let ids = try [TrainingBucket.push, .fullBody, .core].map { bucket in
            try #require(pool.first { $0.bucket == bucket }).id
        }
        let end = now.addingTimeInterval(-20 * 3600)
        let pushFullBody = FinishedWorkout(endDate: end, name: "Push + Full Body", startDate: end.addingTimeInterval(-3600),
                                           muscleGroup: WorkoutCategory.fullbody.rawValue, exercisesSequenceID: ids)
        let history = [pushFullBody, finished(.back, hoursAgo: 50),
                       finished(.legs, hoursAgo: 60), finished(.chest, hoursAgo: 100)]

        let next = bestSplit(history: history)
        #expect(next != .push)
        #expect(next != .pushFullbody)
        #expect(next == .leg)
    }

    /// "Arms" is ambiguous (biceps vs triceps), so it must not reset either day.
    @Test func armsDoNotResetPullDay() {
        let lastTrained = PersonalizedWorkoutGenerator.lastTrainedByBucket(history: [finished(.arms, hoursAgo: 2)])
        #expect(lastTrained[.pull] == nil)
        #expect(lastTrained[.push] == nil)
    }

    /// Regenerating must be able to produce a different selection on the same day.
    @Test func variationChangesSelection() {
        let equipment = Set(Equipment.allCases.map(\.rawValue))
        let generator = PersonalizedWorkoutGenerator(availableEquipment: equipment, history: [])
        let recovery = RecoveryEstimator.estimate(from: RecoveryInputs())
        let first = generator.generate(recovery: recovery, now: now, variation: 0)?.exercises.map(\.id)
        let second = generator.generate(recovery: recovery, now: now, variation: 1)?.exercises.map(\.id)
        #expect(first != nil)
        #expect(first != second)
    }

    /// A type the user picks in For You replaces the recommended one, and the
    /// plan still knows the recommendation for the picker.
    @Test func chosenSplitOverridesRecommendation() throws {
        let equipment = Set(Equipment.allCases.map(\.rawValue))
        let history = [finished(.chest, hoursAgo: 24), finished(.legs, hoursAgo: 48), finished(.back, hoursAgo: 80)]
        let generator = PersonalizedWorkoutGenerator(availableEquipment: equipment, history: history)
        let recovery = RecoveryEstimator.estimate(from: RecoveryInputs())

        let recommended = try #require(generator.generate(recovery: recovery, now: now))
        #expect(recommended.split == .pull)
        #expect(!recommended.isUserChosenSplit)
        #expect(Set(recommended.availableSplits) == Set(GymSplit.allCases))
        // Compared in the device language: the simulator may run in German.
        #expect(recommended.rationale == String(format: NSLocalizedString("A full %d-exercise %@ session, picked for the muscles you've rested longest.", comment: ""),
                                                recommended.exercises.count, GymSplit.pull.displayName))

        let chosen = try #require(generator.generate(recovery: recovery, now: now, split: .leg))
        #expect(chosen.split == .leg)
        #expect(chosen.recommendedSplit == .pull)
        #expect(chosen.isUserChosenSplit)
        // A chosen type wasn't picked for being rested.
        #expect(chosen.rationale == String(format: NSLocalizedString("A full %d-exercise %@ session.", comment: ""),
                                           chosen.exercises.count, GymSplit.leg.displayName))
    }

    /// Every type the For You picker offers must build when tapped, for any
    /// equipment set and readiness — otherwise the card turns into "Not
    /// enough equipment" and the picker disappears with it.
    @Test func everyOfferedSplitBuilds() {
        let kinds = Equipment.allCases.filter { $0 != .other }.map(\.rawValue)
        var sets: [Set<Int>] = [Set(kinds)]
        for (i, a) in kinds.enumerated() {
            sets.append([a, Equipment.exerciseMat.rawValue])
            for b in kinds[(i + 1)...] { sets.append([a, b]) }
        }
        let bands: [RecoveryEstimate] = [
            RecoveryEstimate(score: 85, band: .ready, factors: [], hasHealthData: true),
            RecoveryEstimate(score: 60, band: .moderate, factors: [], hasHealthData: true),
            RecoveryEstimate(score: 30, band: .rest, factors: [], hasHealthData: true)
        ]
        var failures: [String] = []
        for equipment in sets {
            let generator = PersonalizedWorkoutGenerator(availableEquipment: equipment, history: [])
            for recovery in bands {
                guard let plan = generator.generate(recovery: recovery, now: now) else { continue }
                for split in plan.availableSplits where generator.generate(recovery: recovery, now: now, split: split)?.split != split {
                    failures.append("\(split) with \(equipment.sorted()) at \(recovery.band)")
                }
            }
        }
        #expect(failures.isEmpty, "\(failures.count) offered splits don't build, e.g. \(failures.prefix(5))")
    }

    @Test func dumbbellsOnlyRestrictsEquipment() {
        let request = KeywordWorkoutParser.parse("45 min upper body, dumbbells only")
        let all = Set(Equipment.allCases.map(\.rawValue))
        let allowed = request.allowedEquipment(available: all)
        #expect(allowed == [Equipment.dumbbells.rawValue, Equipment.exerciseMat.rawValue])

        let pool = GymExerciseCatalog.exercises(forMuscleGroups: request.focus.muscleGroups,
                                                availableEquipment: allowed)
        #expect(pool.count >= 3)
        #expect(pool.allSatisfy { Set($0.equipment).isSubset(of: allowed) })
    }

    /// Naming equipment without "only" doesn't rule the rest out.
    @Test func namingEquipmentWithoutOnlyDoesNotRestrict() {
        #expect(KeywordWorkoutParser.parse("hard leg day with a barbell").equipmentOnly.isEmpty)
    }

    /// The sleep window spans yesterday evening to today's noon, whenever the
    /// app is opened — never a trailing lookback from "now".
    @Test func lastNightWindowIsAnchoredToTheDay() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Berlin")!
        let day = calendar.date(from: DateComponents(year: 2026, month: 3, day: 10))!
        let evening = calendar.date(byAdding: .hour, value: 22, to: day)!
        let morning = calendar.date(byAdding: .hour, value: 7, to: day)!

        let eveningWindow = RecoveryMetricsProvider.lastNightWindow(now: evening, calendar: calendar)
        #expect(eveningWindow.start == calendar.date(byAdding: .hour, value: -6, to: day))
        #expect(eveningWindow.end == calendar.date(byAdding: .hour, value: 12, to: day))

        let morningWindow = RecoveryMetricsProvider.lastNightWindow(now: morning, calendar: calendar)
        #expect(morningWindow.end == morning)
    }

    // MARK: Recovery confidence

    @Test func noSignalsMeansLowConfidence() {
        let estimate = RecoveryEstimator.estimate(from: RecoveryInputs())
        #expect(estimate.signals.isEmpty)
        #expect(estimate.confidence == 0)
        #expect(estimate.isLowConfidence)
    }

    @Test func allSignalsMeansFullConfidence() {
        let estimate = RecoveryEstimator.estimate(from: RecoveryInputs(
            hrv: 60, hrvBaseline: 55, restingHR: 55, restingHRBaseline: 56,
            sleepHoursLastNight: 7.5, acuteLoad: 60, chronicLoad: 60))
        #expect(estimate.signals == RecoverySignal.automatic)
        #expect(abs(estimate.confidence - 1) < 0.0001)
        #expect(!estimate.isLowConfidence)
    }

    /// Sleep + load alone isn't enough to present the score as a measurement.
    @Test func sleepAndLoadOnlyIsLowConfidence() {
        let estimate = RecoveryEstimator.estimate(from: RecoveryInputs(
            sleepHoursLastNight: 7, acuteLoad: 60, chronicLoad: 60))
        #expect(estimate.signals == [.sleep, .trainingLoad])
        #expect(estimate.isLowConfidence)
    }

    // MARK: Difficulty calibration

    private func rated(effort: Int?, predicted: Double?, hoursAgo: Double) -> FinishedWorkout {
        let fw = finished(.chest, hoursAgo: hoursAgo)
        fw.perceivedEffort = effort
        fw.predictedDifficulty = predicted
        return fw
    }

    @Test func effortScaleMapsOntoRatingScale() {
        #expect(WorkoutDifficultyPredictor.effortAsRating(1) == 1)
        #expect(WorkoutDifficultyPredictor.effortAsRating(10) == 5)
        #expect(abs(WorkoutDifficultyPredictor.effortAsRating(5) - (1 + 4.0 * 4 / 9)) < 0.0001)
    }

    @Test func noRatingsMeansNoCalibration() {
        let history = [rated(effort: nil, predicted: 3, hoursAgo: 24), rated(effort: 8, predicted: nil, hoursAgo: 48)]
        #expect(WorkoutDifficultyPredictor.calibrationOffset(history: history) == 0)
    }

    /// Sessions consistently felt harder than predicted → positive offset,
    /// shrunk for a small sample.
    @Test func consistentUnderPredictionRaisesOffset() {
        // Effort 10 → 5.0 on the rating scale; predicted 4.0 → residual +1.
        let history = (1...3).map { rated(effort: 10, predicted: 4, hoursAgo: Double($0) * 24) }
        let offset = WorkoutDifficultyPredictor.calibrationOffset(history: history)
        #expect(abs(offset - 0.5) < 0.0001) // 1 × 3 / (3 + 3)
    }

    @Test func calibrationShiftsPredictionButNotRawRating() {
        let base = WorkoutDifficultyPredictor.predict(
            exerciseDifficulties: [2, 2, 2], exerciseCount: 3, setLength: 3,
            durationMinutes: 30, recovery: 0.8, history: [])
        let calibrated = WorkoutDifficultyPredictor.predict(
            exerciseDifficulties: [2, 2, 2], exerciseCount: 3, setLength: 3,
            durationMinutes: 30, recovery: 0.8, history: [], calibration: 0.8)
        #expect(calibrated.rawRating == base.rawRating)
        #expect(abs(calibrated.rating - (base.rating + 0.8)) < 0.0001)
    }

    /// Skipped rep-based exercises don't count as trained once sets were logged.
    @Test func performedExercisesDropSkippedOnes() throws {
        let container = try ModelContainer(
            for: Exercise.self, Workout.self, Plan.self, FinishedWorkout.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none))
        let ctx = ModelContext(container)

        let bench = Exercise(id: "bench", difficultyInt: 2, equipment: [], muscleGroup: 7, name: "Bench")
        bench.repCount = 8
        let curl = Exercise(id: "curl", difficultyInt: 1, equipment: [], muscleGroup: 3, name: "Curl")
        curl.repCount = 10
        let plank = Exercise(id: "plank", difficultyInt: 1, equipment: [], muscleGroup: 6, name: "Plank")
        [bench, curl, plank].forEach(ctx.insert)

        let fw = FinishedWorkout(endDate: now, name: "T", startDate: now, muscleGroup: 7,
                                 exercisesSequenceID: ["bench", "curl", "plank"])
        ctx.insert(fw)
        fw.exercises = [bench, curl, plank]
        #expect(Set(fw.performedExercises.map(\.id)) == ["bench", "curl", "plank"])

        fw.setReps = ["bench": [8, 8]]
        #expect(Set(fw.performedExercises.map(\.id)) == ["bench", "plank"])
    }
}

// MARK: - Personal baselines and training load

@Suite("Personal recovery baselines")
struct PersonalBaselineTests {

    /// Four copies of `pattern` — 12 days of history with a known spread.
    private static func repeated(_ pattern: [Double]) -> [Double] {
        (0..<4).flatMap { _ in pattern }
    }

    /// The same 10% HRV dip matters more for someone whose HRV is normally
    /// very stable than for someone whose HRV swings a lot day to day.
    @Test func hrvIsJudgedAgainstPersonalSpread() {
        let stable = RecoveryInputs(hrv: 45, hrvHistory: Self.repeated([49, 50, 51]))
        let noisy = RecoveryInputs(hrv: 45, hrvHistory: Self.repeated([35, 50, 65]))
        let stableImpact = RecoveryEstimator.hrvImpact(hrv: 45, inputs: stable)!.impact
        let noisyImpact = RecoveryEstimator.hrvImpact(hrv: 45, inputs: noisy)!.impact
        #expect(stableImpact < noisyImpact)
        #expect(noisyImpact < 0)
    }

    /// Too little history falls back to the plain ratio against the baseline.
    @Test func shortHistoryFallsBackToRatio() {
        let inputs = RecoveryInputs(hrv: 50, hrvBaseline: 50, hrvHistory: [40, 60])
        #expect(RecoveryEstimator.hrvImpact(hrv: 50, inputs: inputs)!.impact == 0)
    }

    @Test func elevatedRestingHRLowersScore() {
        let history = Self.repeated([55, 56, 57])
        let normal = RecoveryEstimator.restingHRImpact(rhr: 56, inputs: RecoveryInputs(restingHRHistory: history))!
        let elevated = RecoveryEstimator.restingHRImpact(rhr: 62, inputs: RecoveryInputs(restingHRHistory: history))!
        #expect(abs(normal.impact) < 0.5)
        #expect(elevated.impact < -10)
        #expect(normal.baseline == 56)
    }

    /// The target follows the user's usual sleep but never drops below 7 h.
    @Test func sleepTargetIsPersonalButFloored() {
        #expect(RecoveryEstimator.sleepTarget(history: [8.4, 8.5, 8.6, 8.5, 8.5]) == 8.5)
        #expect(RecoveryEstimator.sleepTarget(history: [6, 6, 6, 6, 6]) == 7)
        #expect(RecoveryEstimator.sleepTarget(history: [8, 8]) == RecoveryEstimator.defaultSleepTarget)
        // Untracked nights (0) and watch-off nights don't count.
        #expect(RecoveryEstimator.sleepTarget(history: [8, 0, 8, 1, 8, 8, 8]) == 8)
    }

    @Test func sleepDebtAddsUpRecentShortNights() {
        #expect(RecoveryEstimator.sleepDebt(history: [6, 6.5, 7, 5], target: 8) == 4.5)
        #expect(RecoveryEstimator.sleepDebt(history: [0, 8, 9], target: 8) == 0)

        let rested = RecoveryEstimator.estimate(from: RecoveryInputs(sleepHoursLastNight: 8, sleepHistory: [8, 8, 8]))
        let inDebt = RecoveryEstimator.estimate(from: RecoveryInputs(sleepHoursLastNight: 8, sleepHistory: [6, 6, 6]))
        #expect(inDebt.score < rested.score)
    }

    @Test func windowAveragesAreAlignedAndHalfOpen() {
        let t0 = Date(timeIntervalSince1970: 0)
        let samples = [(date: t0, value: 10.0), (date: t0.addingTimeInterval(50), value: 20),
                       (date: t0.addingTimeInterval(100), value: 99)]
        let windows = [DateInterval(start: t0, end: t0.addingTimeInterval(100)),
                       DateInterval(start: t0.addingTimeInterval(200), end: t0.addingTimeInterval(300))]
        let averages = RecoveryMetricsProvider.windowAverages(samples, windows: windows)
        #expect(averages[0] == 15)
        #expect(averages[1] == nil)
    }

    @Test func onlySamplesTakenAsleepAreKept() {
        let t0 = Date(timeIntervalSince1970: 0)
        let samples = [(date: t0.addingTimeInterval(-60), value: 30.0),   // awake, before bed
                       (date: t0.addingTimeInterval(3600), value: 60),    // asleep
                       (date: t0.addingTimeInterval(8 * 3600), value: 35)] // awake again
        let asleep = [(start: t0, end: t0.addingTimeInterval(7 * 3600))]
        #expect(RecoveryMetricsProvider.samples(samples, during: asleep).map(\.value) == [60])
    }

    @Test func nightlySleepClipsToEachNight() {
        let t0 = Date(timeIntervalSince1970: 0)
        let night1 = DateInterval(start: t0, end: t0.addingTimeInterval(10 * 3600))
        let night2 = DateInterval(start: t0.addingTimeInterval(24 * 3600), end: t0.addingTimeInterval(34 * 3600))
        let asleep = [(start: t0.addingTimeInterval(-3600), end: t0.addingTimeInterval(7 * 3600)),
                      (start: t0.addingTimeInterval(3600), end: t0.addingTimeInterval(5 * 3600))]
        let hours = RecoveryMetricsProvider.nightlySleepHours(asleep, windows: [night1, night2])
        #expect(hours == [7, 0])
    }
}

@Suite("Training load")
struct TrainingLoadTests {

    private let now = Date(timeIntervalSince1970: 1_790_000_000)

    private func session(daysAgo: Double, minutes: Double = 60, effort: Double = 5) -> LoadSession {
        let end = now.addingTimeInterval(-daysAgo * 86_400)
        return LoadSession(start: end.addingTimeInterval(-minutes * 60), end: end, effort: effort)
    }

    @Test func loadIsMinutesTimesEffort() {
        #expect(session(daysAgo: 1, minutes: 60, effort: 7).load == 420)
        // A workout left running all day is capped.
        #expect(session(daysAgo: 1, minutes: 600, effort: 5).load == LoadSession.maxMinutes * 5)
    }

    /// The chronic baseline excludes the acute week (uncoupled) and is a
    /// weekly average.
    @Test func chronicIsUncoupledWeeklyAverage() {
        let sessions = [session(daysAgo: 2), session(daysAgo: 10), session(daysAgo: 17), session(daysAgo: 25)]
        let load = TrainingLoad.load(sessions: sessions, now: now)
        #expect(load.acute == 300)
        #expect(load.chronic == 300)
    }

    /// A new user's first week must not read as a spike over an empty baseline.
    @Test func noChronicLoadWithoutEnoughHistory() {
        let sessions = [session(daysAgo: 1), session(daysAgo: 3), session(daysAgo: 9)]
        #expect(TrainingLoad.load(sessions: sessions, now: now).chronic == nil)
        // Two and a half weeks before the acute week is still too short a baseline.
        #expect(TrainingLoad.load(sessions: sessions + [session(daysAgo: 24)], now: now).chronic == nil)
        let estimate = RecoveryEstimator.estimate(from: RecoveryInputs(acuteLoad: 900, chronicLoad: nil))
        #expect(!estimate.signals.contains(.trainingLoad))
    }

    @Test func userRatingOverridesDefaultEffort() {
        let end = now
        let fw = FinishedWorkout(endDate: end, name: "T", startDate: end.addingTimeInterval(-3600), muscleGroup: 7,
                                 workoutType: Int(HKWorkoutActivityType.traditionalStrengthTraining.rawValue),
                                 exercisesSequenceID: [])
        #expect(TrainingLoad.sessions(history: [fw], external: [])[0].effort == 6)
        fw.perceivedEffort = 9
        #expect(TrainingLoad.sessions(history: [fw], external: [])[0].effort == 9)
    }

    /// Another app's copy of one of our sessions isn't counted twice, but its
    /// own workouts are.
    @Test func externalDuplicatesAreDropped() {
        let end = now
        let fw = FinishedWorkout(endDate: end, name: "T", startDate: end.addingTimeInterval(-3600), muscleGroup: 7,
                                 exercisesSequenceID: [])
        let duplicate = ExternalWorkout(start: end.addingTimeInterval(-3500), end: end.addingTimeInterval(60),
                                        activityType: Int(HKWorkoutActivityType.traditionalStrengthTraining.rawValue))
        let run = ExternalWorkout(start: end.addingTimeInterval(-86_400), end: end.addingTimeInterval(-86_400 + 1800),
                                  activityType: Int(HKWorkoutActivityType.running.rawValue))
        let sessions = TrainingLoad.sessions(history: [fw], external: [duplicate, run])
        #expect(sessions.count == 2)
    }

    @Test func easyActivitiesWeighLess() {
        let walk = TrainingLoad.defaultEffort(activityType: Int(HKWorkoutActivityType.walking.rawValue))
        let hiit = TrainingLoad.defaultEffort(activityType: Int(HKWorkoutActivityType.highIntensityIntervalTraining.rawValue))
        let yogaDay = TrainingLoad.defaultEffort(activityType: Int(HKWorkoutActivityType.traditionalStrengthTraining.rawValue),
                                                 muscleGroup: WorkoutCategory.yoga.rawValue)
        #expect(walk < hiit)
        #expect(yogaDay == 2)
    }
}

// MARK: - Workout-request parsing and coach guardrails

@Suite("Workout request parsing")
struct WorkoutRequestParsingTests {

    /// The keyword fallback must get every evaluation case right — it's what
    /// every device without Apple Intelligence uses. (The model is scored on
    /// the same cases on a device, via the DEBUG evaluation screen.)
    @Test(arguments: WorkoutParserEvalCase.all)
    func keywordParserPassesEvaluationCase(_ evalCase: WorkoutParserEvalCase) {
        let mismatches = evalCase.mismatches(in: KeywordWorkoutParser.parse(evalCase.prompt))
        #expect(mismatches.isEmpty, "\(evalCase.prompt): \(mismatches.joined(separator: "; "))")
    }

    /// Unstated values come from recovery, not a fixed guess.
    @Test func unstatedValuesFollowRecovery() {
        let request = KeywordWorkoutParser.parse("leg day")
        #expect(request.durationMinutes == nil)
        #expect(request.intensity == nil)
        #expect(request.resolved(for: .rest) == (30, .easy))
        #expect(request.resolved(for: .ready) == (40, .moderate))

        let stated = KeywordWorkoutParser.parse("hard leg day, 50 min")
        #expect(stated.resolved(for: .rest) == (50, .hard))
    }

    @Test func wordBoundariesPreventFalseMatches() {
        // "warm-up" is not "arm", "backpack" is not "back".
        #expect(KeywordWorkoutParser.parse("warm-up then legs").targetMuscles == [WorkoutCategory.legs.rawValue])
        #expect(KeywordWorkoutParser.parse("gym backpack session").targetMuscles.isEmpty)
    }

    /// Every muscle area the model can return must map to catalog groups —
    /// an unmapped value would silently drop the user's target.
    @Test func everyModelMuscleAreaMaps() {
        let areas = ["arms", "legs", "glutes", "back", "chest", "shoulders", "core", "cardio"]
        for area in areas {
            #expect(!MuscleAreaWord.groups(for: area).isEmpty, "\(area)")
        }
    }

    @Test func durationUnits() {
        #expect(KeywordWorkoutParser.parse("1.5 hours full body").durationMinutes == 90)
        #expect(KeywordWorkoutParser.parse("halbe Stunde Beine").durationMinutes == 30)
        #expect(KeywordWorkoutParser.parse("5x5 squats").durationMinutes == nil)
        #expect(KeywordWorkoutParser.parse("10 reps of everything").durationMinutes == nil)
        #expect(KeywordWorkoutParser.parse("media hora de pierna").durationMinutes == 30)
        #expect(KeywordWorkoutParser.parse("1 heure haut du corps").durationMinutes == 60)
        #expect(KeywordWorkoutParser.parse("3 séries de 10, jambes").durationMinutes == nil)
    }

    /// The For You change field and "Describe a workout" follow-ups in
    /// Spanish and French: relative words and exclusions.
    @Test func spanishAndFrenchFollowUps() {
        let base = KeywordWorkoutParser.parse("leg day")
        let current = (durationMinutes: 40, intensity: NLIntensity.moderate)
        #expect(base.adjusted(by: "más corto", current: current).durationMinutes == 25)
        #expect(base.adjusted(by: "plus long", current: current).durationMinutes == 55)
        #expect(base.adjusted(by: "plus intense", current: current).intensity == .hard)
        #expect(base.adjusted(by: "más suave", current: current).intensity == .easy)
        #expect(base.adjusted(by: "30 min, sin piernas", current: current).excluded.contains(WorkoutCategory.legs.rawValue))
        #expect(base.adjusted(by: "30 min, sans jambes", current: current).excluded.contains(WorkoutCategory.legs.rawValue))
    }
}

@Suite("Coach narrative guardrails")
@MainActor
struct CoachNarrativeTests {

    @Test func inventedNumbersAreRejected() {
        let facts = "Recovery score: 82/100\nRecovery factor: Sleep +5 points (7.9 h last night, target 7.5 h)"
        #expect(WorkoutCoach.usesOnlyKnownNumbers("You slept 7,9 h — score 82, ready to go.", facts: facts))
        #expect(!WorkoutCoach.usesOnlyKnownNumbers("This burns about 500 kcal.", facts: facts))
        #expect(WorkoutCoach.usesOnlyKnownNumbers("Great day for it!", facts: facts))
    }

    @Test func factsCarryTheReasonAndLimitedData() {
        let recovery = RecoveryEstimator.estimate(from: RecoveryInputs(sleepHoursLastNight: 5.5))
        let equipment = Set(Equipment.allCases.map(\.rawValue))
        let plan = PersonalizedWorkoutGenerator(availableEquipment: equipment, history: []).generate(recovery: recovery)!
        let facts = WorkoutCoach.facts(for: plan)
        #expect(facts.contains("Recovery data: limited"))
        #expect(facts.contains("Recovery factor:"))
        #expect(facts.contains("haven't been trained recently"))
    }
}

// MARK: - Seed deduplication (multi-device CloudKit merge)

@Suite("Seed deduplication")
@MainActor
struct SeedDeduplicationTests {

    /// Held for the test's lifetime: a context whose container has been
    /// released fails its next save ("No eligible connection available").
    private let container: ModelContainer

    init() throws {
        container = try ModelContainer(
            for: Exercise.self, Workout.self, Plan.self, FinishedWorkout.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        )
    }

    private func makeContext() throws -> ModelContext {
        ModelContext(container)
    }

    private func seedWorkout(id: String, name: String, exerciseIDs: [String] = []) -> Workout {
        Workout(id: id, infoText: "", isUserGenerated: false, muscleGroup: 1, setLength: 3,
                straightSets: false, difficultyInt: 2, name: name, duration: 10,
                exercisesSequenceID: exerciseIDs, finishedExercisesSequence: [], plan: [],
                workoutActivityType: 0, workoutSessionLocation: 0)
    }

    /// A separate store, standing in for another device's. Returned with its
    /// container, which has to outlive the context.
    private func makeDeviceStore() throws -> (ModelContainer, ModelContext) {
        let container = try ModelContainer(
            for: Exercise.self, Workout.self, Plan.self, FinishedWorkout.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        )
        return (container, ModelContext(container))
    }

    /// Two devices that both seeded the catalog hold copies with the same
    /// fixed ID. Each store lists its own copy first, so a pick by fetch order
    /// kept a different copy on each device, each deleted the other's, and
    /// iCloud carried both deletes everywhere. Both devices keep the older one.
    @Test func sameIDWorkoutCopiesKeepTheSameOneOnEveryDevice() throws {
        for olderFirst in [true, false] {
            let (container, ctx) = try makeDeviceStore()
            let older = seedWorkout(id: "seed-workout-push-beginner", name: "Push")
            older.index = 1_700_000_000
            older.infoText = "older"
            let newer = seedWorkout(id: "seed-workout-push-beginner", name: "Push")
            newer.index = 1_700_000_500
            newer.infoText = "newer"
            (olderFirst ? [older, newer] : [newer, older]).forEach(ctx.insert)
            try ctx.save()

            deduplicateWorkouts(modelContext: ctx)

            #expect(try ctx.fetch(FetchDescriptor<Workout>()).map(\.infoText) == ["older"])
            _ = container
        }
    }

    @Test func sameIDPlanCopiesKeepTheSameOneOnEveryDevice() throws {
        for olderFirst in [true, false] {
            let (container, ctx) = try makeDeviceStore()
            func plan(_ marker: String, createdAt: Date) -> Plan {
                let plan = Plan(id: "seed-plan-ppl-beginner", goal: 1, infoText: marker, muscleGroup: 1,
                                name: "PPL", interval: [:], intervalType: "")
                plan.createdAt = createdAt
                return plan
            }
            let older = plan("older", createdAt: Date(timeIntervalSince1970: 1_700_000_000))
            let newer = plan("newer", createdAt: Date(timeIntervalSince1970: 1_700_000_500))
            (olderFirst ? [older, newer] : [newer, older]).forEach(ctx.insert)
            try ctx.save()

            deduplicatePlans(modelContext: ctx)

            #expect(try ctx.fetch(FetchDescriptor<Plan>()).map(\.infoText) == ["older"])
            _ = container
        }
    }

    /// Same-ID exercise copies have no creation date; their settings decide,
    /// and a copy carrying the user's target weight is the one kept.
    @Test func sameIDExerciseCopiesKeepTheSameOneOnEveryDevice() throws {
        for weightedFirst in [true, false] {
            let (container, ctx) = try makeDeviceStore()
            let weighted = Exercise(id: "squats", difficultyInt: 2, equipment: [], muscleGroup: 5, name: "Squats")
            weighted.targetWeightKg = 60
            let plain = Exercise(id: "squats", difficultyInt: 2, equipment: [], muscleGroup: 5, name: "Squats")
            (weightedFirst ? [weighted, plain] : [plain, weighted]).forEach(ctx.insert)
            try ctx.save()

            deduplicateExercises(modelContext: ctx)

            #expect(try ctx.fetch(FetchDescriptor<Exercise>()).map(\.targetWeightKg) == [60])
            _ = container
        }
    }

    /// If two devices still each deleted the copy the other kept, the
    /// workouts keep listing the ID, and the exercise comes back from the
    /// catalog under it. One no workout lists (the user deleted it) doesn't.
    @Test func catalogExerciseAWorkoutStillListsIsRestored() throws {
        let ctx = try makeContext()
        let listed = try #require(GymExerciseCatalog.all.first)
        let unlisted = try #require(GymExerciseCatalog.all.last)
        let workout = seedWorkout(id: "w", name: "Legs", exerciseIDs: [listed.id, "gone-for-good"])
        ctx.insert(workout)
        try ctx.save()

        restoreMissingCatalogExercises(modelContext: ctx)

        let ids = try ctx.fetch(FetchDescriptor<Exercise>()).map(\.id)
        #expect(ids == [listed.id])
        #expect(!ids.contains(unlisted.id))
        #expect(workout.exercises?.map(\.id) == [listed.id])
    }

    /// Workouts and history reference exercises by ID. Deleting the duplicate
    /// without rewriting those IDs silently dropped exercises from workouts.
    @Test func exerciseIDsFollowTheSurvivor() throws {
        let ctx = try makeContext()
        ctx.insert(Exercise(id: "a", difficultyInt: 2, equipment: [], muscleGroup: 1, name: "Squat"))
        ctx.insert(Exercise(id: "b", difficultyInt: 2, equipment: [], muscleGroup: 1, name: "squat "))
        let workout = seedWorkout(id: "w", name: "Legs", exerciseIDs: ["b"])
        ctx.insert(workout)
        let finished = FinishedWorkout(endDate: .now, name: "Legs", startDate: .now,
                                       muscleGroup: 1, exercisesSequenceID: ["b"])
        ctx.insert(finished)
        finished.setWeights = ["b": [50, 55]]
        finished.setReps = ["b": [8, 6]]
        try ctx.save()

        deduplicateExercises(modelContext: ctx)

        #expect(try ctx.fetch(FetchDescriptor<Exercise>()).map(\.id) == ["a"])
        #expect(workout.exercisesSequenceID == ["a"])
        #expect(finished.exercisesSequenceID == ["a"])
        #expect(finished.setWeights == ["a": [50, 55]])
        #expect(finished.setReps == ["a": [8, 6]])
    }

    /// A user's own exercise that happens to share a catalog name is not a
    /// duplicate: it must survive with its own settings, and workouts keep
    /// pointing at it. A plain second copy is still merged.
    @Test func userExerciseSharingACatalogNameIsKept() throws {
        let ctx = try makeContext()
        let catalog = Exercise(id: "squats", difficultyInt: 2, equipment: [], muscleGroup: 5, name: "Squats")
        catalog.repCount = 12
        let usersOwn = Exercise(id: UUID().uuidString, difficultyInt: 3, equipment: [6], muscleGroup: 5, name: "squats")
        usersOwn.repCount = 5
        let plainCopy = Exercise(id: UUID().uuidString, difficultyInt: 2, equipment: [], muscleGroup: 5, name: "Squats")
        plainCopy.repCount = 12
        [catalog, usersOwn, plainCopy].forEach(ctx.insert)
        let workout = seedWorkout(id: "w", name: "Legs", exerciseIDs: [usersOwn.id, plainCopy.id])
        ctx.insert(workout)
        try ctx.save()

        deduplicateExercises(modelContext: ctx)

        let remaining = Set(try ctx.fetch(FetchDescriptor<Exercise>()).map(\.id))
        #expect(remaining == ["squats", usersOwn.id])
        #expect(usersOwn.repCount == 5)
        #expect(workout.exercisesSequenceID == [usersOwn.id, "squats"])
    }

    /// Copies that differ from the kept catalog entry (because the user edited
    /// it) are still copies of each other and merge into one.
    @Test func copiesOfAnEditedCatalogExerciseMergeWithEachOther() throws {
        let ctx = try makeContext()
        let catalog = Exercise(id: "squats", difficultyInt: 2, equipment: [], muscleGroup: 5, name: "Squats")
        catalog.repCount = 15   // edited by the user
        let copyA = Exercise(id: "A" + UUID().uuidString.dropFirst(), difficultyInt: 2, equipment: [], muscleGroup: 5, name: "Squats")
        copyA.repCount = 12
        let copyB = Exercise(id: "B" + UUID().uuidString.dropFirst(), difficultyInt: 2, equipment: [], muscleGroup: 5, name: "Squats")
        copyB.repCount = 12
        [catalog, copyA, copyB].forEach(ctx.insert)
        let workout = seedWorkout(id: "w", name: "Legs", exerciseIDs: [copyB.id])
        ctx.insert(workout)
        try ctx.save()

        deduplicateExercises(modelContext: ctx)

        #expect(Set(try ctx.fetch(FetchDescriptor<Exercise>()).map(\.id)) == ["squats", copyA.id])
        #expect(catalog.repCount == 15)
        #expect(workout.exercisesSequenceID == [copyA.id])
    }

    /// Plans list their workouts by ID; the survivor must take the duplicate's
    /// place there, and a bookmark on the removed copy must carry over.
    @Test func workoutIDsInPlansFollowTheSurvivor() throws {
        let ctx = try makeContext()
        let survivor = seedWorkout(id: "w1", name: "Push")
        let duplicate = seedWorkout(id: "w2", name: "Push")
        duplicate.isSaved = true
        ctx.insert(survivor)
        ctx.insert(duplicate)
        let plan = Plan(goal: 1, infoText: "", muscleGroup: 1, name: "P", interval: [:], intervalType: "",
                        workoutsSequenceIDs: ["w2"], finishedWorkoutsSequence: ["w2"])
        ctx.insert(plan)
        try ctx.save()

        deduplicateWorkouts(modelContext: ctx)

        #expect(try ctx.fetch(FetchDescriptor<Workout>()).map(\.id) == ["w1"])
        #expect(plan.workoutsSequenceIDs == ["w1"])
        #expect(plan.finishedWorkoutsSequence == ["w1"])
        #expect(survivor.isSaved)
    }

    /// Retired (hidden) presets share names with their replacements. They
    /// must not be merged: the old UUID sorts first and used to win, deleting
    /// the visible catalog workout while For You was showing it.
    @Test func hiddenPresetsAreNotMerged() throws {
        let ctx = try makeContext()
        let legacy = seedWorkout(id: UUID().uuidString, name: "Push")
        legacy.isHidden = true
        ctx.insert(legacy)
        ctx.insert(seedWorkout(id: "seed-workout-push-beginner", name: "Push"))
        try ctx.save()

        deduplicateWorkouts(modelContext: ctx)

        #expect(try ctx.fetch(FetchDescriptor<Workout>()).count == 2)
    }

    /// Catalog records have fixed IDs; they must survive over UUID copies so
    /// catalog updates keyed by ID keep finding them.
    @Test func catalogIDWinsOverUUID() throws {
        let ctx = try makeContext()
        ctx.insert(seedWorkout(id: "0" + UUID().uuidString.dropFirst(), name: "Pull"))
        ctx.insert(seedWorkout(id: "seed-workout-pull-beginner", name: "Pull"))
        try ctx.save()

        deduplicateWorkouts(modelContext: ctx)

        #expect(try ctx.fetch(FetchDescriptor<Workout>()).map(\.id) == ["seed-workout-pull-beginner"])
    }
}

// MARK: - Plan reminder weekday keys

@Suite("Plan reminder weekday keys")
struct PlanReminderWeekdayTests {

    /// Older builds stored the weekday under the name shown when the plan was
    /// set up. Both languages must resolve regardless of the current one, or
    /// reminders break after a language change or on a synced device.
    @Test func resolvesEnglishAndGermanNames() {
        #expect(PlanWeekday.number(for: "Sunday") == 1)
        #expect(PlanWeekday.number(for: "Monday") == 2)
        #expect(PlanWeekday.number(for: "Montag") == 2)
        #expect(PlanWeekday.number(for: "samstag") == 7)
        #expect(PlanWeekday.number(for: "nextDate") == nil)
    }

    /// Translated keys become the English storage keys; "nextDate" stays.
    @Test func normalizesTranslatedKeys() {
        let monday = Date(timeIntervalSince1970: 1_000)
        let friday = Date(timeIntervalSince1970: 2_000)
        let next = Date(timeIntervalSince1970: 3_000)
        let normalized = PlanWeekday.normalized(["Montag": monday, "Friday": friday, "nextDate": next])
        #expect(normalized == ["Monday": monday, "Friday": friday, "nextDate": next])
    }

    /// A day stored under both names keeps the time under its English key.
    @Test func englishKeyWinsOverTranslatedDuplicate() {
        let english = Date(timeIntervalSince1970: 1_000)
        let german = Date(timeIntervalSince1970: 2_000)
        #expect(PlanWeekday.normalized(["Monday": english, "Montag": german]) == ["Monday": english])
    }

    /// The bug: a plan set up in German showed no days in English.
    @Test func describesTranslatedKeysInCurrentLanguage() {
        let date = Date()
        let text = Plan.reminderDescription(interval: ["Montag": date, "Dienstag": date, "Donnerstag": date],
                                            type: .fixedDates)
        let monday = PlanWeekday.displayName(for: "Monday")
        let tuesday = PlanWeekday.displayName(for: "Tuesday")
        let thursday = PlanWeekday.displayName(for: "Thursday")
        #expect(text == "\(monday)-\(tuesday), \(thursday)")
    }

    /// The raw values are what `Plan.intervalType` stores (and syncs).
    @Test func reminderTypeKeepsStoredValues() {
        #expect(PlanReminderType.none.rawValue == "")
        #expect(PlanReminderType.fixedDates.rawValue == "fixedDates")
        #expect(PlanReminderType.afterFinishedWorkout.rawValue == "setAfterFinishedWorkout")
        let plan = Plan(goal: 1, infoText: "", muscleGroup: 1, name: "P", interval: [:], intervalType: "setAfterFinishedWorkout")
        #expect(plan.reminderType == .afterFinishedWorkout)
    }

    @Test func noRemindersDescribeAsEmpty() {
        #expect(Plan.reminderDescription(interval: [:], type: .none) == "")
        #expect(Plan.reminderDescription(interval: [:], type: .fixedDates) == "")
        #expect(Plan.reminderDescription(interval: [:], type: .afterFinishedWorkout) == "")
    }
}

// MARK: - Weekly goals widget snapshot

@Suite("Weekly goals widget snapshot")
struct WeeklyGoalsWidgetSnapshotTests {

    /// Fixed calendar so the week boundary doesn't depend on the test
    /// machine's locale: weeks start Monday, Berlin time.
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.firstWeekday = 2
        calendar.timeZone = TimeZone(identifier: "Europe/Berlin") ?? .current
        return calendar
    }()

    private func date(_ day: Int, month: Int = 10, hour: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour)) ?? .now
    }

    private func finished(_ type: HKWorkoutActivityType, endingOn end: Date) -> FinishedWorkout {
        FinishedWorkout(endDate: end, name: "T", startDate: end.addingTimeInterval(-1800),
                        muscleGroup: 1, workoutType: Int(type.rawValue), exercisesSequenceID: [])
    }

    private let goals = [WeeklyGoal(category: .gym, targetPerWeek: 2),
                         WeeklyGoal(category: .running, targetPerWeek: 1)]

    /// Counts only this week's matching sessions, with the same rule the For
    /// You card uses, and ends the week at next Monday 00:00.
    @Test func countsThisWeeksSessionsPerGoal() {
        let now = date(28)  // Wednesday
        let history = [
            finished(.traditionalStrengthTraining, endingOn: date(26)),  // Monday, this week
            finished(.running, endingOn: date(27)),
            finished(.traditionalStrengthTraining, endingOn: date(25)),  // Sunday, last week
            finished(.yoga, endingOn: date(27)),                          // no goal for yoga
        ]
        let snapshot = WeeklyGoalsWidgetSync.snapshot(goals: goals, history: history, now: now, calendar: calendar)

        #expect(snapshot.goals == [.init(id: "gym", title: GoalCategory.gym.displayName, symbolName: "dumbbell.fill",
                                         completed: 1, target: 2),
                                   .init(id: "running", title: GoalCategory.running.displayName, symbolName: "figure.run",
                                         completed: 1, target: 1)])
        #expect(snapshot.weekEnd == date(2, month: 11, hour: 0))
    }

    /// Once the week is over the widget shows a fresh week, even if the app
    /// hasn't written a new snapshot yet.
    @Test func resetsCountsWhenTheWeekEnds() {
        let snapshot = WeeklyGoalsSnapshot(goals: [.init(id: "gym", title: "Gym", symbolName: "dumbbell.fill",
                                                         completed: 2, target: 2)],
                                           weekEnd: date(2, month: 11, hour: 0))
        #expect(snapshot.goals(at: date(1, month: 11)).first?.completed == 2)
        #expect(snapshot.goals(at: date(2, month: 11, hour: 0)).first?.completed == 0)
        #expect(snapshot.goals(at: date(2, month: 11, hour: 0)).first?.target == 2)
    }

    @Test func roundTripsThroughTheSharedFile() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("snapshot-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }

        let snapshot = WeeklyGoalsSnapshot(goals: [.init(id: "type.46", title: "Swimming", symbolName: "figure.pool.swim",
                                                         completed: 0, target: 1)],
                                           weekEnd: date(2, month: 11, hour: 0))
        #expect(WeeklyGoalsSnapshot.load(from: url, legacyDefaults: nil) == nil)
        snapshot.save(to: url)
        #expect(WeeklyGoalsSnapshot.load(from: url, legacyDefaults: nil) == snapshot)
    }

    /// A snapshot written to shared UserDefaults by an earlier version still
    /// shows until the app writes the file.
    @Test func readsTheOldDefaultsSnapshotWithoutAFile() throws {
        let suite = "WeeklyGoalsWidgetSnapshotTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let snapshot = WeeklyGoalsSnapshot(goals: [.init(id: "gym", title: "Gym", symbolName: "dumbbell.fill",
                                                         completed: 1, target: 2)],
                                           weekEnd: date(2, month: 11, hour: 0))
        defaults.set(try JSONEncoder().encode(snapshot), forKey: "weeklyGoalsSnapshot")
        let missing = FileManager.default.temporaryDirectory.appendingPathComponent("missing-\(UUID().uuidString).json")
        #expect(WeeklyGoalsSnapshot.load(from: missing, legacyDefaults: defaults) == snapshot)
    }

    /// The medium widget's "days left" counts today, so the week's last day
    /// reads 1 and its first reads 7.
    @Test func countsDaysLeftInTheWeek() {
        #expect(WeeklyGoalsSnapshot.daysLeftInWeek(at: date(28), calendar: calendar) == 5)         // Wednesday
        #expect(WeeklyGoalsSnapshot.daysLeftInWeek(at: date(1, month: 11, hour: 23), calendar: calendar) == 1)  // Sunday night
        #expect(WeeklyGoalsSnapshot.daysLeftInWeek(at: date(2, month: 11, hour: 0), calendar: calendar) == 7)   // Monday 00:00
    }

    /// The widget's timeline gets one entry per midnight until the week ends.
    @Test func listsTheMidnightsUntilTheWeekEnds() {
        let days = WeeklyGoalsSnapshot.dayStarts(from: date(28), to: date(2, month: 11, hour: 0), calendar: calendar)
        #expect(days == [date(29, hour: 0), date(30, hour: 0), date(31, hour: 0), date(1, month: 11, hour: 0)])
    }

    /// A snapshot written before goals could be any sport still shows after
    /// the update, until the app writes a new one.
    @Test func decodesSnapshotsFromBeforeSports() throws {
        let json = #"{"goals":[{"category":"gym","completed":1,"target":2},{"category":"running","completed":0,"target":1}],"weekEnd":815266800}"#
        let snapshot = try JSONDecoder().decode(WeeklyGoalsSnapshot.self, from: Data(json.utf8))
        #expect(snapshot.goals.map(\.id) == ["gym", "running"])
        #expect(snapshot.goals.map(\.symbolName) == ["dumbbell.fill", "figure.run"])
        #expect(snapshot.goals.map(\.completed) == [1, 0])
        #expect(snapshot.goals.allSatisfy { !$0.title.isEmpty })
    }
}

// MARK: - Weekly goal sports

@Suite("Weekly goal sports")
struct WeeklyGoalSportTests {

    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.firstWeekday = 2
        calendar.timeZone = TimeZone(identifier: "Europe/Berlin") ?? .current
        return calendar
    }()

    private func date(_ day: Int, hour: Int = 12, minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 10, day: day, hour: hour, minute: minute)) ?? .now
    }

    private func finished(_ type: HKWorkoutActivityType, from start: Date, minutes: Double = 30) -> FinishedWorkout {
        FinishedWorkout(endDate: start.addingTimeInterval(minutes * 60), name: "T", startDate: start,
                        muscleGroup: 1, workoutType: Int(type.rawValue), exercisesSequenceID: [])
    }

    private func external(_ type: HKWorkoutActivityType, from start: Date, minutes: Double = 30) -> ExternalWorkout {
        ExternalWorkout(start: start, end: start.addingTimeInterval(minutes * 60), activityType: Int(type.rawValue))
    }

    private let cardio = GoalCategory(id: "group.cardio", customName: "Cardio", activityTypes: [
        Int(HKWorkoutActivityType.running.rawValue),
        Int(HKWorkoutActivityType.cycling.rawValue),
        Int(HKWorkoutActivityType.swimming.rawValue)
    ])

    /// Goals saved before any sport could be picked stored a bare category.
    @Test func decodesGoalsSavedBeforeSports() throws {
        let json = #"[{"category":"gym","targetPerWeek":2},{"category":"running","targetPerWeek":1}]"#
        let goals = try JSONDecoder().decode([WeeklyGoal].self, from: Data(json.utf8))
        #expect(goals == [WeeklyGoal(category: .gym, targetPerWeek: 2), WeeklyGoal(category: .running, targetPerWeek: 1)])
    }

    @Test func groupsRoundTrip() throws {
        let goal = WeeklyGoal(category: cardio, targetPerWeek: 3)
        let decoded = try JSONDecoder().decode(WeeklyGoal.self, from: JSONEncoder().encode(goal))
        #expect(decoded == goal)
        #expect(decoded.category.displayName == "Cardio")
        #expect(decoded.category.groupSports.map(\.id) == ["running", "type.13", "type.46"])
    }

    @Test func groupCountsAnyOfItsSports() {
        let history = [finished(.running, from: date(26)), finished(.swimming, from: date(27)), finished(.yoga, from: date(27))]
        #expect(completedThisWeek(cardio, history: history, now: date(28), calendar: calendar) == 2)
    }

    /// A swim recorded by Apple's Workout app counts — but only this week's.
    @Test func countsOtherAppsWorkouts() {
        let swimming = GoalCategory.sport(.swimming)
        let external = [external(.swimming, from: date(27)), external(.swimming, from: date(25))]  // Sunday = last week
        #expect(completedThisWeek(swimming, history: [], external: external, now: date(28), calendar: calendar) == 1)
    }

    /// The same run recorded by TrainingLab and another app is one session.
    @Test func countsASessionRecordedTwiceOnce() {
        let history = [finished(.running, from: date(27, hour: 10))]
        let external = [external(.running, from: date(27, hour: 10, minute: 1), minutes: 28),  // same run
                        external(.running, from: date(27, hour: 18))]                          // a second one
        #expect(completedThisWeek(.running, history: history, external: external, now: date(28), calendar: calendar) == 2)
    }

    @Test func runningFromTheFullListIsTheBuiltIn() {
        #expect(GoalCategory.sport(.running) == .running)
        #expect(GoalCategory.allSports.filter { $0.id == "running" }.count == 1)
    }

    /// Every sport in the picker reads as itself, not as "Other", with a
    /// symbol that exists — and no two share a name.
    @Test func everySportHasANameAndSymbol() {
        for type in HKWorkoutActivityType.selectable where type != .other {
            #expect(type.name != HKWorkoutActivityType.other.name, "\(type.rawValue) has no name")
            #expect(UIImage(systemName: type.symbolName) != nil, "\(type.symbolName) missing")
        }
        let names = GoalCategory.allSports.map(\.displayName)
        #expect(Set(names).count == names.count)
    }

    /// History and goals drop another app's copy of a TrainingLab session,
    /// and keep everything else.
    @Test func distinctDropsSessionsRecordedTwice() {
        let history = [finished(.running, from: date(27, hour: 10))]
        let copy = external(.running, from: date(27, hour: 10, minute: 1), minutes: 28)
        let other = external(.swimming, from: date(27, hour: 18))
        #expect(ExternalWorkout.distinct([copy, other], from: history).map(\.id) == [other.id])
    }

    /// The goal card says how many of a goal's sessions came from other apps.
    @Test func splitsOwnAndOtherAppsSessions() {
        let history = [finished(.running, from: date(26))]
        let external = [external(.cycling, from: date(27)), external(.swimming, from: date(25))]  // the swim was last week
        let progress = goalProgressThisWeek(cardio, history: history, external: external, now: date(28), calendar: calendar)
        #expect(progress.own == 1)
        #expect(progress.external == 1)
    }

    /// A goal sport's session is a plain timer for that activity: outdoor
    /// (GPS route) for a ride, indoor for a pool swim.
    @Test func goalSessionsMatchTheirSport() {
        let ride = GoalSessionBuilder.makeWorkout(type: .cycling, uniqueName: "Cycling")
        #expect(ride.workoutActivityType == Int(HKWorkoutActivityType.cycling.rawValue))
        #expect(ride.workoutSessionLocation == HKWorkoutSessionLocationType.outdoor.rawValue)
        #expect(ride.exercisesSequenceID.isEmpty)
        #expect(ride.muscleGroup == WorkoutCategory.cardio.rawValue)

        let swim = GoalSessionBuilder.makeWorkout(type: .swimming, uniqueName: "Swimming")
        #expect(swim.workoutSessionLocation == HKWorkoutSessionLocationType.indoor.rawValue)
        #expect(GoalSessionBuilder.muscleGroup(for: .yoga) == .yoga)
    }
}

// MARK: - Gym logging

@Suite("Per-exercise plans")
struct ExercisePlanTests {

    private func makeContext() throws -> ModelContext {
        let container = try ModelContainer(
            for: Exercise.self, Workout.self, Plan.self, FinishedWorkout.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        )
        return ModelContext(container)
    }

    private func workout(setLength: Double = 4) -> Workout {
        Workout(infoText: "", isUserGenerated: true, muscleGroup: WorkoutCategory.legs.rawValue, setLength: setLength,
                straightSets: false, difficultyInt: 2, name: "T", duration: 30, exercisesSequenceID: [],
                finishedExercisesSequence: [], workoutActivityType: 0, workoutSessionLocation: 0)
    }

    /// A workout from before per-exercise plans keeps its old sets and reps.
    @Test func exercisesWithoutAPlanUseTheOldValues() {
        let squat = Exercise(id: "squat", difficultyInt: 2, equipment: [], muscleGroup: 5, name: "Squat")
        squat.repCount = 8
        let w = workout(setLength: 4)
        #expect(w.plan(for: squat) == ExercisePlan(sets: 4, reps: 8))
        w.exercisePlans = ["squat": ExercisePlan(sets: 5, reps: 5)]
        #expect(w.plan(for: squat) == ExercisePlan(sets: 5, reps: 5))
    }

    /// Linked neighbours share a superset group; the rest have none.
    @Test func linkedExercisesFormASuperset() {
        let exercises = ["a", "b", "c", "d"].map { Exercise(id: $0, difficultyInt: 2, equipment: [], muscleGroup: 3, name: $0) }
        var items = exercises.map(PlannedExercise.init(exercise:))
        items[0].linkedToNext = true
        items[1].linkedToNext = true
        let plans = PlannedExercise.plans(items)
        #expect(plans["a"]?.supersetGroup == 0)
        #expect(plans["b"]?.supersetGroup == 0)
        #expect(plans["c"]?.supersetGroup == 0)
        #expect(plans["d"]?.supersetGroup == nil)

        let w = workout()
        w.exercisePlans = plans
        #expect(PlannedExercise.items(for: w, ordered: exercises).map(\.linkedToNext) == [true, true, false, false])
    }

    /// A hand-built gym workout is strength training, indoors — so it counts
    /// toward the Gym goal and lands in Health as such.
    @Test func detailsFollowTheMuscleGroup() {
        #expect(WorkoutDefaults.activityType(forMuscleGroup: WorkoutCategory.chest.rawValue) == .traditionalStrengthTraining)
        #expect(WorkoutDefaults.location(forMuscleGroup: WorkoutCategory.chest.rawValue) == .indoor)
        #expect(WorkoutDefaults.activityType(forMuscleGroup: WorkoutCategory.hiit.rawValue) == .highIntensityIntervalTraining)
        #expect(WorkoutDefaults.activityType(forMuscleGroup: WorkoutCategory.yoga.rawValue) == .yoga)
        #expect(GoalCategory.gym.activityTypes.contains(Int(AddWorkoutDummy().workoutActivityType)))
    }

    /// The generators and catalog updates leave a user's own edits alone.
    @Test func materializeKeepsCustomizedFields() throws {
        let context = try makeContext()
        let def = try #require(GymExerciseCatalog.all.first { $0.repCount > 0 })
        let exercise = Exercise(id: def.id, difficultyInt: def.difficultyInt, equipment: [99], muscleGroup: def.muscleGroup, name: def.name)
        exercise.repCount = def.repCount + 7
        context.insert(exercise)
        exercise.customizedFields = ["repCount", "equipment"]
        let result = def.materialize(in: context, existing: [exercise])
        #expect(result.repCount == def.repCount + 7)
        #expect(result.equipment == [99])

        exercise.customizedFields = []
        _ = def.materialize(in: context, existing: [exercise])
        #expect(exercise.repCount == def.repCount)
        #expect(exercise.equipment == def.equipment)
    }
}

@Suite("Straight-set sequencing")
struct StraightSetSequencerTests {

    private typealias Entry = StraightSetSequencer.Entry

    @Test func staysThenMovesThenFinishes() {
        let entries = [Entry(id: "a", sets: 2, supersetGroup: nil), Entry(id: "b", sets: 1, supersetGroup: nil)]
        #expect(StraightSetSequencer.next(after: 0, entries: entries, done: ["a": 1], skipped: []) == .stay)
        #expect(StraightSetSequencer.next(after: 0, entries: entries, done: ["a": 2], skipped: []) == .move(to: 1))
        #expect(StraightSetSequencer.next(after: 1, entries: entries, done: ["a": 2, "b": 1], skipped: []) == .finish)
    }

    /// A superset alternates set by set, then moves past the group.
    @Test func supersetsAlternate() {
        let entries = [Entry(id: "a", sets: 2, supersetGroup: 0), Entry(id: "b", sets: 2, supersetGroup: 0),
                       Entry(id: "c", sets: 3, supersetGroup: nil)]
        #expect(StraightSetSequencer.next(after: 0, entries: entries, done: ["a": 1], skipped: []) == .move(to: 1))
        #expect(StraightSetSequencer.next(after: 1, entries: entries, done: ["a": 1, "b": 1], skipped: []) == .move(to: 0))
        #expect(StraightSetSequencer.next(after: 1, entries: entries, done: ["a": 2, "b": 2], skipped: []) == .move(to: 2))
    }

    /// Skipped exercises count as done; one jumped past comes back at the end.
    @Test func skipsAndWrapsAround() {
        let entries = [Entry(id: "a", sets: 3, supersetGroup: nil), Entry(id: "b", sets: 1, supersetGroup: nil),
                       Entry(id: "c", sets: 1, supersetGroup: nil)]
        #expect(StraightSetSequencer.next(after: 0, entries: entries, done: [:], skipped: ["a"]) == .move(to: 1))
        #expect(StraightSetSequencer.next(after: 2, entries: entries, done: ["b": 1, "c": 1], skipped: []) == .move(to: 0))
        #expect(StraightSetSequencer.next(after: 2, entries: entries, done: ["b": 1, "c": 1], skipped: ["a"]) == .finish)
    }
}

@Suite("Set kinds, 1RM and recent sessions")
struct SetKindStatsTests {

    private let warmup = SetDetail(kind: .warmup)
    private let working = SetDetail()
    private let drop = SetDetail(kind: .drop)

    private func snapshot(_ id: String, day: Double, weights: [Double], reps: [Int], details: [SetDetail],
                          note: String? = nil) -> WorkoutStats.Snapshot {
        WorkoutStats.Snapshot(id: id, endDate: Date(timeIntervalSince1970: day * 86_400),
                              setWeights: ["bench": weights], setReps: ["bench": reps],
                              log: SessionLog(setDetails: ["bench": details], exerciseNotes: note.map { ["bench": $0] } ?? [:]))
    }

    /// Warm-ups add no volume; drop sets do.
    @Test func volumeSkipsWarmUps() {
        let s = snapshot("1", day: 1, weights: [40, 100, 70], reps: [10, 5, 10], details: [warmup, working, drop])
        #expect(WorkoutStats.volumeKilograms(s) == 100 * 5 + 70 * 10)
    }

    /// Neither a heavy warm-up nor a drop set is a PR or the next start weight.
    @Test func recordsAndStartWeightUseWorkingSets() {
        let before = snapshot("1", day: 1, weights: [100], reps: [5], details: [working])
        let today = snapshot("2", day: 2, weights: [120, 95, 60], reps: [1, 5, 10], details: [warmup, working, drop])
        #expect(WorkoutStats.personalRecordExerciseIDs(current: today, history: [before]).isEmpty)
        #expect(WorkoutStats.lastLoggedWeightKg(forExerciseID: "bench", in: [before, today]) == 95)
    }

    /// Records without details are all working sets, as before.
    @Test func oldRecordsAreWorkingSets() {
        let old = WorkoutStats.Snapshot(id: "1", endDate: .now, setWeights: ["bench": [80, 85]], setReps: ["bench": [5, 5]])
        #expect(old.workingSets("bench").count == 2)
    }

    @Test func estimatesTheOneRepMax() throws {
        let fiveReps = try #require(WorkoutStats.estimatedOneRepMaxKg(kg: 100, reps: 5))
        #expect(abs(fiveReps - 116.666) < 0.01)
        #expect(WorkoutStats.estimatedOneRepMaxKg(kg: 100, reps: 1) == 100)
        #expect(WorkoutStats.estimatedOneRepMaxKg(kg: 100, reps: 10) != nil)
        #expect(WorkoutStats.estimatedOneRepMaxKg(kg: 100, reps: 11) == nil)
        #expect(WorkoutStats.estimatedOneRepMaxKg(kg: 100, reps: 15) == nil)
        #expect(WorkoutStats.estimatedOneRepMaxKg(kg: 0, reps: 5) == nil)
    }

    @Test func recentSessionsAreNewestFirstWithNotes() {
        let history = [snapshot("1", day: 1, weights: [80], reps: [5], details: [working]),
                       snapshot("2", day: 3, weights: [40, 90], reps: [10, 3], details: [warmup, working], note: "Seat 4"),
                       snapshot("3", day: 2, weights: [85], reps: [5], details: [working])]
        let sessions = WorkoutStats.recentSessions(forExerciseID: "bench", in: history, limit: 2)
        #expect(sessions.map(\.id) == ["2", "3"])
        #expect(sessions.first?.note == "Seat 4")
        #expect(sessions.first?.bestE1RM == WorkoutStats.estimatedOneRepMaxKg(kg: 90, reps: 3))
    }

    /// Warm-up and drop sets are marked, RIR is shown, and weight on a
    /// bodyweight exercise reads as added.
    @Test @MainActor func formatsMarkedSets() {
        let unit = SettingsManager.shared.weightUnit
        let w = NSLocalizedString("W", comment: "Set marker: warm-up set, before the weight")
        let rir = String(format: NSLocalizedString("RIR %d", comment: "Set marker: reps in reserve"), 2)
        #expect(unit.formatSet(WorkoutStats.LoggedSet(kg: 40, reps: 10, detail: warmup))
                == "\(w) \(unit.formatSet(kilograms: 40, reps: 10))")
        #expect(unit.formatSet(WorkoutStats.LoggedSet(kg: 80, reps: 8, detail: SetDetail(repsInReserve: 2)))
                == "\(unit.formatSet(kilograms: 80, reps: 8)) (\(rir))")
        #expect(unit.formatSet(WorkoutStats.LoggedSet(kg: 10, reps: 8, detail: working), bodyweight: true)
                == "+\(unit.formatSet(kilograms: 10, reps: 8))")
    }

    /// Saved data from before these fields decodes.
    @Test func olderDataStillDecodes() throws {
        let log = try JSONDecoder().decode(SessionLog.self, from: Data("{}".utf8))
        #expect(log == SessionLog())
        let snapshotJSON = #"{"workoutID":"w","workoutName":"W","exerciseIndex":1,"setIndex":2,"setCount":3,"startDate":0,"loggedWeights":{},"loggedReps":{}}"#
        let snapshot = try JSONDecoder().decode(ResumeSnapshot.self, from: Data(snapshotJSON.utf8))
        #expect(snapshot.exerciseIDs == nil)
        #expect(snapshot.completedSets == nil)
    }
}

@Suite("Swap suggestions")
struct SwapSuggestionTests {

    /// Built-in exercises are offered by movement pattern, never the exercise
    /// itself or one already in the session.
    @Test func suggestsTheSameMovementPattern() throws {
        let library = GymExerciseCatalog.all.map {
            Exercise(id: $0.id, difficultyInt: $0.difficultyInt, equipment: $0.equipment, muscleGroup: $0.muscleGroup, name: $0.name)
        }
        let bench = try #require(library.first { $0.id == "seed-exercise-bench-press" })
        let pattern = GymExerciseCatalog.all.first { $0.id == bench.id }?.pattern
        let suggestions = SwapSuggestions.candidates(for: bench, library: library,
                                                     availableEquipment: Set(1...30),
                                                     excluded: ["seed-exercise-incline-bench-press"])
        #expect(!suggestions.isEmpty)
        for suggestion in suggestions {
            #expect(suggestion.id != bench.id)
            #expect(suggestion.id != "seed-exercise-incline-bench-press")
            #expect(GymExerciseCatalog.all.first { $0.id == suggestion.id }?.pattern == pattern)
        }
    }
}

@Suite("Progression, rest, plates and workout changes")
struct TrainingAidTests {

    private func set(_ kg: Double, _ reps: Int, rir: Int? = nil) -> WorkoutStats.LoggedSet {
        WorkoutStats.LoggedSet(kg: kg, reps: reps, detail: SetDetail(repsInReserve: rir))
    }

    @Test func addsWeightOnceEveryRepIsDone() {
        let sets = [set(60, 8), set(60, 8, rir: 2), set(60, 9)]
        #expect(ProgressionAdvisor.suggestion(lastSets: sets, targetReps: 8, stepKg: 2.5) == .addWeight(toKg: 62.5))
        // A typed weight between steps goes to the next step.
        #expect(ProgressionAdvisor.suggestion(lastSets: [set(61, 8)], targetReps: 8, stepKg: 2.5) == .addWeight(toKg: 62.5))
        // Pounds: 135 lb → 137.5 lb, though stored in kilograms.
        let lb = WeightUnit.pounds
        let suggestion = ProgressionAdvisor.suggestion(lastSets: [set(lb.toKilograms(135), 8)], targetReps: 8, stepKg: lb.toKilograms(2.5))
        guard case .addWeight(let kg)? = suggestion else { Issue.record("No suggestion in pounds"); return }
        #expect(abs(lb.fromKilograms(kg) - 137.5) < 0.001)
    }

    @Test func lowRecoveryStartsLighter() {
        let last = [set(60, 8), set(60, 8)]
        // 90 % of 60 is 54 → down to the step: 52.5.
        #expect(ProgressionAdvisor.advice(recentSessions: [last], targetReps: 8, stepKg: 2.5, lowRecovery: true)
                == .lighten(toKg: 52.5, reason: .lowRecovery))
        // Without weight there's nothing to take off: repeat last time.
        #expect(ProgressionAdvisor.advice(recentSessions: [[set(0, 12)]], targetReps: 12, stepKg: 2.5, lowRecovery: true) == nil)
        // A normal day keeps the usual progression.
        #expect(ProgressionAdvisor.advice(recentSessions: [last], targetReps: 8, stepKg: 2.5, lowRecovery: false)
                == .addWeight(toKg: 62.5))
    }

    @Test func threeShortSessionsAtOneWeightLighten() {
        let short = [set(80, 5), set(80, 4)]
        #expect(ProgressionAdvisor.advice(recentSessions: [short, short, short], targetReps: 5, stepKg: 2.5, lowRecovery: false)
                == .lighten(toKg: 70, reason: .stalled))   // 72 → 70
        // Two short sessions aren't a stall yet.
        #expect(ProgressionAdvisor.advice(recentSessions: [short, short], targetReps: 5, stepKg: 2.5, lowRecovery: false) == nil)
        // Short at a heavier weight than before is progress, not a stall.
        let lighterBefore = [set(77.5, 5), set(77.5, 4)]
        #expect(ProgressionAdvisor.advice(recentSessions: [short, short, lighterBefore], targetReps: 5, stepKg: 2.5, lowRecovery: false) == nil)
        // A session that made every rep breaks the run.
        #expect(ProgressionAdvisor.advice(recentSessions: [short, [set(80, 5), set(80, 5)], short], targetReps: 5, stepKg: 2.5, lowRecovery: false) == nil)
    }

    @Test func lighterIsAlwaysAWholeStepDown() {
        #expect(ProgressionAdvisor.lighter(than: 20, stepKg: 2.5) == 17.5)   // 18 → 17.5
        #expect(ProgressionAdvisor.lighter(than: 10, stepKg: 2.5) == 7.5)    // 9 → 7.5, one step at least
        #expect(ProgressionAdvisor.lighter(than: 2.5, stepKg: 2.5) == nil)   // nothing lighter than one step
        #expect(ProgressionAdvisor.lighter(than: 0, stepKg: 2.5) == nil)
    }

    @Test func repeatsAfterAShortSetOrAFailedOne() {
        #expect(ProgressionAdvisor.suggestion(lastSets: [set(60, 8), set(60, 6)], targetReps: 8, stepKg: 2.5) == nil)
        #expect(ProgressionAdvisor.suggestion(lastSets: [set(60, 8), set(60, 8, rir: 0)], targetReps: 8, stepKg: 2.5) == nil)
        #expect(ProgressionAdvisor.suggestion(lastSets: [set(60, 8)], targetReps: 0, stepKg: 2.5) == nil)
        #expect(ProgressionAdvisor.suggestion(lastSets: [], targetReps: 8, stepKg: 2.5) == nil)
    }

    @Test func bodyweightWithoutLoadGetsARep() {
        let sets = [set(0, 12), set(0, 10)]
        #expect(ProgressionAdvisor.suggestion(lastSets: sets, targetReps: 10, stepKg: 2.5) == .addRep(to: 11))
    }

    private let entries = [StraightSetSequencer.Entry(id: "a", sets: 3, supersetGroup: nil),
                           StraightSetSequencer.Entry(id: "b", sets: 3, supersetGroup: 1),
                           StraightSetSequencer.Entry(id: "c", sets: 3, supersetGroup: 1)]

    @Test func restFollowsSetsButNotDropSetsOrASupersetRound() {
        #expect(RestRule.restsAfter(kind: .working, current: 0, next: .stay, entries: entries))
        #expect(RestRule.restsAfter(kind: .working, current: 0, next: .move(to: 1), entries: entries))
        #expect(RestRule.restsAfter(kind: .warmup, current: 0, next: .stay, entries: entries))
        #expect(!RestRule.restsAfter(kind: .drop, current: 0, next: .stay, entries: entries))
        #expect(!RestRule.restsAfter(kind: .working, current: 0, next: .finish, entries: entries))
        // b → c is the same round; c → b starts the next one.
        #expect(!RestRule.restsAfter(kind: .working, current: 1, next: .move(to: 2), entries: entries))
        #expect(RestRule.restsAfter(kind: .working, current: 2, next: .move(to: 1), entries: entries))
    }

    @Test func loadsPlatesHeaviestFirst() {
        let kg = PlateCalculator.availablePlates(for: .kilograms)
        #expect(PlateCalculator.perSide(total: 100, bar: 20, plates: kg).plates == [25, 15])
        #expect(PlateCalculator.perSide(total: 62.5, bar: 20, plates: kg).plates == [20, 1.25])
        #expect(PlateCalculator.perSide(total: 20, bar: 20, plates: kg).plates.isEmpty)
        let odd = PlateCalculator.perSide(total: 101, bar: 20, plates: kg)
        #expect(odd.plates == [25, 15])
        #expect(abs(odd.remainder - 1) < 0.001)
        #expect(PlateCalculator.perSide(total: 225, bar: 45, plates: PlateCalculator.availablePlates(for: .pounds)).plates == [45, 45])
    }

    @Test func barOptionsKeepTheSavedBar() {
        #expect(PlateCalculator.barOptionsKg(for: .kilograms, current: 20) == [20, 15, 10])
        // A 20 kg bar stays selectable after switching to pounds.
        let pounds = PlateCalculator.barOptionsKg(for: .pounds, current: 20)
        #expect(pounds.count == 4)
        #expect(pounds.last == 20)
        #expect(PlateCalculator.barOptionsKg(for: .pounds, current: WeightUnit.pounds.toKilograms(45)).count == 3)
    }

    @Test func difficultyLevelsShareOneScale() {
        #expect(DifficultyLevel.allCases.map(\.rawValue) == [1, 2, 3])
        // Values outside the scale read as intermediate, as before.
        #expect(DifficultyLevel.name(for: 0) == DifficultyLevel.intermediate.name)
        #expect(DifficultyLevel.name(for: 3) == DifficultyLevel.advanced.name)
    }

    private let saved = ["a": ExercisePlan(sets: 3, reps: 10), "b": ExercisePlan(sets: 4, reps: 8)]

    @Test func noChangeWhenRunAsSaved() {
        #expect(RoutineChanges.detect(savedIDs: ["a", "b"], savedPlans: saved, sessionIDs: ["a", "b"], sessionPlans: [:]) == nil)
        // A session plan equal to the saved one isn't a change either.
        #expect(RoutineChanges.detect(savedIDs: ["a", "b"], savedPlans: saved, sessionIDs: ["a", "b"],
                                      sessionPlans: ["a": ExercisePlan(sets: 3, reps: 10)]) == nil)
    }

    @Test func reorderSwapAndSetsAreChanges() throws {
        let reordered = try #require(RoutineChanges.detect(savedIDs: ["a", "b"], savedPlans: saved,
                                                           sessionIDs: ["b", "a"], sessionPlans: [:]))
        #expect(reordered.exerciseIDs == ["b", "a"])
        #expect(reordered.plans == saved)

        let swapped = try #require(RoutineChanges.detect(savedIDs: ["a", "b"], savedPlans: saved, sessionIDs: ["a", "c"],
                                                         sessionPlans: ["c": ExercisePlan(sets: 4, reps: 12)]))
        #expect(swapped.plans["c"] == ExercisePlan(sets: 4, reps: 12))
        #expect(swapped.plans["b"] == nil)

        let moreSets = try #require(RoutineChanges.detect(savedIDs: ["a", "b"], savedPlans: saved, sessionIDs: ["a", "b"],
                                                          sessionPlans: ["a": ExercisePlan(sets: 5, reps: 10)]))
        #expect(moreSets.plans["a"]?.sets == 5)
    }

    @Test func historyCSVHasOneRowPerSetAndEscapes() {
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        let log = SessionLog(setDetails: ["bench": [SetDetail(kind: .warmup), SetDetail(repsInReserve: 2)],
                                          "plank": [SetDetail(seconds: 45)]],
                             exerciseNotes: ["bench": "Seat 4, grip wide"])
        let lift = HistoryCSV.Session(name: "Push \"A\"", start: start, end: start.addingTimeInterval(3600),
                                      activity: "Strength", calories: 300.4, note: "",
                                      exercises: [(id: "bench", name: "Bench Press"), (id: "plank", name: "Plank")],
                                      setWeights: ["bench": [40, 80], "plank": [0]], setReps: ["bench": [10, 8], "plank": [0]], log: log)
        let run = HistoryCSV.Session(name: "Run", start: start.addingTimeInterval(86_400), end: start.addingTimeInterval(88_200),
                                     activity: "Running", calories: nil, note: "Felt easy",
                                     exercises: [], setWeights: [:], setReps: [:], log: SessionLog())
        let lines = HistoryCSV.make([run, lift], unit: .kilograms).split(separator: "\n").map(String.init)
        #expect(lines.count == 5)
        #expect(lines[0] == HistoryCSV.header.joined(separator: ","))
        #expect(lines[1].hasPrefix("2027-01-15T"))
        #expect(lines[1].contains(",\"Push \"\"A\"\"\",Strength,60,300,Bench Press,1,warmup,40,kg,10,,,\"Seat 4, grip wide\""))
        #expect(lines[2].hasSuffix("Bench Press,2,working,80,kg,8,,2,"))
        // A timed set: its hold time in seconds.
        #expect(lines[3].hasSuffix("Plank,1,working,0,kg,0,45,,"))
        #expect(lines[4].hasSuffix(",Run,Running,30,,,,,,,,,,Felt easy"))
    }

    /// Text a spreadsheet would run as a formula comes out as plain text,
    /// in every text column; ordinary text and the numbers are untouched.
    @Test func historyCSVNeutralizesFormulas() {
        #expect(HistoryCSV.plainText("=HYPERLINK(\"http://x\")") == "'=HYPERLINK(\"http://x\")")
        for start in ["+", "-", "@", "\t", "\r"] {
            #expect(HistoryCSV.plainText(start + "1+1") == "'" + start + "1+1")
        }
        #expect(HistoryCSV.plainText("Push A") == "Push A")
        #expect(HistoryCSV.plainText("") == "")
        #expect(HistoryCSV.plainText("a=b") == "a=b")

        let start = Date(timeIntervalSince1970: 1_800_000_000)
        let session = HistoryCSV.Session(name: "=cmd|' /C calc'!A0", start: start, end: start.addingTimeInterval(1800),
                                         activity: "Strength", calories: nil, note: "@SUM(A1:A9)",
                                         exercises: [(id: "x", name: "+Bench")], setWeights: ["x": [60]], setReps: ["x": [5]],
                                         log: SessionLog(exerciseNotes: ["x": "-felt heavy"]))
        let lines = HistoryCSV.make([session], unit: .kilograms).split(separator: "\n").map(String.init)
        #expect(lines.count == 3)
        #expect(lines[1].contains(",'=cmd|' /C calc'!A0,Strength,30,,'+Bench,1,working,60,kg,5,,,'-felt heavy"))
        #expect(lines[2].hasSuffix(",,,,,,,,'@SUM(A1:A9)"))
    }

    /// A timed exercise's plan carries its hold; plans saved before holds
    /// existed still decode, and show "timed" until a length is known.
    @Test @MainActor func timedExercisePlansCarryTheirHold() throws {
        let old = try JSONDecoder().decode(ExercisePlan.self, from: Data(#"{"sets":3,"reps":0}"#.utf8))
        #expect(old.seconds == nil)
        #expect(PlannedExercisesSection.summary(sets: 3, reps: 0, seconds: 45) == "3 × 0:45")
        #expect(PlannedExercisesSection.summary(sets: 3, reps: 0, seconds: 90) == "3 × 1:30")
        #expect(PlannedExercisesSection.summary(sets: 4, reps: 8, seconds: 45) == "4 × 8")
        let plan = ExercisePlan(sets: 3, reps: 0, seconds: 60)
        let decoded = try JSONDecoder().decode(ExercisePlan.self, from: JSONEncoder().encode(plan))
        #expect(decoded.seconds == 60)
        // Only strength workouts hold; yoga and circuits keep their own pace.
        #expect(WorkoutCategory.holdsTimedExercises(WorkoutCategory.core.rawValue))
        #expect(WorkoutCategory.holdsTimedExercises(WorkoutCategory.fullbody.rawValue))
        #expect(!WorkoutCategory.holdsTimedExercises(WorkoutCategory.yoga.rawValue))
        #expect(!WorkoutCategory.holdsTimedExercises(WorkoutCategory.hiit.rawValue))
    }

    /// A timed set shows how long it was held, after any added weight; sets
    /// logged before hold times existed still decode.
    @Test func timedSetsShowTheirHoldTime() throws {
        let unit = WeightUnit.kilograms
        let plank = WorkoutStats.LoggedSet(kg: 0, reps: 0, detail: SetDetail(seconds: 45))
        #expect(unit.formatSet(plank) == "0:45")
        let weighted = WorkoutStats.LoggedSet(kg: 10, reps: 0, detail: SetDetail(seconds: 60))
        #expect(unit.formatSet(weighted, bodyweight: true) == "+10 kg · 1:00")
        let old = try JSONDecoder().decode(SetDetail.self, from: Data(#"{"kind":"working"}"#.utf8))
        #expect(old.seconds == nil)
    }

    @Test func bodyWeightCountsForBodyweightExercisesOnly() throws {
        let log = SessionLog(bodyWeightKg: 80, bodyweightExerciseIDs: ["pullup"])
        let volume = WorkoutStats.volumeKilograms(setWeights: ["pullup": [0, 10], "row": [50]],
                                                  setReps: ["pullup": [8, 5], "row": [10]], log: log)
        #expect(volume == 80 * 8 + 90 * 5 + 50 * 10)
        // Older logs have neither field.
        let old = try JSONDecoder().decode(SessionLog.self, from: Data(#"{"sessionNote":"x"}"#.utf8))
        #expect(old.bodyWeightKg == nil)
        #expect(old.bodyweightExerciseIDs.isEmpty)
    }

    @Test func seedPlansFallIntoGoalGroups() {
        func plan(goal: PlanGoal, muscleGroup: WorkoutCategory = .fullbody) -> Plan {
            Plan(id: UUID().uuidString, goal: goal.rawValue, infoText: "", muscleGroup: muscleGroup.rawValue, name: "",
                 difficultyInt: 2, interval: [:], intervalType: "", isUserGenerated: false,
                 workoutsSequenceIDs: [], finishedWorkoutsSequence: [], workoutsInPlan: [])
        }
        #expect(PlanGroup.of(plan(goal: .muscleBuilding)) == .strength)
        #expect(PlanGroup.of(plan(goal: .strengthTraining)) == .strength)
        #expect(PlanGroup.of(plan(goal: .enduranceAndStamina, muscleGroup: .cardio)) == .cardio)
        #expect(PlanGroup.of(plan(goal: .functionalFitness)) == .bodyweight)
        #expect(PlanGroup.of(plan(goal: .flexibilityAndMobility, muscleGroup: .mobilityFlexibility)) == .flexibility)
        #expect(PlanGroup.of(plan(goal: .overallHealthAndWellness)) == .wellness)
        #expect(PlanGroup.of(plan(goal: .other, muscleGroup: .yoga)) == .flexibility)
    }
}

@Suite("App styles")
struct AppThemeTests {

    private func traits(dark: Bool, highContrast: Bool = false, theme: AppTheme = .pistachio,
                        intensity: ColorIntensity = .vivid) -> UITraitCollection {
        UITraitCollection { traits in
            traits.userInterfaceStyle = dark ? .dark : .light
            traits.accessibilityContrast = highContrast ? .high : .normal
            traits.appTheme = theme
            traits.colorIntensity = intensity
        }
    }

    /// Every style stays readable: its accent and quieter text on the page,
    /// on its own cards and on the panels inside them, its body text on both,
    /// and the text on its buttons — 4.5:1 (AA), and 7:1 (AAA) with Increase
    /// Contrast, in light and dark mode, vivid and subtle.
    @Test(arguments: AppTheme.allCases, ColorIntensity.allCases)
    func meetsContrast(_ theme: AppTheme, _ intensity: ColorIntensity) {
        for dark in [false, true] {
            for high in [false, true] {
                let traits = traits(dark: dark, highContrast: high, intensity: intensity)
                let minimum = high ? 7.0 : 4.5
                let context = "\(theme), \(intensity), dark \(dark), high contrast \(high)"
                let surface = theme.rgb(.surface, for: traits)
                let inset = theme.rgb(.inset, for: traits)
                let page: RGB = dark ? .black : .white
                for background in [page, surface, inset] {
                    #expect(theme.rgb(.accent, for: traits).contrast(with: background) >= minimum, "accent, \(context)")
                    #expect(theme.rgb(.accentEnd, for: traits).contrast(with: background) >= minimum, "accent end, \(context)")
                    #expect(theme.rgb(.secondaryText, for: traits).contrast(with: background) >= minimum, "secondary text, \(context)")
                }
                #expect(theme.rgb(.primaryText, for: traits).contrast(with: surface) >= 7, "body text, \(context)")
                #expect(theme.rgb(.primaryText, for: traits).contrast(with: inset) >= 7, "body text on a panel, \(context)")
                #expect(theme.rgb(.fill, for: traits).contrast(with: theme.rgb(.onFill, for: traits)) >= minimum, "button, \(context)")
                #expect(theme.rgb(.fillEnd, for: traits).contrast(with: theme.rgb(.onFill, for: traits)) >= minimum, "button end, \(context)")
            }
        }
    }

    /// Text on a tinted page stays at 4.5:1, and the cards, tinted the same
    /// hue, still stand out from it — all along the tint, on plan pages too.
    /// Frosted cards stand out by their edge and shadow instead.
    /// (With Increase Contrast there's no tint.)
    @Test(arguments: AppTheme.allCases, ColorIntensity.allCases)
    func pageTintKeepsContrast(_ theme: AppTheme, _ intensity: ColorIntensity) {
        for dark in [false, true] {
            let traits = traits(dark: dark, intensity: intensity)
            let page: RGB = dark ? .black : .white
            let surface = theme.rgb(.surface, for: traits)
            for onPlanPages in [false, true] {
                let tint = theme.pageTint(onPlanPages: onPlanPages, intensity: intensity)
                let (top, bottom) = dark ? (tint.top.dark, tint.bottom.dark) : (tint.top.light, tint.bottom.light)
                for step in 0...10 {
                    let tinted = page.mixed(with: top.mixed(with: bottom, by: Double(step) / 10),
                                            by: dark ? tint.darkOpacity : tint.lightOpacity)
                    let context = "\(theme), \(intensity), dark \(dark), plan pages \(onPlanPages), at \(step)/10"
                    for role in [AppTheme.Role.accent, .accentEnd, .secondaryText] {
                        #expect(theme.rgb(role, for: traits).contrast(with: tinted) >= 4.5, "\(role), \(context)")
                    }
                    if !theme.geometry.frostedCards {
                        #expect(surface.contrast(with: tinted) >= 1.05, "cards, \(context)")
                    }
                }
            }
        }
    }

    /// The app's colors follow the style the view carries, not a stored value.
    @Test func themedColorsFollowTheTrait() {
        let ocean = traits(dark: false, theme: .ocean)
        for role in [AppTheme.Role.fill, .surface, .inset, .primaryText] {
            let resolved = AppTheme.themed(role).resolvedColor(with: ocean)
            #expect(resolved == AppTheme.ocean.rgb(role, for: ocean).uiColor)
            #expect(resolved != AppTheme.pistachio.rgb(role, for: ocean).uiColor)
        }
    }

    /// Subtle keeps a style's accent and buttons and mutes its cards, text
    /// and page tint — only in the styles with tinted cards, not in Graphite,
    /// which Settings doesn't offer the switch for.
    @Test func subtleMutesOnlyTheSurroundings() {
        #expect(AppTheme.allCases.filter { !$0.followsColorIntensity } == [.graphite])
        for theme in AppTheme.allCases {
            let vivid = traits(dark: false, theme: theme)
            let subtle = traits(dark: false, theme: theme, intensity: .subtle)
            for role in [AppTheme.Role.accent, .fill, .onFill] {
                #expect(theme.rgb(role, for: subtle) == theme.rgb(role, for: vivid), "\(theme) \(role)")
            }
            let muted = theme.followsColorIntensity
            for role in [AppTheme.Role.surface, .inset, .primaryText, .secondaryText] {
                let (less, more) = (OKLCH(theme.rgb(role, for: subtle)).c, OKLCH(theme.rgb(role, for: vivid)).c)
                #expect(muted ? less < more : less == more, "\(theme) \(role)")
            }
            #expect((theme.pageTint(intensity: .subtle).lightOpacity < theme.pageTint(intensity: .vivid).lightOpacity) == muted, "\(theme) tint")
        }
    }

    /// The derived cards, panels and text are equally light in every style
    /// with tinted cards, so one style can't drift darker than another.
    @Test(arguments: [false, true])
    func derivedLayersShareLightness(dark: Bool) {
        let tinted = AppTheme.allCases.filter(\.followsColorIntensity)
        for role in [AppTheme.Role.surface, .inset, .primaryText, .secondaryText] {
            let lightness = tinted.map { OKLCH($0.rgb(role, for: traits(dark: dark, theme: $0))).l }
            #expect(lightness.max()! - lightness.min()! < 0.005, "\(role), dark \(dark): \(lightness)")
        }
    }

    /// OKLCH round-trips sRGB, and a color too vivid for the screen keeps its
    /// lightness and hue.
    @Test func oklchConverts() {
        for hex: RGB in [0x7A5234, 0x1A5BC4, 0xFF4F8B, 0xF2F3F4, 0x000000, 0xFFFFFF] {
            let back = OKLCH(hex).rgb
            #expect(abs(back.red - hex.red) < 0.001 && abs(back.green - hex.green) < 0.001 && abs(back.blue - hex.blue) < 0.001)
        }
        let white = OKLCH(.white)
        #expect(abs(white.l - 1) < 0.001 && white.c < 0.001)
        let tooVivid = OKLCH(l: 0.6, c: 0.5, h: 200)
        let fitted = OKLCH(tooVivid.rgb)
        #expect(abs(fitted.l - 0.6) < 0.01 && abs(fitted.h - 200) < 2 && fitted.c < 0.5)
    }

    /// The Live Activity's card is the style's dark card; its white text,
    /// the 62 % secondary and the accent all read on it.
    @Test(arguments: AppTheme.allCases, ColorIntensity.allCases)
    func liveActivityStaysReadable(_ theme: AppTheme, _ intensity: ColorIntensity) {
        let card = theme.rgb(.surface, for: traits(dark: true, theme: theme, intensity: intensity))
        #expect(RGB.white.contrast(with: card) >= 7, "\(theme) text")
        #expect(card.mixed(with: .white, by: 0.62).contrast(with: card) >= 4.5, "\(theme) secondary")
        #expect(theme.spec.accent.dark.contrast(with: card) >= 4.5, "\(theme) accent")
    }

    /// Status colors and the accent's shades read on the page, the cards
    /// and the panels in them: text at 4.5:1, shades as icons at 3:1.
    @Test(arguments: AppTheme.allCases)
    func statusColorsAndShadesRead(_ theme: AppTheme) {
        for dark in [false, true] {
            let traits = traits(dark: dark, theme: theme)
            let page: RGB = dark ? .black : .white
            for background in [page, theme.rgb(.surface, for: traits), theme.rgb(.inset, for: traits)] {
                for role in [AppTheme.Role.success, .warning, .danger] {
                    #expect(theme.rgb(role, for: traits).contrast(with: background) >= 4.5, "\(theme) \(role), dark \(dark)")
                }
                for tone in 0..<5 {
                    #expect(theme.tone(tone, for: traits).contrast(with: background) >= 3, "\(theme) tone \(tone), dark \(dark)")
                }
            }
        }
    }

    /// A chart's category colors: the first is the accent, and in every style
    /// and mode no two are so alike that neighbors in a bar blur together.
    @Test(arguments: AppTheme.allCases)
    func chartShadesStayApart(_ theme: AppTheme) {
        func oklab(_ rgb: RGB) -> (Double, Double, Double) {
            let c = OKLCH(rgb)
            return (c.l, c.c * cos(c.h * .pi / 180), c.c * sin(c.h * .pi / 180))
        }
        for dark in [false, true] {
            for intensity in ColorIntensity.allCases {
                let traits = traits(dark: dark, theme: theme, intensity: intensity)
                #expect(theme.chartShade(0, for: traits) == theme.rgb(.accent, for: traits))
                let shades = (0...5).map { oklab(theme.chartShade($0, for: traits)) }
                for i in shades.indices {
                    for j in shades.indices where j > i {
                        let (a, b) = (shades[i], shades[j])
                        let distance = ((a.0 - b.0) * (a.0 - b.0) + (a.1 - b.1) * (a.1 - b.1) + (a.2 - b.2) * (a.2 - b.2)).squareRoot()
                        #expect(distance >= 0.05, "\(theme) shades \(i) and \(j), dark \(dark): \(distance)")
                    }
                }
            }
        }
    }

    @Test func stylesHaveDistinctNames() {
        #expect(Set(AppTheme.allCases.map(\.name)).count == AppTheme.allCases.count)
    }

    /// A stored style that's gone shows the default one and is replaced by it.
    @Test @MainActor func removedStylesBecomeTheDefault() {
        let store = AppTheme.store, before = store?.string(forKey: AppTheme.storageKey), theme = SettingsManager.shared.appTheme
        defer {
            SettingsManager.shared.appTheme = theme
            store?.set(before, forKey: AppTheme.storageKey)
        }
        for removed in ["earth", "indigo"] {
            store?.set(removed, forKey: AppTheme.storageKey)
            #expect(AppTheme.current == .clay)
            AppIconSync.replaceRemovedStyle()
            #expect(store?.string(forKey: AppTheme.storageKey) == "clay")
        }
        store?.set("ocean", forKey: AppTheme.storageKey)
        AppIconSync.replaceRemovedStyle()
        #expect(store?.string(forKey: AppTheme.storageKey) == "ocean")
    }

    /// "App icon in style colors" on picks the style's icon, off the primary
    /// one; every style's name is registered as an alternate icon.
    @Test @MainActor func appIconFollowsStyle() {
        #expect(AppTheme.defaultStyle == .clay)
        #expect(AppIconSync.iconName(for: .clay, enabled: true) == "AppIcon-Clay")
        #expect(AppIconSync.iconName(for: .neon, enabled: true) == "AppIcon-Neon")
        let registered = Set(((Bundle(for: SettingsManager.self).infoDictionary?["CFBundleIcons"] as? [String: Any])?[
            "CFBundleAlternateIcons"] as? [String: Any])?.keys.map { $0 } ?? [])
        for theme in AppTheme.allCases {
            #expect(AppIconSync.iconName(for: theme, enabled: false) == nil)
            if let name = AppIconSync.iconName(for: theme, enabled: true) {
                #expect(registered.contains(name), "\(name) isn't an alternate icon")
            }
        }
    }
}

@Suite("Watch ending the iPhone's workout")
struct WatchEndTests {

    private let start = Date(timeIntervalSince1970: 1_800_000_000)

    private func ended(_ id: String, startedAt: Date?) -> WorkoutState {
        WorkoutState(workoutId: id, workoutName: "Run", isActive: false, startTime: startedAt)
    }

    /// The previous workout's end, delivered late — a queued `.workoutEnd`
    /// or a freshly woken watch — doesn't close the run that just began.
    @Test func anotherWorkoutsEndIsIgnored() {
        let followed = (id: "run-2", start: start)
        #expect(!iOSWorkoutObserver.watchEnded(ended("run-1", startedAt: start.addingTimeInterval(-3_600)),
                                               following: followed, watchRan: true))
    }

    /// A catalog workout keeps its id, so the last run of it has the same
    /// one: its earlier start gives it away.
    @Test func theSameWorkoutsLastRunIsIgnored() {
        let followed = (id: "catalog-push", start: start)
        #expect(!iOSWorkoutObserver.watchEnded(ended("catalog-push", startedAt: start.addingTimeInterval(-1_800)),
                                               following: followed, watchRan: true))
    }

    /// Before the watch has reported the session running, an inactive
    /// state is its placeholder or a failed start, not an end.
    @Test func anEndBeforeTheWatchRanItIsIgnored() {
        let followed = (id: "run-2", start: start)
        #expect(!iOSWorkoutObserver.watchEnded(ended("run-2", startedAt: start.addingTimeInterval(2)),
                                               following: followed, watchRan: false))
    }

    /// The watch's stop button, once it ran the session: the iPhone ends
    /// too — also with the watch's clock a little behind.
    @Test func theWatchsRealEndCounts() {
        let followed = (id: "run-2", start: start)
        #expect(iOSWorkoutObserver.watchEnded(ended("run-2", startedAt: start.addingTimeInterval(3)),
                                              following: followed, watchRan: true))
        #expect(iOSWorkoutObserver.watchEnded(ended("run-2", startedAt: start.addingTimeInterval(-10)),
                                              following: followed, watchRan: true))
        #expect(!iOSWorkoutObserver.watchEnded(WorkoutState(), following: followed, watchRan: true),
                "The placeholder state of a launching watch")
    }
}

@Suite("Loading equipment and calorie rates")
struct LoadingEquipmentAndCalorieTests {

    private func makeContext() throws -> ModelContext {
        let container = try ModelContainer(
            for: Exercise.self, Workout.self, Plan.self, FinishedWorkout.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        )
        return ModelContext(container)
    }

    private func exercise(_ equipment: [Int], id: String = UUID().uuidString) -> Exercise {
        Exercise(id: id, difficultyInt: 2, equipment: equipment, muscleGroup: 1, name: "T")
    }

    /// Sled and Smith machine carry the load like a barbell does, so the logged
    /// weight is the whole load, not weight added to the body.
    @Test func sledAndSmithMachineAreLoaded() {
        #expect(!exercise([Equipment.smithMaschine.rawValue]).isBodyweight)
        #expect(!exercise([Equipment.sled.rawValue]).isBodyweight)
        #expect(exercise([]).isBodyweight)
        #expect(exercise([Equipment.pullUpBar.rawValue]).isBodyweight)
    }

    /// The band carries the load of a band curl or pull-apart, so the body's
    /// weight must not be added to its volume. Hanging from a pull-up bar with
    /// a band (an assisted pull-up) still lifts the body.
    @Test func bandsCarryTheLoadUnlessTheyAssistAPullUp() {
        #expect(!exercise([Equipment.resistanceBands.rawValue]).isBodyweight)
        #expect(!exercise([Equipment.resistanceBands.rawValue, Equipment.exerciseMat.rawValue]).isBodyweight)
        #expect(exercise([Equipment.resistanceBands.rawValue, Equipment.pullUpBar.rawValue]).isBodyweight)
        #expect(!exercise([Equipment.resistanceBands.rawValue, Equipment.dumbbells.rawValue]).isBodyweight)
        #expect(Exercise.resistanceBandsEquipment == Equipment.resistanceBands.rawValue)
        #expect(Exercise.pullUpBarEquipment == Equipment.pullUpBar.rawValue)
    }

    @Test func catalogSmithSquatAndSledPushAreNotBodyweight() throws {
        let context = try makeContext()
        for id in ["seed-exercise-smith-machine-squat", "seed-exercise-sled-push"] {
            let def = try #require(GymExerciseCatalog.byID[id])
            #expect(!def.materialize(in: context, existing: []).isBodyweight, "\(id)")
        }
    }

    /// The catalog's figures are kcal/min; stored per second they must be
    /// small. 0.25 kcal/s is 900 kcal/h — above any listed movement.
    @Test func catalogRatesArePerSecond() {
        for def in GymExerciseCatalog.all {
            #expect(def.caloriesPerSecond > 0, "\(def.id)")
            #expect(def.caloriesPerSecond < 0.25, "\(def.id)")
        }
    }

    @Test func materializeStoresAndCorrectsTheRate() throws {
        let context = try makeContext()
        let def = try #require(GymExerciseCatalog.byID["seed-exercise-bench-press"])
        let fresh = def.materialize(in: context, existing: [])
        #expect(fresh.caloriesPerSecond == def.kcalPerMinute / 60)

        // Older installs stored the per-minute figure in the per-second field.
        let legacy = exercise(def.equipment, id: def.id)
        legacy.caloriesPerSecond = 5
        _ = def.materialize(in: context, existing: [legacy])
        #expect(legacy.caloriesPerSecond == def.caloriesPerSecond)
    }

    /// A phone-only half hour of catalog exercises gets a plausible estimate.
    @Test func catalogWorkoutGetsAnEnergyEstimate() throws {
        let context = try makeContext()
        let rates = ["seed-exercise-bench-press", "seed-exercise-smith-machine-squat", "seed-exercise-lat-pulldown"]
            .compactMap { GymExerciseCatalog.byID[$0]?.materialize(in: context, existing: []).caloriesPerSecond }
        let kcal = try #require(PhoneWorkoutHealthWriter.estimatedEnergy(caloriesPerSecond: rates, duration: 1800))
        #expect(kcal > 30 && kcal < 300)
    }

    /// Saved sessions stop counting the body on Smith/sled sets; real
    /// bodyweight exercises keep it.
    @Test func repairDropsSmithAndSledFromSavedLogs() throws {
        let context = try makeContext()
        context.insert(exercise([Equipment.smithMaschine.rawValue], id: "smith"))
        context.insert(exercise([Equipment.sled.rawValue], id: "sled"))
        context.insert(exercise([Equipment.pullUpBar.rawValue], id: "pullup"))

        let mixed = FinishedWorkout(endDate: .now, name: "T", startDate: .now, muscleGroup: 1,
                                    exercisesSequenceID: ["smith", "pullup"])
        mixed.loggingDetails = SessionLog(bodyWeightKg: 80, bodyweightExerciseIDs: ["smith", "pullup"])
        let sledOnly = FinishedWorkout(endDate: .now, name: "T", startDate: .now, muscleGroup: 1,
                                       exercisesSequenceID: ["sled"])
        sledOnly.loggingDetails = SessionLog(bodyWeightKg: 80, bodyweightExerciseIDs: ["sled"])
        context.insert(mixed)
        context.insert(sledOnly)

        #expect(removeSmithSledFromBodyweightLogs(modelContext: context))
        #expect(mixed.loggingDetails.bodyweightExerciseIDs == ["pullup"])
        #expect(mixed.loggingDetails.bodyWeightKg == 80)
        #expect(mixed.loggingDetails.load("smith", addedKg: 40) == 40)
        #expect(sledOnly.loggingDetails.bodyweightExerciseIDs.isEmpty)
        #expect(sledOnly.loggingDetails.bodyWeightKg == nil)
        #expect(!removeSmithSledFromBodyweightLogs(modelContext: context), "Idempotent")
    }
}

// MARK: - Item managers

@Suite("Item managers")
@MainActor
struct ItemManagerTests {

    private func makeContext() throws -> ModelContext {
        let container = try ModelContainer(
            for: Exercise.self, Workout.self, Plan.self, FinishedWorkout.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        )
        return ModelContext(container)
    }

    @Test func addsExerciseFromDummy() throws {
        let ctx = try makeContext()
        var dummy = AddExerciseDummy()
        dummy.name = "Curl"
        dummy.repCount = 10
        dummy.duration = 30
        ExerciseItemManager.addItem(fromDummy: dummy, in: ctx)
        let saved = try ctx.fetch(FetchDescriptor<Exercise>())
        #expect(saved.map(\.name) == ["Curl"])
        #expect(saved.first?.repCount == 10)
        // Rep-based: no work duration.
        #expect(saved.first?.duration == nil)
    }

    /// Deleting an exercise also takes it out of the workouts that list it.
    @Test func deletingExerciseRemovesItFromWorkouts() throws {
        let ctx = try makeContext()
        let exercise = Exercise(id: "ex", difficultyInt: 2, equipment: [], muscleGroup: 1, name: "Dips")
        ctx.insert(exercise)
        let workout = Workout(id: "w", infoText: "", isUserGenerated: true, muscleGroup: 1, setLength: 3,
                              straightSets: false, difficultyInt: 2, name: "Push", duration: 10,
                              exercisesSequenceID: ["ex", "other", "ex"], finishedExercisesSequence: [],
                              workoutActivityType: 50, workoutSessionLocation: 1)
        ctx.insert(workout)
        ExerciseItemManager.delete(exercise: exercise, in: ctx)
        #expect(try ctx.fetch(FetchDescriptor<Exercise>()).isEmpty)
        #expect(workout.exercisesSequenceID == ["other"])
    }

    @Test func addsWorkoutFromDummy() throws {
        let ctx = try makeContext()
        var dummy = AddWorkoutDummy()
        dummy.workoutName = "Legs"
        dummy.exercisesSequenceID = ["a", "b"]
        WorkoutItemManager.addWorkout(fromDummy: dummy, in: ctx)
        let saved = try ctx.fetch(FetchDescriptor<Workout>())
        #expect(saved.map(\.name) == ["Legs"])
        #expect(saved.first?.exercisesSequenceID == ["a", "b"])
        #expect(saved.first?.isUserGenerated == true)
    }

    /// Deleting a workout also takes it out of the plans that list it.
    @Test func deletingWorkoutRemovesItFromPlans() throws {
        let ctx = try makeContext()
        let workout = Workout(id: "w", infoText: "", isUserGenerated: true, muscleGroup: 1, setLength: 3,
                              straightSets: false, difficultyInt: 2, name: "Push", duration: 10,
                              exercisesSequenceID: [], finishedExercisesSequence: [],
                              workoutActivityType: 50, workoutSessionLocation: 1)
        ctx.insert(workout)
        let plan = Plan(goal: 1, infoText: "", muscleGroup: 1, name: "P", interval: [:], intervalType: "",
                        workoutsSequenceIDs: ["w", "x"], finishedWorkoutsSequence: ["w"])
        ctx.insert(plan)
        WorkoutItemManager.delete(workout: workout, in: ctx)
        #expect(try ctx.fetch(FetchDescriptor<Workout>()).isEmpty)
        #expect(plan.workoutsSequenceIDs == ["x"])
        #expect(plan.finishedWorkoutsSequence.isEmpty)
    }
}

// MARK: - HRV measure (SDNN / RMSSD)

@Suite("HRV measure choice")
struct HRVMeasureTests {

    private typealias Reading = RecoveryMetricsProvider.HRVReading
    private let week = Array(repeating: 50.0, count: RecoveryEstimator.minBaselineDays)

    /// RMSSD takes over only with a full baseline of its own.
    @Test func rmssdWithFullBaselineIsPreferred() {
        let choice = RecoveryMetricsProvider.preferredHRV(rmssd: Reading(recent: 60, history: week),
                                                          sdnn: Reading(recent: 45, history: week))
        #expect(choice.metric == .rmssd)
        #expect(choice.reading.recent == 60)
    }

    /// A watch that just started recording RMSSD keeps scoring on SDNN.
    @Test func newRmssdKeepsSdnnUntilItsBaselineIsFull() {
        let choice = RecoveryMetricsProvider.preferredHRV(rmssd: Reading(recent: 60, history: [55, 58]),
                                                          sdnn: Reading(recent: 45, history: week))
        #expect(choice.metric == .sdnn)
        #expect(choice.reading.recent == 45)
    }

    @Test func rmssdAloneIsUsedWithoutSdnn() {
        let choice = RecoveryMetricsProvider.preferredHRV(rmssd: Reading(recent: 60, history: [55]),
                                                          sdnn: Reading(recent: nil, history: []))
        #expect(choice.metric == .rmssd)
    }

    /// Before iOS 27 (no RMSSD samples) nothing changes.
    @Test func withoutRmssdSdnnIsUsed() {
        let sdnn = Reading(recent: 45, history: [44, 46])
        let choice = RecoveryMetricsProvider.preferredHRV(rmssd: Reading(), sdnn: sdnn)
        #expect(choice.metric == .sdnn)
        #expect(choice.reading == sdnn)
    }

    /// Readings taken asleep win over the rest of the night window.
    @Test func readingPrefersSamplesTakenAsleep() {
        let calendar = Calendar(identifier: .gregorian)
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let night = RecoveryMetricsProvider.lastNightWindow(now: now, calendar: calendar)
        let windows = RecoveryMetricsProvider.HRVWindows(
            night: night, pastNights: [],
            last24h: DateInterval(start: now.addingTimeInterval(-86_400), end: now), pastDayBlocks: [])
        let asleepStart = night.start.addingTimeInterval(4 * 3600)
        let asleep = [(start: asleepStart, end: asleepStart.addingTimeInterval(6 * 3600))]
        let samples = [(date: night.start.addingTimeInterval(3600), value: 30.0),       // evening, awake
                       (date: asleepStart.addingTimeInterval(3600), value: 70.0)]      // asleep
        #expect(RecoveryMetricsProvider.hrvReading(samples, asleep: asleep, windows: windows).recent == 70)
        // No sleep data: the whole night window.
        #expect(RecoveryMetricsProvider.hrvReading(samples, asleep: [], windows: windows).recent == 50)
    }
}

@Suite("Recovery baseline progress")
struct RecoveryBaselineProgressTests {

    /// A short history says it's still learning; a full one doesn't.
    @Test func shortBaselineSaysHowFarAlong() {
        let short = RecoveryEstimator.estimate(from: RecoveryInputs(hrv: 60, hrvBaseline: 50, hrvHistory: [50, 52, 48]))
        let hrv = short.factors.first { $0.systemImage == "waveform.path.ecg" }
        #expect(hrv?.detail.contains("3") == true)
        #expect(hrv?.detail.contains(" · ") == true)

        let full = RecoveryEstimator.estimate(from: RecoveryInputs(hrv: 60, hrvHistory: Array(repeating: 50, count: 10)))
        let fullHRV = full.factors.first { $0.systemImage == "waveform.path.ecg" }
        #expect(fullHRV != nil)
        #expect(fullHRV?.detail.contains(" · ") == false)
    }
}

// MARK: - Heart-rate zones

@Suite("Heart-rate zones")
struct HeartRateZoneTests {

    private func times(_ minutes: [Double]) -> HeartRateZoneTimes {
        HeartRateZoneTimes(zones: minutes.enumerated().map {
            HeartRateZoneTimes.Zone(number: $0.offset + 1, lowerBPM: nil, upperBPM: nil, seconds: $0.element * 60)
        })
    }

    /// Lowest zone 2, highest 9, any zone count.
    @Test func zoneEffortSpansTheScale() {
        #expect(HeartRateZoneTimes.effort(ofZone: 1, count: 5) == 2)
        #expect(HeartRateZoneTimes.effort(ofZone: 5, count: 5) == 9)
        #expect(HeartRateZoneTimes.effort(ofZone: 2, count: 3) == 5.5)
    }

    @Test func effortIsTimeWeighted() {
        // 20 min easy, 20 min at the top: halfway.
        #expect(times([20, 0, 0, 0, 20]).effort == 5.5)
        // All in zone 3 of 5.
        #expect(times([0, 0, 30, 0, 0]).effort == 5.5)
    }

    /// A few minutes of heart rate isn't a session's effort.
    @Test func tooLittleDataHasNoEffort() {
        #expect(times([2, 1, 0, 0, 0]).effort == nil)
    }

    @Test func heartRateFindsItsZone() {
        let bounds: [(lower: Double?, upper: Double?)] = [(nil, 120), (120, 140), (140, 160), (160, nil)]
        #expect(HealthMetrics.zoneNumber(bpm: 100, bounds: bounds) == 1)
        #expect(HealthMetrics.zoneNumber(bpm: 120, bounds: bounds) == 2)   // a lower bound belongs to its zone
        #expect(HealthMetrics.zoneNumber(bpm: 159.9, bounds: bounds) == 3)
        #expect(HealthMetrics.zoneNumber(bpm: 190, bounds: bounds) == 4)
        #expect(HealthMetrics.zoneNumber(bpm: 100, bounds: []) == nil)
    }

    /// The wrist taps on a real change: not for the first zone, not for the
    /// same zone, and not again within `zoneAlertInterval`.
    @Test func zoneChangeTapsTheWrist() {
        let now = Date(timeIntervalSince1970: 1_000)
        #expect(HealthMetrics.zoneAlert(from: 2, to: 3, lastAlert: nil, now: now) == .up)
        #expect(HealthMetrics.zoneAlert(from: 4, to: 2, lastAlert: nil, now: now) == .down)
        #expect(HealthMetrics.zoneAlert(from: nil, to: 2, lastAlert: nil, now: now) == nil)
        #expect(HealthMetrics.zoneAlert(from: 3, to: 3, lastAlert: nil, now: now) == nil)
        let recent = now.addingTimeInterval(-(HealthMetrics.zoneAlertInterval - 1))
        #expect(HealthMetrics.zoneAlert(from: 2, to: 3, lastAlert: recent, now: now) == nil)
        let earlier = now.addingTimeInterval(-HealthMetrics.zoneAlertInterval)
        #expect(HealthMetrics.zoneAlert(from: 2, to: 3, lastAlert: earlier, now: now) == .up)
    }

    /// Only endurance sports tap: in a strength workout the zone changes
    /// with every set and rest.
    @Test func onlyEnduranceSportsTap() {
        #expect(HealthMetrics.alertsZoneChanges(activityType: HKWorkoutActivityType.running.rawValue))
        #expect(HealthMetrics.alertsZoneChanges(activityType: HKWorkoutActivityType.cycling.rawValue))
        #expect(HealthMetrics.alertsZoneChanges(activityType: HKWorkoutActivityType.swimming.rawValue))
        #expect(!HealthMetrics.alertsZoneChanges(activityType: HKWorkoutActivityType.traditionalStrengthTraining.rawValue))
        #expect(!HealthMetrics.alertsZoneChanges(activityType: HKWorkoutActivityType.highIntensityIntervalTraining.rawValue))
        #expect(!HealthMetrics.alertsZoneChanges(activityType: 999_999))
    }

    /// The easiest zone gets the first colour and the hardest the last,
    /// whatever the number of zones.
    @Test func zoneColourSpansTheScale() {
        #expect(HealthMetrics.zoneLevel(zone: 1, count: 5, levels: 5) == 0)
        #expect(HealthMetrics.zoneLevel(zone: 3, count: 5, levels: 5) == 2)
        #expect(HealthMetrics.zoneLevel(zone: 5, count: 5, levels: 5) == 4)
        #expect(HealthMetrics.zoneLevel(zone: 3, count: 3, levels: 5) == 4)
        #expect(HealthMetrics.zoneLevel(zone: 9, count: 9, levels: 5) == 4)
        #expect(HealthMetrics.zoneLevel(zone: 12, count: 9, levels: 5) == 4)   // out of range: clamped
        #expect(HealthMetrics.zoneLevel(zone: 1, count: 1, levels: 5) == 0)
    }

    /// A Live Activity state from before the zone (an update installed while
    /// one runs) still decodes, without a zone.
    @Test func liveActivityStateWithoutZoneDecodes() throws {
        let state = WorkoutActivityAttributes.ContentState(
            currentExerciseName: "Bench Press", nextExerciseName: nil, exerciseIndex: 0, totalExercises: 3,
            setIndex: 0, totalSets: 3, isResting: false, isPaused: false, pausedAt: nil, phaseEndDate: nil,
            canCompleteSet: true, loggedSetCount: 0, symbolName: "dumbbell", heartRateZone: 3)
        var json = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(state)) as? [String: Any])
        #expect(json["heartRateZone"] as? Int == 3)
        json["heartRateZone"] = nil
        let old = try JSONDecoder().decode(WorkoutActivityAttributes.ContentState.self,
                                           from: JSONSerialization.data(withJSONObject: json))
        #expect(old.heartRateZone == nil)
        #expect(old.currentExerciseName == "Bench Press")
    }

    /// Payloads from builds without the zone still decode.
    @Test func metricsWithoutZoneDecode() throws {
        let old = #"{"heartRate":130,"timestamp":0}"#.data(using: .utf8)!
        let decoded = try JSONDecoder().decode(HealthMetrics.self, from: old)
        #expect(decoded.heartRate == 130)
        #expect(decoded.heartRateZone == nil)
        let new = try JSONDecoder().decode(HealthMetrics.self,
                                           from: JSONEncoder().encode(HealthMetrics(heartRate: 150, heartRateZone: 3)))
        #expect(new.heartRateZone == 3)
    }
}

@Suite("Zone-weighted training load")
struct ZoneTrainingLoadTests {

    private let start = Date(timeIntervalSince1970: 1_800_000_000)

    private func finished(effort: Int?) -> FinishedWorkout {
        let workout = FinishedWorkout(endDate: start.addingTimeInterval(3600), name: "Run", startDate: start,
                                      muscleGroup: WorkoutCategory.cardio.rawValue,
                                      workoutType: Int(HKWorkoutActivityType.running.rawValue),
                                      exercisesSequenceID: [])
        workout.perceivedEffort = effort
        return workout
    }

    private var hardZones: ZoneSession {
        ZoneSession(start: start.addingTimeInterval(30), end: start.addingTimeInterval(3590),
                    zones: HeartRateZoneTimes(zones: (1...5).map {
                        HeartRateZoneTimes.Zone(number: $0, lowerBPM: nil, upperBPM: nil, seconds: $0 == 5 ? 3000 : 0)
                    }))
    }

    @Test func zonesSetTheEffortOfUnratedSessions() {
        let sessions = TrainingLoad.sessions(history: [finished(effort: nil)], external: [], zoneSessions: [hardZones])
        #expect(sessions[0].effort == 9)
    }

    /// The user's own rating comes first.
    @Test func ratingBeatsZones() {
        let sessions = TrainingLoad.sessions(history: [finished(effort: 4)], external: [], zoneSessions: [hardZones])
        #expect(sessions[0].effort == 4)
    }

    @Test func otherAppsWorkoutsUseTheirZones() {
        let ride = ExternalWorkout(start: start, end: start.addingTimeInterval(3600),
                                   activityType: Int(HKWorkoutActivityType.cycling.rawValue))
        #expect(TrainingLoad.sessions(history: [], external: [ride], zoneSessions: [hardZones])[0].effort == 9)
        #expect(TrainingLoad.sessions(history: [], external: [ride])[0].effort == 5)
    }
}

// MARK: - Backup

@Suite("Backup and restore")
@MainActor
struct BackupTests {

    private func makeContext() throws -> ModelContext {
        let container = try ModelContainer(
            for: Exercise.self, Workout.self, Plan.self, FinishedWorkout.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        )
        return ModelContext(container)
    }

    /// A store with one of everything: an own exercise and an edited
    /// catalog one, a workout with per-exercise plans, a plan with progress
    /// and reminders, and a logged session.
    private func filledContext() throws -> ModelContext {
        let ctx = try makeContext()
        let squat = Exercise(id: "seed-exercise-squat", difficultyInt: 2, equipment: [6], muscleGroup: 3, name: "Squats")
        squat.repCount = 8
        squat.targetWeightKg = 80
        squat.name = "Back squat"
        squat.customizedFields = ["name"]
        let carry = Exercise(id: "own-carry", difficultyInt: 3, equipment: [2], muscleGroup: 5, name: "Farmer carry")
        carry.duration = 40
        carry.symbol = "figure.walk"
        ctx.insert(squat)
        ctx.insert(carry)

        let workout = Workout(id: "own-workout", infoText: "Legs", isUserGenerated: true, muscleGroup: 3, setLength: 4,
                              straightSets: false, difficultyInt: 3, name: "Leg day", duration: 50,
                              exercisesSequenceID: ["seed-exercise-squat", "own-carry"], finishedExercisesSequence: [],
                              exercises: [squat, carry], workoutActivityType: 50, workoutSessionLocation: 2)
        workout.exercisePlans = ["seed-exercise-squat": ExercisePlan(sets: 5, reps: 5, targetWeightKg: 100, supersetGroup: 1)]
        workout.restSeconds = 90
        workout.index = 1_790_000_000.25
        ctx.insert(workout)

        let plan = Plan(id: "own-plan", goal: 2, infoText: "", muscleGroup: 3, name: "Strength block", difficultyInt: 3,
                        workouts: [workout], interval: ["Monday": Date(timeIntervalSince1970: 1_790_000_000)],
                        intervalType: PlanReminderType.fixedDates.rawValue, isUserGenerated: true,
                        workoutsSequenceIDs: ["own-workout", "own-workout"], finishedWorkoutsSequence: ["own-workout"])
        ctx.insert(plan)

        let start = Date(timeIntervalSince1970: 1_790_100_000.123)
        let session = FinishedWorkout(id: "session-1", endDate: start.addingTimeInterval(3_000), name: "Leg day",
                                      startDate: start, muscleGroup: 3, workoutType: 50, caloriesBurned: 420,
                                      additionalData: .walking(distance: 1.2, steps: 1500),
                                      exercisesSequenceID: ["seed-exercise-squat", "own-carry"], exercises: [squat, carry])
        session.setWeights = ["seed-exercise-squat": [60, 100, 100]]
        session.setReps = ["seed-exercise-squat": [10, 5, 5]]
        session.loggingDetails = SessionLog(setDetails: ["seed-exercise-squat": [SetDetail(kind: .warmup)]],
                                            exerciseNotes: ["own-carry": "grip gave out"], sessionNote: "-felt strong",
                                            bodyWeightKg: 78)
        session.perceivedEffort = 8
        ctx.insert(session)
        try ctx.save()
        return ctx
    }

    @Test func roundTripRestoresEverything() throws {
        let backup = TrainingLabBackup.make(context: try filledContext(), settings: .shared)
        let decoded = try TrainingLabBackup.decode(try backup.encoded())
        // Dates are kept to the millisecond: written again, the file is the same.
        #expect(try decoded.encoded() == backup.encoded())
        #expect(decoded.workouts == backup.workouts && decoded.exercises == backup.exercises)

        let target = try makeContext()
        #expect(decoded.preview(in: target) == BackupSummary(exercises: 2, workouts: 1, plans: 1, sessions: 1))
        let summary = decoded.restore(into: target)
        try target.save()
        #expect(summary == BackupSummary(exercises: 2, workouts: 1, plans: 1, sessions: 1))

        let workout = try #require(try target.fetch(FetchDescriptor<Workout>()).first)
        #expect(workout.name == "Leg day" && workout.isUserGenerated && workout.restSeconds == 90)
        #expect(workout.exercisesSequenceID == ["seed-exercise-squat", "own-carry"])
        #expect(Set((workout.exercises ?? []).map(\.id)) == ["seed-exercise-squat", "own-carry"])
        #expect(workout.exercisePlans["seed-exercise-squat"]?.targetWeightKg == 100)
        #expect(workout.createdAt == Date(timeIntervalSince1970: 1_790_000_000.25))

        let plan = try #require(try target.fetch(FetchDescriptor<Plan>()).first)
        #expect(plan.finishedWorkoutsSequence == ["own-workout"] && plan.reminderType == .fixedDates)
        #expect(plan.workouts?.map(\.id) == ["own-workout"])

        let session = try #require(try target.fetch(FetchDescriptor<FinishedWorkout>()).first)
        #expect(abs(session.startDate.timeIntervalSince1970 - 1_790_100_000.123) < 0.001)
        #expect(session.setReps["seed-exercise-squat"] == [10, 5, 5] && session.perceivedEffort == 8)
        #expect(session.loggingDetails.sessionNote == "-felt strong" && session.loggingDetails.bodyWeightKg == 78)
        #expect(session.additionalData == .walking(distance: 1.2, steps: 1500))
        #expect((session.exercises ?? []).count == 2)

        let squat = try #require(try target.fetch(FetchDescriptor<Exercise>()).first { $0.id == "seed-exercise-squat" })
        #expect(squat.name == "Back squat" && squat.customizedFields == ["name"] && squat.targetWeightKg == 80)
    }

    /// Restoring adds; a second restore adds nothing, and what's in the
    /// store wins over the file.
    @Test func restoreNeverDuplicatesOrOverwrites() throws {
        let backup = TrainingLabBackup.make(context: try filledContext(), settings: .shared)
        let target = try makeContext()
        backup.restore(into: target)
        try target.save()

        let workout = try #require(try target.fetch(FetchDescriptor<Workout>()).first)
        workout.name = "Renamed here"
        try target.save()

        #expect(backup.preview(in: target).isEmpty)
        #expect(backup.restore(into: target).isEmpty)
        try target.save()
        #expect(try target.fetchCount(FetchDescriptor<Workout>()) == 1)
        #expect(try target.fetchCount(FetchDescriptor<FinishedWorkout>()) == 1)
        #expect(try target.fetchCount(FetchDescriptor<Exercise>()) == 2)
        #expect(workout.name == "Renamed here")
    }

    /// Records already here gain what they lack, and keep what they have.
    @Test func existingRecordsAreFilledIn() throws {
        let backup = TrainingLabBackup.make(context: try filledContext(), settings: .shared)
        let target = try makeContext()
        // A fresh install's catalog squat, unedited.
        let squat = Exercise(id: "seed-exercise-squat", difficultyInt: 2, equipment: [6], muscleGroup: 3, name: "Squats")
        target.insert(squat)
        // The same plan, not started and without reminders.
        let plan = Plan(id: "own-plan", goal: 2, infoText: "", muscleGroup: 3, name: "Strength block", interval: [:],
                        intervalType: "", isUserGenerated: true, workoutsSequenceIDs: ["own-workout", "own-workout"])
        target.insert(plan)
        backup.restore(into: target)

        #expect(squat.name == "Back squat" && squat.customizedFields == ["name"] && squat.targetWeightKg == 80)
        #expect(plan.finishedWorkoutsSequence == ["own-workout"])
        #expect(plan.reminderType == .fixedDates)

        // Edited here, or further along another way: left alone.
        let edited = try makeContext()
        let mine = Exercise(id: "seed-exercise-squat", difficultyInt: 2, equipment: [6], muscleGroup: 3, name: "Front squat")
        mine.customizedFields = ["name"]
        edited.insert(mine)
        let other = Plan(id: "own-plan", goal: 2, infoText: "", muscleGroup: 3, name: "Strength block", interval: [:],
                         intervalType: "", isUserGenerated: true, workoutsSequenceIDs: ["a", "b"],
                         finishedWorkoutsSequence: ["b"])
        edited.insert(other)
        backup.restore(into: edited)
        #expect(mine.name == "Front squat")
        #expect(other.finishedWorkoutsSequence == ["b"])
    }

    /// A file written by hand or by another version: missing and mistyped
    /// fields take defaults, unreadable records are skipped, unknown keys
    /// and kinds of data don't stop the rest.
    @Test func oddFilesAreReadTolerantly() throws {
        let json = """
        {
          "format": "TrainingLab backup", "version": 1, "futureKey": [1, 2],
          "exercises": [
            {"id": "e1", "name": "Curl", "repCount": "twelve"},
            {"name": "No id"},
            {"id": "", "name": "Empty id"}
          ],
          "workouts": [{"id": "w1", "name": "Arms", "exerciseIDs": ["e1", "gone"], "isUserGenerated": true}],
          "history": [
            {"id": "s1", "name": "Arms", "startDate": "2026-12-01T10:00:00Z", "endDate": "2026-12-01T10:45:00.500Z",
             "additionalData": {"teleporting": {"distance": 3}}},
            {"id": "s2", "name": "No dates"}
          ],
          "settings": {"weightUnit": "stones", "barbellWeightKg": 15}
        }
        """
        let backup = try TrainingLabBackup.decode(Data(json.utf8))
        #expect(backup.exercises.map(\.id) == ["e1"])
        #expect(backup.exercises.first?.repCount == 0)
        #expect(backup.history.map(\.id) == ["s1"])
        #expect(backup.history.first?.additionalData == WorkoutAdditionalData.none)
        #expect(backup.history.first?.duration == 2_700.5)
        #expect(backup.plans.isEmpty && backup.createdAt == .distantPast)
        #expect(backup.settings?.barbellWeightKg == 15)

        let target = try makeContext()
        backup.restore(into: target)
        let workout = try #require(try target.fetch(FetchDescriptor<Workout>()).first)
        #expect(workout.exercisesSequenceID == ["e1", "gone"], "The order is kept as it was")
        #expect(workout.exercises?.map(\.id) == ["e1"], "Only what exists is linked")
    }

    @Test func otherFilesAreRefused() throws {
        func error(_ text: String, maxBytes: Int = TrainingLabBackup.maxBytes) -> BackupError? {
            do {
                _ = try TrainingLabBackup.decode(Data(text.utf8), maxBytes: maxBytes)
                return nil
            } catch {
                return error as? BackupError
            }
        }
        #expect(error("not json") == .notABackup)
        #expect(error(#"{"workouts": []}"#) == .notABackup)
        #expect(error(#"{"format": "Something else", "version": 1}"#) == .notABackup)
        #expect(error(#"{"format": "TrainingLab backup", "version": 99}"#) == .newerVersion)
        #expect(error(#"{"format": "TrainingLab backup", "version": 1}"#, maxBytes: 10) == .tooLarge)
        #expect(error(#"{"format": "TrainingLab backup", "version": 1}"#) == nil)
    }

    @Test func summaryNamesWhatItAdds() {
        #expect(BackupSummary().isEmpty)
        // In the simulator's language: only the numbers are checked.
        let text = BackupSummary(exercises: 0, workouts: 1, plans: 2, sessions: 140).text
        #expect(text.contains("1 ") && text.contains("2 ") && text.contains("140 "), "\(text)")
        #expect(!BackupSummary(exercises: 3).text.contains("0"), "Nothing to add isn't listed")
    }

    @Test func datesKeepTheirMillisecond() {
        #expect(TrainingLabBackup.text(for: Date(timeIntervalSince1970: 1_790_100_000.123)) == "2026-09-22T18:00:00.123Z")
        #expect(TrainingLabBackup.text(for: Date(timeIntervalSince1970: 1_790_100_000.9996)) == "2026-09-22T18:00:01.000Z")
        #expect(TrainingLabBackup.text(for: Date(timeIntervalSince1970: 0)) == "1970-01-01T00:00:00.000Z")
    }

    /// The same record twice (restored, then downloaded from iCloud) is
    /// merged at launch, keeping the fuller copy.
    @Test func sameIDCopiesAreMerged() throws {
        let ctx = try makeContext()
        let start = Date(timeIntervalSince1970: 1_790_000_000)
        let thin = FinishedWorkout(id: "s", endDate: start.addingTimeInterval(60), name: "Run", startDate: start,
                                   muscleGroup: 1, exercisesSequenceID: [])
        let full = FinishedWorkout(id: "s", endDate: start.addingTimeInterval(60), name: "Run", startDate: start,
                                   muscleGroup: 1, exercisesSequenceID: ["e"])
        full.setWeights = ["e": [20, 20]]
        ctx.insert(thin)
        ctx.insert(full)
        for saved in [false, true] {
            let copy = Workout(id: "w", infoText: "", isUserGenerated: true, isSaved: saved, muscleGroup: 1, setLength: 3,
                               straightSets: false, difficultyInt: 2, name: "Mine", duration: 20, exercisesSequenceID: [],
                               finishedExercisesSequence: [], workoutActivityType: 50, workoutSessionLocation: 1)
            ctx.insert(copy)
        }
        // Presets aren't this function's business.
        for _ in 0..<2 {
            ctx.insert(Workout(id: "preset", infoText: "", isUserGenerated: false, muscleGroup: 1, setLength: 3,
                               straightSets: false, difficultyInt: 2, name: "Preset", duration: 20, exercisesSequenceID: [],
                               finishedExercisesSequence: [], workoutActivityType: 50, workoutSessionLocation: 1))
        }
        try ctx.save()

        deduplicateSameIDRecords(modelContext: ctx)
        let sessions = try ctx.fetch(FetchDescriptor<FinishedWorkout>())
        #expect(sessions.count == 1 && sessions.first?.setWeights["e"] == [20, 20])
        let mine = try ctx.fetch(FetchDescriptor<Workout>()).filter { $0.id == "w" }
        #expect(mine.count == 1 && mine.first?.isSaved == true)
        #expect(try ctx.fetch(FetchDescriptor<Workout>()).filter { $0.id == "preset" }.count == 2)
    }
}

// MARK: - App Intents

@Suite("App Intents", .serialized)
@MainActor
struct TrainingAppIntentTests {

    private func makeContext() throws -> ModelContext {
        let container = try ModelContainer(
            for: Exercise.self, Workout.self, Plan.self, FinishedWorkout.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        )
        return ModelContext(container)
    }

    private func workout(_ id: String, _ name: String, own: Bool, hidden: Bool = false, created: TimeInterval = 0) -> Workout {
        let workout = Workout(id: id, infoText: "", isUserGenerated: own, muscleGroup: 1, setLength: 3,
                              straightSets: false, difficultyInt: 2, name: name, duration: 30,
                              exercisesSequenceID: [], finishedExercisesSequence: [],
                              workoutActivityType: 50, workoutSessionLocation: 1)
        workout.isHidden = hidden
        workout.index = created   // `createdAt` is stored here
        return workout
    }

    /// Own workouts first (newest first), then the catalog by name; hidden
    /// ones (For You sessions, retired presets) never.
    @Test func startableWorkoutsOrderAndFilter() throws {
        let ctx = try makeContext()
        ctx.insert(workout("c2", "Zeta", own: false))
        ctx.insert(workout("c1", "Alpha", own: false))
        ctx.insert(workout("o1", "Mine old", own: true, created: 100))
        ctx.insert(workout("o2", "Mine new", own: true, created: 200))
        ctx.insert(workout("h", "Hidden", own: true, hidden: true))
        #expect(WorkoutEntityQuery.startableWorkouts(in: ctx).map(\.id) == ["o2", "o1", "c1", "c2"])
    }

    /// Pause / resume reach the running workout only through the handlers it
    /// installs; with none, the intent says nothing is running.
    @Test func pauseAndResumeNeedARunningWorkout() {
        let session = WorkoutLiveSession.shared
        session.clear()
        #expect(session.pause() == false)
        var paused = 0, resumed = 0
        session.onPause = { paused += 1 }
        session.onResume = { resumed += 1 }
        #expect(session.pause())
        #expect(session.resume())
        #expect(paused == 1 && resumed == 1)
        session.clear()
        #expect(session.resume() == false)
    }

    /// The Control Center switch follows what the running workout publishes,
    /// and ending the workout turns it off.
    @Test func controlStateFollowsTheWorkout() {
        let session = WorkoutLiveSession.shared
        defer { session.clear() }
        WorkoutControlState.publish(.running)
        #expect(WorkoutControlState.current == .running)
        WorkoutControlState.publish(.paused)
        #expect(WorkoutControlState.current == .paused)
        session.clear()
        #expect(WorkoutControlState.current == .none)
    }

    /// The switch pauses when turned off and resumes when turned on; with no
    /// workout in this process it falls back to "No workout".
    @Test func controlSwitchPausesAndResumes() async throws {
        let session = WorkoutLiveSession.shared
        defer { session.clear() }
        var paused = 0, resumed = 0
        session.onPause = { paused += 1 }
        session.onResume = { resumed += 1 }

        let intent = ToggleWorkoutPauseIntent()
        intent.value = false
        _ = try await intent.perform()
        intent.value = true
        _ = try await intent.perform()
        #expect(paused == 1 && resumed == 1)

        // The app was closed mid-workout: the stored state still says running.
        session.clear()
        WorkoutControlState.publish(.running)
        intent.value = false
        _ = try await intent.perform()
        #expect(WorkoutControlState.current == .none)
    }

    @Test func todaysWorkoutControlOpensForYou() async throws {
        defer { AppOpenRequest.shared.showsToday = false }
        AppOpenRequest.shared.showsToday = false
        _ = try await OpenTodaysWorkoutIntent().perform()
        #expect(AppOpenRequest.shared.showsToday)
    }

    /// "Start" hands the workout to the UI — unless one is already running.
    @Test func startIntentRequestsTheWorkout() async throws {
        let settings = SettingsManager.shared
        let savedSnapshot = settings.resumeSnapshot
        defer { settings.resumeSnapshot = savedSnapshot; IntentNavigator.shared.request = nil }
        let entity = WorkoutEntity(workout("w1", "Push", own: true))

        settings.resumeSnapshot = nil
        IntentNavigator.shared.request = nil
        _ = try await StartTrainingWorkoutIntent(workout: entity).perform()
        #expect(IntentNavigator.shared.request == .init(workoutID: "w1", start: true))

        IntentNavigator.shared.request = nil
        settings.resumeSnapshot = ResumeSnapshot(workoutID: "other", workoutName: "Other", exerciseIndex: 0, setIndex: 0,
                                                 setCount: 3, startDate: .now, loggedWeights: [:], loggedReps: [:])
        _ = try await StartTrainingWorkoutIntent(workout: entity).perform()
        #expect(IntentNavigator.shared.request == nil)
    }
}

// MARK: - Workout recap facts

@Suite("Workout recap facts")
@MainActor
struct WorkoutRecapFactsTests {

    private let calendar = Calendar(identifier: .gregorian)

    private func finished(_ name: String, endDaysAgo: Int, kg: Double, reps: Int, effort: Int? = nil) -> FinishedWorkout {
        let end = Date(timeIntervalSince1970: 1_800_000_000).addingTimeInterval(Double(-endDaysAgo) * 86_400)
        let workout = FinishedWorkout(endDate: end, name: name, startDate: end.addingTimeInterval(-45 * 60),
                                      muscleGroup: 1, exercisesSequenceID: ["bench"])
        workout.setWeights = ["bench": [kg, kg, kg]]
        workout.setReps = ["bench": [reps, reps, reps]]
        workout.perceivedEffort = effort
        return workout
    }

    @Test func factsCompareWithTheLastSessionOfTheSameWorkout() {
        let today = finished("Push", endDaysAgo: 0, kg: 60, reps: 8, effort: 7)
        let lastPush = finished("Push", endDaysAgo: 3, kg: 55, reps: 8)
        let olderPush = finished("Push", endDaysAgo: 10, kg: 50, reps: 8)
        let pull = finished("Pull", endDaysAgo: 1, kg: 40, reps: 10)
        let facts = WorkoutRecap.facts(for: today, exercises: [], history: [today, lastPush, olderPush, pull],
                                       prExerciseIDs: [], unit: .kilograms, calendar: calendar)
        #expect(facts.contains("Duration: 45 minutes"))
        #expect(facts.contains("Sets logged: 3"))
        #expect(facts.contains("How hard it felt: 7 of 10"))
        #expect(facts.contains("Last time: 3 days ago"))
        #expect(facts.contains("Volume last time"))
        #expect(!facts.contains("First time"))
    }

    /// More exercises aren't progress: volume compares only what both had.
    @Test func volumeComparesOnlySharedExercises() {
        let today = finished("Push", endDaysAgo: 0, kg: 60, reps: 8)
        today.setWeights["fly"] = [20, 20]
        today.setReps["fly"] = [12, 12]
        let last = finished("Push", endDaysAgo: 3, kg: 50, reps: 8)
        let facts = WorkoutRecap.facts(for: today, exercises: [], history: [today, last],
                                       prExerciseIDs: [], unit: .kilograms, calendar: calendar)
        // Bench only: 3 × 60 × 8 = 1,440 now, 3 × 50 × 8 = 1,200 then.
        #expect(facts.contains("Volume of the exercises also done last time: now"))
        #expect(facts.contains(WeightUnit.kilograms.format(kilograms: 1440)))
        #expect(facts.contains(WeightUnit.kilograms.format(kilograms: 1200)))
        #expect(!facts.contains("Volume last time"))

        let other = finished("Push", endDaysAgo: 3, kg: 50, reps: 8)
        other.setWeights = ["dips": [0, 0]]
        other.setReps = ["dips": [10, 10]]
        let unrelated = WorkoutRecap.facts(for: today, exercises: [], history: [today, other],
                                           prExerciseIDs: [], unit: .kilograms, calendar: calendar)
        #expect(unrelated.contains("Different exercises than last time"))
        #expect(!unrelated.contains("Volume"))
    }

    /// A recap is written once per workout and kept while its facts hold.
    @Test func recapsAreKeptPerWorkout() throws {
        let file = FileManager.default.temporaryDirectory.appending(path: "recaps-\(UUID().uuidString).json")
        RecapStore.useFile(file)
        defer {
            try? FileManager.default.removeItem(at: file)
            RecapStore.useFile(URL.cachesDirectory.appending(path: "workout-recaps.json"))
        }
        RecapStore.store("Strong push day.", for: "w1", facts: "A")
        #expect(RecapStore.text(for: "w1", facts: "A") == "Strong push day.")
        #expect(RecapStore.text(for: "w1", facts: "B") == nil)   // the facts changed
        #expect(RecapStore.text(for: "w2", facts: "A") == nil)
        // Read back from the file, as after a relaunch.
        RecapStore.useFile(file)
        #expect(RecapStore.text(for: "w1", facts: "A") == "Strong push day.")
        // The oldest go once there are too many.
        let start = Date(timeIntervalSince1970: 0)
        for i in 0..<RecapStore.limit {
            RecapStore.store("r\(i)", for: "x\(i)", facts: "A", now: start.addingTimeInterval(Double(i)))
        }
        #expect(RecapStore.text(for: "x0", facts: "A") == nil)
        #expect(RecapStore.text(for: "x\(RecapStore.limit - 1)", facts: "A") != nil)
    }

    @Test func firstSessionSaysSo() {
        let today = finished("Legs", endDaysAgo: 0, kg: 80, reps: 5)
        let facts = WorkoutRecap.facts(for: today, exercises: [], history: [today],
                                       prExerciseIDs: [], unit: .kilograms, calendar: calendar)
        #expect(facts.contains("First time doing this workout"))
    }

    /// The guard that drops a recap: every number must come from the facts.
    @Test func recapNumbersMustComeFromTheFacts() {
        let facts = "Duration: 45 minutes\nTotal volume lifted: 1,440 kg"
        #expect(WorkoutCoach.usesOnlyKnownNumbers("45 strong minutes and 1,440 kg moved.", facts: facts))
        #expect(!WorkoutCoach.usesOnlyKnownNumbers("You burned 500 kcal.", facts: facts))
    }

    /// Model text that runs past its length is dropped (the coach falls back
    /// to its own text, the recap isn't shown or stored).
    @Test func modelTextHasALengthLimit() {
        let facts = "Duration: 45 minutes"
        #expect(WorkoutCoach.isAcceptable("A solid 45 minutes.", facts: facts, maxLength: WorkoutRecap.maxLength))
        #expect(!WorkoutCoach.isAcceptable("", facts: facts, maxLength: WorkoutRecap.maxLength))
        let long = String(repeating: "Great work today. ", count: 40)
        #expect(long.count > WorkoutRecap.maxLength)
        #expect(!WorkoutCoach.isAcceptable(long, facts: facts, maxLength: WorkoutRecap.maxLength))
        #expect(!WorkoutCoach.isAcceptable("A strong push day ahead", facts: facts, maxLength: 10))
    }
}

// MARK: - Photo → workout

@Suite("Photo workout reader")
@MainActor
struct PhotoWorkoutReaderTests {

    /// A JPEG of `width`×`height` pixels tagged with EXIF `orientation`, as
    /// the camera writes a portrait shot (6: stored rotated, shown upright).
    private func jpeg(width: Int, height: Int, orientation: Int) throws -> Data {
        let context = try #require(CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                             space: CGColorSpaceCreateDeviceRGB(),
                                             bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
        context.setFillColor(gray: 0.5, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        let image = try #require(context.makeImage())
        let data = NSMutableData()
        let destination = try #require(CGImageDestinationCreateWithData(data, "public.jpeg" as CFString, 1, nil))
        CGImageDestinationAddImage(destination, image, [kCGImagePropertyOrientation: orientation] as CFDictionary)
        #expect(CGImageDestinationFinalize(destination))
        return data as Data
    }

    @Test func photosAreTurnedUprightAndScaledDown() throws {
        // Stored landscape, tagged "rotate to portrait".
        let portrait = try #require(PhotoWorkoutReader.uprightImage(from: try jpeg(width: 400, height: 300, orientation: 6)))
        #expect(portrait.width == 300 && portrait.height == 400)
        let big = try #require(PhotoWorkoutReader.uprightImage(from: try jpeg(width: 3000, height: 1500, orientation: 1),
                                                               maxPixelSize: 1000))
        #expect(big.width == 1000 && big.height == 500)
        #expect(PhotoWorkoutReader.uprightImage(from: Data("not an image".utf8)) == nil)
    }

    /// Every catalog exercise can be answered by its English name.
    @Test func choicesCoverTheCatalog() {
        let choices = PhotoWorkoutReader.choices(for: GymExerciseCatalog.all)
        for exercise in GymExerciseCatalog.all {
            #expect(choices[exercise.name] != nil, "\(exercise.name) can't be chosen")
        }
    }

    @Test func wordsDropSetsRepsAndSpellOutAbbreviations() {
        #expect(PhotoWorkoutReader.words("BB Bench Press 4x8") == ["barbell", "bench", "press"])
        #expect(PhotoWorkoutReader.words("Pull-ups 3xAMRAP") == ["pull", "up"])
        #expect(PhotoWorkoutReader.words("DB Curls, 3 sets of 12") == ["dumbbell", "curl", "of"])
        #expect(PhotoWorkoutReader.words("Plank 3x45s") == ["plank"])
    }

    /// The lines of a typical whiteboard, including the one the image-only
    /// matching got wrong ("BB Bench Press" → Barbell Row).
    @Test func whiteboardLinesMatchTheirExercises() {
        let choices = PhotoWorkoutReader.choices(for: GymExerciseCatalog.all)
        func name(_ line: String) -> String? { PhotoWorkoutReader.match(line, choices: choices)?.name }
        #expect(name("BB Bench Press 4x8") == "Bench Press")
        #expect(name("DB Row 3x10") == "Dumbbell Row")
        #expect(name("Pull-ups 3xAMRAP") == "Pull-ups")
        #expect(name("Plank 3x45s") == "Plank")
        #expect(name("Incline DB Press") == "Incline Dumbbell Press")
    }

    /// Lines that aren't exercises match nothing (the model then decides).
    @Test func notesMatchNothing() {
        let choices = PhotoWorkoutReader.choices(for: GymExerciseCatalog.all)
        #expect(PhotoWorkoutReader.match("Cooldown: stretch", choices: choices) == nil)
        #expect(PhotoWorkoutReader.match("WOD — Tuesday", choices: choices) == nil)
        #expect(PhotoWorkoutReader.match("4x8", choices: choices) == nil)
    }

    /// Lines are trimmed and cut, and only the first `maxLines` are read.
    @Test func linesAreLimited() {
        let usable = PhotoWorkoutReader.usableLines(["  Bench Press  ", "", String(repeating: "a", count: 500)])
        #expect(usable == ["Bench Press", String(repeating: "a", count: PhotoWorkoutReader.maxLineLength)])
        let many = (1...100).map { "Line \($0)" }
        #expect(PhotoWorkoutReader.usableLines(many).count == PhotoWorkoutReader.maxLines)
    }

    /// A photo listing the whole catalog adds at most `maxExercises`, each
    /// once, and the model is asked about no more than `maxLines` lines.
    @Test func exercisesAreLimited() async {
        let choices = PhotoWorkoutReader.choices(for: GymExerciseCatalog.all)
        let names = GymExerciseCatalog.all.map(\.name)
        let full = await PhotoWorkoutReader.exercises(fromLines: names + names, choices: choices) { _ in nil }
        #expect(full.count == PhotoWorkoutReader.maxExercises)
        #expect(Set(full.map(\.id)).count == full.count)

        var modelCalls = 0
        let notes = await PhotoWorkoutReader.exercises(fromLines: Array(repeating: "WOD — Tuesday", count: 200),
                                                       choices: choices) { _ in
            modelCalls += 1
            return nil
        }
        #expect(notes.isEmpty)
        #expect(modelCalls == PhotoWorkoutReader.maxLines)

        // The model's pick counts toward the limit and is deduplicated too.
        let bench = GymExerciseCatalog.all.first { $0.name == "Bench Press" }
        let picked = await PhotoWorkoutReader.exercises(fromLines: ["WOD", "Tuesday", "BB Bench Press"],
                                                        choices: choices) { _ in bench }
        #expect(picked.map(\.name) == ["Bench Press"])
    }
}

// MARK: - Describe a workout: follow-ups

@Suite("Workout request follow-ups")
struct WorkoutRequestFollowUpTests {

    private let base = KeywordWorkoutParser.parse("45 min upper body")
    private let current = (durationMinutes: 45, intensity: NLIntensity.moderate)

    @Test func shorterAndLongerMoveTheCurrentLength() {
        #expect(base.adjusted(by: "shorter", current: current).durationMinutes == 30)
        #expect(base.adjusted(by: "kürzer", current: current).durationMinutes == 30)
        #expect(base.adjusted(by: "longer", current: current).durationMinutes == 60)
        #expect(base.adjusted(by: "shorter", current: (10, .moderate)).durationMinutes == ParsedWorkoutRequest.durationRange.lowerBound)
    }

    @Test func statedValuesWin() {
        #expect(base.adjusted(by: "make it 30 min", current: current).durationMinutes == 30)
        #expect(base.adjusted(by: "harder", current: current).intensity == .hard)
        #expect(base.adjusted(by: "lockerer", current: current).intensity == .easy)
        let dumbbells = base.adjusted(by: "dumbbells only", current: current)
        #expect(dumbbells.equipmentOnly == KeywordWorkoutParser.parse("dumbbells only").equipmentOnly)
        #expect(!dumbbells.equipmentOnly.isEmpty)
    }

    /// "Without arms" drops them and keeps the rest of the request.
    @Test func exclusionsAddUp() {
        let arms = Set(KeywordWorkoutParser.parse("arms").targetMuscles)
        let adjusted = base.adjusted(by: "without arms", current: current)
        #expect(arms.isSubset(of: adjusted.excluded))
        #expect(adjusted.focus == base.focus)
        #expect(adjusted.durationMinutes == 45)
        #expect(adjusted.targetGroups.allSatisfy { !arms.contains($0) })
    }

    /// Naming another area switches to it, and brings back one excluded before.
    @Test func namingAnAreaSwitchesToIt() {
        let noLegs = KeywordWorkoutParser.parse("full body without legs")
        let legs = noLegs.adjusted(by: "legs instead", current: current)
        #expect(legs.focus == .legs)
        #expect(!legs.targetGroups.isEmpty)
        #expect(legs.excluded.isDisjoint(with: legs.targetMuscles))
    }
}

// MARK: - Exercise preference (For You)

@Suite("Exercise preference")
@MainActor
struct ExercisePreferenceTests {

    private let now = Date(timeIntervalSince1970: 1_790_000_000)
    private let ready = RecoveryEstimate(score: 85, band: .ready, factors: [], hasHealthData: true)
    private let all = Set(Equipment.allCases.map(\.rawValue))

    /// A session that planned `planned` and logged sets for `logged`.
    private func session(daysAgo: Double, planned: [String], logged: [String]) -> FinishedWorkout {
        let end = now.addingTimeInterval(-daysAgo * 86_400)
        let workout = FinishedWorkout(endDate: end, name: "T", startDate: end.addingTimeInterval(-3600),
                                      muscleGroup: WorkoutCategory.back.rawValue, exercisesSequenceID: planned)
        workout.setReps = Dictionary(uniqueKeysWithValues: logged.map { ($0, [8, 8]) })
        return workout
    }

    @Test func scoresDoneSkippedAndUnlogged() {
        let history = [
            session(daysAgo: 1, planned: ["b", "a", "c"], logged: ["a"]),
            session(daysAgo: 3, planned: ["b", "a"], logged: ["a"]),
            session(daysAgo: 5, planned: ["a", "c"], logged: ["a", "c"]),
            session(daysAgo: 7, planned: ["a"], logged: ["a"]),
            // Nothing logged (a watch-only session): no sign of a skip.
            session(daysAgo: 9, planned: ["d"], logged: []),
            // Ended early twice, before "e": not reached isn't skipped.
            session(daysAgo: 11, planned: ["a", "e"], logged: ["a"]),
            session(daysAgo: 13, planned: ["a", "e"], logged: ["a"]),
        ]
        let scores = PersonalizedWorkoutGenerator.exercisePreference(history: history)
        #expect(scores["a"] == 3)        // done six times, capped
        #expect(scores["b"] == -1)       // left out twice before a logged one, never done
        #expect(scores["c"] == 1)        // done once; not reached once
        #expect(scores["d"] == 1)
        #expect(scores["e"] == nil)
        #expect(scores["x"] == nil)
    }

    @Test func todaysRecoveryOnlyCountsWhenMeasuredToday() {
        defer { TodayRecovery.reset() }
        let low = RecoveryEstimate(score: 25, band: .rest, factors: [], hasHealthData: true, signals: [.hrv, .sleep])
        TodayRecovery.record(low, at: now)
        #expect(TodayRecovery.isLow(now: now))
        #expect(!TodayRecovery.isLow(now: now.addingTimeInterval(2 * 86_400)))
        // The neutral default (no signals) isn't a measurement…
        TodayRecovery.record(RecoveryEstimate(score: 25, band: .rest, factors: [], hasHealthData: false), at: now)
        #expect(!TodayRecovery.isLow(now: now))
        // …and training load alone is too little to lower every weight.
        TodayRecovery.record(RecoveryEstimate(score: 25, band: .rest, factors: [], hasHealthData: true,
                                              signals: [.trainingLoad]), at: now)
        #expect(!TodayRecovery.isLow(now: now))
    }

    /// Favourites are for the main lifts; smaller exercises keep rotating,
    /// but a skipped one is still passed over.
    @Test func onlyMainLiftsBecomeFavourites() throws {
        let main = try #require(GymExerciseCatalog.all.first { $0.role == .primary })
        let small = try #require(GymExerciseCatalog.all.first { $0.role > .secondary && $0.repCount > 0 })
        let skippedSmall = try #require(GymExerciseCatalog.all.first { $0.role > .secondary && $0.repCount > 0 && $0.id != small.id })
        let history = (1...3).map { session(daysAgo: Double($0), planned: [skippedSmall.id, main.id, small.id],
                                            logged: [main.id, small.id]) }
        let scores = PersonalizedWorkoutGenerator.exercisePreference(history: history)
        #expect(scores[main.id] == 3)
        #expect(scores[small.id] == 0)
        #expect(scores[skippedSmall.id] == -1)
    }

    @Test func noHistoryKeepsTheSelection() {
        let pool = GymExerciseCatalog.exercises(for: .pull, availableEquipment: all)
        let plain = GymExerciseCatalog.select(from: pool, targetGroups: GymSplit.pull.targetedMuscleGroups,
                                              count: 6, maxDifficulty: 3, rotationSeed: 42)
        let withEmpty = GymExerciseCatalog.select(from: pool, targetGroups: GymSplit.pull.targetedMuscleGroups,
                                                  count: 6, maxDifficulty: 3, rotationSeed: 42, preference: [:], minimumChoices: 3)
        #expect(plain.map(\.id) == withEmpty.map(\.id))
    }

    /// A compound the default plan doesn't pick, but the user does regularly.
    private func familiarAlternative() throws -> (baseline: [String], exercise: GymExerciseDefinition) {
        let generator = PersonalizedWorkoutGenerator(availableEquipment: all, history: [])
        let baseline = try #require(generator.generate(recovery: ready, now: now, split: .pull)).exercises.map(\.id)
        let pool = GymExerciseCatalog.exercises(for: .pull, availableEquipment: all)
        let alternative = try #require(pool.first { $0.role <= .secondary && !baseline.contains($0.id) })
        return (baseline, alternative)
    }

    @Test func prefersExercisesTheUserDoes() throws {
        let (_, alternative) = try familiarAlternative()
        let history = (1...3).map { session(daysAgo: Double($0 * 4), planned: [alternative.id], logged: [alternative.id]) }
        let plan = try #require(PersonalizedWorkoutGenerator(availableEquipment: all, history: history)
            .generate(recovery: ready, now: now, split: .pull))
        #expect(plan.exercises.map(\.id).contains(alternative.id))
    }

    @Test func passesOverExercisesTheUserSkips() throws {
        let (baseline, _) = try familiarAlternative()
        let skippedID = baseline[0]
        let history = (1...2).map { session(daysAgo: Double($0 * 4), planned: [skippedID, "other"], logged: ["other"]) }
        let plan = try #require(PersonalizedWorkoutGenerator(availableEquipment: all, history: history)
            .generate(recovery: ready, now: now, split: .pull))
        #expect(!plan.exercises.map(\.id).contains(skippedID))
    }

    /// Favourites mustn't freeze the plan: Regenerate still gives another one.
    @Test func regenerateStillVariesWithPreferences() throws {
        let (_, alternative) = try familiarAlternative()
        let history = (1...3).map { session(daysAgo: Double($0 * 4), planned: [alternative.id], logged: [alternative.id]) }
        let generator = PersonalizedWorkoutGenerator(availableEquipment: all, history: history)
        let first = try #require(generator.generate(recovery: ready, now: now, variation: 0, split: .pull))
        let second = try #require(generator.generate(recovery: ready, now: now, variation: 1, split: .pull))
        #expect(first.exercises.map(\.id) != second.exercises.map(\.id))
    }
}

// MARK: - Changing today's workout (For You)

@Suite("Today's change")
@MainActor
struct TodayChangeTests {

    private let now = Date(timeIntervalSince1970: 1_790_000_000)
    private let ready = RecoveryEstimate(score: 85, band: .ready, factors: [], hasHealthData: true)
    private let all = Set(Equipment.allCases.map(\.rawValue))

    private func plan(_ text: String, history: [FinishedWorkout] = []) throws -> PersonalizedWorkoutPlan {
        let change = TodayChange(text: text, request: KeywordWorkoutParser.parse(text))
        return try #require(PersonalizedWorkoutGenerator(availableEquipment: all, history: history)
            .generate(recovery: ready, now: now, change: change))
    }

    /// At the default pace (2.5 min a set, 4 sets on a ready day: 10 min an
    /// exercise), a stated length sets the number of exercises; below three,
    /// the sets come down instead.
    @Test func statedLengthSetsTheSize() throws {
        let short = try plan("only 30 minutes")
        #expect(short.durationMinutes == 30)
        #expect(short.exercises.count == 3)
        #expect(short.setLength == 4)
        #expect(short.change?.text == "only 30 minutes")
        #expect(try plan("an hour").exercises.count == 6)
        let twenty = try plan("20 min")
        #expect(twenty.exercises.count == 3)   // never below three…
        #expect(twenty.setLength == 3)         // …so fewer sets: 3 × 3 × 2.5 ≈ 20
    }

    @Test func easyMakesItLighterOnAReadyDay() throws {
        let easy = try plan("something easy")
        #expect(easy.exercises.count == 3)
        #expect(easy.setLength == 2)
    }

    @Test func excludedAreaDropsItsDayAndItsExercises() throws {
        // A negated area isn't the focus: "no legs" is no request for core.
        let parsed = KeywordWorkoutParser.parse("30 min, no legs")
        #expect(parsed.focus == .fullBody)
        #expect(!parsed.targetGroups.contains(WorkoutCategory.legs.rawValue))
        #expect(parsed.targetGroups.count > 1)
        #expect(KeywordWorkoutParser.parse("keine Beine heute").focus == .fullBody)
        #expect(!(try plan("30 min, no legs").changeAreaUnmatched))

        let noLegs = try plan("no legs today")
        #expect(noLegs.split != .leg)
        #expect(!noLegs.availableSplits.contains(.leg))
        #expect(!noLegs.exercises.contains { $0.muscleGroup == WorkoutCategory.legs.rawValue })
    }

    @Test func namedAreaPicksTheDayThatTrainsIt() throws {
        // Back trained yesterday, so pull wouldn't be recommended on its own.
        let end = now.addingTimeInterval(-86_400)
        let history = [FinishedWorkout(endDate: end, name: "T", startDate: end.addingTimeInterval(-3600),
                                       muscleGroup: WorkoutCategory.back.rawValue, exercisesSequenceID: [])]
        let back = try plan("back please", history: history)
        #expect(back.split == .pull || back.split == .pullFullbody)
        #expect(back.recommendedSplit != .pull)
        #expect(!back.changeAreaUnmatched)
    }

    @Test func areaNoDayTrainsFirstIsFlagged() throws {
        let core = try plan("core, 30 min")
        #expect(core.changeAreaUnmatched)
        #expect(core.durationMinutes == 30)   // the rest of the change still applies
        #expect(!(try plan("30 min").changeAreaUnmatched))
        #expect(!(try plan("full body").changeAreaUnmatched))
    }

    /// Changes add up, relative words start from the workout shown, a type of
    /// day switches the focus, and words with nothing to follow change nothing.
    @Test func changesMergeOntoTheCurrentOne() {
        let current = (durationMinutes: 36, intensity: NLIntensity.hard)
        func change(_ base: ParsedWorkoutRequest, _ text: String) -> ParsedWorkoutRequest {
            base.adjusted(by: KeywordWorkoutParser.parse(text), text: text, current: current)
        }
        let none = ParsedWorkoutRequest(focus: .fullBody)
        #expect(change(none, "shorter").durationMinutes == 21)
        #expect(change(none, "longer").durationMinutes == 51)
        #expect(change(none, "easier").intensity == .easy)
        #expect(change(none, "make it a push day").focus == .push)
        #expect(change(none, "hmm, not sure") == none)

        let thirty = change(none, "30 min")
        let both = change(thirty, "no legs")
        #expect(both.durationMinutes == 30)
        #expect(both.excluded.contains(WorkoutCategory.legs.rawValue))
        #expect(both.focus == .fullBody)
    }

    /// "At home" rules out gear, not the floor work a mat is for.
    @Test func atHomeKeepsMatExercises() throws {
        let home = KeywordWorkoutParser.parse("quick core session at home")
        #expect(home.allowedEquipment(available: all) == [Equipment.exerciseMat.rawValue])
        let crunch = try #require(GymExerciseCatalog.all.first { $0.name == "Crunch" })
        #expect(Set(crunch.equipment).isSubset(of: home.allowedEquipment(available: all)))
    }

    @Test func equipmentRestrictionHolds() throws {
        let dumbbells = Set([Equipment.dumbbells.rawValue, Equipment.exerciseMat.rawValue])
        let restricted = try plan("dumbbells only")
        #expect(restricted.exercises.allSatisfy { Set($0.equipment).isSubset(of: dumbbells) })
    }
}

// MARK: - Exercise info

@Suite("Exercise info")
@MainActor
struct ExerciseInfoTests {
    /// Every catalog exercise has a how-to with its parts. Only relaxation
    /// poses (Corpse, Mountain) name no muscles.
    @Test func everyCatalogExerciseHasAGuide() {
        let guides = ExerciseGuide.all
        let missing = GymExerciseCatalog.all.map(\.id).filter { guides[$0] == nil }
        #expect(missing.isEmpty, "No how-to for \(missing.prefix(5))")
        #expect(guides.count == GymExerciseCatalog.all.count)
        for (id, guide) in guides {
            #expect(GymExerciseCatalog.byID[id] != nil, "\(id) isn't in the catalog")
            #expect(guide.cues.count == 3, "\(id)")
            #expect(!guide.mistake.isEmpty, "\(id)")
            #expect(Set(guide.main).isDisjoint(with: guide.also), "\(id) lists a muscle twice")
        }
        let withoutMuscles = guides.filter { $0.value.main.isEmpty }.keys.sorted()
        #expect(withoutMuscles == ["seed-exercise-corpse-pose", "seed-exercise-mountain-pose"])
    }

    /// Every sentence of every how-to, and every muscle, has its text in each
    /// translation. The strings come in the language the tests run in, so
    /// each is first traced back to its English key through that language's
    /// table (an English run shows the keys themselves).
    @Test(arguments: ["de", "es", "fr"])
    func guidesAreTranslated(_ localization: String) throws {
        func table(_ language: String) -> [String: String]? {
            Bundle.main.path(forResource: "Localizable", ofType: "strings", inDirectory: nil, forLocalization: language)
                .flatMap { NSDictionary(contentsOfFile: $0) as? [String: String] }
        }
        let target = try #require(table(localization))
        let running = Bundle.main.preferredLocalizations.first.flatMap(table) ?? [:]
        var keyForShown: [String: String] = [:]
        for (key, value) in running { keyForShown[value] = keyForShown[value] ?? key }
        let shown = ExerciseGuide.all.values.flatMap { $0.cues + [$0.mistake] } + Muscle.allCases.map(\.displayName)
        let missing = shown.filter { text in
            target[text] == nil && keyForShown[text].map { target[$0] == nil } ?? true
        }
        #expect(missing.isEmpty, "No \(localization) for: \(missing.prefix(5))")
    }

    /// A catalog exercise and its saved copy show the same thing.
    @Test func infoFromCatalogAndSavedExerciseAgree() throws {
        let definition = try #require(GymExerciseCatalog.byID["seed-exercise-bench-press"])
        let saved = Exercise(id: definition.id, difficultyInt: definition.difficultyInt,
                             equipment: definition.equipment, muscleGroup: definition.muscleGroup, name: definition.name)
        let fromCatalog = ExerciseInfo(definition), fromSaved = ExerciseInfo(saved)
        #expect(fromCatalog.id == fromSaved.id)
        #expect(fromCatalog.name == fromSaved.name)
        #expect(fromCatalog.difficulty == fromSaved.difficulty)
        #expect(fromCatalog.equipment == fromSaved.equipment)
    }
}

// MARK: - Taking an exercise out by name (For You)

@Suite("Exercise removal")
@MainActor
struct ExerciseRemovalTests {

    private let card: [GymExerciseDefinition] = [
        "seed-exercise-back-squat", "seed-exercise-bench-press", "seed-exercise-leg-press",
        "seed-exercise-lat-pulldown", "seed-exercise-barbell-curl", "seed-exercise-hammer-curls",
        "seed-exercise-clean-and-press", "seed-exercise-close-grip-bench-press"
    ].compactMap { GymExerciseCatalog.byID[$0] }

    private func removed(_ text: String) -> [String] {
        ExerciseRemoval.parse(text, exercises: card).removed.map(\.id).sorted()
    }

    @Test func namedExercisesAreTakenOut() {
        #expect(card.count == 8)
        // The full name takes only that exercise; part of one, every match.
        #expect(removed("no bench") == ["seed-exercise-bench-press", "seed-exercise-close-grip-bench-press"])
        #expect(removed("not bench press") == ["seed-exercise-bench-press"])
        #expect(removed("not exercise bench press") == ["seed-exercise-bench-press"])
        #expect(removed("skip the lat pulldown") == ["seed-exercise-lat-pulldown"])
        #expect(removed("remove leg press") == ["seed-exercise-leg-press"])
        // Plural and short forms; "curls" names both curls.
        #expect(removed("no squats") == ["seed-exercise-back-squat"])
        #expect(removed("no curls") == ["seed-exercise-barbell-curl", "seed-exercise-hammer-curls"])
        // A list, and a name with "and" in it.
        #expect(removed("no squats and leg press") == ["seed-exercise-back-squat", "seed-exercise-leg-press"])
        #expect(removed("no clean and press") == ["seed-exercise-clean-and-press"])
        #expect(removed("ohne Bench Press") == ["seed-exercise-bench-press"])
    }

    /// Areas, equipment and everything else stay with the other parts of a
    /// change.
    @Test func otherChangesAreLeftAlone() {
        for text in ["no legs", "without arms", "no barbell", "no machines", "drop sets", "not too hard",
                     "30 min", "kein Bauch", "no more than 30 minutes"] {
            let result = ExerciseRemoval.parse(text, exercises: card)
            #expect(result.removed.isEmpty, "\(text)")
            #expect(result.rest == text, "\(text)")
        }
    }

    /// "no squats" takes the squat out — not leg work, as "no legs" would.
    @Test func restIsParsedWithoutTheRemoval() {
        let result = ExerciseRemoval.parse("30 min, no squats", exercises: card)
        #expect(result.removed.map(\.id) == ["seed-exercise-back-squat"])
        #expect(result.restSaysSomething)
        let request = KeywordWorkoutParser.parse(result.rest)
        #expect(request.durationMinutes == 30)
        #expect(request.excluded.isEmpty)
        #expect(!ExerciseRemoval.parse("not bench press, please", exercises: card).restSaysSomething)
    }

    @Test func wordFormsMatch() {
        #expect(ExerciseRemoval.same("kniebeugen", "kniebeuge"))
        #expect(!ExerciseRemoval.same("press", "pressdown"))
        #expect(!ExerciseRemoval.same("row", "rowing"))
    }

    /// Only the named exercise goes: the others stay, in order, and the
    /// length follows the shorter list.
    @Test func generatorDropsOnlyTheNamedExercise() throws {
        let now = Date(timeIntervalSince1970: 1_790_000_000)
        let ready = RecoveryEstimate(score: 85, band: .ready, factors: [], hasHealthData: true)
        let generator = PersonalizedWorkoutGenerator(availableEquipment: Set(Equipment.allCases.map(\.rawValue)),
                                                     history: [])
        let before = try #require(generator.generate(recovery: ready, now: now))
        let target = before.exercises[1]
        let change = TodayChange(text: "not \(target.name)", request: ParsedWorkoutRequest(focus: .fullBody),
                                 removedExercises: [target.id])
        let after = try #require(generator.generate(recovery: ready, now: now, change: change))
        #expect(after.split == before.split)
        #expect(after.exercises.map(\.id) == before.exercises.map(\.id).filter { $0 != target.id })
        #expect(after.durationMinutes < before.durationMinutes)
    }
}

// MARK: - Full-body days and pace (For You)

@Suite("Full-body days and pace")
@MainActor
struct FullBodyAndPaceTests {

    private let start = Date(timeIntervalSince1970: 1_790_000_000)
    private let ready = RecoveryEstimate(score: 85, band: .ready, factors: [], hasHealthData: true)
    private let all = Set(Equipment.allCases.map(\.rawValue))

    private func session(daysAgo: Double, minutes: Double, sets: Int, strength: Bool = true) -> FinishedWorkout {
        let end = start.addingTimeInterval(-daysAgo * 86_400)
        let type = strength ? HKWorkoutActivityType.traditionalStrengthTraining : .running
        let workout = FinishedWorkout(endDate: end, name: "T", startDate: end.addingTimeInterval(-minutes * 60),
                                      muscleGroup: 1, workoutType: Int(type.rawValue), exercisesSequenceID: ["a"])
        workout.setReps = ["a": Array(repeating: 8, count: sets)]
        return workout
    }

    @Test func paceIsLearnedFromFinishedWorkouts() {
        #expect(PersonalizedWorkoutGenerator.minutesPerSet(history: []) == PersonalizedWorkoutGenerator.defaultMinutesPerSet)
        // Two usable sessions aren't enough to go on.
        #expect(PersonalizedWorkoutGenerator.minutesPerSet(history: [session(daysAgo: 1, minutes: 60, sets: 20),
                                                                     session(daysAgo: 3, minutes: 60, sets: 20)]) == 2.5)
        // Median of 3, 3.5 and 4 minutes a set; a 2-set session doesn't count.
        let history = [session(daysAgo: 1, minutes: 60, sets: 20), session(daysAgo: 3, minutes: 70, sets: 20),
                       session(daysAgo: 5, minutes: 80, sets: 20), session(daysAgo: 6, minutes: 30, sets: 2)]
        #expect(PersonalizedWorkoutGenerator.minutesPerSet(history: history) == 3.5)
        // Within 1.5…5: a session left running overnight can't make it absurd.
        let slow = (1...3).map { session(daysAgo: Double($0), minutes: 600, sets: 10) }
        #expect(PersonalizedWorkoutGenerator.minutesPerSet(history: slow) == 5)
        // Only gym sessions: a circuit's timed exercises log no sets.
        let circuits = (1...3).map { session(daysAgo: Double($0), minutes: 40, sets: 4, strength: false) }
        #expect(PersonalizedWorkoutGenerator.minutesPerSet(history: circuits) == 2.5)
    }

    /// A slower pace makes the session longer, not harder: the predicted
    /// difficulty stays what it was tuned on.
    @Test func paceDoesNotChangeThePredictedDifficulty() throws {
        let slow = (1...3).map { session(daysAgo: Double($0), minutes: 100, sets: 20) }
        let quick = (1...3).map { session(daysAgo: Double($0), minutes: 40, sets: 20) }
        let slowPlan = try #require(PersonalizedWorkoutGenerator(availableEquipment: all, history: slow)
            .generate(recovery: ready, now: start))
        let quickPlan = try #require(PersonalizedWorkoutGenerator(availableEquipment: all, history: quick)
            .generate(recovery: ready, now: start))
        #expect(slowPlan.durationMinutes > quickPlan.durationMinutes)
        #expect(slowPlan.prediction.rawRating == quickPlan.prediction.rawRating)
    }

    /// "Last trained" on a full-body day is the latest of its main areas,
    /// not legs alone.
    @Test func fullBodyLastTrainedIsTheLatestArea() throws {
        let push = try #require(GymExerciseCatalog.all.first { $0.bucket == .push && $0.role == .primary })
        let legs = try #require(GymExerciseCatalog.all.first { $0.bucket == .legs && $0.role == .primary })
        func done(_ def: GymExerciseDefinition, daysAgo: Double) -> FinishedWorkout {
            let workout = session(daysAgo: daysAgo, minutes: 60, sets: 0)
            workout.exercisesSequenceID = [def.id]
            workout.setReps = [def.id: [8, 8, 8]]
            return workout
        }
        let plan = try #require(PersonalizedWorkoutGenerator(
            availableEquipment: all, history: [done(push, daysAgo: 1), done(legs, daysAgo: 5)], sessionsPerWeek: 2)
            .generate(recovery: ready, now: start))
        #expect(plan.split == .fullBody)
        let hours = try #require(plan.hoursSinceTrained)
        #expect(abs(hours - 24) < 1)
    }

    @Test func lengthFollowsThePace() throws {
        let generator = PersonalizedWorkoutGenerator(availableEquipment: all, history: [])
        let plan = try #require(generator.generate(recovery: ready, now: start))
        // 6 exercises × 4 sets × 2.5 min — not the old flat 36.
        #expect(plan.exercises.count == 6)
        #expect(plan.durationMinutes == 60)
        #expect(PersonalizedWorkoutGenerator.roundedMinutes(7) == 10)
        #expect(PersonalizedWorkoutGenerator.roundedMinutes(43) == 45)
    }

    @Test func sessionsPerWeekFromGoalOrHistory() {
        #expect(PersonalizedWorkoutGenerator.sessionsPerWeek(goalTarget: 4, history: [], now: start) == 4)
        #expect(PersonalizedWorkoutGenerator.sessionsPerWeek(goalTarget: nil, history: [], now: start) == 2)
        // Under two weeks of history: still a newcomer.
        let fresh = (0..<6).map { session(daysAgo: Double($0) * 2, minutes: 60, sets: 20) }
        #expect(PersonalizedWorkoutGenerator.sessionsPerWeek(goalTarget: nil, history: fresh, now: start) == 2)
        // Five a week for four weeks; runs don't count.
        let regular = (0..<20).map { session(daysAgo: Double($0) * 1.4, minutes: 60, sets: 20) }
            + (0..<8).map { session(daysAgo: Double($0) * 3, minutes: 30, sets: 0, strength: false) }
        #expect(PersonalizedWorkoutGenerator.sessionsPerWeek(goalTarget: nil, history: regular, now: start) == 5)
    }

    @Test func fewSessionsAWeekGetAFullBodyDay() throws {
        func recommended(_ perWeek: Int?) throws -> PersonalizedWorkoutPlan {
            try #require(PersonalizedWorkoutGenerator(availableEquipment: all, history: [], sessionsPerWeek: perWeek)
                .generate(recovery: ready, now: start))
        }
        let twice = try recommended(2)
        #expect(twice.split == .fullBody)
        #expect(twice.fullBodyForSessionsPerWeek == 2)
        #expect(try recommended(3).split == .fullBody)
        #expect(try recommended(5).split != .fullBody)
        #expect(try recommended(nil).split != .fullBody)
        // Still on offer in the picker either way.
        #expect(try recommended(5).availableSplits.contains(.fullBody))
    }

    /// Every full-body day has a main lift for legs, push and pull — each one
    /// the equipment allows — at any readiness.
    @Test func fullBodyDayHasLegsPushAndPull() {
        let kinds = Equipment.allCases.filter { $0 != .other }.map(\.rawValue)
        var sets: [Set<Int>] = [Set(kinds)]
        for (i, a) in kinds.enumerated() { for b in kinds[(i + 1)...] { sets.append([a, b, Equipment.exerciseMat.rawValue]) } }
        let bands = [ready,
                     RecoveryEstimate(score: 60, band: .moderate, factors: [], hasHealthData: true),
                     RecoveryEstimate(score: 30, band: .rest, factors: [], hasHealthData: true)]
        var missing: [String] = []
        for equipment in sets {
            for recovery in bands {
                guard let plan = PersonalizedWorkoutGenerator(availableEquipment: equipment, history: [], sessionsPerWeek: 2)
                    .generate(recovery: recovery, now: start), plan.split == .fullBody else { continue }
                let buckets = Set(plan.exercises.map(\.bucket))
                let possible = Set(GymExerciseCatalog.exercises(for: .fullBody, availableEquipment: equipment)
                    .filter { $0.role <= .secondary }.map(\.bucket))
                    .intersection([.legs, .push, .pull])
                if !buckets.isSuperset(of: possible) {
                    missing.append("\(equipment.sorted()) at \(recovery.band): \(plan.exercises.map(\.name))")
                }
            }
        }
        #expect(missing.isEmpty, "\(missing.count) full-body days lack an area, e.g. \(missing.prefix(3))")
    }

    /// Six weeks of following For You: how long each area waits. Push/pull/
    /// legs alone left 10.5 days at two sessions a week.
    @Test func sixWeeksReachEveryAreaOften() {
        for perWeek in [2, 3, 5] {
            let gap = 7.0 / Double(perWeek)
            var history: [FinishedWorkout] = []
            var trained: [TrainingBucket: [Double]] = [:]
            for i in 0..<(perWeek * 6) {
                let day = Double(i) * gap
                let now = start.addingTimeInterval(day * 86_400)
                guard let plan = PersonalizedWorkoutGenerator(availableEquipment: all, history: history,
                                                              sessionsPerWeek: perWeek)
                    .generate(recovery: ready, now: now) else { continue }
                let ids = plan.exercises.map(\.id)
                let done = FinishedWorkout(endDate: now.addingTimeInterval(3600), name: plan.split.displayName,
                                           startDate: now, muscleGroup: plan.split.primaryMuscleGroup,
                                           exercisesSequenceID: ids)
                done.setReps = Dictionary(uniqueKeysWithValues: ids.map { ($0, [8, 8, 8]) })
                history.insert(done, at: 0)
                for bucket in Set(plan.exercises.map(\.bucket)) { trained[bucket, default: []].append(day) }
            }
            for bucket in [TrainingBucket.legs, .push, .pull] {
                let days = trained[bucket] ?? []
                let longest = zip(days.dropFirst(), days).map { $0 - $1 }.max() ?? .infinity
                // Full body: every session (3.5 days apart at 2 a week).
                // Push/pull/legs at 5: every third session, 4.2 days.
                #expect(longest <= 4.5, "\(perWeek)× a week: \(bucket) waits \(longest) days")
            }
        }
    }
}

// MARK: - Vague requests stay whole-body

@Suite("Training-area wording")
@MainActor
struct TrainingAreaWordingTests {
    /// Without the model, a request that names no area must stay a
    /// whole-body session — the fallback the model only ever narrows.
    @Test func keywordsKeepVagueRequestsWholeBody() {
        let vague = (WorkoutAreaEvalCase.tuned + WorkoutAreaEvalCase.fresh).filter(\.wholeBody)
        #expect(vague.count == 14)
        for evalCase in vague {
            #expect(evalCase.isMet(by: KeywordWorkoutParser.parse(evalCase.prompt)), "\(evalCase.prompt)")
        }
    }
}

// MARK: - Model evaluations (Evaluations framework, iOS 27)

/// A "describe a workout" request and what it should produce.
struct ParserEvalSample: SampleProtocol {
    let input: String
    let expected: ParserOutcome?
}

/// `WorkoutParserEvalCase.Outcome` — the parts of a request that change the
/// workout — in the Codable form the framework records.
struct ParserOutcome: Codable, Sendable, Equatable {
    let groups: [Int]
    let durationMinutes: Int?
    let intensity: String?
    let equipment: [Int]

    init(_ request: ParsedWorkoutRequest) {
        let outcome = WorkoutParserEvalCase.Outcome(request)
        groups = outcome.groups.sorted()
        durationMinutes = outcome.durationMinutes
        intensity = outcome.intensity.map { "\($0)" }
        equipment = outcome.equipment.sorted()
    }
}

/// "Describe a workout" as the app parses it (keywords plus the on-device
/// model, `WorkoutRequestParser.parse`) against `WorkoutParserEvalCase.all`:
/// a score per field and for whole requests, to compare prompt and schema
/// changes. Set `rawModel` to measure the model alone.
@available(iOS 27, *)
struct WorkoutParserModelEvaluation: Evaluation {
    static let correct = Metric("correct")
    static let muscles = Metric("muscles")
    static let duration = Metric("duration")
    static let intensity = Metric("intensity")
    static let equipment = Metric("equipment")

    var rawModel = false

    var name: String { rawModel ? "Describe a workout: on-device model alone" : "Describe a workout: parser" }

    var dataset: ArrayLoader<ParserEvalSample> {
        ArrayLoader(samples: WorkoutParserEvalCase.all.map {
            ParserEvalSample(input: $0.prompt, expected: ParserOutcome($0.expected))
        })
    }

    func subject(from sample: ParserEvalSample) async throws -> ModelSubject<ParserOutcome> {
        guard let parsed = await Self.parse(sample.input, rawModel: rawModel) else { throw CancellationError() }
        return ModelSubject(value: ParserOutcome(parsed))
    }

    @MainActor
    private static func parse(_ text: String, rawModel: Bool) async -> ParsedWorkoutRequest? {
        let parser = WorkoutRequestParser()
        return rawModel ? await parser.parseWithModel(text) : await parser.parse(text).request
    }

    private static func check(_ metric: Metric, _ matches: Bool, _ detail: @autoclosure () -> String) -> Metric {
        matches ? metric.passing() : metric.failing(rationale: detail())
    }

    var evaluators: Evaluators {
        Evaluator<ParserEvalSample> { sample, subject in
            Self.check(Self.correct, sample.expected == subject.value, "\(subject.value)")
        }
        Evaluator<ParserEvalSample> { sample, subject in
            Self.check(Self.muscles, sample.expected?.groups == subject.value.groups, "\(subject.value.groups)")
        }
        Evaluator<ParserEvalSample> { sample, subject in
            Self.check(Self.duration, sample.expected?.durationMinutes == subject.value.durationMinutes,
                       "\(String(describing: subject.value.durationMinutes))")
        }
        Evaluator<ParserEvalSample> { sample, subject in
            Self.check(Self.intensity, sample.expected?.intensity == subject.value.intensity,
                       "\(String(describing: subject.value.intensity))")
        }
        Evaluator<ParserEvalSample> { sample, subject in
            Self.check(Self.equipment, sample.expected?.equipment == subject.value.equipment, "equipment differs")
        }
    }

    func aggregateMetrics(using aggregator: inout MetricsAggregator) {
        for metric in [Self.correct, Self.muscles, Self.duration, Self.intensity, Self.equipment] {
            aggregator.computeMean(of: metric)
        }
    }
}

/// A request's expected training areas, in the Codable form the framework records.
struct AreaExpectation: Codable, Sendable, Equatable {
    let required: [Int]
    let allowed: [Int]
    let wholeBody: Bool

    init(_ evalCase: WorkoutAreaEvalCase) {
        required = evalCase.required.map(\.rawValue).sorted()
        allowed = evalCase.allowed.map(\.rawValue).sorted()
        wholeBody = evalCase.wholeBody
    }

    var evalCase: WorkoutAreaEvalCase {
        WorkoutAreaEvalCase(prompt: "",
                            required: Set(required.compactMap(WorkoutCategory.init(rawValue:))),
                            allowed: Set(allowed.compactMap(WorkoutCategory.init(rawValue:))),
                            wholeBody: wholeBody)
    }
}

/// The trained groups a parse came to.
struct AreaGroups: Codable, Sendable, Equatable {
    let groups: [Int]
}

/// No single expected answer — several area sets pass — so `expected` stays
/// nil and `criteria` says what passes.
struct AreaEvalSample: SampleProtocol {
    let input: String
    let expected: AreaGroups?
    let criteria: AreaExpectation
}

/// "Describe a workout" on unusual and vague wording (`WorkoutAreaEvalCase`),
/// scored on the training areas only. `fresh` picks the set never tuned against.
@available(iOS 27, *)
struct WorkoutAreaModelEvaluation: Evaluation {
    static let areas = Metric("areas")

    var fresh = false

    var name: String { fresh ? "Training areas: fresh wording" : "Training areas: tuned wording" }

    var dataset: ArrayLoader<AreaEvalSample> {
        ArrayLoader(samples: (fresh ? WorkoutAreaEvalCase.fresh : WorkoutAreaEvalCase.tuned).map {
            AreaEvalSample(input: $0.prompt, expected: nil, criteria: AreaExpectation($0))
        })
    }

    func subject(from sample: AreaEvalSample) async throws -> ModelSubject<AreaGroups> {
        let groups = await Self.groups(sample.input)
        return ModelSubject(value: AreaGroups(groups: groups))
    }

    @MainActor
    private static func groups(_ text: String) async -> [Int] {
        WorkoutAreaEvalCase.groups(of: await WorkoutRequestParser().parse(text).request).sorted()
    }

    private static func check(_ sample: AreaEvalSample, groups: [Int]) -> Metric {
        var request = ParsedWorkoutRequest(focus: .fullBody)
        request.targetMuscles = groups
        let met = sample.criteria.evalCase.isMet(by: request)
        return met ? areas.passing() : areas.failing(rationale: "\(sample.input) → \(groups)")
    }

    var evaluators: Evaluators {
        Evaluator<AreaEvalSample> { sample, subject in
            Self.check(sample, groups: subject.value.groups)
        }
    }

    func aggregateMetrics(using aggregator: inout MetricsAggregator) {
        aggregator.computeMean(of: Self.areas)
    }
}

/// Opt-in: runs the real model, so it's slow and its score can move. Run with
/// `TEST_RUNNER_RUN_MODEL_EVALUATIONS=1 xcodebuild test … -only-testing:WorkoutAppTests/ModelEvaluationTests`
/// on an Apple Intelligence device or the iOS 27 Simulator.
@Suite("Model evaluations", .enabled(if: ProcessInfo.processInfo.environment["RUN_MODEL_EVALUATIONS"] == "1"))
struct ModelEvaluationTests {

    /// The share of requests parsed fully right. 2026-11-29, iOS 27.2
    /// Simulator: 0.93, then 1.0 once the model quotes the words that name an
    /// area (`areaWords`) — before, requests naming none ("easy recovery
    /// session") came back as core. A prompt or schema change must not drop
    /// below this.
    static let minimumCorrect = 0.9

    @Test func describeAWorkoutParser() async throws {
        guard #available(iOS 27, *) else { return }
        guard await MainActor.run(body: { AppleIntelligence.isAvailable }) else { return }
        let result = try await WorkoutParserModelEvaluation().run()
        print(result.groupedSummary)
        let correct = result.aggregateValue(.mean(of: WorkoutParserModelEvaluation.correct))
        print("EVAL parser correct:", correct)
        #expect(correct >= Self.minimumCorrect)
    }

    /// Unusual and vague wording, areas only. 2026-11-29, iOS 27.2 Simulator:
    /// tuned 21/24 (0.875), fresh 15/18 (0.83); the keyword parser alone
    /// scores 10/24 and 8/18. Misses: goals without a body part ("posture",
    /// "V-taper"), which stay whole-body.
    @Test func trainingAreas() async throws {
        guard #available(iOS 27, *) else { return }
        guard await MainActor.run(body: { AppleIntelligence.isAvailable }) else { return }
        for (fresh, floor) in [(false, 0.8), (true, 0.75)] {
            let result = try await WorkoutAreaModelEvaluation(fresh: fresh).run()
            print(result.groupedSummary)
            let score = result.aggregateValue(.mean(of: WorkoutAreaModelEvaluation.areas))
            print("EVAL areas \(fresh ? "fresh" : "tuned"):", score)
            #expect(score >= floor)
        }
    }

    /// The model alone, for comparing prompts and model versions. Reported,
    /// not enforced: the iOS 27 model fills in unstated fields, which is why
    /// the app takes those from the keywords.
    @Test func onDeviceModelAlone() async throws {
        guard #available(iOS 27, *) else { return }
        guard await MainActor.run(body: { AppleIntelligence.isAvailable }) else { return }
        let result = try await WorkoutParserModelEvaluation(rawModel: true).run()
        print(result.groupedSummary)
        print("EVAL model correct:", result.aggregateValue(.mean(of: WorkoutParserModelEvaluation.correct)))
    }
}

// MARK: - Swimming

@Suite("Swimming")
@MainActor
struct SwimmingTests {

    /// Each pool sets up a swim HealthKit accepts, and reads back the same.
    @Test func poolsRoundTripThroughTheConfiguration() {
        for pool in SwimPool.allCases {
            let configuration = HKWorkoutConfiguration()
            pool.configure(configuration)
            #expect(configuration.activityType == .swimming)
            #expect(SwimPool(configuration: configuration) == pool, "\(pool)")
            if pool == .openWater {
                #expect(configuration.swimmingLocationType == .openWater)
                #expect(configuration.locationType == .outdoor)
                #expect(configuration.lapLength == nil)
            } else {
                #expect(configuration.swimmingLocationType == .pool)
                #expect(configuration.locationType == .indoor)
                #expect(configuration.lapLength != nil)
            }
        }
        // A swim that says nothing about where isn't a pool yet.
        let unknown = HKWorkoutConfiguration()
        unknown.activityType = .swimming
        #expect(SwimPool(configuration: unknown) == nil)
        #expect(SwimPool.pool(lengthMeters: 22.86) == .yards25)
        #expect(SwimPool.pool(lengthMeters: 50) == .meters50)
        #expect(SwimPool.pool(lengthMeters: 25) == .meters25)
    }

    @Test func lengthsAndPace() {
        #expect(SwimMath.lengths(distanceMeters: 1000, pool: .meters25) == 40)
        #expect(SwimMath.lengths(distanceMeters: 1000, pool: .meters50) == 20)
        #expect(SwimMath.lengths(distanceMeters: 24.9, pool: .meters25) == 0)
        #expect(SwimMath.lengths(distanceMeters: 1000, pool: .openWater) == nil)
        // 40 lengths of 25 yd.
        #expect(SwimMath.lengths(distanceMeters: 40 * 25 * 0.9144, pool: .yards25) == 40)
        #expect(abs(SwimMath.displayDistance(meters: 914.4, pool: .yards25) - 1000) < 0.01)

        // 1,000 m in 20 minutes: 2:00 per 100 m.
        let pace = SwimMath.pacePer100(seconds: 20 * 60, distanceMeters: 1000, pool: .meters25)
        #expect(pace == 120)
        #expect(SwimMath.formatPace(112) == "1:52")
        #expect(SwimMath.formatPace(59.6) == "1:00")
        // Not before the first 25.
        #expect(SwimMath.pacePer100(seconds: 60, distanceMeters: 20, pool: .meters25) == nil)
    }

    @Test func energyEstimate() {
        #expect(SwimLog.estimatedEnergy(bodyWeightKg: 70, seconds: 3600) == 490)
        #expect(SwimLog.estimatedEnergy(bodyWeightKg: nil, seconds: 1800) == 245)
    }

    /// What the summary card shows, in yards for a yard pool.
    @Test func summaryValues() {
        let swim = SwimDetails(distanceMeters: 914.4, pool: .yards25, lengths: 40, strokes: 600,
                               activeSeconds: 20 * 60, healthKitID: nil)
        #expect(swim.distanceText.contains("1") && swim.distanceText.contains("yd"))
        #expect(swim.pacePer100 == 120)
        let noPool = SwimDetails(distanceMeters: 1500, pool: nil, lengths: nil, strokes: nil,
                                 activeSeconds: 30 * 60, healthKitID: nil)
        #expect(noPool.pacePer100 == 120)
        #expect(noPool.distanceText.contains("m"))
    }
}

// MARK: - History time breakdown

@Suite("History time breakdown")
struct TimeBreakdownTests {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        calendar.firstWeekday = 2
        return calendar
    }

    private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12))!
    }

    private func entry(_ start: Date, minutes: Double, _ activity: String, area: String? = nil) -> TimeEntry {
        let type: HKWorkoutActivityType = switch activity {
        case "Strength": .traditionalStrengthTraining
        case "Running":  .running
        case "Swimming": .swimming
        default:         .other
        }
        return TimeEntry(id: UUID().uuidString, start: start, duration: minutes * 60, activity: activity,
                         activityType: Int(type.rawValue), area: area)
    }

    /// From 100 hours on, the total drops its minutes (rounded to the hour).
    @Test func totalDropsMinutesFrom100Hours() {
        let hour: TimeInterval = 3600
        #expect(HistoryDuration.format(100 * hour + 37 * 60) == HistoryDuration.format(101 * hour))
        #expect(HistoryDuration.format(250 * hour + 10 * 60) == HistoryDuration.format(250 * hour))
        #expect(HistoryDuration.format(99 * hour + 30 * 60) != HistoryDuration.format(99 * hour))
        #expect(HistoryDuration.format(5 * hour + 30 * 60) != HistoryDuration.format(5 * hour))
        #expect(!HistoryDuration.format(0).isEmpty)
        #expect(!HistoryDuration.format(20).isEmpty)
    }

    @Test func sharesAreLongestFirst() {
        let now = date(2026, 12, 1)
        let entries = [entry(now, minutes: 60, "Strength", area: "Legs"),
                       entry(now, minutes: 30, "Swimming"),
                       entry(now, minutes: 45, "Strength", area: "Push"),
                       entry(now, minutes: 20, "Strength", area: "Legs")]
        let activities = TimeBreakdown.shares(entries) { $0.activity }
        #expect(activities.map(\.name) == ["Strength", "Swimming"])
        #expect(activities[0].seconds == 125 * 60 && activities[0].count == 3)
        // Other apps' workouts have no area and aren't counted there.
        let areas = TimeBreakdown.shares(entries) { $0.area }
        #expect(areas.map(\.name) == ["Legs", "Push"])
        #expect(areas.reduce(0) { $0 + $1.seconds } == 125 * 60)
    }

    /// Twelve weekly bars for 12 weeks, gaps included; older workouts left out.
    @Test func weeklyBucketsIncludeGaps() {
        let now = date(2026, 12, 1)
        let entries = [entry(now, minutes: 60, "Strength"),
                       entry(date(2026, 11, 30), minutes: 30, "Strength"),
                       entry(date(2026, 10, 1), minutes: 40, "Running"),
                       entry(date(2025, 1, 1), minutes: 90, "Running")]
        let inPeriod = TimeBreakdown.entries(entries, in: .weeks12, now: now, calendar: calendar)
        #expect(inPeriod.count == 3)
        let buckets = TimeBreakdown.buckets(inPeriod, unit: .weekOfYear,
                                            from: TimeBreakdown.start(of: .weeks12, now: now, calendar: calendar),
                                            now: now, calendar: calendar)
        #expect(buckets.count == 12)
        #expect(buckets.last?.seconds == 5400.0)
        #expect(buckets.reduce(0) { $0 + $1.seconds } == 130 * 60)
        #expect(buckets.filter { $0.seconds == 0 }.count == 10)
    }

    /// Activity types fall into the chart's kinds of training.
    @Test func activitiesFallIntoCategories() {
        func kind(_ type: HKWorkoutActivityType) -> TimeCategory { TimeCategory(activityType: Int(type.rawValue)) }
        #expect(kind(.traditionalStrengthTraining) == .gym)
        #expect(kind(.functionalStrengthTraining) == .gym)
        #expect(kind(.highIntensityIntervalTraining) == .gym)
        #expect(kind(.running) == .running)
        #expect(kind(.swimming) == .swimming)
        #expect(kind(.cycling) == .cycling)
        #expect(kind(.hiking) == .walking && kind(.walking) == .walking)
        #expect(kind(.yoga) == .other && kind(.soccer) == .other)
        #expect(TimeCategory(activityType: -1) == .other)
        #expect(Set(TimeCategory.allCases.map(\.name)).count == TimeCategory.allCases.count)
    }

    /// Each bar keeps its time per kind of training, and the kinds add up to it.
    @Test func bucketsSplitByCategory() {
        let now = date(2026, 12, 1)
        let entries = [entry(now, minutes: 60, "Strength"),
                       entry(now, minutes: 30, "Running"),
                       entry(date(2026, 11, 30), minutes: 15, "Running"),
                       entry(now, minutes: 20, "Yoga")]
        let buckets = TimeBreakdown.buckets(entries, unit: .weekOfYear, from: date(2026, 11, 30),
                                            now: now, calendar: calendar)
        #expect(buckets.count == 1)
        let week = buckets[0]
        #expect(week.byCategory == [.gym: 3600, .running: 2700, .other: 1200])
        #expect(week.categories == [.gym, .running, .other])
        #expect(week.seconds == 7500)
    }

    /// All time draws months for a short history, years for a long one.
    @Test func allTimeUnitFollowsTheHistory() {
        let now = date(2026, 12, 1)
        let short = [entry(date(2026, 3, 1), minutes: 30, "Strength")]
        let long = [entry(date(2022, 3, 1), minutes: 30, "Strength")]
        #expect(TimeBreakdown.unit(for: .all, entries: short, now: now, calendar: calendar) == .month)
        #expect(TimeBreakdown.unit(for: .all, entries: long, now: now, calendar: calendar) == .year)
        let years = TimeBreakdown.buckets(long, unit: .year, from: nil, now: now, calendar: calendar)
        #expect(years.count == 5)
        let months = TimeBreakdown.buckets(short, unit: .month,
                                           from: TimeBreakdown.start(of: .months12, now: now, calendar: calendar),
                                           now: now, calendar: calendar)
        #expect(months.count == 12)
    }
}

// MARK: - Stored blobs (data written by other app versions)

/// Sessions and workouts keep structured values as JSON blobs, which iCloud
/// shares between devices that can run different app versions.
@Suite("Stored blobs")
@MainActor
struct StoredBlobTests {

    private func decode<T: Decodable>(_ type: T.Type, _ json: String) throws -> T {
        try JSONDecoder().decode(type, from: Data(json.utf8))
    }

    /// A set kind a newer version added must not make the whole log
    /// unreadable (which read back as an empty log, notes and all).
    @Test func unknownSetKindReadsAsWorkingSet() throws {
        let log = try decode(SessionLog.self, """
            {"setDetails": {"squat": [{"kind": "failure", "repsInReserve": 0}, {"kind": "warmup"}]},
             "sessionNote": "Heavy day"}
            """)
        #expect(log.sessionNote == "Heavy day")
        #expect(log.detail("squat", 0) == SetDetail(kind: .working, repsInReserve: 0))
        #expect(log.detail("squat", 1).kind == .warmup)
    }

    @Test func setDetailWithoutKindDecodes() throws {
        #expect(try decode(SetDetail.self, #"{"seconds": 45}"#) == SetDetail(kind: .working, seconds: 45))
    }

    @Test func exercisePlanWithMissingFieldsDecodes() throws {
        let plans = try decode([String: ExercisePlan].self, #"{"squat": {"sets": 5, "seconds": 30}}"#)
        #expect(plans["squat"] == ExercisePlan(sets: 5, reps: 0, seconds: 30))
    }

    /// Data this version can't read was replaced with a default on the next
    /// write, and iCloud carried the loss to every device.
    @Test func unreadableBlobIsNotOverwritten() throws {
        let newer = Data(#"{"climbing": {"height": 120}}"#.utf8)
        let finished = FinishedWorkout(endDate: .now, name: "Climb", startDate: .now,
                                       muscleGroup: 1, exercisesSequenceID: [])
        finished.additionalDataStorage = newer

        #expect(finished.additionalData == .none)
        finished.additionalData = .running(distance: 5)
        #expect(finished.additionalDataStorage == newer)

        let unreadableLog = Data(#"{"setDetails": 5}"#.utf8)
        #expect(StoredBlob.encode(SessionLog(sessionNote: "x"), replacing: unreadableLog) == nil)
    }

    @Test func readableBlobIsUpdatedAndUnchangedOneIsLeftAlone() throws {
        let finished = FinishedWorkout(endDate: .now, name: "Run", startDate: .now,
                                       muscleGroup: 1, exercisesSequenceID: [])
        finished.additionalData = .running(distance: 5)
        #expect(finished.additionalData == .running(distance: 5))
        finished.additionalData = .running(distance: 7.5)
        #expect(finished.additionalData == .running(distance: 7.5))

        let current = try JSONEncoder().encode(SessionLog(sessionNote: "Same"))
        #expect(StoredBlob.encode(SessionLog(sessionNote: "Same"), replacing: current) == nil)
        #expect(StoredBlob.encode(SessionLog(sessionNote: "New"), replacing: current) != nil)
    }
}

// MARK: - Schema (versioning, delete rules)

@Suite("Schema")
@MainActor
struct SchemaTests {

    private func workout(_ id: String) -> Workout {
        Workout(id: id, infoText: "", isUserGenerated: true, muscleGroup: 1, setLength: 3,
                straightSets: false, difficultyInt: 2, name: id, duration: 10,
                exercisesSequenceID: [], finishedExercisesSequence: [], plan: [],
                workoutActivityType: 0, workoutSessionLocation: 0)
    }

    /// A deleted record leaves the other side of each relationship. Code
    /// walking that list (dedup, the delete confirmation's workout count)
    /// would otherwise meet a deleted record.
    @Test func deletingARecordRemovesItFromTheOtherSide() throws {
        let container = try ModelContainer.trainingLab(
            ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        )
        let ctx = ModelContext(container)
        let exercise = Exercise(id: "squat", difficultyInt: 2, equipment: [], muscleGroup: 5, name: "Squat")
        let legDay = workout("legs")
        let plan = Plan(id: "plan", goal: 1, infoText: "", muscleGroup: 1, name: "Plan",
                        interval: [:], intervalType: "")
        let session = FinishedWorkout(endDate: .now, name: "Legs", startDate: .now,
                                      muscleGroup: 5, exercisesSequenceID: ["squat"])
        [exercise].forEach(ctx.insert)
        ctx.insert(legDay)
        ctx.insert(plan)
        ctx.insert(session)
        legDay.exercises = [exercise]
        legDay.plan = [plan]
        session.exercises = [exercise]
        try ctx.save()
        #expect(exercise.workouts?.count == 1)
        #expect(exercise.finishedWorkouts?.count == 1)
        #expect(plan.workouts?.count == 1)

        ctx.delete(legDay)
        ctx.delete(session)
        try ctx.save()

        #expect(exercise.workouts?.isEmpty ?? true)
        #expect(exercise.finishedWorkouts?.isEmpty ?? true)
        #expect(plan.workouts?.isEmpty ?? true)
    }

    /// Once the deletion is processed, before any save.
    @Test func deletedRecordLeavesTheListBeforeTheSave() throws {
        let container = try ModelContainer.trainingLab(
            ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        )
        let ctx = container.mainContext
        let exercise = Exercise(id: "squat", difficultyInt: 2, equipment: [], muscleGroup: 5, name: "Squat")
        let legDay = workout("legs")
        ctx.insert(exercise)
        ctx.insert(legDay)
        legDay.exercises = [exercise]
        try ctx.save()

        ctx.delete(legDay)
        ctx.processPendingChanges()

        #expect(exercise.workouts?.isEmpty ?? true)
    }

    /// Released versions (up to 1.3.x) created the store without a schema
    /// version. Opened through `SchemaV1`, it has to come up as it is: had
    /// the versioning not matched it, the app would have fallen back to a
    /// local and then a temporary store, without the user's data.
    @Test func storeFromAnUnversionedReleaseOpensWithItsData() throws {
        let url = URL.temporaryDirectory.appending(path: "unversioned-\(UUID().uuidString).store")
        defer {
            for suffix in ["", "-wal", "-shm"] {
                try? FileManager.default.removeItem(at: URL(filePath: url.path() + suffix))
            }
        }
        do {
            // How 1.3.x opens it.
            let released = try ModelContainer(
                for: Exercise.self, Workout.self, Plan.self, FinishedWorkout.self,
                configurations: ModelConfiguration(url: url, cloudKitDatabase: .none)
            )
            let ctx = ModelContext(released)
            let exercise = Exercise(id: "squat", difficultyInt: 2, equipment: [1], muscleGroup: 5, name: "Squat")
            let legDay = workout("legs")
            legDay.exercisesSequenceID = ["squat"]
            let session = FinishedWorkout(endDate: .now, name: "Legs", startDate: .now,
                                          muscleGroup: 5, exercisesSequenceID: ["squat"])
            session.setWeights = ["squat": [60, 70]]
            session.loggingDetails = SessionLog(sessionNote: "Felt strong")
            ctx.insert(exercise)
            ctx.insert(legDay)
            ctx.insert(session)
            legDay.exercises = [exercise]
            session.exercises = [exercise]
            try ctx.save()
        }

        let versioned = try ModelContainer.trainingLab(ModelConfiguration(url: url, cloudKitDatabase: .none))
        let ctx = ModelContext(versioned)
        let session = try #require(try ctx.fetch(FetchDescriptor<FinishedWorkout>()).first)
        #expect(session.setWeights == ["squat": [60, 70]])
        #expect(session.loggingDetails.sessionNote == "Felt strong")
        #expect(session.exercises?.map(\.id) == ["squat"])
        let legDay = try #require(try ctx.fetch(FetchDescriptor<Workout>()).first)
        #expect(legDay.exercisesSequenceID == ["squat"])
        #expect(legDay.exercises?.first?.equipment == [1])

        // And works with the new delete rule.
        ctx.delete(legDay)
        try ctx.save()
        #expect(try ctx.fetch(FetchDescriptor<Exercise>()).first?.workouts?.isEmpty ?? true)
    }

    /// The app this test runs in opened the simulator's existing store
    /// (written by earlier builds) through the versioned schema, rather than
    /// ending up on the temporary store.
    @Test func appOpenedItsStore() {
        #expect(!Workout_App.isUsingTemporaryStore)
    }
}

// MARK: - Active workout session state

@Suite("Workout session state")
struct WorkoutSessionStateTests {
    private let t0 = Date(timeIntervalSince1970: 1_800_000_000)

    private func snapshot(workoutID: String = "w", completedSets: [String: Int]? = ["a": 3, "b": 1],
                          pausedAt: Date? = nil) -> ResumeSnapshot {
        ResumeSnapshot(workoutID: workoutID, workoutName: "Push", exerciseIndex: 1, setIndex: 1, setCount: 2,
                       startDate: t0, loggedWeights: ["a": [50, 50, 50], "b": [20]],
                       loggedReps: ["a": [8, 8, 7], "b": [10]], exerciseIDs: ["a", "b", "c"],
                       sessionPlans: ["b": ExercisePlan(sets: 4, reps: 10)], completedSets: completedSets,
                       skippedExerciseIDs: ["c"], loggedDetails: ["a": [SetDetail(), SetDetail(), SetDetail(kind: .drop)]],
                       exerciseNotes: ["a": "elbows in"],
                       pauseIntervals: [DateInterval(start: t0.addingTimeInterval(60), duration: 30)],
                       pausedAt: pausedAt)
    }

    @Test func freshStartIgnoresAnotherWorkoutsSnapshot() {
        let other = snapshot(workoutID: "other")
        let ids = WorkoutSessionState.initialExerciseIDs(workoutID: "w", workoutExerciseIDs: ["x", "y"], resuming: other)
        #expect(ids == ["x", "y"])
        var state = WorkoutSessionState(exerciseIDs: ids, setCount: 3)
        #expect(state.resumeSnapshot(workoutID: "w", workoutName: "Push") == nil, "no snapshot before the start")
        let resumed = state.begin(workoutID: "w", resuming: other, isStraightSets: true, now: t0, savedSets: { _ in 3 })
        #expect(!resumed)
        #expect(state.startDate == t0)
        #expect(state.loggedWeights.isEmpty)
        #expect(state.setCount == 3)
    }

    /// A resumed session continues where it was, with its logs, plans and
    /// pauses; a pause still running when the app was killed ends now.
    @Test func resumeRestoresEverythingAndClosesARunningPause() {
        let snap = snapshot(pausedAt: t0.addingTimeInterval(600))
        let ids = WorkoutSessionState.initialExerciseIDs(workoutID: "w", workoutExerciseIDs: ["a"], resuming: snap)
        #expect(ids == ["a", "b", "c"])
        var state = WorkoutSessionState(exerciseIDs: ids, setCount: 5)
        let now = t0.addingTimeInterval(900)
        let resumed = state.begin(workoutID: "w", resuming: snap, isStraightSets: true, now: now, savedSets: { _ in 3 })
        #expect(resumed)
        #expect(state.exerciseIndex == 1)
        #expect(state.setIndex == 1)
        #expect(state.setCount == 2)
        #expect(state.startDate == t0)
        #expect(state.loggedReps == snap.loggedReps)
        #expect(state.completedSets == ["a": 3, "b": 1])
        #expect(state.skippedExerciseIDs == ["c"])
        #expect(state.sessionPlans["b"]?.sets == 4)
        #expect(state.exerciseNotes == ["a": "elbows in"])
        #expect(state.pausedAt == nil)
        #expect(state.pauseIntervals.count == 2)
        #expect(state.pauseIntervals.last == DateInterval(start: t0.addingTimeInterval(600), end: now))
    }

    /// Snapshots from before per-exercise progress: the exercises before the
    /// current one count as done, with the session's sets where it changed them.
    @Test func resumeFromAnOldSnapshotRebuildsProgress() {
        var snap = snapshot(completedSets: nil)
        snap.exerciseIndex = 2
        snap.sessionPlans = ["b": ExercisePlan(sets: 4, reps: 10)]
        var state = WorkoutSessionState(exerciseIDs: ["a", "b", "c"], setCount: 1)
        state.begin(workoutID: "w", resuming: snap, isStraightSets: true, now: t0, savedSets: { _ in 3 })
        #expect(state.completedSets == ["a": 3, "b": 4, "c": 1])

        var circuit = WorkoutSessionState(exerciseIDs: ["a", "b", "c"], setCount: 1)
        circuit.begin(workoutID: "w", resuming: snap, isStraightSets: false, now: t0, savedSets: { _ in 3 })
        #expect(circuit.completedSets.isEmpty)
    }

    /// The position is clamped when the snapshot points past the list.
    @Test func resumeClampsThePosition() {
        var snap = snapshot()
        snap.exerciseIndex = 9
        var state = WorkoutSessionState(exerciseIDs: ["a", "b", "c"], setCount: 1)
        state.begin(workoutID: "w", resuming: snap, isStraightSets: true, now: t0, savedSets: { _ in 3 })
        #expect(state.exerciseIndex == 2)
    }

    /// What is saved for the resume banner comes back unchanged.
    @Test func snapshotRoundTrips() throws {
        var state = WorkoutSessionState(exerciseIDs: ["a", "b"], setCount: 1)
        state.begin(workoutID: "w", resuming: nil, isStraightSets: true, now: t0, savedSets: { _ in 3 })
        state.record("a", kg: 60, reps: 5, detail: SetDetail(kind: .working, repsInReserve: 2))
        state.completedSets["a"] = 1
        state.exerciseIndex = 1
        state.exerciseNotes["b"] = "slow"
        state.sessionPlans["b"] = ExercisePlan(sets: 2, reps: 12)
        state.setRunning(false, at: t0.addingTimeInterval(100))
        state.setRunning(true, at: t0.addingTimeInterval(160))

        let snap = try #require(state.resumeSnapshot(workoutID: "w", workoutName: "Pull"))
        let decoded = try JSONDecoder().decode(ResumeSnapshot.self, from: JSONEncoder().encode(snap))
        var restored = WorkoutSessionState(
            exerciseIDs: WorkoutSessionState.initialExerciseIDs(workoutID: "w", workoutExerciseIDs: [], resuming: decoded),
            setCount: 1)
        restored.begin(workoutID: "w", resuming: decoded, isStraightSets: true, now: t0, savedSets: { _ in 3 })
        #expect(restored == state)
    }

    @Test func pausesCountTheRunningOne() {
        var state = WorkoutSessionState(exerciseIDs: ["a"], setCount: 1)
        state.setRunning(false, at: t0)
        state.setRunning(true, at: t0.addingTimeInterval(30))
        state.setRunning(false, at: t0.addingTimeInterval(100))
        let end = t0.addingTimeInterval(130)
        #expect(state.pauses(until: end) == [DateInterval(start: t0, duration: 30),
                                              DateInterval(start: t0.addingTimeInterval(100), end: end)])
        // Ended before the running pause began: only the finished ones.
        #expect(state.pauses(until: t0.addingTimeInterval(50)).count == 1)
    }

    /// Weights, reps and details stay index-aligned; undoing a working set
    /// takes it off the completed count, undoing a drop set doesn't.
    @Test func recordingAndUndoingSets() throws {
        var state = WorkoutSessionState(exerciseIDs: ["a"], setCount: 1)
        // An older snapshot's sets have no details.
        state.loggedWeights["a"] = [40]
        state.loggedReps["a"] = [10]
        state.record("a", kg: 50, reps: 8, detail: SetDetail(kind: .working, repsInReserve: 1))
        state.record("a", kg: 40, reps: 6, detail: SetDetail(kind: .drop))
        state.completedSets["a"] = 2
        #expect(state.loggedDetails["a"] == [SetDetail(), SetDetail(kind: .working, repsInReserve: 1), SetDetail(kind: .drop)])
        #expect(state.lastWorkingSet("a")?.kg == 50, "the drop set isn't a working set")
        #expect(state.loggedSetCount == 3)

        let removedDrop = state.removeLastSet("a")
        let drop = try #require(removedDrop)
        #expect(drop.detail.kind == .drop)
        #expect(drop.kg == 40)
        #expect(state.completedSets["a"] == 2)
        let removedWorking = state.removeLastSet("a")
        let working = try #require(removedWorking)
        #expect(working.detail.repsInReserve == 1)
        #expect(state.completedSets["a"] == 1)
        #expect(state.loggedWeights["a"] == [40])
        #expect(state.loggedDetails["a"] == [SetDetail()])
        #expect(state.hasLoggedSet("a"))
        _ = state.removeLastSet("a")
        #expect(!state.hasLoggedSet("a"))
        let nothing = state.removeLastSet("a")
        #expect(nothing == nil)
    }

    @Test func historyLogKeepsNotesAndBodyWeightOnlyWhereTheyBelong() {
        var state = WorkoutSessionState(exerciseIDs: ["pushup", "bench"], setCount: 1)
        state.exerciseNotes = ["pushup": "  slow  ", "bench": " \n"]
        #expect(state.trimmedNotes == ["pushup": "slow"])
        state.record("bench", kg: 60, reps: 5, detail: SetDetail())
        let noBodyweight = state.sessionLog(notes: [:], bodyWeightKg: 80, isBodyweight: { $0 == "pushup" })
        #expect(noBodyweight.bodyWeightKg == nil)
        state.record("pushup", kg: 0, reps: 20, detail: SetDetail())
        let log = state.sessionLog(notes: state.trimmedNotes, bodyWeightKg: 80, isBodyweight: { $0 == "pushup" })
        #expect(log.bodyWeightKg == 80)
        #expect(log.bodyweightExerciseIDs == ["pushup"])
        #expect(log.exerciseNotes == ["pushup": "slow"])
        #expect(log.setDetails["bench"]?.count == 1)
    }
}

@Suite("Session ticker")
@MainActor
struct SessionTickerTests {
    private let t0 = Date(timeIntervalSince1970: 1_800_000_000)

    @Test func stepsAboutOnceASecond() {
        let ticker = SessionTicker()
        #expect(ticker.tick(at: t0, running: true) == .idle)
        #expect(ticker.tick(at: t0.addingTimeInterval(0.5), running: true) == .idle)
        #expect(ticker.tick(at: t0.addingTimeInterval(1.0), running: true) == .step)
        #expect(ticker.tick(at: t0.addingTimeInterval(1.5), running: true) == .idle)
        #expect(ticker.tick(at: t0.addingTimeInterval(2.0), running: true) == .step)
    }

    /// A gap means the phone was locked: the seconds are caught up instead of
    /// stepped, and counting carries on from there.
    @Test func gapsAreCaughtUp() {
        let ticker = SessionTicker()
        _ = ticker.tick(at: t0, running: true)
        #expect(ticker.tick(at: t0.addingTimeInterval(7.4), running: true) == .catchUp(seconds: 7))
        #expect(ticker.tick(at: t0.addingTimeInterval(8.4), running: true) == .step)
    }

    /// Paused, nothing counts — not even the time spent paused once it resumes.
    @Test func pausedTimeIsNotCounted() {
        let ticker = SessionTicker()
        _ = ticker.tick(at: t0, running: true)
        #expect(ticker.tick(at: t0.addingTimeInterval(0.9), running: false) == .idle)
        #expect(ticker.tick(at: t0.addingTimeInterval(60), running: false) == .idle)
        #expect(ticker.tick(at: t0.addingTimeInterval(61), running: true) == .idle)
        #expect(ticker.tick(at: t0.addingTimeInterval(61.5), running: true) == .idle)
        #expect(ticker.tick(at: t0.addingTimeInterval(62), running: true) == .step)
    }

    @Test func restartWaitsAFullSecond() {
        let ticker = SessionTicker()
        _ = ticker.tick(at: t0, running: true)
        _ = ticker.tick(at: t0.addingTimeInterval(0.9), running: true)
        ticker.restart()
        #expect(ticker.tick(at: t0.addingTimeInterval(1.0), running: true) == .idle)
        #expect(ticker.tick(at: t0.addingTimeInterval(2.0), running: true) == .step)
    }
}

@Suite("What's New")
@MainActor
struct WhatsNewTests {
    /// The sheet leaves out what this device can't use: zone alerts need
    /// watchOS 27, so iOS 27.
    @Test func itemsMatchWhatTheDeviceCanUse() {
        let symbols = Set(WhatsNew.items.map(\.symbol))
        if #available(iOS 27, *) {
            #expect(symbols.contains("heart.circle"))
        } else {
            #expect(!symbols.contains("heart.circle"))
        }
        // Everything else is shown everywhere.
        #expect(symbols.isSuperset(of: ["applewatch.watchface", "switch.2", "gauge.with.dots.needle.67percent", "face.smiling", "chart.bar.xaxis", "flame", "square.and.arrow.down.on.square", "paintpalette"]))
        #expect(symbols.count == WhatsNew.items.count, "Item ids must stay unique")
        for symbol in symbols {
            #expect(UIImage(systemName: symbol) != nil, "No SF Symbol named \(symbol)")
        }
    }
}

@Suite("Plural strings")
struct PluralStringTests {
    /// The format string of `key` in `language`, with its plural rules, read
    /// from that language's table whatever language the tests run in.
    private func format(_ key: String, _ language: String) throws -> String {
        let path = try #require(Bundle.main.path(forResource: language, ofType: "lproj"))
        let bundle = try #require(Bundle(path: path))
        return bundle.localizedString(forKey: key, value: nil, table: nil)
    }

    /// Counts of one read in the singular, in every language. The app formats
    /// these with `String(format:)`, so that's what's checked.
    @Test func singleCount() throws {
        #expect(String(format: try format("%d sets", "en"), 1) == "1 set")
        #expect(String(format: try format("%d sets", "en"), 3) == "3 sets")
        #expect(String(format: try format("%d reps", "de"), 1) == "1 Wiederholung")
        #expect(String(format: try format("%d reps", "de"), 8) == "8 Wiederholungen")
        #expect(String(format: try format("%d exercises", "es"), 1) == "1 ejercicio")
        #expect(String(format: try format("%d lengths", "fr"), 1) == "1 longueur")
        #expect(String(format: try format("%lld logged", "es"), 1) == "1 registrada")
        #expect(String(format: try format("%lld logged", "es"), 2) == "2 registradas")
        #expect(String(format: try format("Remaining %lld seconds", "en"), 1) == "Remaining 1 second")
    }

    /// Strings with two numbers vary by the one that counts the noun.
    @Test func countAmongOtherArguments() throws {
        #expect(String(format: try format("%d of %d sets", "en"), 0, 1) == "0 of 1 set")
        #expect(String(format: try format("%d of %d sets", "de"), 2, 4) == "2 von 4 Sätzen")
        // French agrees with the sets done.
        #expect(String(format: try format("%d of %d sets", "fr"), 1, 3) == "1 série sur 3")
        #expect(String(format: try format("%d of %d sets", "fr"), 2, 3) == "2 séries sur 3")
        #expect(String(format: try format("%d exercises · about %d min", "de"), 1, 20) == "1 Übung · ungefähr 20 Minuten")
        #expect(String(format: try format("%@, about %lld minutes. %@", "es"), "Push", 1, "Listo.") == "Push, 1 minuto. Listo.")
        #expect(String(format: try format("%@, about %lld minutes. %@", "es"), "Push", 40, "Listo.") == "Push, unos 40 minutos. Listo.")
    }
}

@Suite("Saving with failure reporting")
@MainActor
struct SaveFailureTests {
    /// A save that works stores the change and reports success; the alert
    /// path is only taken on failure.
    @Test func successfulSave() throws {
        let container = try ModelContainer(
            for: Exercise.self, Workout.self, Plan.self, FinishedWorkout.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none))
        let context = ModelContext(container)
        context.insert(FinishedWorkout(endDate: .now, name: "T", startDate: .now,
                                       muscleGroup: 1, exercisesSequenceID: []))
        #expect(context.saveOrAlert("the test workout"))
        #expect(!context.hasChanges)
        #expect(context.saveOrLog("nothing"))
    }
}

// MARK: - Review prompt

@Suite("Research-based defaults")
struct ResearchDefaultsTests {

    /// A new install starts with a 90 s rest; a stored value (Off included,
    /// or a launch argument) is kept, and UI tests keep the timer off.
    @Test func restTimerDefaultOnlyForNewInstalls() {
        #expect(NewInstallDefaults.restTimerSeconds(stored: nil, arguments: []) == 90)
        #expect(NewInstallDefaults.restTimerSeconds(stored: 0, arguments: []) == nil)
        #expect(NewInstallDefaults.restTimerSeconds(stored: 120, arguments: []) == nil)
        #expect(NewInstallDefaults.restTimerSeconds(stored: nil, arguments: ["-UITestSkipHealthKit"]) == nil)
    }

    /// The cold-water tip follows strength sessions only, and not a summary
    /// opened from the history or a UI test run.
    @Test func coldWaterTipFollowsStrengthSessions() {
        let strength = Int(HKWorkoutActivityType.traditionalStrengthTraining.rawValue)
        let functional = Int(HKWorkoutActivityType.functionalStrengthTraining.rawValue)
        let running = Int(HKWorkoutActivityType.running.rawValue)
        #expect(ColdWaterTip.shows(afterSession: true, workoutType: strength, arguments: []))
        #expect(ColdWaterTip.shows(afterSession: true, workoutType: functional, arguments: []))
        #expect(!ColdWaterTip.shows(afterSession: true, workoutType: running, arguments: []))
        #expect(!ColdWaterTip.shows(afterSession: false, workoutType: strength, arguments: []))
        #expect(!ColdWaterTip.shows(afterSession: true, workoutType: strength, arguments: ["-UITestSkipHealthKit"]))
    }
}

@Suite("Review prompt")
@MainActor
struct ReviewPromptTests {

    private func context(workouts: Int) throws -> ModelContext {
        let container = try ModelContainer(
            for: Exercise.self, Workout.self, Plan.self, FinishedWorkout.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        )
        let ctx = ModelContext(container)
        for _ in 0..<workouts {
            ctx.insert(FinishedWorkout(endDate: .now, name: "T", startDate: .now,
                                       muscleGroup: 1, exercisesSequenceID: []))
        }
        try ctx.save()
        return ctx
    }

    private func freshDefaults() -> UserDefaults {
        let name = "ReviewPromptTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    /// The 3rd and 10th saved workout, not the ones around them.
    @Test func asksAtTheMilestones() {
        let rule = { (count: Int, asked: Int, version: String?) in
            ReviewPrompt.milestone(savedWorkouts: count, askedMilestone: asked, askedVersion: version, version: "1.5")
        }
        #expect(rule(2, 0, nil) == nil)
        #expect(rule(3, 0, nil) == 3)
        #expect(rule(9, 3, "1.4") == nil)
        #expect(rule(10, 3, "1.4") == 10)
        #expect(rule(40, 10, "1.4") == nil)
        // Long-time users get the first milestone, the next one an update later.
        #expect(rule(40, 0, nil) == 3)
        #expect(rule(40, 3, "1.5") == nil)
    }

    /// Asked once, then not again in the same version.
    @Test func asksOncePerVersion() throws {
        let ctx = try context(workouts: 12)
        let defaults = freshDefaults()
        #expect(ReviewPrompt.take(context: ctx, defaults: defaults, version: "1.5", arguments: []))
        #expect(defaults.integer(forKey: ReviewPrompt.askedMilestoneKey) == 3)
        #expect(!ReviewPrompt.take(context: ctx, defaults: defaults, version: "1.5", arguments: []))
        #expect(ReviewPrompt.take(context: ctx, defaults: defaults, version: "1.6", arguments: []))
        #expect(defaults.integer(forKey: ReviewPrompt.askedMilestoneKey) == 10)
        #expect(!ReviewPrompt.take(context: ctx, defaults: defaults, version: "1.7", arguments: []))
    }

    /// Too few workouts, UI test runs and a running workout ask nothing,
    /// and don't use up the ask.
    @Test func skipsBadMoments() throws {
        let defaults = freshDefaults()
        #expect(!ReviewPrompt.take(context: try context(workouts: 2), defaults: defaults, version: "1.5", arguments: []))

        let ctx = try context(workouts: 3)
        #expect(!ReviewPrompt.take(context: ctx, defaults: defaults, version: "1.5", arguments: ["-UITestSkipHealthKit"]))

        // The switch's state is shared with the App Intents tests; this
        // synchronous test puts back what it found.
        let before = WorkoutControlState.current
        defer { WorkoutControlState.publish(before) }
        WorkoutControlState.publish(.running)
        #expect(!ReviewPrompt.take(context: ctx, defaults: defaults, version: "1.5", arguments: []))
        #expect(defaults.string(forKey: ReviewPrompt.askedVersionKey) == nil)

        WorkoutControlState.publish(.none)
        #expect(ReviewPrompt.take(context: ctx, defaults: defaults, version: "1.5", arguments: []))
    }
}

// MARK: - Plan reminder time zone

@Suite("Plan reminder time zone")
struct PlanReminderZoneTests {
    private let berlin = TimeZone(identifier: "Europe/Berlin")!
    private let newYork = TimeZone(identifier: "America/New_York")!

    private func date(_ hour: Int, _ minute: Int, in zone: TimeZone, day: Int = 17) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        return calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }

    private func clock(_ date: Date, in zone: TimeZone) -> [Int] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let parts = calendar.dateComponents([.day, .hour, .minute], from: date)
        return [parts.day!, parts.hour!, parts.minute!]
    }

    /// 18:00 picked in Berlin stays 18:00 in New York, for weekdays and for
    /// the next reminder's date.
    @Test func timesKeepTheirClockAfterAFlight() {
        let stored = PlanReminderZone.stamped(["Monday": date(18, 0, in: berlin),
                                               "nextDate": date(7, 30, in: berlin, day: 20)], berlin)
        #expect(PlanReminderZone.zone(of: stored) == berlin)

        let inNewYork = PlanReminderZone.inZone(stored, newYork)
        #expect(Set(inNewYork.keys) == ["Monday", "nextDate"])
        #expect(clock(inNewYork["Monday"]!, in: newYork) == [17, 18, 0])
        #expect(clock(inNewYork["nextDate"]!, in: newYork) == [20, 7, 30])
        // Back home, unchanged.
        #expect(PlanReminderZone.inZone(stored, berlin)["Monday"] == date(18, 0, in: berlin))
    }

    /// Saving replaces the zone; no times, no zone; reminders from before
    /// the zone key read as before.
    @Test func stampingAndOldReminders() {
        let monday = date(18, 0, in: berlin)
        let berlinTimes = PlanReminderZone.stamped(["Monday": monday], berlin)
        let edited = PlanReminderZone.stamped(PlanReminderZone.inZone(berlinTimes, newYork), newYork)
        #expect(edited.keys.filter(PlanReminderZone.isZoneKey) == ["timeZone:America/New_York"])
        #expect(clock(edited["Monday"]!, in: newYork) == [17, 18, 0])

        #expect(PlanReminderZone.stamped([:], berlin).isEmpty)
        #expect(PlanReminderZone.stamped(berlinTimes.filter { PlanReminderZone.isZoneKey($0.key) }, berlin).isEmpty)

        let old = ["Monday": monday]
        #expect(PlanReminderZone.zone(of: old) == nil)
        #expect(PlanReminderZone.inZone(old, newYork) == old)
    }

    /// The key leaves what older builds read alone: their weekday cleanup
    /// keeps it, and the reminder line only names the days.
    @Test func olderBuildsIgnoreTheKey() {
        let times = ["Monday": date(18, 0, in: berlin), "Wednesday": date(18, 0, in: berlin)]
        let stored = PlanReminderZone.stamped(times, berlin)
        #expect(PlanWeekday.normalized(stored).keys.contains("timeZone:Europe/Berlin"))
        #expect(PlanWeekday.number(for: "timeZone:Europe/Berlin") == nil)
        #expect(Plan.reminderDescription(interval: stored, type: .fixedDates)
                == Plan.reminderDescription(interval: times, type: .fixedDates))
    }
}

// MARK: - Effort in Health

@Suite("Effort in Health")
struct EffortHealthWriterTests {
    private let start = Date(timeIntervalSince1970: 1_790_100_000)
    private var end: Date { start.addingTimeInterval(3600) }

    private func candidate(_ startOffset: TimeInterval, _ endOffset: TimeInterval, own: Bool = true) -> EffortHealthWriter.Candidate {
        .init(start: start.addingTimeInterval(startOffset), end: start.addingTimeInterval(endOffset), isOwn: own)
    }

    /// The rating goes on TrainingLab's own workout that overlaps the
    /// session most and starts near it; nothing else.
    @Test func picksTheSessionsOwnWorkout() {
        let rule = { EffortHealthWriter.match($0, start: self.start, end: self.end) }
        // Another app's workout of the same hour is left alone.
        #expect(rule([candidate(0, 3600, own: false)]) == nil)
        #expect(rule([candidate(0, 3600, own: false), candidate(30, 3590)]) == 1)
        // The watch started a minute late; a short walk earlier overlaps less.
        #expect(rule([candidate(-900, 120), candidate(60, 3600)]) == 1)
        // Too far off, or not overlapping at all.
        #expect(rule([candidate(-1200, 1800)]) == nil)
        #expect(rule([candidate(3700, 4000)]) == nil)
        #expect(rule([]) == nil)
    }

    /// The catch-up writes recent ratings Health lacks, including changed ones.
    @Test func catchUpTakesWhatHealthLacks() {
        let now = start.addingTimeInterval(2 * 24 * 3600)
        func rating(_ id: String, effort: Int, daysAgo: Double) -> EffortHealthWriter.Rating {
            let end = now.addingTimeInterval(-daysAgo * 24 * 3600)
            return .init(sessionID: id, start: end.addingTimeInterval(-3600), end: end, effort: effort)
        }
        let ratings = [rating("new", effort: 7, daysAgo: 0.1),
                       rating("written", effort: 6, daysAgo: 1),
                       rating("changed", effort: 9, daysAgo: 1),
                       rating("old", effort: 5, daysAgo: 4)]
        let pending = EffortHealthWriter.pending(ratings, written: ["written": 6, "changed": 8], now: now)
        #expect(pending.map(\.sessionID) == ["new", "changed"])
    }
}

// MARK: - Personal records

@Suite("Personal records")
struct PersonalRecordTests {
    private let day: TimeInterval = 86_400
    private let start = Date(timeIntervalSince1970: 1_790_100_000)

    private func session(_ id: String, daysIn: Double, _ sets: [String: [(Double, Int)]],
                         warmups: [String: Set<Int>] = [:]) -> WorkoutStats.Snapshot {
        var log = SessionLog()
        for (exercise, indices) in warmups {
            log.setDetails[exercise] = (0..<(sets[exercise]?.count ?? 0)).map {
                indices.contains($0) ? SetDetail(kind: .warmup) : SetDetail()
            }
        }
        return .init(id: id, endDate: start.addingTimeInterval(daysIn * day),
                     setWeights: sets.mapValues { $0.map(\.0) }, setReps: sets.mapValues { $0.map(\.1) }, log: log)
    }

    /// The heaviest working set, ties broken by reps and kept from the
    /// first time; the best estimated 1RM separately; newest record first.
    @Test func recordsPerExercise() {
        let history = [
            session("a", daysIn: 0, ["bench": [(60, 8), (80, 3)], "squat": [(100, 5)]]),
            session("b", daysIn: 7, ["bench": [(80, 3), (70, 10)], "squat": [(140, 1)]], warmups: ["squat": [0]]),
            session("c", daysIn: 14, ["bench": [(80, 4)], "curl": [(0, 12)]]),
        ]
        let records = WorkoutStats.personalRecords(from: history)
        #expect(records.map(\.exerciseID) == ["bench", "squat"])

        let bench = records[0]
        #expect(bench.heaviestKg == 80 && bench.heaviestReps == 4)
        #expect(bench.heaviestDate == start.addingTimeInterval(14 * day))
        // 70 × 10 (93.3) beats 80 × 4 (90.7) and 80 × 3 (88).
        #expect(abs((bench.bestE1RMKg ?? 0) - 70 * (1 + 10.0 / 30)) < 0.001)
        #expect(bench.bestE1RMDate == start.addingTimeInterval(7 * day))

        // The warm-up 140 doesn't count.
        let squat = records[1]
        #expect(squat.heaviestKg == 100 && squat.heaviestDate == start)
        #expect(WorkoutStats.personalRecords(from: []).isEmpty)
    }
}

// MARK: - Readiness for Siri

@Suite("Readiness intent")
struct ReadinessIntentTests {

    @Test @MainActor func saysTheScoreOnlyWhenItIsOne() {
        var inputs = RecoveryInputs()
        inputs.sleepHoursLastNight = 7.5
        inputs.hrv = 60
        inputs.hrvBaseline = 60
        let measured = RecoveryEstimator.estimate(from: inputs)
        #expect(ReadinessIntent.value(for: measured) == measured.score)
        #expect(String(localized: ReadinessIntent.text(for: measured)).contains("\(measured.score)"))

        // Training history alone: the band, no number.
        let rough = RecoveryEstimator.estimate(from: RecoveryInputs(acuteLoad: 100, chronicLoad: 100))
        #expect(ReadinessIntent.value(for: rough) == nil)
        let text = String(localized: ReadinessIntent.text(for: rough))
        #expect(text.contains(rough.band.title) && !text.contains("\(rough.score)"))
    }
}

// MARK: - Warm-up

@Suite("Warm-up planner")
struct WarmupPlannerTests {

    private func text(_ steps: [WarmupPlanner.Step], _ unit: WeightUnit = .kilograms) -> [String] {
        steps.map { "\(unit.displayNumber(kilograms: $0.kg))x\($0.reps)" }.map { $0.replacingOccurrences(of: ",", with: ".") }
    }

    @Test func barbellStartsWithTheBar() {
        #expect(text(WarmupPlanner.steps(workingKg: 100, barKg: 20, stepKg: 2.5)) == ["20x10", "40x8", "60x5", "80x3"])
        // 40 % and 60 % of 60 kg are too close to what came before.
        let sixty = WarmupPlanner.steps(workingKg: 60, barKg: 20, stepKg: 2.5)
        #expect(sixty.first == .init(kg: 20, reps: 10))
        #expect(sixty.allSatisfy { $0.kg >= 20 && $0.kg <= 54 })
        #expect(zip(sixty, sixty.dropFirst()).allSatisfy { $1.kg - $0.kg >= 6 })
    }

    @Test func lightWeightsNeedLittleOrNoWarmup() {
        #expect(WarmupPlanner.steps(workingKg: 20, barKg: 20, stepKg: 2.5).isEmpty)
        #expect(text(WarmupPlanner.steps(workingKg: 25, barKg: 20, stepKg: 2.5)) == ["20x10"])
        #expect(WarmupPlanner.steps(workingKg: 2.5, barKg: nil, stepKg: 2.5).isEmpty)
        #expect(WarmupPlanner.steps(workingKg: 0, barKg: 20, stepKg: 2.5).isEmpty)
    }

    /// Every weight can be loaded: the plates leave nothing over.
    @Test(arguments: [WeightUnit.kilograms, .pounds])
    func barbellWeightsCanBeLoaded(unit: WeightUnit) {
        let bar = unit == .kilograms ? 20.0 : 45.0
        for working in stride(from: 50.0, through: 400, by: 7.5) {
            let steps = WarmupPlanner.steps(workingKg: unit.toKilograms(working), barKg: unit.toKilograms(bar),
                                            stepKg: WarmupPlanner.barbellStepKg(for: unit))
            for step in steps {
                let total = unit.fromKilograms(step.kg)
                #expect(PlateCalculator.perSide(total: total, bar: bar, plates: PlateCalculator.availablePlates(for: unit)).remainder == 0)
                #expect(total <= working * 0.9 + 0.01)
            }
        }
    }

    @Test func nextFollowsTheLoggedOnes() {
        let steps = WarmupPlanner.steps(workingKg: 100, barKg: 20, stepKg: 2.5)
        #expect(WarmupPlanner.next(in: steps, logged: 0)?.kg == 20)
        #expect(WarmupPlanner.next(in: steps, logged: 2)?.kg == 60)
        #expect(WarmupPlanner.next(in: steps, logged: 9)?.kg == 80)
        #expect(WarmupPlanner.next(in: [], logged: 0) == nil)
    }
}

// MARK: - Check-in

@Suite("Check-in")
struct MorningCheckInTests {

    private func estimate(_ sleep: Int?, _ fresh: Int, _ energy: Int, measuredSleep: Double? = nil) -> RecoveryEstimate {
        var inputs = RecoveryInputs()
        inputs.sleepHoursLastNight = measuredSleep
        inputs.checkIn = MorningCheckIn(date: .now, sleepQuality: sleep, freshness: fresh, energy: energy)
        return RecoveryEstimator.estimate(from: inputs)
    }

    @Test func bandsFromAnswersAlone() {
        #expect(estimate(1, 1, 1).score == 37 && estimate(1, 1, 1).band == .rest)
        #expect(estimate(2, 2, 2).score == 56 && estimate(2, 2, 2).band == .moderate)
        #expect(estimate(3, 3, 3).score == 75)
        #expect(estimate(5, 5, 5).score == 90 && estimate(5, 5, 5).band == .ready)
        #expect(!estimate(3, 3, 3).isLowConfidence)
        #expect(!estimate(3, 3, 3).hasHealthData)
    }

    /// Measured sleep replaces the sleep answer; the others still count.
    @Test func sleepCountsOnce() {
        let good = estimate(5, 3, 3, measuredSleep: 7.5), bad = estimate(1, 3, 3, measuredSleep: 7.5)
        #expect(good.score == bad.score)
        #expect(estimate(nil, 1, 1, measuredSleep: 7.5).score == 75 - 26)
        #expect(bad.confidence <= 1)
    }

    @Test func onlyTodaysCheckInCounts() throws {
        let name = "MorningCheckInTests"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let now = Date()
        #expect(MorningCheckIn.today(now: now, defaults: defaults) == nil)
        MorningCheckIn(date: now, sleepQuality: 4, freshness: 3, energy: 2).save(to: defaults)
        #expect(MorningCheckIn.today(now: now, defaults: defaults)?.energy == 2)
        #expect(MorningCheckIn.today(now: now.addingTimeInterval(86_400), defaults: defaults) == nil)
    }
}

// MARK: - Long-term analytics

@Suite("Muscle volume, plateaus and weekly load")
struct LongTermStatsTests {

    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Berlin")!
        calendar.firstWeekday = 2
        return calendar
    }()
    /// A Wednesday.
    private var now: Date { calendar.date(from: DateComponents(year: 2026, month: 12, day: 16, hour: 12))! }
    private func daysAgo(_ days: Int) -> Date { calendar.date(byAdding: .day, value: -days, to: now)! }

    private func session(_ id: String, _ date: Date, kg: [Double], reps: [Int], kinds: [SetKind] = []) -> WorkoutStats.Snapshot {
        WorkoutStats.Snapshot(id: UUID().uuidString, endDate: date, setWeights: [id: kg], setReps: [id: reps],
                              log: SessionLog(setDetails: [id: kinds.map { SetDetail(kind: $0) }]))
    }

    @Test func helpersCountHalfAndWarmupsNot() {
        let bench = "seed-exercise-bench-press"
        let history = [session(bench, now, kg: [40, 80, 80, 60], reps: [10, 8, 8, 8], kinds: [.warmup, .working, .working, .drop])]
        let week = MuscleVolume.weeks(from: history, muscleGroups: [bench: WorkoutCategory.chest.rawValue], now: now, calendar: calendar).last
        #expect(week?.sets[.chest] == 2)
        #expect(week?.sets[.triceps] == 1)
        #expect(week?.sets[.shoulders] == 1)
        #expect(week?.sets[.quads] == nil)
    }

    @Test func ownExercisesUseTheirMuscleGroup() {
        #expect(MuscleVolume.shares(exerciseID: "mine", muscleGroup: WorkoutCategory.chest.rawValue) == [.chest: 1])
        #expect(MuscleVolume.shares(exerciseID: "mine", muscleGroup: WorkoutCategory.yoga.rawValue).isEmpty)
        #expect(MuscleVolume.shares(exerciseID: "mine", muscleGroup: WorkoutCategory.undefined.rawValue).isEmpty)
    }

    @Test func weeksStartOnMondayAndIncludeEmptyOnes() {
        let group = ["mine": WorkoutCategory.chest.rawValue]
        // Monday and the Sunday before it.
        let history = [session("mine", daysAgo(2), kg: [50], reps: [8]), session("mine", daysAgo(3), kg: [50, 50], reps: [8, 8]),
                       session("mine", daysAgo(100), kg: [50], reps: [8])]
        let weeks = MuscleVolume.weeks(from: history, muscleGroups: group, now: now, calendar: calendar)
        #expect(weeks.map { $0.sets[.chest] ?? 0 } == [0, 0, 0, 0, 0, 0, 2, 1])
    }

    @Test func plateauNeedsRecentTrainingWithoutABest() {
        let old = [session("a", daysAgo(60), kg: [80], reps: [5]), session("a", daysAgo(50), kg: [85], reps: [5])]
        let recent = [20, 12, 4].map { session("a", daysAgo($0), kg: [85], reps: [5]) }
        #expect(WorkoutStats.plateaus(from: old + recent, now: now) == [.init(exerciseID: "a", bestDate: daysAgo(50))])
        // Two recent sessions are too few, one better set ends it, and
        // someone who just started has nothing to be stuck at.
        #expect(WorkoutStats.plateaus(from: old + recent.dropLast(), now: now).isEmpty)
        #expect(WorkoutStats.plateaus(from: old + recent + [session("a", daysAgo(1), kg: [85], reps: [6])], now: now).isEmpty)
        #expect(WorkoutStats.plateaus(from: recent, now: now).isEmpty)
    }

    @Test func loadPerWeek() {
        let hour = { (end: Date) in LoadSession(start: end.addingTimeInterval(-3600), end: end, effort: 5) }
        let load = MuscleVolume.weeklyLoad([hour(daysAgo(0)), hour(daysAgo(2)), hour(daysAgo(3)), hour(daysAgo(90))],
                                           count: 3, now: now, calendar: calendar)
        #expect(load.map(\.load) == [0, 300, 600])
    }
}

// MARK: - Import from Strong and Hevy

@Suite("History import")
@MainActor
struct HistoryImportTests {

    /// The sample exports in `Fixtures`, made up in the apps' layouts. Read
    /// from the source folder: the Simulator sees the Mac's files.
    private func sample(_ name: String) throws -> Data {
        try Data(contentsOf: URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/\(name)"))
    }

    private func makeContext() throws -> ModelContext {
        let container = try ModelContainer(for: Workout.self, Exercise.self, Plan.self, FinishedWorkout.self,
                                           configurations: ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none))
        let context = ModelContext(container)
        for item in GymExerciseCatalog.all {
            context.insert(Exercise(id: item.id, difficultyInt: item.difficultyInt, equipment: item.equipment,
                                    muscleGroup: item.muscleGroup, name: item.name))
        }
        try context.save()
        return context
    }

    private func matcher() -> ExerciseNameMatcher {
        ExerciseNameMatcher(GymExerciseCatalog.all.map {
            .init(id: $0.id, name: $0.name, displayName: $0.name, equipment: Set($0.equipment), muscleGroup: $0.muscleGroup, symbol: "")
        })
    }

    private func choices(_ file: HistoryImport, _ matcher: ExerciseNameMatcher) -> [String: HistoryImport.Choice] {
        Dictionary(uniqueKeysWithValues: file.exerciseNames.map { name in
            if case .same(let candidate) = matcher.match(name.name) { return (name.name, .existing(candidate)) }
            return (name.name, .own(like: matcher.match(name.name).candidate))
        })
    }

    private let berlin = TimeZone(identifier: "Europe/Berlin")!

    @Test func readsStrong() throws {
        let file = try HistoryImport.parse(try sample("strong-sample.csv"), timeZone: berlin)
        #expect(file.source == .strong && file.unit == .kilograms && file.skippedRows == 1)
        #expect(file.sessions.map(\.name) == ["Push; heavy", "Morning Run", "Legs"])

        let push = file.sessions[0]
        #expect(push.start == ISO8601DateFormatter().date(from: "2026-03-02T16:44:10Z"))
        #expect(push.end.timeIntervalSince(push.start) == 4419)
        #expect(push.note == "Slept badly, still \"good\"")
        let bench = push.exercises[0]
        #expect(bench.sets.map(\.weight) == [40, 82.5, 82.5, 60, 60] && bench.sets.map(\.reps) == [10, 5, 5, 12, 9])
        #expect(bench.sets.map(\.detail.kind) == [.warmup, .working, .working, .drop, .working])
        #expect(bench.sets.map(\.detail.repsInReserve) == [nil, 2, 0, nil, 0])
        #expect(bench.notes == ["Elbows in\nsecond line"])
        #expect(push.exercises[2].sets == [.init(weight: 0, reps: 0, detail: SetDetail(seconds: 60))])
        #expect(file.sessions[1].exercises[0].meters == 5_000)
        // No length in the file: estimated from its two sets.
        #expect(file.sessions[2].end.timeIntervalSince(file.sessions[2].start) == 300)
    }

    @Test func readsHevy() throws {
        let file = try HistoryImport.parse(try sample("hevy-sample.csv"), timeZone: berlin)
        #expect(file.source == .hevy && file.unit == .kilograms && file.skippedRows == 0)
        let pull = file.sessions[0]
        #expect(pull.name == "Pull, light" && pull.end.timeIntervalSince(pull.start) == 65 * 60)
        #expect(pull.start == ISO8601DateFormatter().date(from: "2026-05-29T14:26:00Z"))
        #expect(pull.note == "Good \"pump\"")
        #expect(pull.exercises[0].sets.map(\.detail) == [SetDetail(kind: .warmup), SetDetail(repsInReserve: 1), SetDetail(kind: .drop)])
        #expect(pull.exercises[0].notes == ["Slow\nnegatives"])
        #expect(pull.exercises.map(\.name) == ["Lat Pulldown (Cable)", "Bicep Curl (Barbell)", "Pull Up", "Plank", "My Zercher Thing"])
        #expect(file.sessions[1].exercises[0].meters == 24_500)
    }

    /// Strong's older layout: commas, "1h 8m", and no unit.
    @Test func readsOlderStrongAndAsksForTheUnit() throws {
        let csv = "\u{FEFF}Date,Workout Name,Duration,Exercise Name,Set Order,Weight,Reps,Distance,Seconds,Notes,Workout Notes,RPE\r\n"
            + "2022-09-21 10:26:28,\"Legs, A\",1h 8m,\"Squat (Barbell)\",1,225.0,5,0,0,\"\",\"\",\r\n"
        let file = try HistoryImport.parse(Data(csv.utf8))
        #expect(file.unit == nil && file.sessions[0].end.timeIntervalSince(file.sessions[0].start) == 68 * 60)
        let record = file.backup(choices: choices(file, matcher()), unit: .pounds, besides: []).history[0]
        #expect(abs(record.setWeights["seed-exercise-back-squat"]![0] - 102.06) < 0.01)
        // Nothing weighted, nothing to ask.
        let run = csv.replacingOccurrences(of: "225.0,5,0,0", with: "0,0,0,900")
        #expect(try HistoryImport.parse(Data(run.utf8)).unit == .kilograms)
        // A unit on each row.
        let rows = "Date;Workout Name;Exercise Name;Set Order;Weight;Weight Unit;Reps\n2022-09-21 10:26:28;A;Squat;1;100;lbs;5\n"
        let mixed = try HistoryImport.parse(Data(rows.utf8))
        #expect(mixed.unit == .kilograms && abs(mixed.sessions[0].exercises[0].sets[0].weight - 45.36) < 0.01)
    }

    /// Strong writes its column names in the app's language. The German ones
    /// are from a real export; the reader goes by the layout, so others work.
    @Test func readsStrongInOtherLanguages() throws {
        let rows = "2026-12-25 14:43:27,\"Workout B\",50m,\"Squat (Barbell)\",W,20.0,5.0,0,0.0,\n"
            + "2026-12-25 14:43:27,\"Workout B\",50m,\"Squat (Barbell)\",1,50.0,5.0,0,0.0,8\n"
            + "2026-12-25 14:43:27,\"Workout B\",50m,\"Squat (Barbell)\",Pausentimer,0,0,0,90.0,\n"
        let german = "Datum,Workout-Name,Dauer,Name der Übung,Reihenfolge festlegen,Gewicht,Wiederh.,Entfernung,Sekunden,RPE\n"
        let english = "Date,Workout Name,Duration,Exercise Name,Set Order,Weight,Reps,Distance,Seconds,RPE\n"
        let file = try HistoryImport.parse(Data((german + rows).utf8), timeZone: berlin)
        #expect(file == (try HistoryImport.parse(Data((english + rows).utf8), timeZone: berlin)))
        #expect(file.source == .strong && file.unit == nil && file.skippedRows == 0)
        #expect(file.sessions[0].end.timeIntervalSince(file.sessions[0].start) == 50 * 60)
        #expect(file.sessions[0].exercises[0].sets == [.init(weight: 20, reps: 5, detail: SetDetail(kind: .warmup)),
                                                       .init(weight: 50, reps: 5, detail: SetDetail(repsInReserve: 2))])
        // The layout with a number per workout, its unit in the name.
        let numbered = String(decoding: try sample("strong-sample.csv"), as: UTF8.self)
        let body = numbered.drop { $0 != "\n" }
        let translated = "\"A\";\"B\";\"C\";\"D\";\"E\";\"F\";\"Gewicht (kg)\";\"H\";\"I\";\"Entfernung (meters)\";\"K\";\"L\";\"M\"" + body
        #expect(try HistoryImport.parse(Data(translated.utf8), timeZone: berlin) == HistoryImport.parse(Data(numbered.utf8), timeZone: berlin))
        // As many columns, but something else.
        let other = german + "2026-12-25,a,b,c,d,e,f,g,h,i\n"
        #expect(throws: HistoryImportError.notRecognized) { try HistoryImport.parse(Data(other.utf8)) }
    }

    @Test func readsPoundsAndLocalizedDatesFromHevy() throws {
        let header = "title,start_time,end_time,exercise_title,set_type,weight_lbs,reps\n"
        for date in ["21 août 2024, 18:05", "21 Aug 2024, 18:05", "21 ago 2024, 18:05", "21 Aug 2024, 6:05 PM", "2024-08-21T18:05:00+02:00"] {
            let file = try HistoryImport.parse(Data((header + "A,\"\(date)\",\"\(date)\",Plank,normal,10,5\n").utf8), timeZone: berlin)
            #expect(file.unit == .pounds)
            #expect(file.sessions[0].start == ISO8601DateFormatter().date(from: "2024-08-21T16:05:00Z"), "\(date)")
        }
        let german = try HistoryImport.parse(Data((header + "A,\"3 Mai 2025, 08:00\",\"3 Mai 2025, 09:00\",Plank,normal,10,5\n").utf8))
        #expect(german.sessions.count == 1)
        // Short month names, with and without a dot, in the app's languages.
        let months = [["Jan", "Januar", "ene", "janv"], ["Feb", "Februar", "févr"], ["Mär", "Mrz", "März", "Mar", "mars"],
                      ["Apr", "April", "abr", "avr"], ["Mai", "May", "may"], ["Jun", "Juni", "juin"], ["Jul", "Juli", "juil"],
                      ["Aug", "August", "ago", "août"], ["Sep", "Sept", "sept"], ["Okt", "Oct", "oct"], ["Nov", "nov"],
                      ["Dez", "Dec", "dic", "déc"]]
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = berlin
        for (index, names) in months.enumerated() {
            for name in names.flatMap({ [$0, $0 + "."] }) {
                let row = "A,\"5 \(name) 2025, 08:00\",\"5 \(name) 2025, 09:00\",Plank,normal,10,5\n"
                let start = try? HistoryImport.parse(Data((header + row).utf8), timeZone: berlin).sessions.first?.start
                #expect(start == calendar.date(from: DateComponents(year: 2025, month: index + 1, day: 5, hour: 8)), "\(name)")
            }
        }
    }

    @Test func refusesOtherFiles() throws {
        func error(_ text: String, maxBytes: Int = HistoryImport.maxBytes) -> HistoryImportError? {
            do { _ = try HistoryImport.parse(Data(text.utf8), maxBytes: maxBytes); return nil } catch { return error as? HistoryImportError }
        }
        #expect(error("") == .empty && error("\n") == .empty)
        #expect(error("{\"format\": \"TrainingLab backup\"}") == .notRecognized)
        #expect(error("Name,Amount\nRent,900\n") == .notRecognized)
        #expect(error("Date,Exercise Name,Set Order\n") == .empty)
        #expect(error("Date,Exercise Name,Set Order,Reps\nsoon,Plank,1,5\n") == .unreadable)
        #expect(error("Date,Exercise Name,Set Order\n", maxBytes: 5) == .tooLarge)
        // Broken quoting and short rows don't crash.
        #expect(error("Date,Exercise Name,Set Order,Reps\n2026-01-01 10:00:00,\"Plank,1,5\n2026-01-01") != nil)
    }

    @Test func readsNumbers() {
        #expect(HistoryImport.number("82,5") == 82.5 && HistoryImport.number("1,234.5") == 1234.5)
        #expect(HistoryImport.number("1.234,5") == 1234.5 && HistoryImport.number("nan") == nil && HistoryImport.number("") == nil)
        #expect(HistoryImport.duration("2h") == 7200 && HistoryImport.duration("38min") == 2280 && HistoryImport.duration("") == nil)
    }

    // MARK: Matching

    @Test func everyAliasNamesABuiltInExercise() {
        let ids = Set(GymExerciseCatalog.all.map(\.id))
        let matcher = matcher()
        for (name, id) in ExerciseNameMatcher.aliasNames {
            #expect(ids.contains("seed-exercise-" + id), "\(id)")
            guard case .same(let candidate) = matcher.match(name) else { Issue.record("No match for \(name)"); continue }
            #expect(candidate.id == "seed-exercise-" + id, "\(name) became \(candidate.name)")
        }
    }

    @Test func matchesStandardNamesByEquipment() {
        let matcher = matcher()
        for (name, expected) in ["Bench Press (Barbell)": "Bench Press", "Bench Press (Dumbbell)": "Dumbbell Bench Press",
                                 "Deadlift (Barbell)": "Deadlifts", "Lat Pulldown (Cable)": "Lat Pulldown",
                                 "Leg Extension (Machine)": "Leg Extension", "Chest Press (Machine)": "Machine Chest Press",
                                 "Lateral Raise (Cable)": "Cable Lateral Raise", "Lateral Raise (Dumbbell)": "Lateral Raise",
                                 "Crunch (Machine)": "Machine Crunch", "Crunch": "Crunch", "Pull Up": "Pull-ups",
                                 "Triceps Pushdown": "Tricep Pushdown", "Bicep Curl (Dumbbell)": "Bicep Curl",
                                 "Romanian Deadlift (Barbell)": "Romanian Deadlift", "Running": "Running"] {
            guard case .same(let candidate) = matcher.match(name) else { Issue.record("No match for \(name)"); continue }
            #expect(candidate.name == expected, "\(name) became \(candidate.name)")
        }
        // Another machine or bar than the built-in one isn't the same.
        for name in ["Bench Press (Smith Machine)", "Triceps Extension (Barbell)", "Bench Press - Close Grip (Dumbbell)"] {
            if case .same(let candidate) = matcher.match(name) { Issue.record("\(name) silently became \(candidate.name)") }
        }
    }

    /// The user's own wording is offered a match, never given one.
    @Test func ownNamesAreOnlySuggested() {
        let matcher = matcher()
        #expect(matcher.match("G12 Crunch (@Cable)").candidate?.name == "Cable Crunch")
        #expect(matcher.match("G12 Bench Press (@Machine, einarmig)").candidate.map { $0.equipment.isDisjoint(with: [6]) } ?? true)
        for name in ["G12 Crunch (@Cable)", "G12 Bench Press (@Machine, einarmig)", "G12 Triceps Pushdown (@Cable, einarmig)", "My Zercher Thing"] {
            if case .same = matcher.match(name) { Issue.record("\(name) was taken as built in") }
        }
        #expect(matcher.match("My Zercher Thing") == .none)
    }

    // MARK: Saving

    @Test func importsOnce() throws {
        let context = try makeContext()
        func spans() throws -> [HistoryImport.Span] {
            try context.fetch(FetchDescriptor<FinishedWorkout>()).map { .init(start: $0.startDate, end: $0.endDate) }
        }
        for (name, sessions, own) in [("strong-sample.csv", 3, 1), ("hevy-sample.csv", 2, 1)] {
            let file = try HistoryImport.parse(try sample(name))
            func matched() throws -> [String: HistoryImport.Choice] {
                choices(file, ExerciseNameMatcher(exercises: try context.fetch(FetchDescriptor<Exercise>())))
            }
            let summary = file.backup(choices: try matched(), unit: .kilograms, besides: try spans()).restore(into: context)
            try context.save()
            #expect(summary == BackupSummary(exercises: own, sessions: sessions), "\(name)")
            // The own exercise from before is found again.
            #expect(try matched().values.allSatisfy { if case .existing = $0 { true } else { false } })
            #expect(file.backup(choices: try matched(), unit: .kilograms, besides: try spans()).restore(into: context).isEmpty)
        }

        let history = try context.fetch(FetchDescriptor<FinishedWorkout>())
        let push = try #require(history.first { $0.name == "Push; heavy" })
        #expect(push.exercisesSequenceID.first == "seed-exercise-bench-press" && push.exercises?.count == 4)
        #expect(push.setWeights["seed-exercise-bench-press"] == [40, 82.5, 82.5, 60, 60])
        #expect(push.loggingDetails.detail("seed-exercise-bench-press", 0).kind == .warmup)
        #expect(push.workoutType == Int(HKWorkoutActivityType.traditionalStrengthTraining.rawValue))
        // Warm-up and drop set don't count.
        #expect(WorkoutStats.snapshots(from: [push])[0].workingSets("seed-exercise-bench-press").count == 3)

        let run = try #require(history.first { $0.name == "Morning Run" })
        #expect(run.workoutType == Int(HKWorkoutActivityType.running.rawValue) && run.additionalData == .running(distance: 5))
        let ride = try #require(history.first { $0.name == "Evening ride" })
        #expect(ride.additionalData == .cycling(distance: 24.5))

        let own = try #require(try context.fetch(FetchDescriptor<Exercise>()).first { $0.name.hasPrefix("G12") })
        #expect(own.muscleGroup == WorkoutCategory.chest.rawValue && !own.isBodyweight && own.repCount == 10)

        // None of it counts toward asking for a rating.
        let defaults = UserDefaults(suiteName: "HistoryImportTests-\(UUID().uuidString)")!
        #expect(!ReviewPrompt.take(context: context, defaults: defaults, version: "1.5", arguments: []))
    }

    /// Hevy can hold the workouts someone imported there from Strong.
    @Test func theSameWorkoutFromBothAppsIsOne() throws {
        let strong = "Date;Workout Name;Duration (sec);Exercise Name;Set Order;Weight (kg);Reps\n2026-03-02 17:44:10;Push;3600;Plank;1;0;5\n"
        let hevy = "title,start_time,end_time,exercise_title,set_type,weight_kg,reps\nPush day,\"2 Mar 2026, 17:44\",\"2 Mar 2026, 18:44\",Plank,normal,,5\n"
        let first = try HistoryImport.parse(Data(strong.utf8)), second = try HistoryImport.parse(Data(hevy.utf8))
        let session = first.sessions[0]
        #expect(second.newSessions(besides: []).count == 1)
        #expect(second.newSessions(besides: [.init(start: session.start, end: session.end)]).isEmpty)
    }

    /// Health's copy of an imported workout isn't training on top of it.
    @Test func healthCopiesDontCountTwice() throws {
        let session = try HistoryImport.parse(try sample("strong-sample.csv")).sessions[0]
        #expect(TrainingLoad.overlapsMostly(session.start.addingTimeInterval(20), session.end.addingTimeInterval(45), session.start, session.end))
    }

    /// Ten years, four times a week, twenty sets each.
    @Test func readsALongHistoryQuickly() throws {
        var csv = "\"Date\";\"Workout Name\";\"Duration (sec)\";\"Exercise Name\";\"Set Order\";\"Weight (kg)\";\"Reps\"\n"
        for day in 0..<2_000 {
            let date = Date(timeIntervalSince1970: 1_450_000_000 + Double(day) * 150_000)
                .formatted(.iso8601.year().month().day().dateTimeSeparator(.space).time(includingFractionalSeconds: false))
            for set in 1...20 { csv += "\"\(date)\";\"Day\";\"3600\";\"Bench Press (Barbell)\";\"\(set)\";\"80.0\";\"8\"\n" }
        }
        let start = ContinuousClock.now
        // GMT: these times could fall into another zone's clock change.
        let file = try HistoryImport.parse(Data(csv.utf8), timeZone: .gmt)
        #expect(file.sessions.count == 2_000)
        #expect(ContinuousClock.now - start < .seconds(20))
    }
}

// MARK: - Activity rings

@Suite("Activity rings")
@MainActor
struct ActivityManagerTests {
    private let today = Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 23, hour: 23, minute: 50))!
    private var tomorrow: Date { today.addingTimeInterval(20 * 60) }

    private func summary(_ kcal: Double) -> HKActivitySummary {
        let summary = HKActivitySummary()
        summary.activeEnergyBurned = HKQuantity(unit: .kilocalorie(), doubleValue: kcal)
        return summary
    }

    private func kcal(_ manager: ActivityManager) -> Double? {
        manager.activitySummary?.activeEnergyBurned.doubleValue(for: .kilocalorie())
    }

    @Test func showsTheLatestRings() {
        let manager = ActivityManager()
        manager.finish(summaries: [summary(300)], error: nil, now: today)
        #expect(kcal(manager) == 300)
        manager.finish(summaries: [summary(450)], error: nil, now: today)
        #expect(kcal(manager) == 450)
    }

    @Test func noDataClearsTheRings() {
        let manager = ActivityManager()
        for (summaries, error) in [([], nil), (nil, nil), (nil, HKError(.errorNoData))] as [([HKActivitySummary]?, Error?)] {
            manager.finish(summaries: [summary(300)], error: nil, now: today)
            manager.finish(summaries: summaries, error: error, now: today)
            #expect(manager.activitySummary == nil)
        }
    }

    @Test func anErrorKeepsOnlyTodaysRings() {
        let manager = ActivityManager()
        let locked = HKError(.errorDatabaseInaccessible)
        manager.finish(summaries: [summary(300)], error: nil, now: today)
        manager.finish(summaries: nil, error: locked, now: today)
        #expect(kcal(manager) == 300)
        manager.finish(summaries: nil, error: locked, now: tomorrow)
        #expect(manager.activitySummary == nil)
    }

    /// Yesterday's rings go at once, even if Health never answers.
    @Test func aNewDayClearsTheRingsBeforeTheAnswer() {
        let manager = ActivityManager()
        manager.finish(summaries: [summary(300)], error: nil, now: today)
        manager.fetchActivityRings(now: today)
        #expect(kcal(manager) == 300)
        manager.fetchActivityRings(now: tomorrow)
        #expect(manager.activitySummary == nil)
    }
}

// MARK: - Muscle recovery

@Suite("Muscle recovery")
@MainActor
struct MuscleRecoveryTests {
    private let now = Date(timeIntervalSince1970: 1_797_422_400)
    private let bench = "seed-exercise-bench-press"
    private let everything = Set(Equipment.allCases.map(\.rawValue))

    private func done(_ sets: [String: Int], hoursAgo: Double, details: [String: [SetDetail]] = [:]) -> FinishedWorkout {
        let end = now.addingTimeInterval(-hoursAgo * 3600)
        let finished = FinishedWorkout(endDate: end, name: "Gym", startDate: end.addingTimeInterval(-3600),
                                       muscleGroup: WorkoutCategory.undefined.rawValue,
                                       workoutType: Int(HKWorkoutActivityType.traditionalStrengthTraining.rawValue),
                                       exercisesSequenceID: sets.keys.sorted())
        finished.setWeights = sets.mapValues { Array(repeating: 50, count: $0) }
        finished.setReps = sets.mapValues { Array(repeating: 8, count: $0) }
        finished.loggingDetails = SessionLog(setDetails: details)
        return finished
    }

    private func status(_ region: MuscleRegion, _ history: [FinishedWorkout], after hours: Double = 0) -> MuscleRecovery.Status? {
        let date = now.addingTimeInterval(hours * 3600)
        return MuscleRecovery.statuses(sessions: MuscleRecovery.sessions(from: history, now: date), now: date).first { $0.region == region }
    }

    @Test func fatigueFallsWithTime() {
        #expect(MuscleRecovery.remaining(sets: 8, hours: 0) == 1)
        #expect(MuscleRecovery.remaining(sets: 8, hours: 36) == 0.5)
        #expect(MuscleRecovery.remaining(sets: 20, hours: 72) == 0)
        #expect(MuscleRecovery.remaining(sets: 0, hours: 0) == 0)
        // More sets leave more to recover from at any time.
        for hours in stride(from: 0.0, through: 71, by: 1) {
            #expect(MuscleRecovery.remaining(sets: 8, hours: hours) >= MuscleRecovery.remaining(sets: 4, hours: hours))
        }
    }

    @Test func mainMusclesTireMoreThanHelpers() throws {
        let history = [done([bench: 8], hoursAgo: 1)]
        #expect(status(.chest, history)?.state == .tired)
        #expect(status(.triceps, history)?.state == .recovering)
        #expect(status(.quads, history) == nil)
        let readyAt = try #require(status(.chest, history)?.readyAt)
        #expect(status(.chest, history, after: readyAt.timeIntervalSince(now) / 3600)?.state == .ready)
        #expect(status(.chest, history, after: 80)?.readyAt == nil)
    }

    @Test func warmupsDoNotTireAndHardSetsTireMore() {
        let warm = done([bench: 4], hoursAgo: 1, details: [bench: Array(repeating: SetDetail(kind: .warmup), count: 4)])
        #expect(status(.chest, [warm]) == nil)
        #expect(MuscleRecovery.effort(repsInReserve: 0) > MuscleRecovery.effort(repsInReserve: nil))
        #expect(MuscleRecovery.effort(repsInReserve: 5) < MuscleRecovery.effort(repsInReserve: 3))
    }

    @Test func aSessionWithoutLoggedSetsStillCounts() {
        let watch = done([bench: 0], hoursAgo: 1)
        #expect(MuscleRecovery.sessions(from: [watch], now: now).first?.sets[.chest] == MuscleRecovery.unloggedSets)
    }

    /// The history editor and an import can leave rows with nothing in them.
    @Test func emptySetsDoNotTire() {
        let empty = done([bench: 4], hoursAgo: 1)
        empty.setWeights = [bench: [0, 0, 0, 0]]
        empty.setReps = [bench: [0, 0, 0, 0]]
        #expect(status(.chest, [empty]) == nil)

        let timed = done([bench: 4], hoursAgo: 1, details: [bench: Array(repeating: SetDetail(seconds: 30), count: 4)])
        timed.setWeights = [bench: [0, 0, 0, 0]]
        timed.setReps = [bench: [0, 0, 0, 0]]
        #expect(MuscleRecovery.sessions(from: [timed], now: now).first?.sets[.chest] == 4)
    }

    @Test func oldAndFutureSessionsAreIgnored() {
        #expect(status(.chest, [done([bench: 8], hoursAgo: 24 * 9), done([bench: 8], hoursAgo: -5)]) == nil)
    }

    private func plan(_ history: [FinishedWorkout], split: GymSplit, change: TodayChange? = nil) -> PersonalizedWorkoutPlan? {
        PersonalizedWorkoutGenerator(availableEquipment: everything, history: history)
            .generate(recovery: RecoveryEstimate(score: 85, band: .ready, factors: [], hasHealthData: true),
                      now: now, split: split, change: change)
    }

    @Test func restedMusclesChangeNothing() throws {
        let fresh = try #require(plan([done([bench: 8], hoursAgo: 80)], split: .push))
        #expect(fresh.muscleAdjustment == nil)
        #expect(fresh.setLength == 4)
    }

    /// Whatever was tired: either nothing it mainly trains is left, or the
    /// sets go down — and the workout never gets shorter than it was.
    @Test(arguments: GymSplit.allCases) func tiredMusclesAreSpared(split: GymSplit) throws {
        let before = try #require(plan([], split: split))
        for exercise in before.exercises {
            let history = [done([exercise.id: 10], hoursAgo: 2)]
            let tired = Set(MuscleRecovery.statuses(sessions: MuscleRecovery.sessions(from: history, now: now), now: now)
                .filter { $0.state == .tired }.map(\.region))
            let after = try #require(plan(history, split: split))
            #expect(after.split == split)
            #expect(after.exercises.count >= 3)
            #expect(Set(after.exercises.map(\.id)).count == after.exercises.count)
            if let adjustment = after.muscleAdjustment {
                #expect(!adjustment.regions.isEmpty && Set(adjustment.regions).isSubset(of: tired))
                #expect(after.setLength == (adjustment.fewerSets ? 3 : 4))
                #expect(adjustment.fewerSets || !adjustment.replaced.isEmpty)
                #expect(!adjustment.note.isEmpty)
            }
        }
    }

    @Test func aTiredPushDayAdapts() throws {
        let history = [done([bench: 6, "seed-exercise-overhead-press": 6, "seed-exercise-tricep-pushdown": 5], hoursAgo: 12)]
        let adjusted = try #require(plan(history, split: .push))
        #expect(adjusted.muscleAdjustment?.fewerSets == true)
        #expect(adjusted.setLength == 3)
        #expect(adjusted.usual?.setLength == 4)
        // Neither the text nor the model's facts call it a full session.
        #expect(adjusted.rationale != plan([], split: .push)?.rationale)
        #expect(WorkoutCoach.facts(for: adjusted).contains("fewer sets than usual"))
    }

    /// What the user asks for wins.
    @Test func aStatedIntensityIsKept() throws {
        let history = [done([bench: 6, "seed-exercise-overhead-press": 6, "seed-exercise-tricep-pushdown": 5], hoursAgo: 12)]
        var request = ParsedWorkoutRequest(focus: .fullBody)
        request.intensity = .hard
        let plan = try #require(plan(history, split: .push, change: TodayChange(text: "hard", request: request)))
        #expect(plan.muscleAdjustment == nil)
        #expect(plan.setLength == 4)
    }

    /// A legs-only session leaves the full-body day the other areas.
    @Test func fullBodySwapsTiredLegs() throws {
        let legs = ["seed-exercise-back-squat": 8, "seed-exercise-romanian-deadlift": 8]
        // The same session long ago: the same favourite lifts, but no fatigue.
        let before = try #require(plan([done(legs, hoursAgo: 24 * 10)], split: .fullBody))
        #expect(before.muscleAdjustment == nil)
        let after = try #require(plan([done(legs, hoursAgo: 10)], split: .fullBody))
        let replaced = try #require(after.muscleAdjustment?.replaced)
        #expect(!replaced.isEmpty)
        #expect(Set(replaced).isSubset(of: before.exercises.map(\.id)))
        #expect(Set(replaced).isDisjoint(with: after.exercises.map(\.id)))
        #expect(after.exercises.count >= before.exercises.count)
    }
}

// MARK: - Easier week

@Suite("Easier week")
@MainActor
struct EasierWeekTests {
    private let now = Date(timeIntervalSince1970: 1_797_422_400)
    private let lifts = ["seed-exercise-bench-press", "seed-exercise-back-squat", "seed-exercise-barbell-row"]
    private let rested = RecoveryEstimate(score: 85, band: .ready, factors: [], hasHealthData: true)

    /// Three sessions a week for six weeks with all lifts, the newest today.
    private func history(minutes: (Int) -> Double = { _ in 60 }, kg: (Int) -> Double = { _ in 100 }, reps: (Int) -> Int = { _ in 8 },
                         effort: (Int) -> Int? = { _ in nil }) -> [FinishedWorkout] {
        (0..<42).filter { [0, 2, 4].contains($0 % 7) }.map { day in
            let end = now.addingTimeInterval(-Double(day) * 86_400 - 3600)
            let finished = FinishedWorkout(endDate: end, name: "Gym", startDate: end.addingTimeInterval(-minutes(day) * 60),
                                           muscleGroup: WorkoutCategory.undefined.rawValue,
                                           workoutType: Int(HKWorkoutActivityType.traditionalStrengthTraining.rawValue),
                                           exercisesSequenceID: lifts)
            finished.setWeights = Dictionary(uniqueKeysWithValues: lifts.map { ($0, [kg(day), kg(day)]) })
            finished.setReps = Dictionary(uniqueKeysWithValues: lifts.map { ($0, [reps(day), reps(day)]) })
            finished.perceivedEffort = effort(day)
            return finished
        }
    }

    private func signs(_ history: [FinishedWorkout]) -> [EasierWeek.Sign] {
        EasierWeek.signs(history: history, recovery: rested, now: now)
    }

    @Test func steadyTrainingAloneIsNoReason() {
        #expect(signs(history()).isEmpty)
        #expect(signs([]).isEmpty)
    }

    @Test func oneSignIsNotEnough() {
        #expect(signs(history(reps: { $0 < 14 ? 5 : 8 })).isEmpty)
        #expect(signs(history(effort: { $0 < 14 ? 9 : 7 })).isEmpty)
        #expect(signs(history(minutes: { $0 < 14 ? 80 : 60 })).isEmpty)
    }

    @Test func twoSignsSuggestIt() {
        #expect(signs(history(reps: { $0 < 14 ? 5 : 8 }, effort: { $0 < 14 ? 9 : 7 })) == [.strengthFalling(exercises: 3), .effortRising])
        #expect(signs(history(minutes: { $0 < 14 ? 80 : 60 }, reps: { $0 < 14 ? 5 : 8 })) == [.strengthFalling(exercises: 3), .timeRising])
    }

    /// More training and a bad day don't show that it was too much.
    @Test func loadAndABadDayAreNotFatigue() {
        let tired = RecoveryEstimate(score: 30, band: .rest, factors: [], hasHealthData: true,
                                     signals: [.hrv, .restingHeartRate, .sleep])
        #expect(!tired.isLowConfidence)
        #expect(EasierWeek.signs(history: history(minutes: { $0 < 14 ? 80 : 60 }), recovery: tired, now: now).isEmpty)
    }

    /// One rep less is an ordinary day.
    @Test func aSmallDipIsNotWeaker() {
        #expect(signs(history(reps: { $0 < 14 ? 7 : 8 }, effort: { $0 < 14 ? 9 : 7 })).isEmpty)
    }

    /// The app itself lowers weights by 10 % on some days; that's no loss.
    @Test func aLoweredWeightIsNotWeaker() {
        #expect(signs(history(kg: { $0 < 14 ? 90 : 100 }, effort: { $0 < 14 ? 9 : 7 })).isEmpty)
    }

    @Test func weightsStayTheSame() {
        let short = Array(repeating: WorkoutStats.LoggedSet(kg: 80, reps: 4, detail: SetDetail()), count: 2)
        let done = Array(repeating: WorkoutStats.LoggedSet(kg: 80, reps: 5, detail: SetDetail()), count: 2)
        for (sessions, low) in [([short, short, short], false), ([done], false), ([done], true)] {
            #expect(ProgressionAdvisor.advice(recentSessions: sessions, targetReps: 5, stepKg: 2.5,
                                              lowRecovery: low, easierWeek: true) == .hold)
        }
        #expect(ProgressionAdvisor.advice(recentSessions: [], targetReps: 5, stepKg: 2.5, lowRecovery: false, easierWeek: true) == nil)
    }

    @Test func anEasyOrMissedWeekCountsAsRest() {
        let tiring = history(reps: { $0 < 14 ? 5 : 8 }, effort: { $0 < 14 ? 9 : 7 })
        #expect(!signs(tiring).isEmpty)
        let missed = tiring.filter { !(7..<14).contains(Int(now.timeIntervalSince($0.endDate) / 86_400)) }
        #expect(signs(missed).isEmpty)
        #expect(signs(history(minutes: { (7..<14).contains($0) ? 20 : 60 }, reps: { $0 < 14 ? 5 : 8 },
                              effort: { $0 < 14 ? 9 : 7 })).isEmpty)
    }

    @Test func theDecisionLastsSevenDays() throws {
        let day = 86_400.0
        var decision = EasierWeek.Decision(startedAt: now)
        let end = try #require(decision.end())
        #expect(decision.isActive(now: now) && decision.isActive(now: end.addingTimeInterval(-1)))
        #expect(!decision.isActive(now: end))
        #expect(!decision.allowsSuggestion(now: now.addingTimeInterval(27 * day)))
        #expect(decision.allowsSuggestion(now: now.addingTimeInterval(29 * day)))
        decision.endedEarly = true
        #expect(!decision.isActive(now: now))

        let declined = EasierWeek.Decision(declinedAt: now)
        #expect(!declined.isActive(now: now))
        #expect(!declined.allowsSuggestion(now: now.addingTimeInterval(13 * day)))
        #expect(declined.allowsSuggestion(now: now.addingTimeInterval(15 * day)))
    }

    @Test func theDecisionIsStored() throws {
        let name = "EasierWeekTests"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        #expect(EasierWeek.decision(defaults: defaults) == EasierWeek.Decision())
        let decision = EasierWeek.Decision(startedAt: now, endedEarly: true, declinedAt: now)
        EasierWeek.save(decision, defaults: defaults)
        #expect(EasierWeek.decision(defaults: defaults) == decision)
    }

    @Test func theWorkoutGetsHalfTheSets() throws {
        let generator = PersonalizedWorkoutGenerator(availableEquipment: Set(Equipment.allCases.map(\.rawValue)), history: [])
        let usual = try #require(generator.generate(recovery: rested, now: now, split: .push))
        let easier = try #require(generator.generate(recovery: rested, now: now, split: .push, easierWeek: true))
        #expect(usual.setLength == 4 && easier.setLength == 2)
        #expect(easier.exercises.map(\.id) == usual.exercises.map(\.id))
        #expect(easier.durationMinutes < usual.durationMinutes)
        #expect(easier.isEasierWeek && easier.rationale != usual.rationale)
        #expect(WorkoutCoach.facts(for: easier).contains("easier week"))

        // What the user asks for today wins.
        var request = ParsedWorkoutRequest(focus: .fullBody)
        request.intensity = .hard
        let hard = try #require(generator.generate(recovery: rested, now: now, split: .push,
                                                   change: TodayChange(text: "hard", request: request), easierWeek: true))
        #expect(hard.setLength == 4 && !hard.isEasierWeek)
        #expect([4, 3, 2, 1].map(EasierWeek.setLength) == [2, 2, 2, 1])
    }

    /// A typed length is filled with exercises; the sets stay reduced.
    @Test(arguments: [15, 30, 45, 60, 90]) func aTypedLengthKeepsFewerSets(minutes: Int) throws {
        let generator = PersonalizedWorkoutGenerator(availableEquipment: Set(Equipment.allCases.map(\.rawValue)), history: [])
        var request = ParsedWorkoutRequest(focus: .fullBody)
        request.durationMinutes = minutes
        let change = TodayChange(text: "\(minutes) min", request: request)
        let plan = try #require(generator.generate(recovery: rested, now: now, split: .push, change: change, easierWeek: true))
        #expect(plan.setLength == 2 && plan.isEasierWeek && plan.usual == nil)
        #expect(plan.durationMinutes <= minutes)
        // Outside such a week the length is taken as it was typed.
        let usual = try #require(generator.generate(recovery: rested, now: now, split: .push, change: change))
        #expect(usual.durationMinutes == minutes && usual.usual == nil)
    }

    /// Started today: fewer sets. Saved to keep: the usual ones.
    @Test func savingKeepsTheUsualSets() throws {
        let container = try ModelContainer(for: Workout.self, Exercise.self, FinishedWorkout.self, Plan.self,
                                           configurations: ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none))
        let context = container.mainContext
        let generator = PersonalizedWorkoutGenerator(availableEquipment: Set(Equipment.allCases.map(\.rawValue)), history: [])
        let usual = try #require(generator.generate(recovery: rested, now: now, split: .push))
        let easier = try #require(generator.generate(recovery: rested, now: now, split: .push, easierWeek: true))
        #expect(usual.usual == nil)
        let started = easier.makeWorkout(in: context, existingExercises: [], name: "A")
        #expect(started.setLength == 2 && started.duration == easier.durationMinutes)
        let saved = easier.makeWorkout(in: context, existingExercises: [], name: "B", keepsUsualSets: true)
        #expect(saved.setLength == usual.setLength && saved.duration == usual.durationMinutes)
        #expect(saved.infoText == usual.rationale)
        #expect(saved.predictedDifficulty == usual.prediction.rawRating)
        #expect(saved.exercisesSequenceID == easier.exercises.map(\.id))
    }

    @Test func runsAreEasyAndShorter() {
        for run in 0..<5 {
            let easier = RunningSessionBuilder.nextSession(completedThisWeek: run, recovery: rested, easierWeek: true)
            #expect(easier.kind == .easy)
            #expect(easier.durationMinutes < RunningSessionBuilder.nextSession(completedThisWeek: 0, recovery: rested).durationMinutes)
        }
    }
}

// MARK: - Data quality

@Suite("Data quality")
@MainActor
struct DataQualityTests {
    private let now = Date(timeIntervalSince1970: 1_797_422_400)
    private func daysAgo(_ days: Double) -> Date { now.addingTimeInterval(-days * 86_400) }

    private var complete: RecoveryInputs {
        RecoveryInputs(hrv: 60, hrvHistory: Array(repeating: 58, count: 25), restingHR: 52,
                       restingHRHistory: Array(repeating: 53, count: 28), sleepHoursLastNight: 7.5,
                       sleepHistory: Array(repeating: 7.5, count: 12) + [0, 0], acuteLoad: 1_000, chronicLoad: 1_000,
                       lastHRV: now, lastRestingHR: now, lastSleep: now, firstWorkout: daysAgo(90), lastWorkout: daysAgo(1))
    }

    private func quality(_ inputs: RecoveryInputs) -> DataQuality {
        DataQuality(inputs: inputs, estimate: RecoveryEstimator.estimate(from: inputs), now: now)
    }

    private func source(_ signal: RecoverySignal, _ inputs: RecoveryInputs) throws -> DataQuality.Source {
        try #require(quality(inputs).sources.first { $0.signal == signal })
    }

    @Test func completeDataIsSolid() throws {
        let result = quality(complete)
        #expect(result.confidence == .solid && result.hasHealthData)
        #expect(result.sources.map(\.signal) == RecoverySignal.allCases)
        for source in result.sources where source.signal != .checkIn {
            #expect(source.state == .used && source.tip == nil)
            #expect(!source.details(now: now).isEmpty)
        }
        #expect(try source(.sleep, complete).coverage?.days == 12)
    }

    @Test func nothingIsRough() {
        let result = quality(RecoveryInputs())
        #expect(result.confidence == .rough && !result.hasHealthData)
        for source in result.sources {
            #expect(source.state == .missing && source.tip != nil && source.details(now: now).isEmpty)
        }
    }

    /// In use on the sheet means in use in the score, and nothing else does.
    @Test func statesMatchTheScore() {
        var cases = [complete, RecoveryInputs()]
        var noNight = complete; noNight.sleepHoursLastNight = nil; cases.append(noNight)
        var noHRV = complete; noHRV.hrv = nil; cases.append(noHRV)
        var pause = complete; pause.chronicLoad = 0; cases.append(pause)
        for inputs in cases {
            let signals = RecoveryEstimator.estimate(from: inputs).signals
            #expect(Set(quality(inputs).sources.filter { $0.state == .used }.map(\.signal)) == signals)
        }
    }

    @Test func aFewDaysAreStillLearning() throws {
        var inputs = complete
        inputs.hrvHistory = [58, 57, 59, 60]
        #expect(try source(.hrv, inputs).state == .learning(days: 4, needed: RecoveryEstimator.minBaselineDays))
        #expect(quality(inputs).confidence == .fair)
        inputs = complete
        inputs.chronicLoad = nil
        inputs.firstWorkout = daysAgo(10)
        #expect(try source(.trainingLoad, inputs).state == .learning(days: 10, needed: 25))
    }

    @Test func oldDataIsNotCurrent() throws {
        var inputs = complete
        inputs.sleepHoursLastNight = nil
        inputs.lastSleep = daysAgo(3)
        let sleep = try source(.sleep, inputs)
        #expect(sleep.state == .outdated && sleep.tip != nil)
        inputs.chronicLoad = 0
        #expect(try source(.trainingLoad, inputs).state == .outdated)
    }

    @Test func theCheckInAloneIsFair() throws {
        let inputs = RecoveryInputs(checkIn: MorningCheckIn(date: now, sleepQuality: 3, freshness: 3, energy: 3))
        #expect(quality(inputs).confidence == .fair)
        #expect(try source(.checkIn, inputs).state == .used)
    }

    /// The days shown as needed are the ones the load really waits for.
    @Test func neededDaysMatchTheLoad() {
        func chronic(days: Double) -> Double? {
            let sessions = stride(from: 1.0, through: days, by: 1).map {
                LoadSession(start: daysAgo($0).addingTimeInterval(-3600), end: daysAgo($0), effort: 6)
            }
            return TrainingLoad.load(sessions: sessions, now: now).chronic
        }
        #expect(chronic(days: Double(TrainingLoad.neededDays)) != nil)
        #expect(chronic(days: Double(TrainingLoad.neededDays - 1)) == nil)
    }

    /// A slow Health service doesn't hold up the page, and its answer still
    /// arrives afterwards.
    @Test func aSlowAnswerIsGivenUpOnButNotLost() async {
        let slow = Task { try? await Task.sleep(for: .seconds(1)); return 7 }
        #expect(await slow.value(within: .milliseconds(50)) == nil)
        #expect(await slow.value == 7)
        #expect(await Task { 3 }.value(within: .seconds(5)) == 3)
    }

    @Test func daysAreCalendarDays() {
        let calendar = Calendar.current
        let morning = calendar.date(bySettingHour: 7, minute: 0, second: 0, of: now)!
        let texts = [0.0, 8, 32].map { DataQuality.Source.dayText(morning.addingTimeInterval(-$0 * 3600), now: morning) }
        #expect(Set(texts).count == 3)
        #expect(DataQuality.Source.dayText(morning.addingTimeInterval(-6 * 3600), now: morning) == texts[0])
    }
}

// MARK: - Shared history files

@Suite("Shared history files")
@MainActor
struct SharedHistoryImportTests {
    /// iOS only lists the app in the share sheet for the types it declares.
    @Test func theAppOpensCSVFiles() throws {
        let types = try #require(Bundle.main.object(forInfoDictionaryKey: "CFBundleDocumentTypes") as? [[String: Any]])
        #expect(types.contains { ($0["LSItemContentTypes"] as? [String])?.contains("public.comma-separated-values-text") == true })
        #expect(Bundle.main.object(forInfoDictionaryKey: "LSSupportsOpeningDocumentsInPlace") as? Bool == false)
    }

    @Test func onlyTheSystemsCopyIsDeleted() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let home = root.appendingPathComponent("Home", isDirectory: true)
        /// Whether a file in this folder is still there afterwards.
        func survives(_ folder: String) throws -> Bool {
            let directory = root.appendingPathComponent(folder, isDirectory: true)
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let file = directory.appendingPathComponent("strong.csv")
            try Data("a".utf8).write(to: file)
            SharedHistoryImport.discardCopy(file, home: home)
            return FileManager.default.fileExists(atPath: file.path)
        }
        #expect(try !survives("Home/Documents/Inbox"))
        #expect(try !survives("Home/tmp/Besser.Workout-Justus-Inbox"))
        #expect(try survives("Home/Documents"))
        #expect(try survives("Elsewhere/Inbox"))
    }
}
