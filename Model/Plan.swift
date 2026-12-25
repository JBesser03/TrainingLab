//
//  Plan.swift
//  TrainingLab
//
//  Created by Justus Besser on 28.02.24.
//  Copyright © 2024 Justus Besser. All rights reserved.
//

import Foundation
import SwiftData
import CoreData

@Model public class Plan {
    public var id: String = UUID().uuidString
    var difficulty: String = ""
    var difficultyInt: Int = 2
    var goal: Int = 100
    var infoText: String = ""
    var isUserGenerated: Bool = false
    var muscleGroup: Int = 100
    var name: String = ""
    var isNew: Bool = true
    var isSaved: Bool = false
    /// Retires a preset plan from discovery surfaces without deleting it. See
    /// `Workout.isHidden` for the same rationale.
    var isHidden: Bool = false
    /// When the plan was created; nil for plans from before 1.2. Optional, so
    /// it's CloudKit-migration-safe (additive schema change) — but it has to
    /// be deployed to the Production schema before a release uses it.
    var createdAt: Date?

    /// Newest first; plans without a creation date keep a stable alphabetical
    /// order behind the dated ones. Same rule as `Workout.newestFirst`.
    static func newestFirst(_ lhs: Plan, _ rhs: Plan) -> Bool {
        switch (lhs.createdAt, rhs.createdAt) {
        case let (l?, r?) where l != r: return l > r
        case (_?, nil): return true
        case (nil, _?): return false
        default: return lhs.displayName.localizedStandardCompare(rhs.displayName) == .orderedAscending
        }
    }

    /// User-facing, localized plan title. `name` stores a localization key for seeded
    /// plans or raw text for user-generated ones; `NSLocalizedString` returns the input
    /// unchanged when it isn't a catalog key. A built-in plan's level is
    /// shown on its own, not in its name (`CatalogName`).
    var displayName: String {
        let shown = isUserGenerated ? name : CatalogName.withoutLevel(name) ?? name
        return NSLocalizedString(shown, comment: "Plan name")
    }

    /// User-facing, localized plan description. See `displayName`.
    var displayInfoText: String { NSLocalizedString(infoText, comment: "Plan description") }

    /// User-facing, localized difficulty, derived from `difficultyInt`. The
    /// stored `difficulty` string was localized once when the plan was
    /// created, so it shows in whatever language the app had back then.
    var displayDifficulty: String { DifficultyLevel.name(for: difficultyInt) }

    @Attribute
    private var intervalData: Data = Data()
    
    var interval: [String: Date] {
        get {
            guard !intervalData.isEmpty,
                  let decoded = try? JSONDecoder().decode([String: Date].self, from: intervalData)
            else { return [:] }
            return decoded
        }
        set {
            if let encoded = try? JSONEncoder().encode(newValue) {
                intervalData = encoded
            } else {
                intervalData = Data()
            }
        }
    }
    
    var intervalType: String = ""
    
    // Handle notificationIDs manually
    @Attribute
    private var notificationIDsData: Data = Data()
    
    var notificationIDs: [String] {
        get {
            guard !notificationIDsData.isEmpty,
                  let decoded = try? JSONDecoder().decode([String].self, from: notificationIDsData)
            else { return [] }
            return decoded
        }
        set {
            if let encoded = try? JSONEncoder().encode(newValue) {
                notificationIDsData = encoded
            } else {
                notificationIDsData = Data()
            }
        }
    }
    
    // Handle finishedWorkoutsSequence manually
    @Attribute
    private var finishedWorkoutsSequenceData: Data = Data()
    
    var finishedWorkoutsSequence: [String] {
        get {
            guard !finishedWorkoutsSequenceData.isEmpty,
                  let decoded = try? JSONDecoder().decode([String].self, from: finishedWorkoutsSequenceData)
            else { return [] }
            return decoded
        }
        set {
            if let encoded = try? JSONEncoder().encode(newValue) {
                finishedWorkoutsSequenceData = encoded
            } else {
                finishedWorkoutsSequenceData = Data()
            }
        }
    }
    
