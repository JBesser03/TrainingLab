//
//  SwimSession.swift
//  TrainingLab
//
//  Copyright © 2026 Justus Besser. All rights reserved.
//
//  Swimming, done the way a swimmer can: an iPhone lying next to the pool
//  can't track a swim, so "Start Swimming" hands the swim to the Apple Watch
//  (which counts lengths, distance and pace), or logs one afterwards. The
//  summary shows what the swim recorded in Apple Health.
//

import SwiftUI
import SwiftData
import HealthKit

// MARK: - Starting a swim

/// What "Start Swimming" opens. With an Apple Watch, the swim starts there;
/// without one, the sheet is the form to log a swim.
struct SwimStartSheet: View {
    /// Whether the swim can run on the user's Apple Watch.
    let watchAvailable: Bool

    @Environment(\.dismiss) private var dismiss
    @State private var pool = SwimPool.lastUsed
    @State private var isStarting = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            if watchAvailable {
                startOnWatch
            } else {
                SwimLogForm(onCancel: { dismiss() }) { dismiss() }
            }
        }
    }

    private var startOnWatch: some View {
        StyledForm {
            Section {
                SwimPoolPicker(pool: $pool)
            } header: {
                Text(NSLocalizedString("Where are you swimming?", comment: "Watch: swim pool choice title"))
            }

            Section {
                Button(action: start) {
                    HStack {
                        Spacer()
                        Label(NSLocalizedString("Start on Apple Watch", comment: "Swim: start the swim on the watch"),
                              systemImage: "applewatch")
                            .bold()
                        Spacer()
                    }
                    .foregroundStyle(Theme.onAccent)
                    .padding(.vertical, 6)
                }
                .listRowBackground(Theme.accentFillGradient)
                .disabled(isStarting)
                .accessibilityIdentifier("swim.startOnWatch")
            } footer: {
                Text(NSLocalizedString("Your watch counts lengths, distance and pace and locks its screen against water. Your iPhone can stay in your bag.",
                                       comment: "Swim: why the swim runs on the watch"))
            }

            if let errorMessage {
                Section {
                    Text(errorMessage)
                        .foregroundStyle(Theme.danger)
                }
            }

            Section {
                NavigationLink {
                    SwimLogForm(initialPool: pool) { dismiss() }
                } label: {
                    Label(NSLocalizedString("Log a swim instead", comment: "Swim: enter a swim by hand"),
                          systemImage: "square.and.pencil")
                }
                .accessibilityIdentifier("swim.logInstead")
            } footer: {
                Text(NSLocalizedString("For a swim you did without your watch.", comment: "Swim: when to log a swim by hand"))
            }
        }
        .navigationTitle(NSLocalizedString("Swimming", comment: "Sport category, swimming"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button(NSLocalizedString("Cancel", comment: "")) { dismiss() }
            }
        }
    }

    /// Starts the swim on the watch with the chosen pool. The watch runs it
    /// as its own and reports it, so the iPhone shows it live and saves it to
    /// the history when it ends.
    private func start() {
        isStarting = true
        errorMessage = nil
        SwimPool.lastUsed = pool
        let configuration = HKWorkoutConfiguration()
        pool.configure(configuration)
        Task {
            do {
                try await HKHealthStore.shared.startWatchApp(toHandle: configuration)
                Haptics.start()
                dismiss()
            } catch {
                appLog("Starting the swim on the watch failed: \(error)")
                errorMessage = String(format: NSLocalizedString("Couldn't start the workout on your Apple Watch: %@",
                                                                comment: "iOS error: generic watch wake failure"),
                                      error.localizedDescription)
                isStarting = false
            }
        }
    }
}

/// The pool choices as a picker.
struct SwimPoolPicker: View {
    @Binding var pool: SwimPool

    var body: some View {
        Picker(NSLocalizedString("Pool", comment: "Swim: pool length picker"), selection: $pool) {
            ForEach(SwimPool.allCases) { option in
                Text(option.displayName).tag(option)
            }
        }
        .accessibilityIdentifier("swim.pool")
    }
}

// MARK: - Logging a swim

