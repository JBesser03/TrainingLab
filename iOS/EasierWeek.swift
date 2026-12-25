//
//  EasierWeek.swift
//  TrainingLab
//
//  Copyright © 2026 Justus Besser. All rights reserved.
//
//  Suggests a lighter training week (a deload) when the history gives reasons
//  for one — never just because some weeks have passed. The user decides; once
//  accepted, For You plans about half the sets and easy runs for seven days.
//  Weights stay as they are: cutting the sets takes most of the fatigue away,
//  and there's nothing to build back up afterwards.
//
//  The thresholds are our own starting values, not from a study.
//

import SwiftUI
import HealthKit

enum EasierWeek {

    /// A reason for a lighter week.
    enum Sign: Equatable {
        /// So many exercises are clearly below their best of the weeks before.
        case strengthFalling(exercises: Int)
        /// Strength sessions are rated harder than before.
        case effortRising
        case timeRising
        case lowRecovery

        /// Whether it shows fatigue by itself. The others only say that there
        /// was much to recover from, or that today is a bad day.
        var isFatigue: Bool {
            switch self {
            case .strengthFalling, .effortRising: return true
            case .timeRising, .lowRecovery:       return false
            }
        }

        var text: String {
            switch self {
            case .strengthFalling(let exercises):
                return String(format: NSLocalizedString("%d exercises are weaker than a few weeks ago", comment: "Easier week card: a reason; the number is always 2 or more"), exercises)
            case .effortRising:
                return NSLocalizedString("Your strength workouts feel harder than before", comment: "Easier week card: a reason, from the user's effort ratings")
            case .timeRising:
                return NSLocalizedString("You trained more in the last two weeks than before", comment: "Easier week card: a reason, from the training time")
            case .lowRecovery:
                return NSLocalizedString("Your recovery is low today", comment: "Easier week card: a reason, from the recovery score")
            }
        }

        var systemImage: String {
            switch self {
            case .strengthFalling: return "chart.line.downtrend.xyaxis"
            case .effortRising:    return "flame"
            case .timeRising:      return "chart.bar.xaxis.ascending"
            case .lowRecovery:     return "battery.25percent"
            }
        }
    }

    // MARK: Detection

    /// Weeks in a row without an easy one before a lighter one is suggested.
    static let steadyWeeks = 4
    /// A week below this share of the average already was an easy one.
    static let easyWeekShare = 0.6
    static let minSessionsPerWeek = 2
    /// The last two weeks are compared with the four before them.
    static let recentDays = 14.0, comparedDays = 42.0
    /// An exercise counts as weaker this far below its earlier best: more
    /// than one rep less, which happens on any day.
    static let strengthDrop = 0.05
    static let minWeakerExercises = 2
    /// How much harder sessions are rated, on the scale from 1 to 10.
    static let effortRise = 1.0
    static let minRatings = 3
    /// Time only: load includes the effort, and one cause must not count as
    /// two signs.
    static let timeRise = 1.2

    /// The reasons for a lighter week now: at least two, one of them fatigue.
    /// Empty when there's no case for one.
    static func signs(history: [FinishedWorkout], recovery: RecoveryEstimate, now: Date = .now) -> [Sign] {
        let recent = history.filter { $0.endDate <= now && age($0.endDate, now) < comparedDays }
        let loads = weeklyLoads(recent, now: now)
        guard isSteady(loads) else { return [] }

        var signs: [Sign] = []
        let weaker = weakerExercises(WorkoutStats.snapshots(from: recent), now: now)
        if weaker >= minWeakerExercises { signs.append(.strengthFalling(exercises: weaker)) }
        if isEffortRising(recent, now: now) { signs.append(.effortRising) }
        if loads[0].minutes + loads[1].minutes >= timeRise * (loads[2].minutes + loads[3].minutes) { signs.append(.timeRising) }
        if recovery.band == .rest, !recovery.isLowConfidence { signs.append(.lowRecovery) }
        return signs.count >= 2 && signs.contains(where: \.isFatigue) ? signs : []
    }

    private static func age(_ date: Date, _ now: Date) -> Double { now.timeIntervalSince(date) / 86_400 }

