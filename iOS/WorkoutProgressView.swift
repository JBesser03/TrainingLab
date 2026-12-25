//
//  WorkoutProgressView.swift
//  TrainingLab
//
//  Copyright © 2026 Justus Besser. All rights reserved.
//
//  Progress-over-time charts built from logged weight/reps history: total
//  training volume per session, per-exercise progression as best weight or
//  estimated 1RM, each exercise's records, and the body-weight trend from
//  Apple Health.
//  All series come from the pure `WorkoutStats` helpers; values are shown in the
//  user's preferred unit.
//

import SwiftUI
import SwiftData
import Charts

struct WorkoutProgressView: View {

    @Query(sort: [SortDescriptor(\FinishedWorkout.endDate)])
    private var finishedWorkouts: [FinishedWorkout]

    @State private var selectedExerciseID: String?
    /// Best weight moves only with heavier sets; the estimated 1RM also
    /// rises when more reps are done at the same weight.
    @State private var showsEstimatedMax = false
    /// Apple Health's daily body weight over the last year, in kg.
    @State private var bodyWeights: [(date: Date, kg: Double)] = []

    /// Records shown before "Show all".
    private static let recordsShown = 5

    private var unit: WeightUnit { SettingsManager.shared.weightUnit }

    private struct DatedValue: Identifiable {
        let id = UUID()
        let date: Date
        let value: Double
    }

    /// Everything the screen shows from the history, worked out once per
    /// change: decoding every session's sets on each redraw got slow with a
    /// long (imported) history. Nil until the first pass is through.
    private struct HistoryData {
        var snapshots: [WorkoutStats.Snapshot] = []
        var volume: [DatedValue] = []
        /// Display names of the exercises in the history.
        var names: [String: String] = [:]
        /// Exercises with at least one logged weight.
        var options: [(id: String, name: String)] = []
        var records: [WorkoutStats.PersonalRecord] = []
        var plateaus: [WorkoutStats.Plateau] = []
        var weeks: [MuscleVolume.Week] = []
        var load: [(start: Date, load: Double)] = []

        /// Regions trained in the weeks shown, most sets this week first.
        var regions: [MuscleRegion] {
            let current = weeks.last?.sets ?? [:]
            return MuscleRegion.allCases
                .filter { region in weeks.contains { ($0.sets[region] ?? 0) > 0 } }
                .enumerated()
                .sorted { (-(current[$0.element] ?? 0), $0.offset) < (-(current[$1.element] ?? 0), $1.offset) }
                .map(\.element)
        }
    }

    @State private var data: HistoryData?
    @State private var selectedRegion: MuscleRegion?
    private static let loadWeeks = 12
    /// Muscles listed before "Show all".
    private static let regionsShown = 6
    @State private var showsAllRegions = false

    private func makeData() -> HistoryData {
        var data = HistoryData()
        data.snapshots = WorkoutStats.snapshots(from: finishedWorkouts)
        data.volume = WorkoutStats.volumeSeries(from: data.snapshots)
            .map { DatedValue(date: $0.date, value: unit.fromKilograms($0.volumeKg)) }
        var groups: [String: Int] = [:]
        for workout in finishedWorkouts {
            for exercise in workout.exercises ?? [] where groups[exercise.id] == nil {
                data.names[exercise.id] = exercise.displayName
                groups[exercise.id] = exercise.muscleGroup
            }
        }
        var logged: Set<String> = []
        for snapshot in data.snapshots {
            for (id, weights) in snapshot.setWeights where weights.contains(where: { $0 > 0 }) { logged.insert(id) }
        }
        data.options = logged
            .map { (id: $0, name: name($0, in: data.names)) }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        data.records = WorkoutStats.personalRecords(from: data.snapshots)
        data.plateaus = WorkoutStats.plateaus(from: data.snapshots)
        data.weeks = MuscleVolume.weeks(from: data.snapshots, muscleGroups: groups)
        data.load = weeklyLoad(external: [])
        return data
    }

    private func weeklyLoad(external: [ExternalWorkout]) -> [(start: Date, load: Double)] {
        MuscleVolume.weeklyLoad(TrainingLoad.sessions(history: finishedWorkouts, external: external), count: Self.loadWeeks)
    }