    // Handle workoutsSequenceIDs manually
    @Attribute
    private var workoutsSequenceIDsData: Data = Data()
    
    var workoutsSequenceIDs: [String] {
        get {
            guard !workoutsSequenceIDsData.isEmpty,
                  let decoded = try? JSONDecoder().decode([String].self, from: workoutsSequenceIDsData)
            else { return [] }
            return decoded
        }
        set {
            if let encoded = try? JSONEncoder().encode(newValue) {
                workoutsSequenceIDsData = encoded
            } else {
                workoutsSequenceIDsData = Data()
            }
        }
    }
    
    @Relationship(deleteRule: .nullify, inverse: \Workout.plan)
    var workouts: [Workout]?
    
    public init(id: String = UUID().uuidString, goal: Int, infoText: String, muscleGroup: Int, name: String, isNew: Bool = true, isSaved: Bool = false, difficultyInt: Int = 2, workouts: [Workout] = [], interval: [String: Date], intervalType: String, notificationIDs: [String] = [], isUserGenerated: Bool = false, workoutsSequenceIDs: [String] = [], finishedWorkoutsSequence: [String] = [], workoutsInPlan: [Workout] = []) {
        self.id = id
        self.goal = goal
        self.infoText = infoText
        self.isUserGenerated = isUserGenerated
        self.muscleGroup = muscleGroup
        self.name = name
        self.isNew = isNew
        self.isSaved = isSaved
        self.workouts = workouts
        self.difficultyInt = difficultyInt
        self.interval = interval
        self.intervalType = intervalType
        self.notificationIDs = notificationIDs // This will trigger the setter
        self.workoutsSequenceIDs = workoutsSequenceIDs // This will trigger the setter
        self.finishedWorkoutsSequence = finishedWorkoutsSequence // This will trigger the setter
        self.createdAt = Date()
    }
}

extension Plan {
    /// Whether each slot of `workoutsSequenceIDs` is done. A workout can be in
    /// a plan more than once: each entry in `finishedWorkoutsSequence` marks
    /// one of its slots done, earliest first.
    var completedSlots: [Bool] {
        var finished = finishedWorkoutsSequence.reduce(into: [String: Int]()) { $0[$1, default: 0] += 1 }
        return workoutsSequenceIDs.map { id in
            guard let count = finished[id], count > 0 else { return false }
            finished[id] = count - 1
            return true
        }
    }

    /// Index in `workoutsSequenceIDs` of the first slot not done yet, or nil
    /// once every slot is done. Pass `existingIDs` to skip ids whose workout
    /// no longer exists (deleted before deletes cleaned up plans), so such a
    /// plan doesn't get stuck.
    func firstIncompleteSlot(existingIDs: Set<String>? = nil) -> Int? {
        let ids = workoutsSequenceIDs
        let done = completedSlots
        return ids.indices.first { !done[$0] && (existingIDs?.contains(ids[$0]) ?? true) }
    }

    /// The workout id of `firstIncompleteSlot`.
    func firstIncompleteWorkoutID(existingIDs: Set<String>? = nil) -> String? {
        firstIncompleteSlot(existingIDs: existingIDs).map { workoutsSequenceIDs[$0] }
    }

    /// Marks `workoutID` done in each of the user's plans (created or saved)
    /// whose next workout it is, wherever the workout was started (iPhone
    /// workout list, For You, or the watch's plan row). Never skips ahead and
    /// never touches preset plans the user hasn't saved. Returns the plans
    /// it credited, so the summary can say so and offer an undo.
    @discardableResult
    static func recordCompletion(ofWorkoutID workoutID: String, in plans: [Plan],
                                 existingIDs: Set<String>? = nil) -> [Plan] {
        var credited: [Plan] = []
        for plan in plans where (plan.isUserGenerated || plan.isSaved) && !plan.isHidden
            && plan.firstIncompleteWorkoutID(existingIDs: existingIDs) == workoutID {
            plan.finishedWorkoutsSequence.append(workoutID)
            credited.append(plan)
        }
        return credited
    }