/// A swim entered afterwards: when, how long, how far and in which pool.
/// Saved to the history and Apple Health, and counts toward the goals.
struct SwimLogForm: View {
    var initialPool: SwimPool = .lastUsed
    /// Set when the form opens on its own, not pushed from the watch choice.
    var onCancel: (() -> Void)? = nil
    let onSaved: () -> Void

    @Environment(\.modelContext) private var modelContext
    @State private var pool: SwimPool = .lastUsed
    @State private var start: Date = .now.addingTimeInterval(-30 * 60)
    @State private var minutes = 30
    @State private var distanceText = ""
    @State private var isSaving = false
    @State private var saveFailed = false
    @FocusState private var distanceFocused: Bool

    /// The entered distance in the pool's unit, or nil when empty or invalid.
    private var enteredDistance: Double? {
        let text = distanceText.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces)
        guard let value = Double(text), value > 0 else { return nil }
        return value
    }

    private var distanceMeters: Double? {
        enteredDistance.map { pool.usesYards ? $0 * 0.9144 : $0 }
    }

    var body: some View {
        StyledForm {
            Section {
                DatePicker(NSLocalizedString("Started", comment: "Swim log: when the swim started"),
                           selection: $start, in: ...Date.now,
                           displayedComponents: [.date, .hourAndMinute])
                Stepper(value: $minutes, in: 5...240, step: 5) {
                    LabeledContent(NSLocalizedString("Duration", comment: "Swim log: how long the swim was"),
                                   value: String(format: NSLocalizedString("%d min", comment: "Workout card: duration in minutes"), minutes))
                }
                .accessibilityIdentifier("swim.duration")
            }

            Section {
                SwimPoolPicker(pool: $pool)
                HStack {
                    TextField(NSLocalizedString("Distance", comment: "Swim log: distance swum"), text: $distanceText)
                        .keyboardType(.decimalPad)
                        .focused($distanceFocused)
                        .accessibilityIdentifier("swim.distance")
                    Text(pool.usesYards ? "yd" : "m")
                        .foregroundStyle(.secondary)
                }
            } footer: {
                Text(summaryLine)
            }

            Section {
                Button {
                    Task { await save() }
                } label: {
                    HStack {
                        Spacer()
                        Text(NSLocalizedString("Save swim", comment: "Swim log: save button"))
                            .bold()
                        Spacer()
                    }
                    .foregroundStyle(Theme.onAccent)
                    .padding(.vertical, 6)
                }
                .listRowBackground(Theme.accentFillGradient)
                .disabled(isSaving)
                .accessibilityIdentifier("swim.save")
            }

            if saveFailed {
                Section {
                    Text(NSLocalizedString("The swim couldn't be saved. Please try again.",
                                           comment: "Swim log: saving failed"))
                        .foregroundStyle(Theme.danger)
                }
            }
        }
        .navigationTitle(NSLocalizedString("Log a swim", comment: "Swim log: title"))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { pool = initialPool }
        .toolbar {
            if let onCancel {
                ToolbarItem(placement: .cancellationAction) {
                    Button(NSLocalizedString("Cancel", comment: ""), action: onCancel)
                }
            }
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button(NSLocalizedString("Done", comment: "")) { distanceFocused = false }
            }
        }
    }

    /// "40 lengths · 1:52 /100 m", or what the distance is for.
    private var summaryLine: String {
        guard let meters = distanceMeters else {
            return NSLocalizedString("With the distance, the summary shows your lengths and pace.",
                                     comment: "Swim log: why to enter the distance")
        }
        var parts: [String] = []
        if let lengths = SwimMath.lengths(distanceMeters: meters, pool: pool) {
            parts.append(String(format: NSLocalizedString("%d lengths", comment: "Swim: number of pool lengths"), lengths))
        }
        if let pace = SwimMath.pacePer100(seconds: Double(minutes) * 60, distanceMeters: meters, pool: pool) {
            parts.append("\(SwimMath.formatPace(pace)) \(SwimMath.paceUnit(pool))")
        }
        return parts.joined(separator: " · ")
    }

    private func save() async {
        isSaving = true
        saveFailed = false
        defer { isSaving = false }
        let duration = TimeInterval(minutes * 60)
        // A start so late that the swim would end in the future moves back.
        let begin = min(start, Date.now.addingTimeInterval(-duration))
        let end = begin.addingTimeInterval(duration)
        let meters = distanceMeters ?? 0
        let energy = SwimLog.estimatedEnergy(bodyWeightKg: await BodyWeight.current(), seconds: duration)

        let finished = FinishedWorkout(
            endDate: end,
            name: NSLocalizedString("Swimming", comment: "Sport category, swimming"),
            startDate: begin,
            muscleGroup: WorkoutCategory.cardio.rawValue,
            workoutLocation: (pool == .openWater ? HKWorkoutSessionLocationType.outdoor : .indoor).rawValue,
            workoutType: Int(HKWorkoutActivityType.swimming.rawValue),
            caloriesBurned: energy,
            additionalData: meters > 0 ? .swimming(swimmingDistance: meters) : .none,
            exercisesSequenceID: []
        )
        modelContext.insert(finished)
        SwimPool.lastUsed = pool
        do {
            try modelContext.save()
        } catch {
            appLogError("Saving the logged swim failed: \(error)")
            // Left in the context, a later save would store it, and next to
            // it the entry a second tap on Save creates.
            modelContext.delete(finished)
            saveFailed = true
            return
        }
        if let id = await SwimHealthWriter.save(start: begin, end: end, distanceMeters: meters,
                                                pool: pool, energyKcal: energy) {
            finished.healthKitWorkoutUUID = id
            // Failed, the link is found again when the swim is next shown.
            modelContext.saveOrLog("the swim's Health link")
        }
        await GoalReminderScheduler.shared.refresh(context: modelContext)
        Haptics.success()
        onSaved()
    }
}

