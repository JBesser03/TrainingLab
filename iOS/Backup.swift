//
//  Backup.swift
//  TrainingLab
//
//  Copyright © 2026 Justus Besser. All rights reserved.
//
//  A backup of everything the user made and logged: exercises, workouts,
//  plans, the workout history and the settings worth carrying to another
//  iPhone, as one JSON file (Settings → Back up all data). For users without
//  iCloud it's the only way to move to a new phone; for everyone it's a copy
//  they hold themselves.
//
//  Restoring adds; it never deletes or overwrites. A record whose id is
//  already in the store keeps what it has, and only gains what it lacks: a
//  bookmark, plan progress that went further, an exercise the user edited.
//  Everything else is inserted with its id, so history keeps pointing at its
//  exercises and plans at their workouts, and a backup restored twice adds
//  nothing the second time.
//
//  The format is versioned and read tolerantly: a missing or mistyped field
//  takes its default, a record that can't be read is skipped rather than
//  failing the file, and a file from a newer version is refused with a
//  message instead of being half understood.
//

import Foundation
import SwiftData

// MARK: - File format

struct TrainingLabBackup: Codable, Equatable {
    static let format = "TrainingLab backup"
    /// Raise when a reader of this version would misread a newer file;
    /// adding fields doesn't need it.
    static let currentVersion = 1
    /// No backup comes near this: a long history is a few MB.
    static let maxBytes = 100 * 1024 * 1024

    var format = TrainingLabBackup.format
    var version = TrainingLabBackup.currentVersion
    var createdAt: Date
    var appVersion: String
    var exercises: [ExerciseRecord]
    var workouts: [WorkoutRecord]
    var plans: [PlanRecord]
    var history: [SessionRecord]
    var settings: SettingsRecord?
}

struct ExerciseRecord: Codable, Equatable {
    var id: String
    var name: String
    var symbol = ""
    var difficultyInt = 2
    var duration: Double?
    var caloriesPerSecond: Double?
    var equipment: [Int] = []
    var muscleGroup = 100
    var repCount = 0
    var targetWeightKg: Double?
    var customizedFields: [String] = []
}

struct WorkoutRecord: Codable, Equatable {
    var id: String
    var name: String
    var infoText = ""
    var shortInfo = ""
    var isUserGenerated = false
    var isNew = false
    var isSaved = false
    var isHidden = false
    var createdAt: Date?
    var muscleGroup = 100
    var setLength = 3.0
    var restSeconds = 30
    var activityType = 3000
    var location = 0
    var difficultyInt = 2
    var duration = 10
    var predictedDifficulty: Double?
    /// The exercises in order (`exercisesSequenceID`).
    var exerciseIDs: [String] = []
    var finishedExerciseIDs: [String] = []
    var exercisePlans: [String: ExercisePlan] = [:]
}

struct PlanRecord: Codable, Equatable {
    var id: String
    var name: String
    var infoText = ""
    var isUserGenerated = false
    var isNew = false
    var isSaved = false
    var isHidden = false
    var createdAt: Date?
    var difficultyInt = 2
    var goal = 100
    var muscleGroup = 100
    var reminderType = ""
    var reminderTimes: [String: Date] = [:]
    var workoutIDs: [String] = []
    var finishedWorkoutIDs: [String] = []
}

/// One entry of the workout history (`FinishedWorkout`).
struct SessionRecord: Codable, Equatable {
    var id: String
    var name: String
    var startDate: Date
    var endDate: Date
    var duration: Double
    var muscleGroup = 100
    var location = 0
    var activityType = 3000
    var healthKitWorkoutUUID: UUID?
    var caloriesBurned: Double?
    var perceivedEffort: Int?
    var predictedDifficulty: Double?
    var additionalData: WorkoutAdditionalData = .none
    var exerciseIDs: [String] = []
    var setWeights: [String: [Double]] = [:]
    var setReps: [String: [Int]] = [:]
    var log = SessionLog()
}