    /// Load, minutes and sessions of the last `steadyWeeks` times seven days, the
    /// latest first.
    private static func weeklyLoads(_ history: [FinishedWorkout], now: Date) -> [(load: Double, minutes: Double, sessions: Int)] {
        var weeks = Array(repeating: (load: 0.0, minutes: 0.0, sessions: 0), count: steadyWeeks)
        for session in TrainingLoad.sessions(history: history, external: []) {
            let index = Int(age(session.end, now) / 7)
            guard weeks.indices.contains(index) else { continue }
            weeks[index].load += session.load
            weeks[index].minutes += session.end.timeIntervalSince(session.start) / 60
            weeks[index].sessions += 1
        }
        return weeks
    }

    private static func isSteady(_ weeks: [(load: Double, minutes: Double, sessions: Int)]) -> Bool {
        let average = weeks.reduce(0) { $0 + $1.load } / Double(weeks.count)
        return weeks.allSatisfy { $0.sessions >= minSessionsPerWeek && $0.load >= easyWeekShare * average }
    }

    /// Exercises whose best estimated 1RM of the last two weeks is clearly
    /// below that of the four weeks before, each with at least two sessions —
    /// at about the same weight. A lighter weight isn't lost strength: the
    /// app takes 10 % off itself on low-recovery days and after a stall.
    private static func weakerExercises(_ history: [WorkoutStats.Snapshot], now: Date) -> Int {
        Set(history.flatMap(\.setWeights.keys)).filter { id in
            let series = WorkoutStats.e1RMSeries(forExerciseID: id, from: history)
            let latest = series.filter { age($0.date, now) < recentDays }.map(\.weightKg)
            let before = series.filter { age($0.date, now) >= recentDays }.map(\.weightKg)
            guard latest.count >= 2, before.count >= 2, let best = latest.max(), let earlier = before.max() else { return false }
            func heaviest(_ isIncluded: (Double) -> Bool) -> Double {
                history.filter { isIncluded(age($0.endDate, now)) }.flatMap { $0.workingSets(id).map(\.kg) }.max() ?? 0
            }
            return best <= earlier * (1 - strengthDrop)
                && heaviest { $0 < recentDays } >= heaviest { $0 >= recentDays } * (1 - strengthDrop)
        }.count
    }

    /// Strength sessions only: a week with more easy runs says nothing.
    private static func isEffortRising(_ history: [FinishedWorkout], now: Date) -> Bool {
        let strength = [HKWorkoutActivityType.traditionalStrengthTraining, .functionalStrengthTraining].map { Int($0.rawValue) }
        let rated = history.filter { strength.contains($0.workoutType) }
            .compactMap { session in session.perceivedEffort.map { (age: age(session.endDate, now), effort: Double($0)) } }
        let latest = rated.filter { $0.age < recentDays }.map(\.effort)
        let before = rated.filter { $0.age >= recentDays }.map(\.effort)
        guard latest.count >= minRatings, before.count >= minRatings else { return false }
        return latest.reduce(0, +) / Double(latest.count) - before.reduce(0, +) / Double(before.count) >= effortRise
    }

    // MARK: The user's decision

    static let days = 7
    /// No new suggestion for so long after "Not now", and after a start.
    static let declinedDays = 14.0, startedDays = 28.0

    /// On this device only, like the check-in.
    struct Decision: Codable, Equatable {
        var startedAt: Date?
        var endedEarly = false
        var declinedAt: Date?

        /// The first moment after the lighter week.
        func end(calendar: Calendar = .current) -> Date? {
            startedAt.flatMap { calendar.date(byAdding: .day, value: EasierWeek.days, to: calendar.startOfDay(for: $0)) }
        }

        func isActive(now: Date = .now, calendar: Calendar = .current) -> Bool {
            guard !endedEarly, let startedAt, let end = end(calendar: calendar) else { return false }
            return startedAt <= now && now < end
        }

        func allowsSuggestion(now: Date = .now) -> Bool {
            if let startedAt, age(startedAt, now) < startedDays { return false }
            if let declinedAt, age(declinedAt, now) < declinedDays { return false }
            return true
        }
    }

    private static let key = "easierWeek"

