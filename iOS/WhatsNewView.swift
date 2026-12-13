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
    static let version = "1.4"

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

    /// Heart-rate zones are read from Health on iOS 27 only
    /// (`HeartRateZoneReader`).
    private static var readsHeartRateZones: Bool {
        if #available(iOS 27, *) { true } else { false }
    }

    private static var allItems: [Item] { [
        Item(symbol: "waveform",
             title: "Siri and Shortcuts",
             detail: "Ask Siri what to train today, or start, pause and resume a workout by voice, from Spotlight or with the Action button."),
        Item(symbol: "heart.text.square",
             title: "Heart rate zones",
             detail: "See how long each workout spent in each zone, using your zones from Apple Health.",
             isAvailable: readsHeartRateZones),
        Item(symbol: "figure.pool.swim",
             title: "Swimming",
             detail: "Start a swim on your Apple Watch, which counts lengths, distance and pace, or log one afterwards."),
        Item(symbol: "camera.viewfinder",
             title: "Workout from a photo",
             detail: "Pick a photo of a whiteboard or a printed plan, and Apple Intelligence turns it into a workout, on your device.",
             isAvailable: PhotoWorkoutReader.isAvailable),
        Item(symbol: "info.circle",
             title: "Exercise guides",
             detail: "Tap ⓘ on any exercise to see the muscles it trains, how to do it and the mistake to avoid."),
        Item(symbol: "globe",
             title: "Español and Français",
             detail: "TrainingLab now speaks Spanish and French."),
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