/// The settings that belong to the user rather than to this device: no
/// permissions, no paired watch, no running workout.
struct SettingsRecord: Codable, Equatable {
    var weightUnit: String?
    var restTimerSeconds: Int?
    var pauseTime: Int?
    var barbellWeightKg: Double?
    var bodyWeightKg: Double?
    var availableGymEquipment: [Int]?
    var weeklyGoals: [WeeklyGoal]?
    var goalReminderHour: Int?
    var goalReminderMinute: Int?
    var appTheme: String?
    var colorIntensity: String?
}

enum BackupError: Error, Equatable {
    case notABackup, newerVersion, tooLarge, unreadable

    var message: String {
        switch self {
        case .notABackup:
            NSLocalizedString("This file isn't a TrainingLab backup.", comment: "Restore backup: wrong file")
        case .newerVersion:
            NSLocalizedString("This backup was made by a newer version of TrainingLab. Update the app to restore it.",
                              comment: "Restore backup: file from a newer app version")
        case .tooLarge:
            NSLocalizedString("This file is too large to be a TrainingLab backup.", comment: "Restore backup: file too large")
        case .unreadable:
            NSLocalizedString("The file couldn't be read.", comment: "Restore backup: file can't be opened")
        }
    }
}

// MARK: - Reading and writing

extension TrainingLabBackup {
    func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .custom { date, encoder in
            var container = encoder.singleValueContainer()
            try container.encode(Self.text(for: date))
        }
        return try encoder.encode(self)
    }

    static func decode(_ data: Data, maxBytes: Int = maxBytes) throws -> TrainingLabBackup {
        guard data.count <= maxBytes else { throw BackupError.tooLarge }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let text = try decoder.singleValueContainer().decode(String.self)
            if let date = (try? Date(text, strategy: dateStyle)) ?? (try? Date(text, strategy: .iso8601)) { return date }
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Not a date: \(text)"))
        }
        // The header first: what isn't a backup, or is a newer one, is
        // refused before anything in it is read as records.
        guard let header = try? decoder.decode(Header.self, from: data), header.format == format else {
            throw BackupError.notABackup
        }
        guard header.version <= currentVersion else { throw BackupError.newerVersion }
        do {
            return try decoder.decode(TrainingLabBackup.self, from: data)
        } catch {
            throw BackupError.unreadable
        }
    }

    private struct Header: Decodable {
        var format: String
        var version: Int
    }

    /// ISO 8601 with milliseconds: readable in the file, and finer than
    /// anything in the app compares.
    private static let dateStyle = Date.ISO8601FormatStyle(includingFractionalSeconds: true)

    /// "2026-12-01T10:00:00.123Z", the milliseconds rounded. The format
    /// style truncates instead, and a date read back sits a hair below its
    /// millisecond, so each restore-and-backup would lose one.
    static func text(for date: Date) -> String {
        let milliseconds = (date.timeIntervalSince1970 * 1000).rounded()
        let seconds = (milliseconds / 1000).rounded(.down)
        let whole = Date(timeIntervalSince1970: seconds).formatted(.iso8601)
        return whole.dropLast() + String(format: ".%03dZ", Int(milliseconds - seconds * 1000))
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        format = try c.decode(String.self, forKey: .format)
        version = try c.decode(Int.self, forKey: .version)
        createdAt = c.value(.createdAt, .distantPast)
        appVersion = c.value(.appVersion, "")
        exercises = c.lossy(.exercises)
        workouts = c.lossy(.workouts)
        plans = c.lossy(.plans)
        history = c.lossy(.history)
        settings = c.value(.settings, nil)
    }
}

/// A record skipped, not a file refused: one that can't be read (a missing
/// id, a field of the wrong type in a required place) is left out.
private struct Lossy<T: Decodable>: Decodable {
    let value: T?
    init(from decoder: Decoder) throws { value = try? T(from: decoder) }
}