    static func decision(defaults: UserDefaults = .standard) -> Decision {
        defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(Decision.self, from: $0) } ?? Decision()
    }

    static func save(_ decision: Decision, defaults: UserDefaults = .standard) {
        defaults.set(try? JSONEncoder().encode(decision), forKey: key)
    }

    static func isActive(now: Date = .now) -> Bool { decision().isActive(now: now) }

    /// What the card shows: the reasons when a lighter week makes sense and
    /// the user hasn't just decided about one.
    static func suggestion(history: [FinishedWorkout], recovery: RecoveryEstimate, now: Date = .now) -> [Sign] {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-UITestSuggestEasierWeek"), !isActive(now: now) {
            return [.strengthFalling(exercises: 3), .effortRising]
        }
        #endif
        guard decision().allowsSuggestion(now: now) else { return [] }
        return signs(history: history, recovery: recovery, now: now)
    }

    /// About half the sets, at least two so an exercise is still practised.
    static func setLength(_ usual: Double) -> Double { min(usual, max((usual / 2).rounded(), 2)) }
}

// MARK: - Cards

/// Why a lighter week would help, and the choice to start one.
struct EasierWeekSuggestionCard: View {
    let signs: [EasierWeek.Sign]
    let onStart: () -> Void
    let onDecline: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            Text(NSLocalizedString("Time for an easier week?", comment: "For You card title: suggests a lighter training week (deload)"))
                .displayFont(.headline)
                .accessibilityAddTraits(.isHeader)
            ForEach(signs, id: \.text) { sign in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Image(systemName: sign.systemImage)
                        .foregroundStyle(Theme.accent)
                        .frame(width: 28)
                        .accessibilityHidden(true)
                    Text(sign.text).font(.subheadline)
                }
            }
            Text(NSLocalizedString("For seven days, For You suggests about half the sets and only easy runs. Your weights stay the same. In your own workouts and plans, leave out sets yourself.", comment: "Easier week card: what happens after accepting"))
                .font(.footnote)
                .foregroundStyle(.secondary)
            Button(action: onStart) {
                Text(NSLocalizedString("Start easier week", comment: "Easier week card: accept"))
            }
            .buttonStyle(.primaryAction)
            .accessibilityIdentifier("easierWeek.start")
            Button(action: onDecline) {
                Text(NSLocalizedString("Not now", comment: "Easier week card: decline"))
            }
            .buttonStyle(.secondaryAction)
            .accessibilityIdentifier("easierWeek.decline")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(padding: 18)
    }
}

/// Says that the lighter week is on, until when, and ends it early.
struct EasierWeekActiveCard: View {
    let lastDay: Date
    let onEnd: () -> Void

    @State private var confirmsEnd = false
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        // Side by side, the largest text sizes leave a few letters per line.
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Spacing.m))
            : AnyLayout(HStackLayout(spacing: Spacing.m))
        layout {
            Image(systemName: "leaf.fill")
                .foregroundStyle(Theme.accent)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(NSLocalizedString("Easier week", comment: "For You card title: a lighter training week is on"))
                    .font(.subheadline.weight(.semibold))
                Text(String(format: NSLocalizedString("Until %@: fewer sets, same weights", comment: "Easier week card: placeholder is the last day, e.g. 'Wed, Dec 31'"),
                            lastDay.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("easierWeek.active")
            .frame(maxWidth: .infinity, alignment: .leading)
            Button(NSLocalizedString("End early", comment: "Easier week card: go back to normal training")) { confirmsEnd = true }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.accent)
                .buttonStyle(.plain)
                .accessibilityIdentifier("easierWeek.end")
                // Asked first: another one isn't suggested for weeks.
                .confirmationDialog(NSLocalizedString("End the easier week?", comment: "Easier week: confirmation title"),
                                    isPresented: $confirmsEnd, titleVisibility: .visible) {
                    Button(NSLocalizedString("End easier week", comment: "Easier week: confirms ending it early"), action: onEnd)
                    Button(NSLocalizedString("Cancel", comment: ""), role: .cancel) {}
                } message: {
                    Text(NSLocalizedString("For You goes back to your usual sets.", comment: "Easier week: what ending it early does"))
                }
        }
        .card(padding: 14)
    }
}
