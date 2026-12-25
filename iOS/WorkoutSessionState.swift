//
//  WorkoutSessionState.swift
//  TrainingLab
//
//  Copyright © 2026 Justus Besser. All rights reserved.
//
//  The data side of a running workout, taken out of `ActiveWorkoutView` so
//  it can be tested without the view.
//

import Foundation
import Combine

/// One workout session's progress: where it is, what was logged and when it
/// was paused. Plain data: the resume snapshot, the restore after a kill and
/// the history entry's logs are built from it and tested without the view.
/// `ActiveWorkoutView` keeps one in `@State`, next to its screen-only state
/// (sheets, entry fields, the countdown).
struct WorkoutSessionState: Equatable {
    /// The session's exercises in order. Starts as the workout's (or a resumed
    /// session's); swapping, adding, removing or reordering during the session
    /// changes only this.
    var exerciseIDs: [String]
    var exerciseIndex = 0
    /// 0-based set within the current exercise (straight sets).
    var setIndex = 0
    /// Circuits: rounds left, the current one included.
    var setCount: Int

    var startDate: Date?
    /// When the session was paused, so the elapsed clock stops there.
    var pausedAt: Date?
    /// The finished pauses, so Health and the energy estimate only count the
    /// time spent working out.
    var pauseIntervals: [DateInterval] = []

    /// Per-set weights in kilograms, keyed by exercise id.
    var loggedWeights: [String: [Double]] = [:]
    /// Per-set reps, index-aligned with `loggedWeights`.
    var loggedReps: [String: [Int]] = [:]
    /// Kind, reps in reserve and hold of each set, index-aligned with `loggedWeights`.
    var loggedDetails: [String: [SetDetail]] = [:]
    var exerciseNotes: [String: String] = [:]
    /// This session's changes to the workout's plans: a sets stepper tap, an
    /// exercise added or swapped in. The saved workout is never changed.
    var sessionPlans: [String: ExercisePlan] = [:]
    /// Working sets finished per exercise, whether or not a weight or reps
    /// entry was recorded for them (a timed plank set has none).
    var completedSets: [String: Int] = [:]
    var skippedExerciseIDs: Set<String> = []

    init(exerciseIDs: [String], setCount: Int) {
        self.exerciseIDs = exerciseIDs
        self.setCount = setCount
    }

    // MARK: Starting and resuming

    /// The exercise ids to start with: a resumed session's own list when
    /// `snapshot` belongs to `workoutID`, else the workout's.
    static func initialExerciseIDs(workoutID: String, workoutExerciseIDs: [String],
                                   resuming snapshot: ResumeSnapshot?) -> [String] {
        guard let snapshot, snapshot.workoutID == workoutID, let ids = snapshot.exerciseIDs else {
            return workoutExerciseIDs
        }
        return ids
    }

    /// Starts the session, or picks up `snapshot` when it is this workout's:
    /// position, logged sets, pauses and the original start time, so the
    /// duration and history stay right. Returns whether it resumed.
    ///
    /// `savedSets` gives an exercise's sets from the saved workout. It is
    /// only needed for a snapshot from before per-exercise progress, and must
    /// not read this state (it is being changed).
    @discardableResult
    mutating func begin(workoutID: String, resuming snapshot: ResumeSnapshot?,
                        isStraightSets: Bool, now: Date = .now,
                        savedSets: (String) -> Int) -> Bool {
        setIndex = 0
        guard let snapshot, snapshot.workoutID == workoutID else {
            startDate = now
            return false
        }
        exerciseIndex = min(snapshot.exerciseIndex, max(exerciseIDs.count - 1, 0))
        setIndex = snapshot.setIndex
        setCount = snapshot.setCount
        loggedWeights = snapshot.loggedWeights
        loggedReps = snapshot.loggedReps
        sessionPlans = snapshot.sessionPlans ?? [:]
        skippedExerciseIDs = snapshot.skippedExerciseIDs ?? []
        loggedDetails = snapshot.loggedDetails ?? [:]
        exerciseNotes = snapshot.exerciseNotes ?? [:]
        pauseIntervals = snapshot.pauseIntervals ?? []
        // Closed while paused: it stayed paused until now, when the resumed
        // session starts running again.
        if let pausedAt = snapshot.pausedAt {
            pauseIntervals.append(DateInterval(start: pausedAt, end: max(pausedAt, now)))
        }
        if let completed = snapshot.completedSets {
            completedSets = completed
        } else if isStraightSets, let id = exerciseIDs[safe: exerciseIndex] {
            // A snapshot from before per-exercise progress: the exercises
            // before the current one were done.
            for earlier in exerciseIDs.prefix(exerciseIndex) {
                completedSets[earlier] = sessionPlans[earlier]?.sets ?? savedSets(earlier)
            }
            completedSets[id] = snapshot.setIndex
        }
        startDate = snapshot.startDate
        return true
    }

    /// What the resume banner brings back; nil before the session started.
    func resumeSnapshot(workoutID: String, workoutName: String) -> ResumeSnapshot? {
        guard let startDate else { return nil }
        return ResumeSnapshot(
            workoutID: workoutID,
            workoutName: workoutName,
            exerciseIndex: exerciseIndex,
            setIndex: setIndex,
            setCount: setCount,
            startDate: startDate,
            loggedWeights: loggedWeights,
            loggedReps: loggedReps,
            exerciseIDs: exerciseIDs,
            sessionPlans: sessionPlans,
            completedSets: completedSets,
            skippedExerciseIDs: skippedExerciseIDs,
            loggedDetails: loggedDetails,
            exerciseNotes: exerciseNotes,
            pauseIntervals: pauseIntervals,
            pausedAt: pausedAt
        )
    }