private extension KeyedDecodingContainer {
    /// The field, or `fallback` when it's missing or can't be read.
    func value<T: Decodable>(_ key: Key, _ fallback: T) -> T {
        (try? decodeIfPresent(T.self, forKey: key)) ?? fallback
    }

    func lossy<T: Decodable>(_ key: Key) -> [T] {
        (try? decodeIfPresent([Lossy<T>].self, forKey: key))?.compactMap(\.value) ?? []
    }

    /// A record's id: required, and not empty.
    func id(_ key: Key) throws -> String {
        let id = try decode(String.self, forKey: key)
        guard !id.isEmpty else {
            throw DecodingError.dataCorruptedError(forKey: key, in: self, debugDescription: "Empty id")
        }
        return id
    }
}

extension ExerciseRecord {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.id(.id)
        name = c.value(.name, "")
        symbol = c.value(.symbol, "")
        difficultyInt = c.value(.difficultyInt, 2)
        duration = c.value(.duration, nil)
        caloriesPerSecond = c.value(.caloriesPerSecond, nil)
        equipment = c.value(.equipment, [])
        muscleGroup = c.value(.muscleGroup, 100)
        repCount = c.value(.repCount, 0)
        targetWeightKg = c.value(.targetWeightKg, nil)
        customizedFields = c.value(.customizedFields, [])
    }
}

extension WorkoutRecord {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.id(.id)
        name = c.value(.name, "")
        infoText = c.value(.infoText, "")
        shortInfo = c.value(.shortInfo, "")
        isUserGenerated = c.value(.isUserGenerated, false)
        isNew = c.value(.isNew, false)
        isSaved = c.value(.isSaved, false)
        isHidden = c.value(.isHidden, false)
        createdAt = c.value(.createdAt, nil)
        muscleGroup = c.value(.muscleGroup, 100)
        setLength = c.value(.setLength, 3)
        restSeconds = c.value(.restSeconds, 30)
        activityType = c.value(.activityType, 3000)
        location = c.value(.location, 0)
        difficultyInt = c.value(.difficultyInt, 2)
        duration = c.value(.duration, 10)
        predictedDifficulty = c.value(.predictedDifficulty, nil)
        exerciseIDs = c.value(.exerciseIDs, [])
        finishedExerciseIDs = c.value(.finishedExerciseIDs, [])
        exercisePlans = c.value(.exercisePlans, [:])
    }
}

extension PlanRecord {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.id(.id)
        name = c.value(.name, "")
        infoText = c.value(.infoText, "")
        isUserGenerated = c.value(.isUserGenerated, false)
        isNew = c.value(.isNew, false)
        isSaved = c.value(.isSaved, false)
        isHidden = c.value(.isHidden, false)
        createdAt = c.value(.createdAt, nil)
        difficultyInt = c.value(.difficultyInt, 2)
        goal = c.value(.goal, 100)
        muscleGroup = c.value(.muscleGroup, 100)
        reminderType = c.value(.reminderType, "")
        reminderTimes = c.value(.reminderTimes, [:])
        workoutIDs = c.value(.workoutIDs, [])
        finishedWorkoutIDs = c.value(.finishedWorkoutIDs, [])
    }
}

extension SessionRecord {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.id(.id)
        name = c.value(.name, "")
        // A session without its dates can't be placed in the history.
        startDate = try c.decode(Date.self, forKey: .startDate)
        endDate = try c.decode(Date.self, forKey: .endDate)
        duration = c.value(.duration, endDate.timeIntervalSince(startDate))
        muscleGroup = c.value(.muscleGroup, 100)
        location = c.value(.location, 0)
        activityType = c.value(.activityType, 3000)
        healthKitWorkoutUUID = c.value(.healthKitWorkoutUUID, nil)
        caloriesBurned = c.value(.caloriesBurned, nil)
        perceivedEffort = c.value(.perceivedEffort, nil)
        predictedDifficulty = c.value(.predictedDifficulty, nil)
        // A kind of distance a newer version added reads as none.
        additionalData = c.value(.additionalData, .none)
        exerciseIDs = c.value(.exerciseIDs, [])
        setWeights = c.value(.setWeights, [:])
        setReps = c.value(.setReps, [:])
        log = c.value(.log, SessionLog())
    }
}

