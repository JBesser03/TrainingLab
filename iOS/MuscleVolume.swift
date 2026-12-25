//
//  MuscleVolume.swift
//  TrainingLab
//
//  Copyright © 2026 Justus Besser. All rights reserved.
//
//  How many working sets each muscle got per week. A set counts fully for
//  the muscles an exercise mainly trains and half for the ones that help
//  (`ExerciseGuide`): "fractional" sets, the count that fit muscle growth
//  best in a 2026 meta-regression (Pelland et al., Sports Medicine).
//  Pure, so it can be tested without the view.
//

import Foundation

/// The muscles Progress tells apart, coarser than `Muscle`.
enum MuscleRegion: String, CaseIterable, Identifiable {
    case chest, back, shoulders, biceps, triceps, forearms
    case core, lowerBack, glutes, quads, hamstrings, adductors, calves

    var id: String { rawValue }

    init(_ muscle: Muscle) {
        switch muscle {
        case .chest:                              self = .chest
        case .frontDelts, .sideDelts, .rearDelts: self = .shoulders
        case .biceps:                             self = .biceps
        case .triceps:                            self = .triceps
        case .forearms:                           self = .forearms
        case .lats, .upperBack:                   self = .back
        case .lowerBack:                          self = .lowerBack
        case .abs, .obliques, .hipFlexors:        self = .core
        case .glutes:                             self = .glutes
        case .quads:                              self = .quads
        case .hamstrings:                         self = .hamstrings
        case .adductors:                          self = .adductors
        case .calves:                             self = .calves
        }
    }

    var displayName: String {
        switch self {
        case .chest:      return Muscle.chest.displayName
        case .back:       return WorkoutCategory.back.displayName
        case .shoulders:  return WorkoutCategory.shoulders.displayName
        case .biceps:     return Muscle.biceps.displayName
        case .triceps:    return Muscle.triceps.displayName
        case .forearms:   return Muscle.forearms.displayName
        case .core:       return WorkoutCategory.core.displayName
        case .lowerBack:  return Muscle.lowerBack.displayName
        case .glutes:     return Muscle.glutes.displayName
        case .quads:      return Muscle.quads.displayName
        case .hamstrings: return Muscle.hamstrings.displayName
        case .adductors:  return Muscle.adductors.displayName
        case .calves:     return Muscle.calves.displayName
        }
    }
}

enum MuscleVolume {

    /// Weekly sets most people who train for muscle land in: a range to
    /// compare with, not a target.
    static let typicalWeeklySets = 10.0...20.0
    static let weeksShown = 8

    /// What one set of an exercise counts for each region. A region counts
    /// once per set, at its highest share. Empty for cardio, yoga and
    /// mobility work.
    static func shares(exerciseID: String, muscleGroup: Int) -> [MuscleRegion: Double] {
        guard !WorkoutCategory.nonWeighted.contains(muscleGroup) else { return [:] }
        var shares: [MuscleRegion: Double] = [:]
        if let guide = ExerciseGuide.all[exerciseID] {
            for muscle in guide.also { shares[MuscleRegion(muscle)] = 0.5 }
            for muscle in guide.main { shares[MuscleRegion(muscle)] = 1 }
            return shares
        }
        // The user's own exercise: only its muscle group is known.
        switch WorkoutCategory(rawValue: muscleGroup) {
        case .chest:     return [.chest: 1]
        case .back:      return [.back: 1]
        case .shoulders: return [.shoulders: 1]
        case .core:      return [.core: 1]
        case .arms:      return [.biceps: 0.5, .triceps: 0.5]
        case .legs:      return [.quads: 1, .glutes: 0.5, .hamstrings: 0.5]
        default:         return [:]
        }
    }

    struct Week: Equatable, Identifiable {
        let start: Date
        var sets: [MuscleRegion: Double] = [:]
        var id: Date { start }
    }

    /// The last `count` calendar weeks, oldest first, the current one last;
    /// weeks without training are there with no sets.
    static func weeks(from history: [WorkoutStats.Snapshot], muscleGroups: [String: Int],
                      count: Int = weeksShown, now: Date = .now, calendar: Calendar = .current) -> [Week] {
        var weeks = weekStarts(count: count, now: now, calendar: calendar).map { Week(start: $0) }
        guard let first = weeks.first?.start else { return [] }
        for snapshot in history where snapshot.endDate >= first && snapshot.endDate <= now {
            guard let index = weeks.lastIndex(where: { $0.start <= snapshot.endDate }) else { continue }
            for id in Set(snapshot.setWeights.keys).union(snapshot.setReps.keys) {
                let sets = snapshot.workingSets(id).filter(\.isPerformed).count
                guard sets > 0 else { continue }
                let group = muscleGroups[id] ?? WorkoutCategory.undefined.rawValue
                for (region, share) in shares(exerciseID: id, muscleGroup: group) {
                    weeks[index].sets[region, default: 0] += Double(sets) * share
                }
            }
        }
        return weeks
    }

    /// The first days of the last `count` calendar weeks, oldest first.
    static func weekStarts(count: Int, now: Date, calendar: Calendar) -> [Date] {
        guard let current = calendar.dateInterval(of: .weekOfYear, for: now)?.start else { return [] }
        return (0..<count).reversed().compactMap { calendar.date(byAdding: .weekOfYear, value: -$0, to: current) }
    }

    /// Training load (minutes × effort) of the last `count` calendar weeks,
    /// oldest first.
    static func weeklyLoad(_ sessions: [LoadSession], count: Int, now: Date = .now,
                           calendar: Calendar = .current) -> [(start: Date, load: Double)] {
        let starts = weekStarts(count: count, now: now, calendar: calendar)
        var loads = Array(repeating: 0.0, count: starts.count)
        for session in sessions where session.end <= now {
            if let index = starts.lastIndex(where: { $0 <= session.end }) { loads[index] += session.load }
        }
        return zip(starts, loads).map { (start: $0, load: $1) }
    }
}
