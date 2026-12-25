//
//  DataQuality.swift
//  TrainingLab
//
//  Copyright © 2026 Justus Besser. All rights reserved.
//
//  What the recovery score rests on: which sources have data, how complete
//  and how recent it is, and what to do about the missing ones. The score
//  itself is worked out in `RecoveryEstimator`; this only explains it.
//

import SwiftUI

struct DataQuality: Equatable {

    enum State: Equatable {
        /// Part of today's score.
        case used
        /// Not enough days yet to know what's normal.
        case learning(days: Int, needed: Int)
        /// There is data, but none recent enough for today.
        case outdated
        case missing

        var title: String {
            switch self {
            case .used:     return NSLocalizedString("In use", comment: "Data quality: the source is part of today's score")
            case .learning: return NSLocalizedString("Learning", comment: "Data quality: still collecting days to know what's normal")
            case .outdated: return NSLocalizedString("Not current", comment: "Data quality: there is data, but too old for today")
            case .missing:  return NSLocalizedString("No data", comment: "Data quality: nothing found for this source")
            }
        }
    }

    struct Source: Identifiable, Equatable {
        let signal: RecoverySignal
        let state: State
        /// Nil when there's nothing in the period looked at.
        let lastUpdate: Date?
        /// Earlier days (or nights) with data, of how many looked at.
        var coverage: (days: Int, of: Int)?

        var id: RecoverySignal { signal }

        static func == (lhs: Source, rhs: Source) -> Bool {
            lhs.signal == rhs.signal && lhs.state == rhs.state && lhs.lastUpdate == rhs.lastUpdate
                && lhs.coverage?.days == rhs.coverage?.days && lhs.coverage?.of == rhs.coverage?.of
        }
    }

    enum Confidence {
        case rough, fair, solid

        var title: String {
            switch self {
            case .rough: return NSLocalizedString("Rough estimate", comment: "Data quality: how far to trust the recovery score")
            case .fair:  return NSLocalizedString("Fair estimate", comment: "Data quality: how far to trust the recovery score")
            case .solid: return NSLocalizedString("Solid estimate", comment: "Data quality: how far to trust the recovery score")
            }
        }

        var detail: String {
            switch self {
            case .rough: return NSLocalizedString("There isn't enough data yet for a score you can rely on.", comment: "Data quality: rough estimate")
            case .fair:  return NSLocalizedString("Some data is missing or still new. Take the score as a guide.", comment: "Data quality: fair estimate")
            case .solid: return NSLocalizedString("Today's score has most of the data it can use.", comment: "Data quality: solid estimate")
            }
        }

        var systemImage: String {
            switch self {
            case .rough: return "circle.dotted"
            case .fair:  return "circle.lefthalf.filled"
            case .solid: return "checkmark.circle.fill"
            }
        }
    }

    let confidence: Confidence
    let sources: [Source]
    /// Nothing from Apple Health at all, the sign of a missing permission.
    let hasHealthData: Bool

    /// Share of the evidence (`RecoveryEstimate.confidence`) for a solid one.
    static let solidConfidence = 0.8