extension SettingsRecord {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        weightUnit = c.value(.weightUnit, nil)
        restTimerSeconds = c.value(.restTimerSeconds, nil)
        pauseTime = c.value(.pauseTime, nil)
        barbellWeightKg = c.value(.barbellWeightKg, nil)
        bodyWeightKg = c.value(.bodyWeightKg, nil)
        availableGymEquipment = c.value(.availableGymEquipment, nil)
        weeklyGoals = c.value(.weeklyGoals, nil)
        goalReminderHour = c.value(.goalReminderHour, nil)
        goalReminderMinute = c.value(.goalReminderMinute, nil)
        appTheme = c.value(.appTheme, nil)
        colorIntensity = c.value(.colorIntensity, nil)
    }
}

// MARK: - Making a backup

extension TrainingLabBackup {
    @MainActor
    static func make(context: ModelContext, settings: SettingsManager, now: Date = .now) -> TrainingLabBackup {
        let exercises = (try? context.fetch(FetchDescriptor<Exercise>())) ?? []
        let workouts = (try? context.fetch(FetchDescriptor<Workout>())) ?? []
        let plans = (try? context.fetch(FetchDescriptor<Plan>())) ?? []
        let history = (try? context.fetch(FetchDescriptor<FinishedWorkout>(sortBy: [SortDescriptor(\.startDate)]))) ?? []
        return TrainingLabBackup(
            createdAt: now,
            appVersion: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "",
            exercises: exercises.map(ExerciseRecord.init),
            workouts: workouts.map(WorkoutRecord.init),
            plans: plans.map(PlanRecord.init),
            history: history.map(SessionRecord.init),
            settings: SettingsRecord(settings))
    }
}

extension ExerciseRecord {
    init(_ exercise: Exercise) {
        self.init(id: exercise.id, name: exercise.name, symbol: exercise.symbol, difficultyInt: exercise.difficultyInt,
                  duration: exercise.duration, caloriesPerSecond: exercise.caloriesPerSecond,
                  equipment: exercise.equipment, muscleGroup: exercise.muscleGroup, repCount: exercise.repCount,
                  targetWeightKg: exercise.targetWeightKg, customizedFields: exercise.customizedFields.sorted())
    }
}

extension WorkoutRecord {
    init(_ workout: Workout) {
        self.init(id: workout.id, name: workout.name, infoText: workout.infoText, shortInfo: workout.shortInfo,
                  isUserGenerated: workout.isUserGenerated, isNew: workout.isNew, isSaved: workout.isSaved,
                  isHidden: workout.isHidden, createdAt: workout.createdAt, muscleGroup: workout.muscleGroup,
                  setLength: workout.setLength, restSeconds: workout.restSeconds,
                  activityType: workout.workoutActivityType, location: workout.workoutSessionLocation,
                  difficultyInt: workout.difficultyInt, duration: workout.duration,
                  predictedDifficulty: workout.predictedDifficulty, exerciseIDs: workout.exercisesSequenceID,
                  finishedExerciseIDs: workout.finishedExercisesSequence, exercisePlans: workout.exercisePlans)
    }
}

extension PlanRecord {
    init(_ plan: Plan) {
        self.init(id: plan.id, name: plan.name, infoText: plan.infoText, isUserGenerated: plan.isUserGenerated,
                  isNew: plan.isNew, isSaved: plan.isSaved, isHidden: plan.isHidden, createdAt: plan.createdAt,
                  difficultyInt: plan.difficultyInt, goal: plan.goal, muscleGroup: plan.muscleGroup,
                  reminderType: plan.intervalType, reminderTimes: plan.interval,
                  workoutIDs: plan.workoutsSequenceIDs, finishedWorkoutIDs: plan.finishedWorkoutsSequence)
    }
}