    /// Reverts `recordCompletion` for one plan (the summary's Undo).
    func undoCompletion(ofWorkoutID workoutID: String) {
        guard let index = finishedWorkoutsSequence.lastIndex(of: workoutID) else { return }
        finishedWorkoutsSequence.remove(at: index)
    }

    /// Drops a deleted workout from this plan's sequence and progress.
    func removeWorkoutID(_ id: String) {
        if workoutsSequenceIDs.contains(id) {
            workoutsSequenceIDs.removeAll { $0 == id }
        }
        if finishedWorkoutsSequence.contains(id) {
            finishedWorkoutsSequence.removeAll { $0 == id }
        }
    }
}

// MARK: - Reminders

/// How a plan reminds the user to train. Stored in `Plan.intervalType` as the
/// raw value, so these strings must not change.
enum PlanReminderType: String {
    case none = ""
    /// Every week on the days keyed in `Plan.interval`, at their times.
    case fixedDates = "fixedDates"
    /// Once, at `Plan.interval["nextDate"]`, which is set again after each
    /// workout of the plan.
    case afterFinishedWorkout = "setAfterFinishedWorkout"
}


/// The weekdays of a plan's fixed-day reminders (`PlanReminderType.fixedDates`).
///
/// `Plan.interval` keys each day by its English name ("Monday") in any app
/// language, and only the UI translates it. Older builds stored the name in
/// the language the app ran in ("Montag"), which a device in another language,
/// or the same one after a language change, no longer matched. Readers go
/// through `normalized(_:)` / `number(for:)`, which take both.
enum PlanWeekday {
    /// The storage keys, Sunday first: index + 1 is the `Calendar` weekday.
    static let keys = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]

    /// The keys in the order of the user's week (`Calendar.firstWeekday`).
    static var keysInWeekOrder: [String] {
        let first = Calendar.current.firstWeekday - 1
        guard keys.indices.contains(first) else { return keys }
        return Array(keys[first...] + keys[..<first])
    }

    /// `Calendar` weekday number (1 = Sunday) for a stored day: its key, or
    /// the translated name an older build stored.
    static func number(for name: String) -> Int? {
        var candidates = [Calendar.current.weekdaySymbols, keys]
        for identifier in ["en", "de"] {
            var calendar = Calendar(identifier: .gregorian)
            calendar.locale = Locale(identifier: identifier)
            candidates.append(calendar.weekdaySymbols)
        }
        candidates.append(keys.map { NSLocalizedString($0, comment: "") })
        for symbols in candidates {
            if let index = symbols.firstIndex(where: { $0.caseInsensitiveCompare(name) == .orderedSame }) {
                return index + 1
            }
        }
        return nil
    }

    /// The storage key for a stored day, or nil for a key that isn't a
    /// weekday ("nextDate").
    static func key(for name: String) -> String? {
        number(for: name).map { keys[$0 - 1] }
    }

    /// `interval` with every day under its storage key; other keys
    /// ("nextDate") stay. A day stored under both names keeps the time under
    /// its key.
    static func normalized(_ interval: [String: Date]) -> [String: Date] {
        var result: [String: Date] = [:]
        for (name, date) in interval {
            let key = key(for: name) ?? name
            if result[key] == nil || name == key {
                result[key] = date
            }
        }
        return result
    }

    /// The day's name in the app's language.
    static func displayName(for key: String) -> String {
        switch key {
        case "Sunday": return NSLocalizedString("Sunday", comment: "Sunday, weekday")
        case "Monday": return NSLocalizedString("Monday", comment: "Monday, weekday")
        case "Tuesday": return NSLocalizedString("Tuesday", comment: "Tuesday, weekday")
        case "Wednesday": return NSLocalizedString("Wednesday", comment: "Wednesday, weekday")
        case "Thursday": return NSLocalizedString("Thursday", comment: "Thursday, weekday")
        case "Friday": return NSLocalizedString("Friday", comment: "Friday, weekday")
        case "Saturday": return NSLocalizedString("Saturday", comment: "Saturday, weekday")
        default: return key
        }
    }
}