    private func name(_ id: String, in names: [String: String]) -> String {
        names[id] ?? NSLocalizedString("Exercise", comment: "Progress: unknown exercise")
    }

    private var bodyWeightPoints: [DatedValue] {
        bodyWeights.map { DatedValue(date: $0.date, value: unit.fromKilograms($0.kg)) }
    }

    private func weightPoints(in snapshots: [WorkoutStats.Snapshot]) -> [DatedValue] {
        guard let id = selectedExerciseID else { return [] }
        let series = showsEstimatedMax
            ? WorkoutStats.e1RMSeries(forExerciseID: id, from: snapshots)
            : WorkoutStats.bestWeightSeries(forExerciseID: id, from: snapshots)
        return series.map { DatedValue(date: $0.date, value: unit.fromKilograms($0.weightKg)) }
    }

    var body: some View {
        Group {
            if let data {
                content(data)
            } else {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .pageTint()
            }
        }
        .navigationTitle(NSLocalizedString("Progress", comment: "Progress screen title"))
        .navigationBarTitleDisplayMode(.inline)
        // Runs again each time the screen comes back, so edits made in
        // between show too.
        .task(id: finishedWorkouts.count) {
            let fresh = makeData()
            data = fresh
            if selectedExerciseID == nil { selectedExerciseID = fresh.options.first?.id }
            if selectedRegion == nil { selectedRegion = fresh.regions.first }
            // Other apps' workouts count toward the load once Health answers.
            if let start = fresh.load.first?.start {
                let external = await RecoveryMetricsProvider().externalWorkouts(from: start, to: .now)
                if !external.isEmpty, !Task.isCancelled { data?.load = weeklyLoad(external: external) }
            }
        }
        .task {
            bodyWeights = await BodyWeight.dailyAverages(since: .now.addingTimeInterval(-365 * 86_400))
        }
    }