extension SessionRecord {
    init(_ session: FinishedWorkout) {
        self.init(id: session.id, name: session.name, startDate: session.startDate, endDate: session.endDate,
                  duration: session.duration, muscleGroup: session.muscleGroup, location: session.workoutLocation,
                  activityType: session.workoutType, healthKitWorkoutUUID: session.healthKitWorkoutUUID,
                  caloriesBurned: session.caloriesBurned, perceivedEffort: session.perceivedEffort,
                  predictedDifficulty: session.predictedDifficulty, additionalData: session.additionalData,
                  exerciseIDs: session.exercisesSequenceID, setWeights: session.setWeights,
                  setReps: session.setReps, log: session.loggingDetails)
    }
}

extension SettingsRecord {
    @MainActor
    init(_ settings: SettingsManager) {
        self.init(weightUnit: settings.weightUnit.rawValue, restTimerSeconds: settings.restTimerSeconds,
                  pauseTime: settings.pauseTime, barbellWeightKg: settings.barbellWeightKg,
                  bodyWeightKg: settings.bodyWeightKg, availableGymEquipment: settings.availableGymEquipment.sorted(),
                  weeklyGoals: settings.weeklyGoals, goalReminderHour: settings.goalReminderHour,
                  goalReminderMinute: settings.goalReminderMinute, appTheme: settings.appTheme.rawValue,
                  colorIntensity: settings.colorIntensity.rawValue)
    }

    /// Puts the backed-up settings in place. Values this version doesn't
    /// know (a removed theme) are skipped.
    @MainActor
    func apply(to settings: SettingsManager) {
        if let unit = weightUnit.flatMap(WeightUnit.init(rawValue:)) { settings.weightUnit = unit }
        if let restTimerSeconds { settings.restTimerSeconds = min(max(restTimerSeconds, 0), 3600) }
        if let pauseTime { settings.pauseTime = min(max(pauseTime, 0), 3600) }
        if let barbellWeightKg, (0...100).contains(barbellWeightKg) { settings.barbellWeightKg = barbellWeightKg }
        if let bodyWeightKg, (20...400).contains(bodyWeightKg) { settings.bodyWeightKg = bodyWeightKg }
        if let availableGymEquipment { settings.availableGymEquipment = Set(availableGymEquipment) }
        if let weeklyGoals { settings.weeklyGoals = weeklyGoals }
        if let goalReminderHour, (0..<24).contains(goalReminderHour) {
            settings.goalReminderHour = goalReminderHour
            settings.goalReminderMinute = min(max(goalReminderMinute ?? 0, 0), 59)
        }
        if let intensity = colorIntensity.flatMap(ColorIntensity.init(rawValue:)) { settings.colorIntensity = intensity }
        if let theme = appTheme.flatMap(AppTheme.init(rawValue:)) { settings.appTheme = theme }
    }
}

// MARK: - Restoring

/// What a restore adds: records whose id the store doesn't have yet.
struct BackupSummary: Equatable {
    var exercises = 0
    var workouts = 0
    var plans = 0
    var sessions = 0

    var isEmpty: Bool { exercises + workouts + plans + sessions == 0 }

    /// "12 workouts, 3 plans and 140 history entries", in the app's language.
    var text: String {
        var parts: [String] = []
        func add(_ count: Int, _ key: String, _ comment: String) {
            guard count > 0 else { return }
            parts.append(String.localizedStringWithFormat(NSLocalizedString(key, comment: comment), Int64(count)))
        }
        add(workouts, "%lld workouts", "Number of workouts")
        add(plans, "%lld plans", "Number of plans")
        add(sessions, "%lld history entries", "Restore backup: number of workout history entries")
        add(exercises, "%lld exercises", "Number of exercises")
        return ListFormatter.localizedString(byJoining: parts)
    }
}