/// The time zone a plan's reminder times were picked in.
///
/// Reminders are wall-clock times: 18:00 should stay 18:00 after a flight.
/// `Plan.interval` stores each time as a `Date`, an absolute moment, and the
/// reminders are rebuilt every time the app opens. Read in the new zone,
/// 18:00 Berlin became 12:00 in New York. So the interval also carries the
/// zone the times belong to, as a key "timeZone:<identifier>" (the value is
/// unused). It's a key rather than a model field so the store and CloudKit
/// schema stay as they are. Older builds skip the key: their weekday lookup
/// doesn't know it, and the reminder line only reads weekdays.
///
/// Without the key, times are in the current zone, as before.
enum PlanReminderZone {
    static let keyPrefix = "timeZone:"

    static func isZoneKey(_ key: String) -> Bool { key.hasPrefix(keyPrefix) }

    /// The zone the interval's times belong to, if it says.
    static func zone(of interval: [String: Date]) -> TimeZone? {
        interval.keys.lazy
            .filter(isZoneKey)
            .compactMap { TimeZone(identifier: String($0.dropFirst(keyPrefix.count))) }
            .first
    }

    /// The interval's times moved to `target` so they keep their wall-clock
    /// time, without the zone key: for showing, editing and scheduling.
    static func inZone(_ interval: [String: Date], _ target: TimeZone = .current) -> [String: Date] {
        let source = zone(of: interval) ?? target
        var from = Calendar(identifier: .gregorian)
        from.timeZone = source
        var to = Calendar(identifier: .gregorian)
        to.timeZone = target
        var result: [String: Date] = [:]
        for (key, date) in interval where !isZoneKey(key) {
            guard source != target else { result[key] = date; continue }
            let parts = from.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
            result[key] = to.date(from: parts) ?? date
        }
        return result
    }

    /// The interval as times picked in `target`, to store: any earlier zone
    /// key is replaced, and an interval without times gets none.
    static func stamped(_ interval: [String: Date], _ target: TimeZone = .current) -> [String: Date] {
        var result = interval.filter { !isZoneKey($0.key) }
        guard !result.isEmpty else { return result }
        result[keyPrefix + target.identifier] = Date(timeIntervalSince1970: 0)
        return result
    }
}

extension Plan {
    var reminderType: PlanReminderType { PlanReminderType(rawValue: intervalType) ?? .none }

    /// The reminder line for a plan's `interval`: its days as ranges in week
    /// order ("Monday-Wednesday, Friday"), or when the next reminder is due.
    /// Empty without reminders.
    static func reminderDescription(interval: [String: Date], type: PlanReminderType) -> String {
        switch type {
        case .fixedDates:
            let days = PlanWeekday.normalized(interval)
            var ranges: [String] = []
            var run: [String] = []
            func closeRun() {
                if let first = run.first, let last = run.last {
                    ranges.append(run.count > 1 ? "\(first)-\(last)" : first)
                }
                run.removeAll()
            }
            for key in PlanWeekday.keysInWeekOrder {
                if days[key] != nil {
                    run.append(PlanWeekday.displayName(for: key))
                } else {
                    closeRun()
                }
            }
            closeRun()
            return ranges.joined(separator: ", ")
        case .afterFinishedWorkout:
            guard let date = PlanReminderZone.inZone(interval)["nextDate"] else { return "" }
            return NSLocalizedString("Next reminder: ", comment: "next reminder")
                + date.formatted(date: .long, time: .shortened)
        case .none:
            return ""
        }
    }
}
