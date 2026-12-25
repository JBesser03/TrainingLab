//
//  TrainingAppIntents.swift
//  TrainingLab
//
//  Copyright © 2026 Justus Besser. All rights reserved.
//
//  Siri, Shortcuts, Spotlight and the Action button: workouts as entities
//  (indexed for Spotlight and the system's semantic search), starting one,
//  pausing and resuming the running one, and today's suggestion from For You.
//

import AppIntents
import CoreSpotlight
import SwiftData
import SwiftUI

// MARK: - Workout entity

/// A workout the user can start: their own, or one of the catalog's.
struct WorkoutEntity: AppEntity, IndexedEntity {
    static var typeDisplayRepresentation: TypeDisplayRepresentation {
        TypeDisplayRepresentation(name: "Workout")
    }
    static let defaultQuery = WorkoutEntityQuery()

    let id: String
    let name: String
    let detail: String

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(name)", subtitle: "\(detail)",
                              image: .init(systemName: "figure.strengthtraining.traditional"))
    }

    @MainActor
    init(_ workout: Workout) {
        id = workout.id
        name = workout.displayName
        detail = workout.levelAndDuration
    }
}

struct WorkoutEntityQuery: EntityStringQuery {

    @MainActor
    func entities(for identifiers: [String]) async throws -> [WorkoutEntity] {
        let ids = Set(identifiers)
        return WorkoutEntityQuery.startableWorkouts().filter { ids.contains($0.id) }.map(WorkoutEntity.init)
    }

    @MainActor
    func entities(matching string: String) async throws -> [WorkoutEntity] {
        WorkoutEntityQuery.startableWorkouts()
            .filter { $0.displayName.localizedStandardContains(string) }
            .map(WorkoutEntity.init)
    }

    /// The user's own workouts first, newest first, then the catalog's.
    @MainActor
    func suggestedEntities() async throws -> [WorkoutEntity] {
        WorkoutEntityQuery.startableWorkouts().map(WorkoutEntity.init)
    }

    /// Workouts shown in Browse: not hidden (For You sessions, retired presets).
    @MainActor
    static func startableWorkouts(in context: ModelContext = Workout_App.sharedContainer.mainContext) -> [Workout] {
        let descriptor = FetchDescriptor<Workout>(predicate: #Predicate { !$0.isHidden })
        let workouts = (try? context.fetch(descriptor)) ?? []
        let own = workouts.filter(\.isUserGenerated).sorted(by: Workout.newestFirst)
        let catalog = workouts.filter { !$0.isUserGenerated }
            .sorted { $0.displayName.localizedStandardCompare($1.displayName) == .orderedAscending }
        return own + catalog
    }
}

@available(iOS 27, *)
extension WorkoutEntityQuery: IndexedEntityQuery {
    func reindexEntities(for identifiers: [String], indexDescription: CSSearchableIndexDescription) async throws {
        let entities = try await entities(for: identifiers)
        try await CSSearchableIndex.default().indexAppEntities(entities)
    }

    func reindexAllEntities(indexDescription: CSSearchableIndexDescription) async throws {
        try await WorkoutSpotlight.reindex()
    }
}

/// Keeps the workouts in Spotlight in step with the library.
enum WorkoutSpotlight {
    /// Replaces the indexed workouts with the current ones, so deleted and
    /// renamed workouts don't linger. Cheap: a library is a few dozen entries.
    @MainActor
    static func reindex() async throws {
        let entities = WorkoutEntityQuery.startableWorkouts().map(WorkoutEntity.init)
        let index = CSSearchableIndex.default()
        try await index.deleteAppEntities(ofType: WorkoutEntity.self)
        try await index.indexAppEntities(entities)
        TrainingShortcuts.updateAppShortcutParameters()
    }
}

// MARK: - Opening the app at a workout

/// Hands a workout picked by an intent to the UI (`TabBarView`), which shows
/// it and, for "Start", starts it the same way the Start button does.
@MainActor
final class IntentNavigator: ObservableObject {
    static let shared = IntentNavigator()

    struct Request: Equatable {
        let workoutID: String
        let start: Bool
    }

    @Published var request: Request?