extension TrainingLabBackup {
    /// What `restore` would add, without changing anything.
    @MainActor
    func preview(in context: ModelContext) -> BackupSummary {
        func missing<M: PersistentModel, R>(_ model: M.Type, _ records: [R], id: (R) -> String,
                                            existing: (M) -> String) -> Int {
            let have = Set(((try? context.fetch(FetchDescriptor<M>())) ?? []).map(existing))
            return Set(records.map(id)).subtracting(have).count
        }
        return BackupSummary(
            exercises: missing(Exercise.self, exercises, id: \.id, existing: \.id),
            workouts: missing(Workout.self, workouts, id: \.id, existing: \.id),
            plans: missing(Plan.self, plans, id: \.id, existing: \.id),
            sessions: missing(FinishedWorkout.self, history, id: \.id, existing: \.id))
    }

    /// Inserts what the store doesn't have and fills in what it lacks.
    /// Doesn't save: the caller does, and rolls back when that fails.
    @MainActor
    @discardableResult
    func restore(into context: ModelContext) -> BackupSummary {
        var summary = BackupSummary()

        var exercisesByID = Self.byID((try? context.fetch(FetchDescriptor<Exercise>())) ?? [], \.id)
        for record in Self.unique(exercises, \.id) {
            if let local = exercisesByID[record.id] {
                record.fillIn(local)
            } else {
                let exercise = record.makeExercise()
                context.insert(exercise)
                exercisesByID[record.id] = exercise
                summary.exercises += 1
            }
        }

        var workoutsByID = Self.byID((try? context.fetch(FetchDescriptor<Workout>())) ?? [], \.id)
        for record in Self.unique(workouts, \.id) {
            if let local = workoutsByID[record.id] {
                if record.isSaved && !local.isSaved { local.isSaved = true }
            } else {
                let workout = record.makeWorkout()
                context.insert(workout)
                workout.exercises = Self.resolve(record.exerciseIDs, in: exercisesByID)
                workoutsByID[record.id] = workout
                summary.workouts += 1
            }
        }

        let plansByID = Self.byID((try? context.fetch(FetchDescriptor<Plan>())) ?? [], \.id)
        for record in Self.unique(plans, \.id) {
            if let local = plansByID[record.id] {
                record.fillIn(local)
            } else {
                let plan = record.makePlan()
                context.insert(plan)
                plan.workouts = Self.resolve(record.workoutIDs, in: workoutsByID)
                summary.plans += 1
            }
        }

        let sessionIDs = Set(((try? context.fetch(FetchDescriptor<FinishedWorkout>())) ?? []).map(\.id))
        for record in Self.unique(history, \.id) where !sessionIDs.contains(record.id) {
            let session = record.makeSession()
            context.insert(session)
            let logged = record.exerciseIDs + record.setWeights.keys.sorted()
            session.exercises = Self.resolve(logged, in: exercisesByID)
            summary.sessions += 1
        }
        return summary
    }

    /// The first record of each id: a file edited by hand may repeat one.
    private static func unique<R>(_ records: [R], _ id: (R) -> String) -> [R] {
        var seen = Set<String>()
        return records.filter { seen.insert(id($0)).inserted }
    }

    private static func byID<M>(_ models: [M], _ id: (M) -> String) -> [String: M] {
        Dictionary(models.map { (id($0), $0) }, uniquingKeysWith: { first, _ in first })
    }

    /// The models behind `ids`, each once, in order; unknown ids are skipped.
    private static func resolve<M>(_ ids: [String], in models: [String: M]) -> [M] {
        var seen = Set<String>()
        return ids.filter { seen.insert($0).inserted }.compactMap { models[$0] }
    }
}

private extension ExerciseRecord {
    func makeExercise() -> Exercise {
        let exercise = Exercise(id: id, difficultyInt: difficultyInt, equipment: equipment,
                                muscleGroup: muscleGroup, name: name)
        exercise.symbol = symbol
        exercise.duration = duration
        exercise.caloriesPerSecond = caloriesPerSecond
        exercise.repCount = repCount
        exercise.targetWeightKg = targetWeightKg
        if !customizedFields.isEmpty { exercise.customizedFields = Set(customizedFields) }
        return exercise
    }