    init(inputs: RecoveryInputs, estimate: RecoveryEstimate, now: Date = .now) {
        func measured(_ signal: RecoverySignal, today: Double?, history: [Double], last: Date?) -> Source {
            let days = history.filter { $0 > 0 }.count
            let state: State
            if today == nil {
                state = last == nil && days == 0 ? .missing : .outdated
            } else if days < RecoveryEstimator.minBaselineDays {
                state = .learning(days: days, needed: RecoveryEstimator.minBaselineDays)
            } else {
                state = .used
            }
            return Source(signal: signal, state: state, lastUpdate: last,
                          coverage: (days, RecoveryMetricsProvider.baselineDays))
        }

        let nights = inputs.sleepHistory.filter { $0 > 0 }.count
        let sleep = Source(signal: .sleep,
                           state: inputs.sleepHoursLastNight != nil ? .used
                               : (inputs.lastSleep == nil && nights == 0 ? .missing : .outdated),
                           lastUpdate: inputs.lastSleep,
                           coverage: (nights, RecoveryMetricsProvider.sleepHistoryNights))

        let load: State
        if estimate.signals.contains(.trainingLoad) {
            load = .used
        } else if let first = inputs.firstWorkout {
            let days = max(Int(now.timeIntervalSince(first) / 86_400), 0)
            // Enough days, but none with a workout in the weeks to compare with.
            load = days < TrainingLoad.neededDays ? .learning(days: days, needed: TrainingLoad.neededDays) : .outdated
        } else {
            load = .missing
        }

        sources = [
            measured(.hrv, today: inputs.hrv, history: inputs.hrvHistory, last: inputs.lastHRV),
            measured(.restingHeartRate, today: inputs.restingHR, history: inputs.restingHRHistory, last: inputs.lastRestingHR),
            sleep,
            Source(signal: .trainingLoad, state: load, lastUpdate: inputs.lastWorkout),
            Source(signal: .checkIn, state: inputs.checkIn == nil ? .missing : .used, lastUpdate: inputs.checkIn?.date)
        ]
        hasHealthData = sources.prefix(3).contains { $0.state != .missing }

        // A value without a personal normal says less than its weight.
        let isLearning = sources.prefix(2).contains { if case .learning = $0.state { true } else { false } }
        confidence = estimate.isLowConfidence ? .rough
            : (estimate.confidence >= Self.solidConfidence && !isLearning ? .solid : .fair)
    }
}

extension DataQuality.Source {

    var title: String {
        switch signal {
        case .hrv:              return NSLocalizedString("Heart rate variability", comment: "Recovery factor")
        case .restingHeartRate: return NSLocalizedString("Resting heart rate", comment: "Recovery factor")
        case .sleep:            return NSLocalizedString("Sleep", comment: "Recovery factor")
        case .trainingLoad:     return NSLocalizedString("Training load", comment: "Recovery factor")
        case .checkIn:          return NSLocalizedString("Check-in", comment: "Data quality: the user's own answers about today")
        }
    }

    var systemImage: String {
        switch signal {
        case .hrv:              return "waveform.path.ecg"
        case .restingHeartRate: return "heart.fill"
        case .sleep:            return "bed.double.fill"
        case .trainingLoad:     return "chart.line.uptrend.xyaxis"
        case .checkIn:          return "face.smiling"
        }
    }

    /// The check-in is only ever about today: not there, it isn't "missing".
    var stateTitle: String {
        signal == .checkIn && state == .missing
            ? NSLocalizedString("Not today", comment: "Data quality: today's check-in wasn't answered") : state.title
    }

    /// How complete the data is and when it last came in, a line each.
    func details(now: Date = .now) -> [String] {
        guard signal != .checkIn else { return [] }
        var lines: [String] = []
        if case .learning(let days, let needed) = state {
            lines.append(String(format: NSLocalizedString("Learning your normal: %1$d of %2$d days", comment: "Data quality: personal baseline being built, e.g. 'Learning your normal: 4 of 7 days'"), days, needed))
        } else if state != .missing, let coverage {
            lines.append(String(format: signal == .sleep
                                ? NSLocalizedString("Nights with data: %1$d of the last %2$d", comment: "Data quality: how complete sleep is")
                                : NSLocalizedString("Days with data: %1$d of the last %2$d", comment: "Data quality: how complete a source is"),
                                coverage.days, coverage.of))
        }
        if let lastUpdate {
            let day = Self.dayText(lastUpdate, now: now)
            lines.append(String(format: signal == .trainingLoad
                                ? NSLocalizedString("Last workout: %@", comment: "Data quality: placeholder is a relative day, e.g. 'yesterday'")
                                : NSLocalizedString("Last reading: %@", comment: "Data quality: placeholder is a relative day, e.g. 'yesterday'"), day))
        }
        return lines
    }