    private func content(_ data: HistoryData) -> some View {
        let volumePoints = data.volume, records = data.records, exerciseOptions = data.options
        let weightPoints = weightPoints(in: data.snapshots)
        return Group {
            if volumePoints.isEmpty && bodyWeightPoints.isEmpty && data.regions.isEmpty {
                EmptyStateView(title: NSLocalizedString("No data yet", comment: "Progress empty state title"),
                               systemImage: "chart.xyaxis.line",
                               message: NSLocalizedString("Complete a workout with logged weights to see your progress here.",
                                                          comment: "Progress empty state description"))
                    .frame(maxHeight: .infinity)
                    .pageTint()
            } else {
                StyledList {
                    if !volumePoints.isEmpty {
                        Section(NSLocalizedString("Total volume", comment: "Progress: volume section")) {
                            // A session's volume depends on what it was, so no
                            // change against the first one here.
                            headline(for: volumePoints, change: .none)
                            chart(for: volumePoints, valueLabel: NSLocalizedString("Volume", comment: "Progress: volume axis"))
                        }
                    }

                    if !data.regions.isEmpty {
                        muscleSection(data)
                    }

                    if !exerciseOptions.isEmpty {
                        Section(NSLocalizedString("Exercise progression", comment: "Progress: per-exercise section")) {
                            Picker(NSLocalizedString("Exercise", comment: "Progress: exercise picker"),
                                   selection: $selectedExerciseID) {
                                ForEach(exerciseOptions, id: \.id) { option in
                                    Text(option.name).tag(Optional(option.id))
                                }
                            }
                            Picker(NSLocalizedString("Show", comment: "Progress: which value the exercise chart shows"),
                                   selection: $showsEstimatedMax) {
                                Text(NSLocalizedString("Best weight", comment: "Progress: chart of the heaviest set")).tag(false)
                                Text(NSLocalizedString("Est. 1RM", comment: "Progress: chart of the estimated one-rep max")).tag(true)
                            }
                            .pickerStyle(.segmented)
                            if weightPoints.count >= 1 {
                                headline(for: weightPoints, change: .percent)
                                chart(for: weightPoints, valueLabel: NSLocalizedString("Weight", comment: "Progress: weight axis"))
                            } else {
                                Text(NSLocalizedString("No sets logged for this exercise yet.", comment: "Progress: exercise no data"))
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }

                    if !data.plateaus.isEmpty {
                        plateauSection(data)
                    }

                    if !records.isEmpty {
                        let names = data.names
                        Section(NSLocalizedString("Personal records", comment: "Progress: section with each exercise's records")) {
                            ForEach(records.prefix(Self.recordsShown), id: \.exerciseID) { record in
                                PersonalRecordRow(record: record, name: name(record.exerciseID, in: names), unit: unit)
                            }
                            if records.count > Self.recordsShown {
                                NavigationLink {
                                    PersonalRecordsList(records: records, names: names, unit: unit)
                                } label: {
                                    Text(NSLocalizedString("Show all", comment: ""))
                                }
                            }
                        }
                    }

                    if data.load.filter({ $0.load > 0 }).count >= 2 {
                        loadSection(data.load)
                    }

                    if !bodyWeightPoints.isEmpty {
                        Section {
                            headline(for: bodyWeightPoints, change: .amount)
                            chart(for: bodyWeightPoints, valueLabel: NSLocalizedString("Body weight", comment: ""), isTrend: true)
                        } header: {
                            Text(NSLocalizedString("Body weight", comment: ""))
                        } footer: {
                            Text(NSLocalizedString("Daily averages from Apple Health over the last year.",
                                                   comment: "Progress: where the body-weight chart comes from"))
                        }
                    }
                }
            }
        }
    }

    // MARK: Sets per muscle

    private func muscleSection(_ data: HistoryData) -> some View {
        let current = data.weeks.last?.sets ?? [:]
        let scale = max(current.values.max() ?? 0, MuscleVolume.typicalWeeklySets.upperBound)
        let shown = showsAllRegions ? data.regions : Array(data.regions.prefix(Self.regionsShown))
        return Section {
            if let region = selectedRegion {
                VStack(alignment: .leading, spacing: Spacing.s) {
                    Text(String(format: NSLocalizedString("%@, last 8 weeks", comment: "Progress: title of a muscle's weekly sets chart, e.g. 'Chest, last 8 weeks'"),
                                region.displayName))
                        .font(.subheadline.weight(.semibold))
                    weeklyBars(data.weeks.map { (start: $0.start, value: $0.sets[region] ?? 0) },
                               valueLabel: NSLocalizedString("Sets", comment: "Progress: weekly sets axis"),
                               range: MuscleVolume.typicalWeeklySets)
                }
            }
            ForEach(shown) { region in
                Button {
                    selectedRegion = region
                } label: {
                    MuscleSetsRow(name: region.displayName, sets: current[region] ?? 0, scale: scale,
                                  isSelected: region == selectedRegion)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(region == selectedRegion ? .isSelected : [])
                .accessibilityIdentifier("progress.muscle.\(region.rawValue)")
            }
            if data.regions.count > Self.regionsShown {
                Button(showsAllRegions ? NSLocalizedString("Show less", comment: "Progress: collapse the muscle list")
                                       : NSLocalizedString("Show all", comment: "")) {
                    withAnimation(.snappy) { showsAllRegions.toggle() }
                }
                .accessibilityIdentifier("progress.muscle.all")
            }
        } header: {
            Text(NSLocalizedString("Sets per muscle this week", comment: "Progress: section header"))
        } footer: {
            Text(NSLocalizedString("Working sets only. A set counts half for muscles that just help. The shaded band, 10 to 20 sets a week, is common when training for muscle; fewer sets still work.",
                                   comment: "Progress: how sets per muscle are counted"))
        }
    }

    // MARK: Plateaus

    private func plateauSection(_ data: HistoryData) -> some View {
        Section {
            ForEach(data.plateaus, id: \.exerciseID) { plateau in
                Button {
                    selectedExerciseID = plateau.exerciseID
                    showsEstimatedMax = true
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(name(plateau.exerciseID, in: data.names))
                            .font(.body.weight(.semibold))
                            .foregroundStyle(Color.themePrimary)
                        Text(String(format: NSLocalizedString("No new best since %@", comment: "Progress: plateau row, with a date like 'Nov 12'"),
                                    plateau.bestDate.formatted(.dateTime.month(.abbreviated).day())))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint(Text(NSLocalizedString("Shows it in the chart above", comment: "Progress: plateau row a11y")))
            }
        } header: {
            Text(NSLocalizedString("Plateaus", comment: "Progress: exercises without a recent best"))
        } footer: {
            Text(NSLocalizedString("Trained at least 3 times in the last 4 weeks without a better estimated 1RM. Other reps, another set or a lighter week can help.",
                                   comment: "Progress: what a plateau is"))
        }
    }

    // MARK: Training load

    private func loadSection(_ weeks: [(start: Date, load: Double)]) -> some View {
        Section {
            weeklyBars(weeks.map { (start: $0.start, value: $0.load) },
                       valueLabel: NSLocalizedString("Load", comment: "Progress: weekly training load axis"))
        } header: {
            Text(NSLocalizedString("Weekly training load", comment: "Progress: section header"))
                .accessibilityIdentifier("progress.load")
        } footer: {
            Text(NSLocalizedString("Minutes times effort, from all your workouts, including other apps'. Several rising weeks in a row are a good time for an easier one.",
                                   comment: "Progress: what training load is"))
        }
    }

    /// One bar per week, the current one in full color, over a shaded
    /// `range` when there is one.
    private func weeklyBars(_ weeks: [(start: Date, value: Double)], valueLabel: String,
                            range: ClosedRange<Double>? = nil) -> some View {
        Chart {
            if let range {
                RectangleMark(yStart: .value(valueLabel, range.lowerBound), yEnd: .value(valueLabel, range.upperBound))
                    .foregroundStyle(Theme.accent.opacity(0.1))
                    .accessibilityHidden(true)
            }
            ForEach(weeks, id: \.start) { week in
                BarMark(x: .value("Week", week.start, unit: .weekOfYear), y: .value(valueLabel, week.value), width: .ratio(0.6))
                    .cornerRadius(4)
                    .foregroundStyle(Theme.accent.opacity(week.start == weeks.last?.start ? 1 : 0.5))
            }
        }
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 4)) { _ in
                AxisValueLabel(format: .dateTime.month(.abbreviated).day())
            }
        }
        .chartYAxis {
            AxisMarks(position: .trailing, values: .automatic(desiredCount: 4)) { _ in
                AxisGridLine().foregroundStyle(Theme.hairline)
                AxisValueLabel()
            }
        }
        .frame(height: 160)
        .padding(.vertical, 4)
    }

    /// What the headline says under the value.
    private enum Change {
        /// "Last session".
        case none
        /// "+12 % since Nov 3", green when it went up.
        case percent
        /// "−2.1 kg since Jun 3", never colored: body weight has no good
        /// direction.
        case amount
    }

    /// The latest value, large, and how far it moved since the first point.
    private func headline(for points: [DatedValue], change mode: Change) -> some View {
        let latest = points.last?.value ?? 0
        let first = points.first?.value ?? 0
        return VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(latest.formatted(.number.precision(.fractionLength(0...1))))
                    .displayNumberFont(size: 30)
                    .contentTransition(.numericText(value: latest))
                Text(unit.abbreviation)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            if mode != .none, points.count >= 2, let start = points.first?.date, first > 0 {
                let change = (latest - first) / first
                let amount = mode == .percent
                    ? change.formatted(.percent.precision(.fractionLength(0)).sign(strategy: .always(includingZero: false)))
                    : (latest - first).formatted(.number.precision(.fractionLength(0...1)).sign(strategy: .always(includingZero: false)))
                        + " " + unit.abbreviation
                Label(String(format: NSLocalizedString("%@ since %@", comment: "Progress: change since the first session, e.g. '+12 % since Nov 3'"),
                             amount, start.formatted(.dateTime.month(.abbreviated).day())),
                      systemImage: change > 0 ? "arrow.up.right" : change < 0 ? "arrow.down.right" : "arrow.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(mode == .percent && change > 0 ? Theme.success : Color.themeSecondary)
            } else {
                Text(NSLocalizedString("Last session", comment: "Progress: the headline value is the latest session's"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .animation(.snappy, value: latest)
        .accessibilityElement(children: .combine)
    }

    /// A line over time. `isTrend` (body weight): the axis fits the values
    /// instead of starting at zero, where a kilo's change would be a flat
    /// line, and only the latest of up to a year of days gets a dot.
    private func chart(for points: [DatedValue], valueLabel: String, isTrend: Bool = false) -> some View {
        let last = points.last?.id
        return Chart(points) { point in
            if !isTrend {
                AreaMark(
                    x: .value("Date", point.date),
                    y: .value(valueLabel, point.value)
                )
                .interpolationMethod(.monotone)
                .foregroundStyle(LinearGradient(colors: [Theme.accent.opacity(0.22), Theme.accent.opacity(0)],
                                                startPoint: .top, endPoint: .bottom))
            }
            LineMark(
                x: .value("Date", point.date),
                y: .value(valueLabel, point.value)
            )
            .interpolationMethod(.monotone)
            .lineStyle(StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
            .foregroundStyle(Theme.accent)
            if !isTrend || point.id == last {
                PointMark(
                    x: .value("Date", point.date),
                    y: .value(valueLabel, point.value)
                )
                .symbolSize(point.id == last ? 90 : 30)
                .foregroundStyle(Theme.accent)
            }
        }
        .chartYScale(domain: .automatic(includesZero: !isTrend))
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 4)) { _ in
                AxisGridLine().foregroundStyle(Theme.hairline)
                AxisValueLabel(format: .dateTime.month(.abbreviated).day())
            }
        }
        .chartYAxis {
            AxisMarks(position: .trailing, values: .automatic(desiredCount: 4)) { _ in
                AxisGridLine().foregroundStyle(Theme.hairline)
                AxisValueLabel()
            }
        }
        .frame(height: 200)
        .padding(.vertical, 4)
    }
}

/// A muscle's sets this week as a bar.
private struct MuscleSetsRow: View {
    let name: String
    let sets: Double
    let scale: Double
    let isSelected: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(name)
                    .font(.subheadline.weight(isSelected ? .semibold : .regular))
                Spacer()
                Text(sets.formatted(.number.precision(.fractionLength(0...1))))
                    .font(.subheadline.monospacedDigit().weight(.semibold))
            }
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.hairline)
                    Capsule().fill(Theme.accent.opacity(isSelected ? 1 : 0.5))
                        .frame(width: proxy.size.width * min(sets / max(scale, 1), 1))
                }
            }
            .frame(height: 6)
            .accessibilityHidden(true)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// An exercise's heaviest set and best estimated 1RM, with the day of its
