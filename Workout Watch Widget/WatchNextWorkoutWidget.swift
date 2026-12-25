//
//  WatchNextWorkoutWidget.swift
//  TrainingLab
//
//  Copyright © 2026 Justus Besser. All rights reserved.
//
//  The next workout of a plan in progress, on the watch face and in the
//  Smart Stack. Tapping it opens the watch app, whose list starts with the
//  plans.
//

import SwiftUI
import WidgetKit

struct WatchNextWorkoutEntry: TimelineEntry {
    let date: Date
    /// Nil until the iPhone has sent its workouts; empty without a plan in
    /// progress.
    let plans: [WatchPlanProgress]?
}

struct WatchNextWorkoutProvider: TimelineProvider {
    func placeholder(in context: Context) -> WatchNextWorkoutEntry {
        WatchNextWorkoutEntry(date: .now, plans: [WatchNextWorkoutEntry.sample])
    }

    func getSnapshot(in context: Context, completion: @escaping (WatchNextWorkoutEntry) -> Void) {
        if context.isPreview, WatchPlanProgress.load() == nil {
            completion(placeholder(in: context))
        } else {
            completion(WatchNextWorkoutEntry(date: .now, plans: WatchPlanProgress.load()))
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<WatchNextWorkoutEntry>) -> Void) {
        // Nothing here changes with time: the watch app reloads the widget
        // when the iPhone sends new workouts.
        completion(Timeline(entries: [WatchNextWorkoutEntry(date: .now, plans: WatchPlanProgress.load())],
                            policy: .never))
    }
}

struct WatchNextWorkoutWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WatchPlanProgress.widgetKind, provider: WatchNextWorkoutProvider()) { entry in
            WatchNextWorkoutView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName(Text(NSLocalizedString("Next workout", comment: "Watch widget: the next workout of a plan")))
        .description(Text(NSLocalizedString("The next workout of your plan.", comment: "Watch widget: gallery description")))
        .supportedFamilies([.accessoryCircular, .accessoryCorner, .accessoryRectangular, .accessoryInline])
    }
}

struct WatchNextWorkoutView: View {
    @Environment(\.widgetFamily) private var family
    let entry: WatchNextWorkoutEntry

    var body: some View {
        if let plan = entry.plans?.first {
            switch family {
            case .accessoryInline:
                Label(plan.workoutName, systemImage: plan.symbolName)
            case .accessoryRectangular:
                VStack(alignment: .leading, spacing: 1) {
                    Text(plan.planName)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    Label(plan.workoutName, systemImage: plan.symbolName)
                        .font(.headline)
                        .lineLimit(2)
                        .widgetAccentable()
                    ProgressView(value: plan.fraction) {
                        Text(verbatim: "\(plan.done)/\(plan.total)")
                            .font(.caption2.monospacedDigit())
                    }
                    .tint(.accentColor)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
            case .accessoryCorner:
                Image(systemName: plan.symbolName)
                    .font(.title3)
                    .widgetAccentable()
                    .widgetLabel {
                        Gauge(value: plan.fraction) {
                            Text(plan.workoutName)
                        } currentValueLabel: {
                            Text(verbatim: "\(plan.done)/\(plan.total)")
                        }
                    }
            default:
                Gauge(value: plan.fraction) {
                    Text(plan.planName)
                } currentValueLabel: {
                    Image(systemName: plan.symbolName)
                        .widgetAccentable()
                }
                .gaugeStyle(.accessoryCircularCapacity)
                .accessibilityLabel(Text(verbatim: "\(plan.workoutName), \(plan.planName) \(plan.done)/\(plan.total)"))
            }
        } else {
            NoPlanView(family: family, neverSynced: entry.plans == nil)
        }
    }
}

private struct NoPlanView: View {
    let family: WidgetFamily
    let neverSynced: Bool

    private var message: String {
        neverSynced
            ? NSLocalizedString("Open TrainingLab on your iPhone", comment: "Watch widget: nothing received from the iPhone yet")
            : NSLocalizedString("Start a plan on your iPhone", comment: "Watch widget: no plan in progress")
    }

    var body: some View {
        switch family {
        case .accessoryInline:
            Text(message)
        case .accessoryRectangular:
            VStack(alignment: .leading) {
                Text(NSLocalizedString("Next workout", comment: "Watch widget: the next workout of a plan"))
                    .font(.headline)
                Text(message)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        case .accessoryCorner:
            Image(systemName: "calendar")
                .font(.title3)
                .widgetLabel { Text(NSLocalizedString("Next workout", comment: "Watch widget: the next workout of a plan")) }
        default:
            Image(systemName: "calendar")
                .font(.title2)
                .accessibilityLabel(Text(message))
        }
    }
}

// MARK: - Samples

extension WatchNextWorkoutEntry {
    static let sample = WatchPlanProgress(
        id: "sample", planName: NSLocalizedString("Push Pull Legs", comment: "Watch widget sample: a plan's name"),
        workoutName: NSLocalizedString("Push", comment: "Watch widget sample: a workout's name"),
        done: 4, total: 12, symbolName: "dumbbell.fill")
}

#Preview("Rectangular", as: .accessoryRectangular) {
    WatchNextWorkoutWidget()
} timeline: {
    WatchNextWorkoutEntry(date: .now, plans: [WatchNextWorkoutEntry.sample])
    WatchNextWorkoutEntry(date: .now, plans: [])
}

#Preview("Circular", as: .accessoryCircular) {
    WatchNextWorkoutWidget()
} timeline: {
    WatchNextWorkoutEntry(date: .now, plans: [WatchNextWorkoutEntry.sample])
}
