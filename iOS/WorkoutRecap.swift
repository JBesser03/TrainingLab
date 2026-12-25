//
//  WorkoutRecap.swift
//  TrainingLab
//
//  Copyright © 2026 Justus Besser. All rights reserved.
//
//  A short coach's recap on the workout summary, written on-device by Apple
//  Intelligence from facts the app computed (sets, volume, records, last time).
//  Like `WorkoutCoach`, the model only phrases those facts: a recap with a
//  number that isn't in them is dropped. Without Apple Intelligence the card
//  doesn't appear; the summary shows the same numbers on its own.
//

import Foundation
import FoundationModels
import SwiftUI

@Generable(description: "A short recap of a finished workout")
private struct GeneratedRecap {
    @Guide(description: "Two or three sentences: what the person did, how it compares with last time if the facts say, and one encouraging note for next time")
    var summary: String
}

@MainActor
enum WorkoutRecap {

    private static let sessions = PreparedLanguageModelSession {
        Instructions("""
        You are a concise, encouraging strength coach. You get facts about a \
        workout the person just finished. Write two or three sentences: what \
        they did, how it compares with last time when the facts include it, and \
        one encouraging note for next time.
        Rules: use only the given facts. Never add numbers, exercises or health \
        claims that aren't in the facts. No medical advice. Don't repeat every \
        number; pick what matters most (a new record first).
        Write in \(modelResponseLanguageName()).
        """)
    }

    static func prewarm() {
        guard AppleIntelligence.isAvailableForUserLanguage else { return }
        sessions.prewarm()
    }

    /// The longest recap shown and stored (`RecapStore`): three sentences
    /// with room for German.
    static let maxLength = 600

    /// The recap, or nil without Apple Intelligence for the user's language,
    /// on failure, or when the model's text strays from the facts or runs
    /// longer than `maxLength`.
    static func recap(facts: String) async -> String? {
        guard AppleIntelligence.isAvailableForUserLanguage else { return nil }
        let session = sessions.take()
        do {
            let response = try await session.respond(to: facts, generating: GeneratedRecap.self,
                                                     options: GenerationOptions(temperature: 0.5))
            let text = response.content.summary.trimmingCharacters(in: .whitespacesAndNewlines)
            guard WorkoutCoach.isAcceptable(text, facts: facts, maxLength: maxLength) else { return nil }
            return text
        } catch {
            appLog("Workout recap failed: \(error)")
            return nil
        }
    }

    /// What the recap may draw on, in the user's language and weight unit.
    /// `history` is every finished workout; the last session of the same
    /// workout before this one is the comparison.
    static func facts(for workout: FinishedWorkout, exercises: [Exercise], history: [FinishedWorkout],
                      prExerciseIDs: Set<String>, unit: WeightUnit, now: Date = .now,
                      calendar: Calendar = .current) -> String {
        var lines = ["Workout: \(workout.name)"]
        let minutes = Int((workout.endDate.timeIntervalSince(workout.startDate) / 60).rounded())
        if minutes > 0 { lines.append("Duration: \(minutes) minutes") }
        if !exercises.isEmpty {
            lines.append("Exercises: " + exercises.map(\.displayName).joined(separator: ", "))
        }
        let sets = workout.setReps.values.reduce(0) { $0 + $1.count }
        if sets > 0 { lines.append("Sets logged: \(sets)") }
        let volume = sessionVolume(workout)
        if volume > 0 { lines.append("Total volume lifted: \(unit.format(kilograms: volume))") }
        let records = exercises.filter { prExerciseIDs.contains($0.id) }.map(\.displayName)
        if !records.isEmpty { lines.append("New personal records: " + records.joined(separator: ", ")) }
        if let effort = workout.perceivedEffort { lines.append("How hard it felt: \(effort) of 10") }

        if let previous = history
            .filter({ $0.name == workout.name && $0.endDate < workout.startDate })
            .max(by: { $0.endDate < $1.endDate }) {
            let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: previous.endDate),
                                               to: calendar.startOfDay(for: workout.endDate)).day ?? 0
            lines.append(days == 1 ? "Last time: yesterday" : "Last time: \(days) days ago")
            // Volume compares only the exercises both sessions had: For You's
            // "Push" isn't the same list each time, and more exercises aren't
            // progress.
            let current = loggedIDs(workout), before = loggedIDs(previous)
            let shared = current.intersection(before)
            let nowShared = sessionVolume(workout, only: shared)
            let beforeShared = sessionVolume(previous, only: shared)
            if nowShared > 0, beforeShared > 0 {
                if current == before {
                    lines.append("Volume last time: \(unit.format(kilograms: beforeShared))")
                } else {
                    lines.append("Volume of the exercises also done last time: now \(unit.format(kilograms: nowShared)), last time \(unit.format(kilograms: beforeShared))")
                }
            } else if !current.isEmpty, !before.isEmpty {
                lines.append("Different exercises than last time")
            }
        } else {
            lines.append("First time doing this workout")
        }
        return lines.joined(separator: "\n")
    }

    private static func sessionVolume(_ workout: FinishedWorkout, only ids: Set<String>? = nil) -> Double {
        let keep: (String) -> Bool = { id in ids?.contains(id) ?? true }
        return WorkoutStats.volumeKilograms(setWeights: workout.setWeights.filter { keep($0.key) },
                                            setReps: workout.setReps.filter { keep($0.key) },
                                            log: workout.loggingDetails)
    }

    /// Exercises with at least one logged set.
    private static func loggedIDs(_ workout: FinishedWorkout) -> Set<String> {
        Set(workout.setReps.filter { !$0.value.isEmpty }.keys)
            .union(workout.setWeights.filter { !$0.value.isEmpty }.keys)
    }
}

