//
//  WatchGoalsWidget.swift
//  TrainingLab
//
//  Copyright © 2026 Justus Besser. All rights reserved.
//
//  This week's training goals on the watch face and in the Smart Stack
//  ("Gym 1/2 · Running 0/1"). Renders the snapshot the iPhone computes and the
//  watch app saves; like the iPhone widget, the only thing it works out
//  itself is the reset when a new week starts.
//

import SwiftUI
import WidgetKit

struct WatchGoalsEntry: TimelineEntry {
    let date: Date
    /// Nil until the iPhone has sent its first snapshot; empty when the user
    /// has no goals.
    let goals: [WeeklyGoalsSnapshot.Goal]?
}

struct WatchGoalsProvider: TimelineProvider {
    func placeholder(in context: Context) -> WatchGoalsEntry {
        WatchGoalsEntry(date: .now, goals: WatchGoalsEntry.sample)
    }

    func getSnapshot(in context: Context, completion: @escaping (WatchGoalsEntry) -> Void) {
        // The face editor shows sample goals until the iPhone has sent real ones.
        if context.isPreview, WeeklyGoalsSnapshot.load() == nil {
            completion(placeholder(in: context))
        } else {
            completion(WatchGoalsEntry(date: .now, goals: WeeklyGoalsSnapshot.load()?.goals(at: .now)))
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<WatchGoalsEntry>) -> Void) {
        let now = Date.now
        let snapshot = WeeklyGoalsSnapshot.load()
        let weekEnd = Calendar.current.dateInterval(of: .weekOfYear, for: now)?.end ?? now
        // The entry at the week's end drops the counts to 0 without waiting
        // for the iPhone. Every other change arrives as a reload from the
        // watch app when the iPhone sends a new snapshot.
        let entries = [now, weekEnd].map { WatchGoalsEntry(date: $0, goals: snapshot?.goals(at: $0)) }
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}

struct WatchGoalsWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WatchPlanProgress.goalsWidgetKind, provider: WatchGoalsProvider()) { entry in
            WatchGoalsView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName(Text(NSLocalizedString("Weekly goals", comment: "Weekly goals editor title")))
        .description(Text(NSLocalizedString("Your training goals for this week.", comment: "Weekly goals widget: gallery description")))
        .supportedFamilies([.accessoryCircular, .accessoryCorner, .accessoryRectangular, .accessoryInline])
    }
}

struct WatchGoalsView: View {
    @Environment(\.widgetFamily) private var family
    let entry: WatchGoalsEntry

    /// The rows that fit the rectangular widget; the editor's order decides
    /// which goals they are.
    static let maxRows = 3

    var body: some View {
        if let goals = entry.goals, !goals.isEmpty {
            switch family {
            case .accessoryInline:
                Text(verbatim: goals.map { "\($0.title) \($0.completed)/\($0.target)" }.joined(separator: " · "))
            case .accessoryRectangular:
                VStack(alignment: .leading, spacing: 1) {
                    ForEach(goals.prefix(Self.maxRows)) { goal in
                        GoalRow(goal: goal)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            case .accessoryCorner:
                let goal = Self.focus(goals)
                Image(systemName: goal.isDone ? "checkmark" : goal.symbolName)
                    .font(.title3)
                    .widgetAccentable()
                    .widgetLabel {
                        Gauge(value: Double(min(goal.completed, goal.target)), in: 0...Double(max(goal.target, 1))) {
                            Text(goal.title)
                        } currentValueLabel: {
                            Text(verbatim: "\(goal.completed)/\(goal.target)")
                        }
                    }
            default:
                GoalGauge(goal: Self.focus(goals))
            }
        } else {
            EmptyGoalsView(family: family, neverSynced: entry.goals == nil)
        }
    }

    /// The goal a one-goal widget shows: the first one still open, or the
    /// first of all once the week's done (it then shows its checkmark).
    static func focus(_ goals: [WeeklyGoalsSnapshot.Goal]) -> WeeklyGoalsSnapshot.Goal {
        goals.first { !$0.isDone } ?? goals[0]
    }
}

private struct GoalRow: View {
    let goal: WeeklyGoalsSnapshot.Goal

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: goal.isDone ? "checkmark.circle.fill" : goal.symbolName)
                .widgetAccentable()
                .frame(width: 18)
            Text(goal.title)
                .font(.headline)
                .lineLimit(1)
            Spacer(minLength: 4)
            Text(verbatim: "\(goal.completed)/\(goal.target)")
                .font(.headline.monospacedDigit())
        }
        .accessibilityElement(children: .combine)
    }
}

/// One goal as a ring that fills up over the week, its sport in the middle.
private struct GoalGauge: View {
    let goal: WeeklyGoalsSnapshot.Goal

    var body: some View {
        Gauge(value: Double(min(goal.completed, goal.target)), in: 0...Double(max(goal.target, 1))) {
            Text(goal.title)
        } currentValueLabel: {
            Image(systemName: goal.isDone ? "checkmark" : goal.symbolName)
                .widgetAccentable()
        }
        .gaugeStyle(.accessoryCircularCapacity)
        .accessibilityLabel(Text(verbatim: "\(goal.title) \(goal.completed)/\(goal.target)"))
    }
}

private struct EmptyGoalsView: View {
    let family: WidgetFamily
    /// The iPhone hasn't sent goals yet, rather than the user having none.
    let neverSynced: Bool

    private var message: String {
        neverSynced
            ? NSLocalizedString("Open TrainingLab on your iPhone", comment: "Watch widget: nothing received from the iPhone yet")
            : NSLocalizedString("Set a goal on your iPhone", comment: "Watch widget: the user has no weekly goals")
    }

    var body: some View {
        switch family {
        case .accessoryInline:
            Text(message)
        case .accessoryRectangular:
            VStack(alignment: .leading) {
                Text(NSLocalizedString("Weekly goals", comment: "Weekly goals editor title"))
                    .font(.headline)
                Text(message)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        case .accessoryCorner:
            Image(systemName: "target")
                .font(.title3)
                .widgetLabel { Text(NSLocalizedString("Weekly goals", comment: "Weekly goals editor title")) }
        default:
            Image(systemName: "target")
                .font(.title2)
                .accessibilityLabel(Text(message))
        }
    }
}

// MARK: - Samples

extension WatchGoalsEntry {
    /// The face editor's placeholder and the previews.
    static let sample: [WeeklyGoalsSnapshot.Goal] = [
        .init(id: "gym", title: NSLocalizedString("Gym", comment: "Weekly goal category"),
              symbolName: "dumbbell.fill", completed: 1, target: 3),
        .init(id: "running", title: NSLocalizedString("Running", comment: "Weekly goal category"),
              symbolName: "figure.run", completed: 1, target: 1),
    ]
}

#Preview("Rectangular", as: .accessoryRectangular) {
    WatchGoalsWidget()
} timeline: {
    WatchGoalsEntry(date: .now, goals: WatchGoalsEntry.sample)
    WatchGoalsEntry(date: .now, goals: [])
    WatchGoalsEntry(date: .now, goals: nil)
}

#Preview("Circular", as: .accessoryCircular) {
    WatchGoalsWidget()
} timeline: {
    WatchGoalsEntry(date: .now, goals: WatchGoalsEntry.sample)
}
