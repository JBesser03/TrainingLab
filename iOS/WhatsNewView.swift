//
//  WhatsNewView.swift
//  TrainingLab
//
//  Copyright © 2026 Justus Besser. All rights reserved.
//
//  One-time "What's New" sheet shown after an update. It remembers the version
//  it was last shown for, so each release's sheet appears once. Fresh installs
//  skip it (`firstLaunch` marks it seen): a new user has nothing to compare to.
//

import SwiftUI

@MainActor
enum WhatsNew {
    /// Bump together with `items` to show the sheet again after a release.
    static let version = "1.5"

    private static let seenKey = "whatsNewSeenVersion"

    static var shouldShow: Bool {
        #if DEBUG
        // UI tests would otherwise find this sheet over every screen.
        if ProcessInfo.processInfo.arguments.contains("-UITestSkipWhatsNew") { return false }
        #endif
        return UserDefaults.standard.string(forKey: seenKey) != version
    }

    static func markSeen() {
        UserDefaults.standard.set(version, forKey: seenKey)
    }

    struct Item: Identifiable {
        let symbol: String
        let title: LocalizedStringKey
        let detail: LocalizedStringKey
        /// False on a device that can't use the feature: the sheet leaves it
        /// out rather than announce something the person can't find.
        var isAvailable = true
        var id: String { symbol }
    }

    /// The items this device can use, checked when the sheet is shown.
    static var items: [Item] { allItems.filter(\.isAvailable) }

    /// Zone alerts need watchOS 27, which pairs with iOS 27. The phone
    /// can't see the watch's version before a workout, so this goes by its
    /// own.
    private static var hasZoneAlerts: Bool {
        if #available(iOS 27, *) { true } else { false }
    }

    private static var allItems: [Item] { [
        Item(symbol: "figure.strengthtraining.traditional",
             title: "Rest for tired muscles",
             detail: "For You shows which muscles are still tired. Today's workout gives them a break with other exercises or fewer sets, and tells you why."),
        Item(symbol: "leaf",
             title: "Easier week",
             detail: "When your strength drops or workouts feel harder, For You can suggest a lighter week: about half the sets at the same weights. You decide."),
        Item(symbol: "face.smiling",
             title: "Readiness without a watch",
             detail: "Rate your sleep, muscles and energy in For You, and today's score and workout take it into account. You can also ask Siri for your readiness."),
        Item(symbol: "checklist",
             title: "Your data",
             detail: "See what your recovery score is based on, how complete the data is and what's missing. Tap “Your data” on the recovery card."),
        Item(symbol: "chart.bar.xaxis",
             title: "More in Progress",
             detail: "See your sets per muscle each week, exercises that have stalled, your weekly training load, your records and your body weight."),
        Item(symbol: "flame",
             title: "Warm-up weights",
             detail: "Tap Warm-up before your first set, and the app fills in the weight and reps, step by step up to your working weight."),
        Item(symbol: "square.and.arrow.down.on.square",
             title: "Import and backup",
             detail: "Bring your history over from Strong or Hevy: export it there and choose TrainingLab in the share sheet. Or save everything in one file, in Settings under Data, and restore it on any iPhone."),
        Item(symbol: "applewatch.watchface",
             title: "Widgets on your watch face",
             detail: "See this week's goals and your plan's next workout on your watch face and in the Smart Stack."),
        Item(symbol: "heart.circle",
             title: "Zone alerts on your watch",
             detail: "With watchOS 27, your watch taps your wrist when a run, ride or swim moves into another heart rate zone, and the heart shows the zone's color.",
             isAvailable: hasZoneAlerts),
        Item(symbol: "switch.2",
             title: "Control Center",
             detail: "Open today's workout, or pause and resume a running workout, from Control Center, the Lock Screen or the Action button."),
        Item(symbol: "gauge.with.dots.needle.67percent",
             title: "Effort in Apple Health",
             detail: "How hard a workout felt, rated from 1 to 10 on its summary, now also goes to Apple Health and the Fitness app."),
        Item(symbol: "paintpalette",
             title: "New styles",
             detail: "Neon and Pistachio are new, and Clay and Ocean have fresher colors. Earth and Indigo are gone; if you used one of them, you now see Clay. In Settings, under Appearance."),
    ] }
}

struct WhatsNewView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    VStack(spacing: 6) {
                        Text("What's New")
                            .font(.largeTitle.bold())
                        Text(String(format: NSLocalizedString("Version %@", comment: "What's New: version subtitle"),
                                    WhatsNew.version))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.bottom, 8)

                    ForEach(WhatsNew.items) { item in
                        HStack(alignment: .top, spacing: 16) {
                            Image(systemName: item.symbol)
                                .font(.title2)
                                .foregroundStyle(Theme.accent)
                                .frame(width: 36)
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(item.title)
                                    .font(.headline)
                                Text(item.detail)
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                .padding(.horizontal, 28)
                .padding(.top, 40)
                .padding(.bottom, 16)
            }

            Button {
                dismiss()
            } label: {
                Text("Continue")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .tint(Theme.accent)
            .padding(.horizontal, 28)
            .padding(.bottom, 16)
        }
        .pageTint()
    }
}

#Preview {
    WhatsNewView()
}