    /// What helps; nil when the source is fine.
    var tip: String? {
        switch (signal, state) {
        case (_, .used), (.hrv, .learning), (.restingHeartRate, .learning), (.sleep, .learning):
            return nil
        case (.hrv, _):
            return NSLocalizedString("Wear your Apple Watch at night: it measures this mostly while you sleep.", comment: "Data quality: tip for missing heart rate variability")
        case (.restingHeartRate, _):
            return NSLocalizedString("Wear your Apple Watch during the day, not only for workouts.", comment: "Data quality: tip for a missing resting heart rate")
        case (.sleep, _):
            return NSLocalizedString("Turn on sleep tracking on your Apple Watch and wear it at night.", comment: "Data quality: tip for missing sleep")
        case (.trainingLoad, .learning):
            return NSLocalizedString("It takes a few weeks of workouts to know your usual week.", comment: "Data quality: training load is still being learned")
        case (.trainingLoad, .outdated):
            return NSLocalizedString("There are no workouts in the weeks before to compare with.", comment: "Data quality: training load after a longer break")
        case (.trainingLoad, _):
            return NSLocalizedString("Log your workouts here or in another app that saves to Apple Health.", comment: "Data quality: tip when there are no workouts")
        case (.checkIn, _):
            return NSLocalizedString("A few taps on the recovery card. Enough for a score even without a watch.", comment: "Data quality: tip to do the check-in")
        }
    }

    /// "today", "yesterday", "3 days ago". By the day only: a resting heart
    /// rate is stamped with the start of its day, not when it was measured.
    static func dayText(_ date: Date, now: Date = .now, calendar: Calendar = .current) -> String {
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: calendar.startOfDay(for: now)).day ?? 0
        let formatter = RelativeDateTimeFormatter()
        formatter.dateTimeStyle = .named
        return formatter.localizedString(from: DateComponents(day: -max(days, 0)))
    }
}

// MARK: - Sheet

struct DataQualitySheet: View {
    let quality: DataQuality

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.l) {
                    HStack(alignment: .firstTextBaseline, spacing: Spacing.m) {
                        Image(systemName: quality.confidence.systemImage)
                            .foregroundStyle(Theme.accent)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(quality.confidence.title).displayFont(.headline)
                            Text(quality.confidence.detail)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("dataQuality.confidence")

                    VStack(alignment: .leading, spacing: Spacing.l) {
                        ForEach(quality.sources) { row($0) }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .card(padding: 18)

                    Text(quality.hasHealthData
                         ? NSLocalizedString("Apple Health doesn't tell apps whether they may read something. If your watch records it but it's missing here, open the Health app, tap your picture, then Apps, then TrainingLab.", comment: "Data quality: where to check Health permissions")
                         : NSLocalizedString("Nothing has come from Apple Health. If you use an Apple Watch, open the Health app, tap your picture, then Apps, then TrainingLab, and allow everything.", comment: "Data quality: no Health data at all"))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .padding()
            }
            .pageTint()
            .navigationTitle(NSLocalizedString("Your data", comment: "Data quality: sheet title and the button that opens it"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(NSLocalizedString("Done", comment: "")) { dismiss() }
                        .accessibilityIdentifier("dataQuality.done")
                }
            }
        }
    }

    private func row(_ source: DataQuality.Source) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: source.systemImage)
                .foregroundStyle(source.state == .used ? Theme.accent : Color.themeSecondary)
                .frame(width: 28)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                // Below the name where both don't fit on one line.
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(source.title).font(.subheadline.weight(.semibold))
                        Spacer(minLength: Spacing.s)
                        state(source)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(source.title).font(.subheadline.weight(.semibold))
                        state(source)
                    }
                }
                ForEach(source.details(), id: \.self) { line in
                    Text(line).font(.caption).foregroundStyle(.secondary)
                }
                if let tip = source.tip {
                    Text(tip).font(.caption)
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("dataQuality.\(source.signal)")
    }

    private func state(_ source: DataQuality.Source) -> some View {
        Text(source.stateTitle)
            .font(.caption.weight(.semibold))
            .foregroundStyle(source.state == .used ? Theme.accent : Color.themeSecondary)
    }
}