/// Recaps already written, by workout, so a summary shows the same one each
/// time it's opened instead of asking the model again. A cache on this
/// device (not in iCloud): a lost one is simply written again.
@MainActor
enum RecapStore {
    private struct Entry: Codable {
        let facts: String
        let text: String
        let savedAt: Date
    }

    static let limit = 300
    static var fileURL = URL.cachesDirectory.appending(path: "workout-recaps.json")
    private static var loaded: [String: Entry]?

    private static var entries: [String: Entry] {
        get {
            if let loaded { return loaded }
            let read = (try? Data(contentsOf: fileURL))
                .flatMap { try? JSONDecoder().decode([String: Entry].self, from: $0) } ?? [:]
            loaded = read
            return read
        }
        set {
            loaded = newValue
            if let data = try? JSONEncoder().encode(newValue) {
                try? data.write(to: fileURL, options: .atomic)
            }
        }
    }

    /// The recap written for `workoutID` from these same facts; nil when
    /// there's none, or the facts changed (an earlier workout was deleted).
    static func text(for workoutID: String, facts: String) -> String? {
        entries[workoutID].flatMap { $0.facts == facts ? $0.text : nil }
    }

    static func store(_ text: String, for workoutID: String, facts: String, now: Date = .now) {
        var all = entries
        all[workoutID] = Entry(facts: facts, text: text, savedAt: now)
        if all.count > limit {
            for (id, _) in all.sorted(by: { $0.value.savedAt < $1.value.savedAt }).prefix(all.count - limit) {
                all[id] = nil
            }
        }
        entries = all
    }

    #if DEBUG
    static func useFile(_ url: URL) {
        fileURL = url
        loaded = nil
    }
    #endif
}

/// The recap on the summary. Appears once the model has written it.
struct WorkoutRecapCard: View {
    let workoutID: String
    let facts: String

    @State private var text: String?

    var body: some View {
        Group {
            if let text {
                VStack(alignment: .leading, spacing: Spacing.s) {
                    Label(NSLocalizedString("Coach's recap", comment: "Summary: Apple Intelligence recap of the workout"),
                          systemImage: "sparkles")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.accent)
                    Text(text)
                        .font(.subheadline)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .card()
                .padding(.horizontal)
                .transition(.opacity)
            }
        }
        .animation(.easeInOut, value: text)
        .task(id: facts) {
            if let saved = RecapStore.text(for: workoutID, facts: facts) {
                text = saved
                return
            }
            text = await WorkoutRecap.recap(facts: facts)
            if let text {
                RecapStore.store(text, for: workoutID, facts: facts)
            }
        }
    }
}
