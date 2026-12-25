//
//  MorningCheckIn.swift
//  TrainingLab
//
//  Copyright © 2026 Justus Besser. All rights reserved.
//
//  How the user feels today, in up to three taps: sleep, soreness and energy
//  from 1 to 5. It makes the recovery score work without an Apple Watch, and
//  adds what a watch can't measure for those who wear one. Always optional.
//
//  Self-reports are worth asking for: in a review of 56 studies they followed
//  training load more consistently than common objective measures (Saw et al.,
//  Br J Sports Med 2016). Single questions did less well in a later review
//  (Duignan et al., J Athl Train 2020), so the texts promise no precision.
//

import SwiftUI

/// Today's answers, 1 (worst) … 5 (best).
struct MorningCheckIn: Codable, Equatable {
    var date: Date
    /// How well they slept. Nil when not asked: Apple Health had the night.
    var sleepQuality: Int?
    /// 5 is no soreness, so that higher is better for every answer.
    var freshness: Int
    var energy: Int

    // MARK: Points

    /// The most each answer takes off and adds to the recovery score. A bad
    /// answer counts for more than a good one, as with the measured signals.
    /// The size of the points is a judgement, not a published scale.
    static let sleepPoints = (worst: -12.0, best: 5.0)
    static let freshnessPoints = (worst: -12.0, best: 4.0)
    static let energyPoints = (worst: -14.0, best: 6.0)

    /// 0 for the middle answer, `worst` for 1, `best` for 5.
    static func points(_ answer: Int, _ range: (worst: Double, best: Double)) -> Double {
        let offset = Double(min(max(answer, 1), 5) - 3) / 2
        return offset < 0 ? -offset * range.worst : offset * range.best
    }

    // MARK: Storage

    /// Only the latest one is kept, on this device: nothing uses older ones.
    static let key = "morningCheckIn"

    func save(to defaults: UserDefaults = .standard) {
        defaults.set(try? JSONEncoder().encode(self), forKey: Self.key)
    }

    /// The check-in of `now`'s calendar day, if there is one.
    static func today(now: Date = .now, calendar: Calendar = .current,
                      defaults: UserDefaults = .standard) -> MorningCheckIn? {
        guard let data = defaults.data(forKey: key),
              let checkIn = try? JSONDecoder().decode(MorningCheckIn.self, from: data),
              calendar.isDate(checkIn.date, inSameDayAs: now) else { return nil }
        return checkIn
    }
}

// MARK: - Sheet

struct MorningCheckInSheet: View {
    /// False when Apple Health already has last night's sleep.
    let asksSleep: Bool
    let onSave: (MorningCheckIn) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var sleep: Int?
    @State private var freshness: Int?
    @State private var energy: Int?

    init(current: MorningCheckIn?, asksSleep: Bool, onSave: @escaping (MorningCheckIn) -> Void) {
        self.asksSleep = asksSleep
        self.onSave = onSave
        _sleep = State(initialValue: current?.sleepQuality)
        _freshness = State(initialValue: current?.freshness)
        _energy = State(initialValue: current?.energy)
    }

    private var checkIn: MorningCheckIn? {
        guard let freshness, let energy, !asksSleep || sleep != nil else { return nil }
        return MorningCheckIn(date: .now, sleepQuality: asksSleep ? sleep : nil, freshness: freshness, energy: energy)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: Spacing.l) {
                    if asksSleep {
                        question(NSLocalizedString("How did you sleep?", comment: "Check-in question"),
                                 low: NSLocalizedString("Badly", comment: "Check-in: worst sleep"),
                                 high: NSLocalizedString("Very well", comment: "Check-in: best sleep"),
                                 id: "sleep", answer: $sleep)
                    }
                    question(NSLocalizedString("How do your muscles feel?", comment: "Check-in question"),
                             low: NSLocalizedString("Very sore", comment: "Check-in: worst soreness"),
                             high: NSLocalizedString("Not sore", comment: "Check-in: no soreness"),
                             id: "freshness", answer: $freshness)
                    question(NSLocalizedString("How much energy do you have?", comment: "Check-in question"),
                             low: NSLocalizedString("None", comment: "Check-in: lowest energy"),
                             high: NSLocalizedString("Lots", comment: "Check-in: highest energy"),
                             id: "energy", answer: $energy)
                    Text(NSLocalizedString("Your answers count toward today's recovery score and stay on this iPhone.",
                                           comment: "Check-in footer"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding()
            }
            .pageTint()
            .navigationTitle(NSLocalizedString("Check-in", comment: "Screen title: how the user feels today"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(NSLocalizedString("Cancel", comment: "")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(NSLocalizedString("Save", comment: "")) {
                        if let checkIn { onSave(checkIn) }
                        dismiss()
                    }
                    .disabled(checkIn == nil)
                    .accessibilityIdentifier("checkIn.save")
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func question(_ title: String, low: String, high: String, id: String, answer: Binding<Int?>) -> some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            Text(title).font(.headline)
            HStack(spacing: Spacing.s) {
                ForEach(1...5, id: \.self) { value in
                    let isOn = answer.wrappedValue == value
                    Button {
                        answer.wrappedValue = value
                        Haptics.select()
                    } label: {
                        Text("\(value)")
                            .font(.body.weight(.semibold).monospacedDigit())
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .foregroundStyle(isOn ? Theme.onAccent : Color.themePrimary)
                            .controlBackground(isOn ? .accent : .inset)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(value == 1 ? "1, \(low)" : value == 5 ? "5, \(high)" : "\(value)"))
                    .accessibilityAddTraits(isOn ? .isSelected : [])
                    .accessibilityIdentifier("checkIn.\(id).\(value)")
                }
            }
            HStack {
                Text(low)
                Spacer()
                Text(high)
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            .accessibilityHidden(true)
        }
        .card(padding: 16)
    }
}
