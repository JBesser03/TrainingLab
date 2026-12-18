//
//  WhatsNewView.swift
//  Workout App (iOS)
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
        Item(symbol: "externaldrive.badge.checkmark",
             title: "Backup and restore",
             detail: "Save all your workouts, plans and history in one file, and bring them back on any iPhone. In Settings, under Data."),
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