enum SwimLog {
    /// Moderate lap swimming (Compendium of Physical Activities, about 7 MET).
    static let met = 7.0

    /// Active energy for a swim: MET × body weight × hours, with 70 kg when
    /// the weight isn't known.
    static func estimatedEnergy(bodyWeightKg: Double?, seconds: TimeInterval) -> Double {
        met * (bodyWeightKg ?? 70) * seconds / 3600
    }
}

/// Writes a logged swim to Apple Health: a swimming workout with its pool,
/// distance and an energy estimate.
enum SwimHealthWriter {
    /// The new workout's id, or nil when Health access is missing or saving
    /// failed — the history entry is saved either way.
    static func save(start: Date, end: Date, distanceMeters: Double, pool: SwimPool,
                     energyKcal: Double?, store: HKHealthStore = .shared) async -> UUID? {
        guard HKHealthStore.isHealthDataAvailable(),
              end.timeIntervalSince(start) >= PhoneWorkoutHealthWriter.minimumDuration,
              store.authorizationStatus(for: .workoutType()) == .sharingAuthorized else { return nil }
        let configuration = HKWorkoutConfiguration()
        pool.configure(configuration)
        let builder = HKWorkoutBuilder(healthStore: store, configuration: configuration, device: .local())
        do {
            try await builder.beginCollection(at: start)
            var samples: [HKSample] = []
            let distanceType = HKQuantityType(.distanceSwimming)
            if distanceMeters > 0, store.authorizationStatus(for: distanceType) == .sharingAuthorized {
                samples.append(HKQuantitySample(type: distanceType,
                                                quantity: HKQuantity(unit: .meter(), doubleValue: distanceMeters),
                                                start: start, end: end))
            }
            let energyType = HKQuantityType(.activeEnergyBurned)
            if let energyKcal, energyKcal > 0, store.authorizationStatus(for: energyType) == .sharingAuthorized {
                samples.append(HKQuantitySample(type: energyType,
                                                quantity: HKQuantity(unit: .kilocalorie(), doubleValue: energyKcal),
                                                start: start, end: end))
            }
            if !samples.isEmpty {
                try await builder.addSamples(samples)
            }
            var metadata: [String: Any] = [
                HKMetadataKeySwimmingLocationType: NSNumber(value: configuration.swimmingLocationType.rawValue),
                HKMetadataKeyIndoorWorkout: pool != .openWater
            ]
            if let lapLength = configuration.lapLength {
                metadata[HKMetadataKeyLapLength] = lapLength
            }
            try await builder.addMetadata(metadata)
            try await builder.endCollection(at: end)
            let workout = try await builder.finishWorkout()
            appLog("Saved logged swim to Health")
            return workout?.uuid
        } catch {
            appLog("Saving the logged swim to Health failed: \(error)")
            return nil
        }
    }
}