    private init() {
        #if DEBUG
        // UI tests stand in for Siri: `-UITestStartWorkout <id>` asks to start it.
        let arguments = ProcessInfo.processInfo.arguments
        if let index = arguments.firstIndex(of: "-UITestStartWorkout"), arguments.indices.contains(index + 1) {
            request = Request(workoutID: arguments[index + 1], start: true)
        }
        #endif
    }
}

/// Starts a workout, as the workout page's Start button does (the watch
/// follows when it's in use).
struct StartTrainingWorkoutIntent: AppIntent {
    static var title: LocalizedStringResource { "Start Workout" }
    static var description: IntentDescription {
        IntentDescription("Opens a workout in TrainingLab and starts it.")
    }
    static let openAppWhenRun = true

    @Parameter(title: "Workout")
    var workout: WorkoutEntity

    init() {}

    init(workout: WorkoutEntity) {
        self.workout = workout
    }

    static var parameterSummary: some ParameterSummary {
        Summary("Start \(\.$workout)")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        // One workout at a time, as in the app: the running one would be lost.
        if SettingsManager.shared.resumeSnapshot != nil {
            return .result(dialog: IntentDialog("A workout is already running. Finish it first."))
        }
        IntentNavigator.shared.request = .init(workoutID: workout.id, start: true)
        return .result(dialog: IntentDialog("Starting \(workout.name)."))
    }
}

/// What tapping a workout in Spotlight does: shows it, without starting it.
struct OpenWorkoutIntent: OpenIntent {
    static var title: LocalizedStringResource { "Open Workout" }

    @Parameter(title: "Workout")
    var target: WorkoutEntity

    init() {}

    @MainActor
    func perform() async throws -> some IntentResult {
        IntentNavigator.shared.request = .init(workoutID: target.id, start: false)
        return .result()
    }
}

// MARK: - Pause / resume

/// Pauses the workout running on this iPhone (and the watch with it).
struct PauseTrainingWorkoutIntent: PauseWorkoutIntent {
    static var title: LocalizedStringResource { "Pause Workout" }
    static var description: IntentDescription {
        IntentDescription("Pauses the workout that's running in TrainingLab.")
    }

    init() {}

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard WorkoutLiveSession.shared.pause() else {
            return .result(dialog: IntentDialog("No workout is running."))
        }
        return .result(dialog: IntentDialog("Workout paused."))
    }
}

struct ResumeTrainingWorkoutIntent: ResumeWorkoutIntent {
    static var title: LocalizedStringResource { "Resume Workout" }
    static var description: IntentDescription {
        IntentDescription("Resumes the paused workout in TrainingLab.")
    }

    init() {}

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard WorkoutLiveSession.shared.resume() else {
            return .result(dialog: IntentDialog("No workout is running."))
        }
        return .result(dialog: IntentDialog("Workout resumed."))
    }
}

// MARK: - Today's suggestion

/// For You's gym suggestion for today, with the recovery behind it.
struct TodaysWorkoutIntent: AppIntent {
    static var title: LocalizedStringResource { "Today's Workout" }
    static var description: IntentDescription {
        IntentDescription("Suggests what to train today, based on your recovery and recent training.")
    }

    init() {}

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog & ShowsSnippetView {
        let (recovery, history) = await TodayRecovery.load()
        let settings = SettingsManager.shared
        let gymGoal = settings.weeklyGoals.first { $0.category.id == GoalCategory.gym.id }?.targetPerWeek
        let generator = PersonalizedWorkoutGenerator(
            availableEquipment: settings.availableGymEquipment, history: history,
            sessionsPerWeek: PersonalizedWorkoutGenerator.sessionsPerWeek(goalTarget: gymGoal, history: history))
        guard let plan = generator.generate(recovery: recovery, easierWeek: EasierWeek.isActive()) else {
            return .result(dialog: IntentDialog("Your gym equipment doesn't cover a workout yet. Choose it in Settings."),
                           view: EmptyView())
        }
        let narrative = await WorkoutCoach.narrative(for: plan)
        let dialog = IntentDialog("\(plan.split.displayName), about \(plan.durationMinutes) minutes. \(narrative.summary)")
        return .result(dialog: dialog, view: TodaysWorkoutSnippet(plan: plan, narrative: narrative))
    }
}

