//
//  MuscleRecovery.swift
//  TrainingLab
//
//  Copyright © 2026 Justus Besser. All rights reserved.
//
//  How rested each muscle is, estimated from the sets it got and the time
//  since. The recovery score is about the whole body; this tells the chest
//  that did ten sets yesterday from the legs that did none. Helping muscles
//  count half (`MuscleVolume.shares`). A rule of thumb, not a measurement:
//  the hours below are starting values, so only three states are shown.
//

import SwiftUI

enum MuscleRecovery {

    enum State: Int, Comparable {
        case tired, recovering, ready

        static func < (lhs: State, rhs: State) -> Bool { lhs.rawValue < rhs.rawValue }

        var title: String {
            switch self {
            case .tired:      return NSLocalizedString("Tired", comment: "Muscle recovery: the muscle needs more rest")
            case .recovering: return NSLocalizedString("Recovering", comment: "Muscle recovery: partly rested")
            case .ready:      return NSLocalizedString("Rested", comment: "Muscle recovery: fully rested")
            }
        }
    }

    /// What one session did to each muscle, in fractional sets.
    struct Session {
        let end: Date
        let sets: [MuscleRegion: Double]
    }

    struct Status: Identifiable, Equatable {
        let region: MuscleRegion
        /// 0 (rested) … 1 and above (just trained hard).
        let fatigue: Double
        let lastTrained: Date
        /// When it should count as rested; nil when it already does.
        let readyAt: Date?

        var id: MuscleRegion { region }
        var state: State { MuscleRecovery.state(fatigue: fatigue) }
    }

    /// Sets in one session that tire a muscle completely.
    static let fullFatigueSets = 8.0
    /// Rest a muscle needs: a day, and more for every set, up to three days.
    static let baseHours = 24.0, hoursPerSet = 6.0, maxHours = 72.0
    static let tiredAbove = 0.5, recoveringAbove = 0.15
    /// Assumed for an exercise that was done without logging sets (a timed
    /// one, or a session recorded by the watch).
    static let unloggedSets = 3.0
    /// Older sessions are only looked at to show when a muscle was trained.
    static let daysShown = 7.0

    static func state(fatigue: Double) -> State {
        fatigue > tiredAbove ? .tired : (fatigue > recoveringAbove ? .recovering : .ready)
    }

    /// What's left of a session's fatigue after `hours`; falls evenly to 0.
    static func remaining(sets: Double, hours: Double) -> Double {
        guard sets > 0, hours >= 0 else { return 0 }
        let needed = min(baseHours + hoursPerSet * sets, maxHours)
        return min(sets / fullFatigueSets, 1) * max(1 - hours / needed, 0)
    }

    /// A set close to failure tires more than one with plenty in reserve.
    static func effort(repsInReserve: Int?) -> Double {
        guard let repsInReserve else { return 1 }
        return repsInReserve <= 1 ? 1.2 : (repsInReserve >= 4 ? 0.8 : 1)
    }

    /// Every muscle trained in the last week, the most tired first.
    static func statuses(sessions: [Session], now: Date = .now) -> [Status] {
        let recent = sessions.filter { $0.end <= now && now.timeIntervalSince($0.end) <= daysShown * 86_400 }
        func fatigue(_ region: MuscleRegion, at date: Date) -> Double {
            recent.reduce(0) { $0 + remaining(sets: $1.sets[region] ?? 0, hours: date.timeIntervalSince($1.end) / 3600) }
        }
        return MuscleRegion.allCases.compactMap { region -> Status? in
            guard let last = recent.filter({ ($0.sets[region] ?? 0) > 0 }).map(\.end).max() else { return nil }
            let current = fatigue(region, at: now)
            let readyAt = state(fatigue: current) == .ready ? nil : (1...Int(maxHours)).lazy
                .map { now.addingTimeInterval(Double($0) * 3600) }
                .first { state(fatigue: fatigue(region, at: $0)) == .ready }
            return Status(region: region, fatigue: current, lastTrained: last, readyAt: readyAt)
        }
        .sorted { $0.fatigue > $1.fatigue }
    }

    /// The last week's sessions, from the logged sets. Warm-ups and
    /// empty rows don't count, drop sets do: they are hard sets, unlike in the weekly volume.
    static func sessions(from history: [FinishedWorkout], now: Date = .now) -> [Session] {
        history.filter { $0.endDate <= now && now.timeIntervalSince($0.endDate) <= daysShown * 86_400 }.map { finished in
            let snapshot = WorkoutStats.snapshots(from: [finished])[0]
            let performed = finished.performedExercises
            var groups = Dictionary(performed.map { ($0.id, $0.muscleGroup) }, uniquingKeysWith: { first, _ in first })
            var ids = Set(snapshot.setWeights.filter { !$0.value.isEmpty }.keys)
                .union(snapshot.setReps.filter { !$0.value.isEmpty }.keys)
            let logged = ids
            ids.formUnion(groups.keys)
            // The exercises may still be on their way from iCloud.
            if ids.isEmpty { ids.formUnion(finished.exercisesSequenceID) }
            for id in ids where groups[id] == nil { groups[id] = GymExerciseCatalog.byID[id]?.muscleGroup }

            var sets: [MuscleRegion: Double] = [:]
            for id in ids {
                let count = logged.contains(id)
                    ? snapshot.sets(id).filter { $0.isPerformed && $0.detail.kind != .warmup }
                        .reduce(0) { $0 + effort(repsInReserve: $1.detail.repsInReserve) }
                    : unloggedSets
                for (region, share) in MuscleVolume.shares(exerciseID: id, muscleGroup: groups[id] ?? WorkoutCategory.undefined.rawValue) {
                    sets[region, default: 0] += count * share
                }
            }
            return Session(end: finished.endDate, sets: sets)
        }
    }