// MARK: - The swim on the summary

/// What a swim recorded: from its workout in Apple Health (the watch's, or a
/// logged one), or the distance stored with the history entry.
struct SwimDetails: Equatable {
    var distanceMeters: Double
    var pool: SwimPool?
    var lengths: Int?
    var strokes: Int?
    var activeSeconds: TimeInterval
    var healthKitID: UUID?

    /// The pool a pace is counted in: the swim's, else meters.
    private var unitPool: SwimPool { pool ?? .meters25 }

    var pacePer100: TimeInterval? {
        SwimMath.pacePer100(seconds: activeSeconds, distanceMeters: distanceMeters, pool: unitPool)
    }

    /// "1,250 m" (yards in a yard pool).
    var distanceText: String {
        let value = SwimMath.displayDistance(meters: distanceMeters, pool: unitPool)
        let unit: UnitLength = unitPool.usesYards ? .yards : .meters
        return Measurement(value: value.rounded(), unit: unit)
            .formatted(.measurement(width: .abbreviated, usage: .asProvided,
                                    numberFormatStyle: .number.precision(.fractionLength(0))))
    }

    /// From a swimming workout in Apple Health.
    init(workout: HKWorkout) {
        let distance = workout.statistics(for: HKQuantityType(.distanceSwimming))?.sumQuantity()
            ?? workout.totalDistance
        let meters = distance?.doubleValue(for: .meter()) ?? 0
        let foundPool: SwimPool?
        if let location = (workout.metadata?[HKMetadataKeySwimmingLocationType] as? NSNumber)
            .flatMap({ HKWorkoutSwimmingLocationType(rawValue: $0.intValue) }), location == .openWater {
            foundPool = .openWater
        } else if let lap = workout.metadata?[HKMetadataKeyLapLength] as? HKQuantity {
            foundPool = SwimPool.pool(lengthMeters: lap.doubleValue(for: .meter()))
        } else {
            foundPool = nil
        }
        distanceMeters = meters
        pool = foundPool
        // A pool swim on the watch marks each length as a lap event.
        let lapEvents = workout.workoutEvents?.filter { $0.type == .lap }.count ?? 0
        if lapEvents > 0 {
            lengths = lapEvents
        } else {
            lengths = foundPool.flatMap { SwimMath.lengths(distanceMeters: meters, pool: $0) }
        }
        strokes = workout.statistics(for: HKQuantityType(.swimmingStrokeCount))?.sumQuantity()
            .map { Int($0.doubleValue(for: .count()).rounded()) }
        activeSeconds = workout.duration
        healthKitID = workout.uuid
    }

    init(distanceMeters: Double, pool: SwimPool?, lengths: Int?, strokes: Int?,
         activeSeconds: TimeInterval, healthKitID: UUID?) {
        self.distanceMeters = distanceMeters
        self.pool = pool
        self.lengths = lengths
        self.strokes = strokes
        self.activeSeconds = activeSeconds
        self.healthKitID = healthKitID
    }

    /// The swimming workout in Apple Health behind a history entry: the one
    /// it links to, else the swim that overlaps its time most.
    static func healthWorkout(linkedID: UUID?, start: Date, end: Date,
                              store: HKHealthStore = .shared) async -> HKWorkout? {
        guard HKHealthStore.isHealthDataAvailable() else { return nil }
        let predicate: NSPredicate
        if let linkedID {
            predicate = HKQuery.predicateForObject(with: linkedID)
        } else {
            predicate = NSCompoundPredicate(andPredicateWithSubpredicates: [
                HKQuery.predicateForSamples(withStart: start.addingTimeInterval(-10 * 60),
                                            end: end.addingTimeInterval(10 * 60), options: []),
                HKQuery.predicateForWorkouts(with: .swimming)
            ])
        }
        let workouts: [HKWorkout] = await withCheckedContinuation { continuation in
            let query = HKSampleQuery(sampleType: .workoutType(), predicate: predicate,
                                      limit: HKObjectQueryNoLimit, sortDescriptors: nil) { _, samples, _ in
                continuation.resume(returning: samples as? [HKWorkout] ?? [])
            }
            store.execute(query)
        }
        func overlap(_ workout: HKWorkout) -> TimeInterval {
            max(min(workout.endDate, end).timeIntervalSince(max(workout.startDate, start)), 0)
        }
        return workouts.filter { $0.workoutActivityType == .swimming }.max { overlap($0) < overlap($1) }
    }
}