    /// A built-in exercise the user edited before the backup, unedited
    /// here: the edit comes back. One edited here keeps its edit.
    func fillIn(_ exercise: Exercise) {
        if exercise.customizedFields.isEmpty, !customizedFields.isEmpty {
            let fields = Set(customizedFields)
            if fields.contains("name") { exercise.name = name }
            if fields.contains("symbol") { exercise.symbol = symbol }
            if fields.contains("equipment") { exercise.equipment = equipment }
            if fields.contains("repCount") { exercise.repCount = repCount }
            if fields.contains("difficulty") { exercise.difficultyInt = difficultyInt }
            if fields.contains("muscleGroup") { exercise.muscleGroup = muscleGroup }
            exercise.customizedFields = fields
        }
        if exercise.targetWeightKg == nil, let targetWeightKg { exercise.targetWeightKg = targetWeightKg }
    }
}

private extension WorkoutRecord {
    func makeWorkout() -> Workout {
        let workout = Workout(id: id, infoText: infoText, isUserGenerated: isUserGenerated, isNew: isNew,
                              isSaved: isSaved, muscleGroup: muscleGroup, setLength: setLength, straightSets: false,
                              difficultyInt: difficultyInt, name: name, duration: duration,
                              exercisesSequenceID: exerciseIDs, finishedExercisesSequence: finishedExerciseIDs,
                              workoutActivityType: activityType, workoutSessionLocation: location)
        workout.shortInfo = shortInfo
        workout.isHidden = isHidden
        workout.restSeconds = restSeconds
        workout.predictedDifficulty = predictedDifficulty
        workout.index = createdAt?.timeIntervalSince1970 ?? 0
        if !exercisePlans.isEmpty { workout.exercisePlans = exercisePlans }
        return workout
    }
}

private extension PlanRecord {
    func makePlan() -> Plan {
        let plan = Plan(id: id, goal: goal, infoText: infoText, muscleGroup: muscleGroup, name: name, isNew: isNew,
                        isSaved: isSaved, difficultyInt: difficultyInt, interval: reminderTimes,
                        intervalType: reminderType, isUserGenerated: isUserGenerated,
                        workoutsSequenceIDs: workoutIDs, finishedWorkoutsSequence: finishedWorkoutIDs)
        plan.isHidden = isHidden
        plan.createdAt = createdAt
        return plan
    }

    /// A plan already here gains the backup's bookmark, its progress when
    /// that went further along the same workouts, and its reminders when it
    /// has none.
    func fillIn(_ plan: Plan) {
        if isSaved && !plan.isSaved { plan.isSaved = true }
        let done = plan.finishedWorkoutsSequence
        if finishedWorkoutIDs.count > done.count, Array(finishedWorkoutIDs.prefix(done.count)) == done {
            plan.finishedWorkoutsSequence = finishedWorkoutIDs
        }
        if plan.intervalType.isEmpty, !reminderType.isEmpty {
            plan.intervalType = reminderType
            plan.interval = reminderTimes
        }
    }
}

private extension SessionRecord {
    func makeSession() -> FinishedWorkout {
        let session = FinishedWorkout(id: id, endDate: endDate, name: name, startDate: startDate,
                                      muscleGroup: muscleGroup, workoutLocation: location, workoutType: activityType,
                                      healthKitWorkout: healthKitWorkoutUUID, caloriesBurned: caloriesBurned,
                                      additionalData: additionalData, exercisesSequenceID: exerciseIDs)
        session.duration = duration
        session.perceivedEffort = perceivedEffort
        session.predictedDifficulty = predictedDifficulty
        if !setWeights.isEmpty { session.setWeights = setWeights }
        if !setReps.isEmpty { session.setReps = setReps }
        if log != SessionLog() { session.loggingDetails = log }
        return session
    }
}