    /// The muscles an exercise mainly trains.
    static func mainRegions(_ exercise: GymExerciseDefinition) -> Set<MuscleRegion> {
        Set(MuscleVolume.shares(exerciseID: exercise.id, muscleGroup: exercise.muscleGroup).filter { $0.value >= 1 }.keys)
    }
}

// MARK: - Adapting a session

/// How today's workout was changed for muscles that are still tired.
struct MuscleAdjustment: Equatable {
    /// The tired muscles it was changed for, in anatomical order.
    let regions: [MuscleRegion]
    /// Exercises that made way for others.
    let replaced: [String]
    /// One set less per exercise, as too much of the day trains them anyway.
    let fewerSets: Bool

    var note: String {
        let muscles = ListFormatter.localizedString(byJoining: regions.map(\.displayName))
        if replaced.isEmpty {
            return String(format: NSLocalizedString("Fewer sets today, still tired: %@.", comment: "For You: why the workout has fewer sets; the placeholder lists muscles, e.g. 'Chest and Triceps'"), muscles)
        }
        if fewerSets {
            return String(format: NSLocalizedString("Other exercises and fewer sets today, still tired: %@.", comment: "For You: why exercises were replaced and sets reduced; the placeholder lists muscles"), muscles)
        }
        return String(format: NSLocalizedString("Other exercises today, still tired: %@.", comment: "For You: why exercises were replaced; the placeholder lists muscles"), muscles)
    }

    /// Replaces exercises whose main muscles are tired where the day has
    /// others to offer, and takes a set off when half of it still trains
    /// them. `reselect` picks the day's exercises again from those allowed.
    static func adapt(_ selected: [GymExerciseDefinition], tired: Set<MuscleRegion>, canReduceSets: Bool,
                      reselect: ((GymExerciseDefinition) -> Bool) -> [GymExerciseDefinition])
        -> (exercises: [GymExerciseDefinition], adjustment: MuscleAdjustment?) {
        func isTiring(_ exercise: GymExerciseDefinition) -> Bool {
            !MuscleRecovery.mainRegions(exercise).isDisjoint(with: tired)
        }
        let affected = selected.filter(isTiring)
        guard !affected.isEmpty else { return (selected, nil) }

        var exercises = selected
        let others = reselect { !isTiring($0) }
        // Only a full session with a main lift takes over: a push day with
        // a tired chest isn't worth three lateral raises.
        if others.count >= selected.count, others.contains(where: { $0.role <= .secondary }) { exercises = others }

        let left = exercises.filter(isTiring).count
        let fewerSets = canReduceSets && left * 2 >= exercises.count
        let ids = Set(exercises.map(\.id))
        let replaced = affected.map(\.id).filter { !ids.contains($0) }
        guard fewerSets || !replaced.isEmpty else { return (selected, nil) }
        let hit = affected.reduce(into: Set<MuscleRegion>()) { $0.formUnion(MuscleRecovery.mainRegions($1)) }.intersection(tired)
        return (exercises, MuscleAdjustment(regions: MuscleRegion.allCases.filter(hit.contains),
                                            replaced: replaced, fewerSets: fewerSets))
    }
}

// MARK: - Card

/// The muscles that still need rest, with the day they should be ready.
struct MuscleRecoveryCard: View {
    let statuses: [MuscleRecovery.Status]

    @State private var showsAll = false
    private static let shortCount = 4

    private var resting: [MuscleRecovery.Status] { statuses.filter { $0.state != .ready } }
    private var rested: [MuscleRecovery.Status] { statuses.filter { $0.state == .ready } }

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            Text(NSLocalizedString("Muscle recovery", comment: "For You card title: how rested each muscle is"))
                .displayFont(.headline)
                .accessibilityAddTraits(.isHeader)

            if resting.isEmpty {
                Text(NSLocalizedString("Every muscle you trained in the last days is rested.", comment: "Muscle recovery card: nothing is tired"))
                    .font(.subheadline)
            }
            ForEach(showsAll ? resting : Array(resting.prefix(Self.shortCount))) { status in
                row(status)
            }
            if resting.count > Self.shortCount {
                Button {
                    withAnimation { showsAll.toggle() }
                } label: {
                    Text(showsAll ? NSLocalizedString("Show less", comment: "Collapses a list")
                                  : NSLocalizedString("Show all", comment: "Expands a list"))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.accent)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("muscleRecovery.showAll")
            }
            if !resting.isEmpty, !rested.isEmpty {
                Text(String(format: NSLocalizedString("Rested: %@", comment: "Muscle recovery card: list of rested muscles"),
                            ListFormatter.localizedString(byJoining: rested.map(\.region.displayName))))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Text(NSLocalizedString("An estimate from the sets you did. Helping muscles count half; runs and other sports don't count.", comment: "Muscle recovery card: how it is worked out"))
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(padding: 18)
    }

    private func row(_ status: MuscleRecovery.Status) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: status.state == .tired ? "battery.25percent" : "battery.75percent")
                .foregroundStyle(status.state == .tired ? Theme.accent : Color.themeSecondary)
                .frame(width: 28)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(status.region.displayName).font(.subheadline)
                if let readyAt = status.readyAt {
                    Text(String(format: NSLocalizedString("Rested around %@", comment: "Muscle recovery: placeholder is a weekday and time, e.g. 'Thu 6 PM'"),
                                readyAt.formatted(.dateTime.weekday(.abbreviated).hour())))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: Spacing.s)
            Text(status.state.title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(status.state == .tired ? Theme.accent : Color.themeSecondary)
        }
        .accessibilityElement(children: .combine)
    }
}