/// The swim's numbers on its summary: distance, lengths, pace per 100,
/// strokes and pool, or a note when the swim has no distance. The summary
/// loads them (`load(for:context:)`): a card that starts out empty would
/// never run a task of its own.
struct SwimSummaryCard: View {
    let details: SwimDetails?

    var body: some View {
        if let details, details.distanceMeters > 0 {
            content(details)
        } else {
            Label(NSLocalizedString("No distance for this swim. Start swims on your Apple Watch, or log the distance, to see lengths and pace.",
                                    comment: "Summary: a swim without distance"),
                  systemImage: "figure.pool.swim")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .card()
                .padding(.horizontal)
                .accessibilityIdentifier("summary.swimNoDistance")
        }
    }

    private func content(_ details: SwimDetails) -> some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            Label(NSLocalizedString("Swim", comment: "Summary: swim card title"), systemImage: "figure.pool.swim")
                .font(.subheadline.weight(.semibold))
            Grid(alignment: .leading, horizontalSpacing: Spacing.xl, verticalSpacing: Spacing.m) {
                GridRow {
                    stat(NSLocalizedString("Distance", comment: "Swim log: distance swum"), details.distanceText)
                    if let lengths = details.lengths {
                        stat(NSLocalizedString("Lengths", comment: "Summary: pool lengths swum"), "\(lengths)")
                    }
                }
                GridRow {
                    if let pace = details.pacePer100 {
                        stat(NSLocalizedString("Pace", comment: "Summary: swim pace"),
                             "\(SwimMath.formatPace(pace)) \(SwimMath.paceUnit(details.pool ?? .meters25))")
                    }
                    if let strokes = details.strokes, strokes > 0 {
                        stat(NSLocalizedString("Strokes", comment: "Summary: swim strokes"), "\(strokes)")
                    }
                }
            }
            if let pool = details.pool {
                Text(pool.displayName)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
        .padding(.horizontal)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("summary.swim")
    }

    private func stat(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.title3.weight(.semibold).monospacedDigit())
        }
    }

    /// The distance the history entry stores, without lengths or strokes.
    static func storedDetails(of workout: FinishedWorkout) -> SwimDetails? {
        guard case .swimming(let meters) = workout.additionalData, meters > 0 else { return nil }
        return SwimDetails(distanceMeters: meters, pool: nil, lengths: nil, strokes: nil,
                           activeSeconds: workout.endDate.timeIntervalSince(workout.startDate),
                           healthKitID: nil)
    }

    /// The swim as Apple Health recorded it. Keeps the Health link and the
    /// distance with the history entry, so History shows the distance and
    /// the next look-up is direct.
    static func healthDetails(of workout: FinishedWorkout, context: ModelContext) async -> SwimDetails? {
        // Never asked for Health access: there's nothing to find, and the
        // query wouldn't answer.
        guard HKHealthStore.isHealthDataAvailable(),
              await HKHealthStore.workoutSharingStatus() != .notDetermined,
              let health = await SwimDetails.healthWorkout(linkedID: workout.healthKitWorkoutUUID,
                                                           start: workout.startDate, end: workout.endDate)
        else { return nil }
        let found = SwimDetails(workout: health)
        var changed = false
        if workout.healthKitWorkoutUUID == nil, let id = found.healthKitID {
            workout.healthKitWorkoutUUID = id
            changed = true
        }
        if found.distanceMeters > 0, workout.additionalData != .swimming(swimmingDistance: found.distanceMeters) {
            workout.additionalData = .swimming(swimmingDistance: found.distanceMeters)
            changed = true
        }
        if changed { context.saveOrLog("the swim details from Health") }
        return found
    }
}