    // MARK: Pauses

    /// Pausing remembers when; resuming turns that into a finished pause.
    mutating func setRunning(_ running: Bool, at now: Date = .now) {
        if running {
            if let pausedAt {
                pauseIntervals.append(DateInterval(start: pausedAt, end: max(pausedAt, now)))
            }
            pausedAt = nil
        } else {
            pausedAt = now
        }
    }

    /// The pauses up to `end`, including one still running.
    func pauses(until end: Date) -> [DateInterval] {
        guard let pausedAt, pausedAt < end else { return pauseIntervals }
        return pauseIntervals + [DateInterval(start: pausedAt, end: end)]
    }

    // MARK: Logged sets

    /// The detail of set `index` of `id`; a working set when none was kept.
    func detail(_ id: String, _ index: Int) -> SetDetail {
        guard let details = loggedDetails[id], details.indices.contains(index) else { return SetDetail() }
        return details[index]
    }

    /// Appends a set to `id`, keeping weights, reps and details index-aligned.
    mutating func record(_ id: String, kg: Double, reps: Int, detail: SetDetail) {
        loggedWeights[id, default: []].append(kg)
        loggedReps[id, default: []].append(reps)
        // Sets restored from an older resume snapshot have no detail and are
        // padded as working sets.
        var details = loggedDetails[id] ?? []
        while details.count < (loggedWeights[id]?.count ?? 1) - 1 { details.append(SetDetail()) }
        details.append(detail)
        loggedDetails[id] = details
    }

    /// Removes the last set of `id`, and a working set from its completed
    /// count. Nil when there was none.
    mutating func removeLastSet(_ id: String) -> (detail: SetDetail, kg: Double?, reps: Int?)? {
        let index = (loggedWeights[id]?.count ?? 0) - 1
        let popped = detail(id, index)
        let kg = loggedWeights[id]?.popLast()
        let reps = loggedReps[id]?.popLast()
        guard kg != nil || reps != nil else { return nil }
        if loggedDetails[id]?.indices.contains(index) == true { loggedDetails[id]?.remove(at: index) }
        if popped.kind == .working {
            completedSets[id] = max((completedSets[id] ?? 1) - 1, 0)
        }
        return (popped, kg, reps)
    }

    /// Whether `id` has a set logged this session.
    func hasLoggedSet(_ id: String) -> Bool {
        !(loggedWeights[id]?.isEmpty ?? true) || !(loggedReps[id]?.isEmpty ?? true)
    }

    /// This session's last working set of `id`, if any.
    func lastWorkingSet(_ id: String) -> (kg: Double, reps: Int)? {
        let weights = loggedWeights[id] ?? []
        let reps = loggedReps[id] ?? []
        guard let index = weights.indices.last(where: { detail(id, $0).kind == .working }) else { return nil }
        return (weights[index], index < reps.count ? reps[index] : 0)
    }

    var loggedSetCount: Int { loggedReps.values.reduce(0) { $0 + $1.count } }

    // MARK: The history entry

    /// The notes worth keeping: trimmed, without empty ones.
    var trimmedNotes: [String: String] {
        exerciseNotes
            .mapValues { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.value.isEmpty }
    }

    /// What was logged beyond weights and reps. The body weight only comes
    /// along when a bodyweight exercise was logged, which is all it's for.
    func sessionLog(notes: [String: String], bodyWeightKg: Double?,
                    isBodyweight: (String) -> Bool) -> SessionLog {
        var log = SessionLog(setDetails: loggedDetails, exerciseNotes: notes)
        if let bodyWeightKg {
            let bodyweightIDs = Set(loggedReps.keys.filter(isBodyweight))
            if !bodyweightIDs.isEmpty {
                log.bodyWeightKg = bodyWeightKg
                log.bodyweightExerciseIDs = bodyweightIDs
            }
        }
        return log
    }
}

/// The active workout's 0.1 s timer and its bookkeeping. Kept in `@State`,
/// so the timer is made once per session instead of on every rebuild of the
/// view, and a class, so the bookkeeping changing ten times a second doesn't
/// redraw the screen.
@MainActor
final class SessionTicker {
    let publisher = Timer.publish(every: 0.1, on: .main, in: .common).autoconnect()

    /// When the timer last fired; nil while the workout is paused.
    var last: Date?
    /// Seconds since the last step, which runs about once a second.
    var accumulated: Double = 0

    enum Tick: Equatable {
        /// Nothing to do on this tick.
        case idle
        /// About a second has passed: run one step of the workout.
        case step
        /// The ticks stopped for this many seconds (the phone was locked).
        case catchUp(seconds: Int)
    }

    /// Books the tick at `now`. Ticks arrive every 0.1 s; a gap of more than
    /// 2 s while running means iOS suspended the app.
    func tick(at now: Date, running: Bool) -> Tick {
        var due = false
        if let last {
            let elapsed = now.timeIntervalSince(last)
            if elapsed > 2 && running {
                self.last = now
                return .catchUp(seconds: Int(elapsed))
            }
            accumulated += elapsed
            if accumulated >= 1 {
                due = true
                accumulated = 0
            }
        }
        last = now
        guard running else {
            // Paused: start counting afresh on resume.
            accumulated = 0
            last = nil
            return .idle
        }
        return due ? .step : .idle
    }

    /// The next step comes a full second from now.
    func restart() {
        accumulated = 0
        last = nil
    }
}