/// Today's suggestion as Siri and Shortcuts show it.
private struct TodaysWorkoutSnippet: View {
    let plan: PersonalizedWorkoutPlan
    let narrative: CoachNarrative

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Label(narrative.title, systemImage: plan.recovery.band.systemImage)
                    .font(.headline)
                Spacer()
                Text(String(format: NSLocalizedString("%d min", comment: "Workout card: duration in minutes"),
                            plan.durationMinutes))
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            Text(plan.exercises.prefix(4).map { NSLocalizedString($0.name, comment: "Gym exercise name") }.joined(separator: " · "))
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(2)
        }
        .padding()
    }
}

// MARK: - Readiness

extension TodayRecovery {
    /// Today's recovery as For You estimates it, and the history it used,
    /// for the intents, which run without that screen.
    static func load() async -> (recovery: RecoveryEstimate, history: [FinishedWorkout]) {
        let context = Workout_App.sharedContainer.mainContext
        let history = (try? context.fetch(FetchDescriptor<FinishedWorkout>(
            sortBy: [SortDescriptor(\.endDate, order: .reverse)]))) ?? []
        let inputs = await RecoveryMetricsProvider().promptInputs(history: history)
        let recovery = RecoveryEstimator.estimate(from: inputs)
        record(recovery)
        return (recovery, history)
    }
}

/// Today's readiness score, said by Siri and returned to automations.
struct ReadinessIntent: AppIntent {
    static var title: LocalizedStringResource { "Readiness" }
    static var description: IntentDescription {
        IntentDescription("Tells you how ready you are to train today, from 0 to 100.")
    }

    init() {}

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<Int?> & ProvidesDialog & ShowsSnippetView {
        let recovery = await TodayRecovery.load().recovery
        return .result(value: Self.value(for: recovery), dialog: IntentDialog(Self.text(for: recovery)),
                       view: ReadinessSnippet(recovery: recovery))
    }

    /// No number for a rough estimate, as on the For You card: an automation
    /// would take it for a measurement.
    static func value(for recovery: RecoveryEstimate) -> Int? {
        recovery.isLowConfidence ? nil : recovery.score
    }

    static func text(for recovery: RecoveryEstimate) -> LocalizedStringResource {
        guard let score = value(for: recovery) else {
            return "There isn't enough data for a score today. Rough estimate: \(recovery.band.title)."
        }
        return "Your recovery is \(score) out of 100: \(recovery.band.title)."
    }
}

/// The score as Siri and Shortcuts show it.
private struct ReadinessSnippet: View {
    let recovery: RecoveryEstimate

    var body: some View {
        HStack {
            Label(recovery.band.title, systemImage: recovery.band.systemImage)
                .font(.headline)
            Spacer()
            if let score = ReadinessIntent.value(for: recovery) {
                Text("\(score)")
                    .font(.title.bold().monospacedDigit())
            } else {
                Text(NSLocalizedString("Limited data", comment: "Recovery card: score is a rough estimate"))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .padding()
    }
}

// MARK: - App Shortcuts

struct TrainingShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: TodaysWorkoutIntent(),
                    phrases: ["What should I train today in \(.applicationName)",
                              "\(.applicationName) workout for today"],
                    shortTitle: "Today's Workout",
                    systemImageName: "sparkles")
        AppShortcut(intent: StartTrainingWorkoutIntent(),
                    phrases: ["Start \(\.$workout) in \(.applicationName)",
                              "Start a workout in \(.applicationName)"],
                    shortTitle: "Start Workout",
                    systemImageName: "play.fill")
        AppShortcut(intent: ReadinessIntent(),
                    phrases: ["What's my readiness in \(.applicationName)",
                              "\(.applicationName) readiness"],
                    shortTitle: "Readiness",
                    systemImageName: "bolt.heart")
        AppShortcut(intent: PauseTrainingWorkoutIntent(),
                    phrases: ["Pause my workout in \(.applicationName)"],
                    shortTitle: "Pause Workout",
                    systemImageName: "pause.fill")
        AppShortcut(intent: ResumeTrainingWorkoutIntent(),
                    phrases: ["Resume my workout in \(.applicationName)"],
                    shortTitle: "Resume Workout",
                    systemImageName: "playpause.fill")
    }
}