/// latest record.
private struct PersonalRecordRow: View {
    let record: WorkoutStats.PersonalRecord
    let name: String
    let unit: WeightUnit

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text(name)
                    .font(.body.weight(.semibold))
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text(record.latestDate.formatted(.dateTime.month(.abbreviated).day()))
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }

    private var detail: String {
        var parts = [unit.formatSet(kilograms: record.heaviestKg, reps: record.heaviestReps)]
        // A single rep's estimate is the set itself.
        if let e1RM = record.bestE1RMKg, record.heaviestReps != 1 || e1RM > record.heaviestKg {
            parts.append(NSLocalizedString("Est. 1RM", comment: "Progress: chart of the estimated one-rep max")
                         + " " + unit.format(kilograms: e1RM))
        }
        return parts.joined(separator: " · ")
    }
}

/// Every exercise's records, newest first.
private struct PersonalRecordsList: View {
    let records: [WorkoutStats.PersonalRecord]
    let names: [String: String]
    let unit: WeightUnit

    var body: some View {
        StyledList {
            ForEach(records, id: \.exerciseID) { record in
                PersonalRecordRow(record: record,
                                  name: names[record.exerciseID] ?? NSLocalizedString("Exercise", comment: "Progress: unknown exercise"),
                                  unit: unit)
            }
        }
        .navigationTitle(NSLocalizedString("Personal records", comment: "Progress: section with each exercise's records"))
        .navigationBarTitleDisplayMode(.inline)
    }
}
