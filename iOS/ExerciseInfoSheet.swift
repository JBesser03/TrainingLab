//
//  ExerciseInfoSheet.swift
//  TrainingLab
//
//  Copyright © 2026 Justus Besser. All rights reserved.
//
//  An exercise's info: what it trains, how to do it, the mistake to avoid,
//  and a link to a demo. Opened from the ⓘ on the For You card, during a
//  workout and on an exercise's own screen. The how-to comes from
//  `ExerciseGuide` (every catalog exercise has one); an exercise the user
//  created gets the header and the demo link.
//

import SwiftUI

// MARK: - Muscles

/// The muscles an `ExerciseGuide` names.
enum Muscle: CaseIterable {
    case chest, frontDelts, sideDelts, rearDelts
    case biceps, triceps, forearms
    case lats, upperBack, lowerBack
    case abs, obliques
    case glutes, quads, hamstrings, adductors, calves, hipFlexors

    var displayName: String {
        switch self {
        case .chest:      return NSLocalizedString("Chest", comment: "Muscle")
        case .frontDelts: return NSLocalizedString("Front shoulders", comment: "Muscle")
        case .sideDelts:  return NSLocalizedString("Side shoulders", comment: "Muscle")
        case .rearDelts:  return NSLocalizedString("Rear shoulders", comment: "Muscle")
        case .biceps:     return NSLocalizedString("Biceps", comment: "Muscle")
        case .triceps:    return NSLocalizedString("Triceps", comment: "Muscle")
        case .forearms:   return NSLocalizedString("Forearms", comment: "Muscle")
        case .lats:       return NSLocalizedString("Lats", comment: "Muscle")
        case .upperBack:  return NSLocalizedString("Upper back", comment: "Muscle")
        case .lowerBack:  return NSLocalizedString("Lower back", comment: "Muscle")
        case .abs:        return NSLocalizedString("Abs", comment: "Muscle")
        case .obliques:   return NSLocalizedString("Obliques", comment: "Muscle")
        case .glutes:     return NSLocalizedString("Glutes", comment: "Muscle")
        case .quads:      return NSLocalizedString("Quads", comment: "Muscle")
        case .hamstrings: return NSLocalizedString("Hamstrings", comment: "Muscle")
        case .adductors:  return NSLocalizedString("Inner thighs", comment: "Muscle")
        case .calves:     return NSLocalizedString("Calves", comment: "Muscle")
        case .hipFlexors: return NSLocalizedString("Hip flexors", comment: "Muscle")
        }
    }
}

// MARK: - Guide content

/// How to do an exercise: cues, the mistake to avoid, and what it trains.
struct ExerciseGuide {
    let cues: [String]
    let mistake: String
    let main: [Muscle]
    let also: [Muscle]
    // The content: `ExerciseGuides.swift`.
}

// MARK: - What the sheet shows

/// An exercise as the info sheet needs it: from a saved exercise (custom
/// ones included) or straight from the catalog.
struct ExerciseInfo: Identifiable {
    let id: String
    let name: String
    let symbol: String
    let difficulty: String
    let equipment: [Int]
    let muscleGroup: Int

    init(_ exercise: Exercise) {
        id = exercise.id
        name = exercise.displayName
        symbol = exercise.symbol
        difficulty = exercise.displayDifficulty
        equipment = exercise.equipment
        muscleGroup = exercise.muscleGroup
    }

    init(_ definition: GymExerciseDefinition) {
        id = definition.id
        name = NSLocalizedString(definition.name, comment: "Gym exercise name")
        symbol = definition.symbol
        difficulty = DifficultyLevel.name(for: definition.difficultyInt)
        equipment = definition.equipment
        muscleGroup = definition.muscleGroup
    }
}

// MARK: - Sheet

struct ExerciseInfoSheet: View {

    let info: ExerciseInfo

    @Environment(\.dismiss) private var dismiss

    private var guide: ExerciseGuide? { ExerciseGuide.all[info.id] }

    private var demoURL: URL? {
        var components = URLComponents(string: "https://www.youtube.com/results")
        components?.queryItems = [URLQueryItem(
            name: "search_query",
            value: info.name + " " + NSLocalizedString("form", comment: "Exercise demo search: added to the exercise name, e.g. 'Bench Press form'"))]
        return components?.url
    }

    var body: some View {
        NavigationStack {
            StyledForm {
                Section { header }

                if let guide {
                    // Relaxation poses train nothing in particular: no muscles.
                    if !guide.main.isEmpty {
                    Section(NSLocalizedString("Muscles", comment: "Exercise info: section")) {
                        LabeledContent(NSLocalizedString("Main", comment: "Exercise info: main muscles"),
                                       value: guide.main.map(\.displayName).joined(separator: ", "))
                        if !guide.also.isEmpty {
                            LabeledContent(NSLocalizedString("Also", comment: "Exercise info: secondary muscles"),
                                           value: guide.also.map(\.displayName).joined(separator: ", "))
                        }
                    }
                    }

                    Section(NSLocalizedString("How to", comment: "Exercise info: section with form cues")) {
                        ForEach(Array(guide.cues.enumerated()), id: \.offset) { index, cue in
                            HStack(alignment: .firstTextBaseline, spacing: Spacing.m) {
                                Text("\(index + 1)")
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(Theme.accent)
                                    .frame(width: 22, height: 22)
                                    .background(Theme.accentTint, in: Circle())
                                Text(cue)
                            }
                        }
                    }

                    Section(NSLocalizedString("Common mistake", comment: "Exercise info: section")) {
                        Label {
                            Text(guide.mistake)
                        } icon: {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(Theme.warning)
                        }
                    }
                }

                if let demoURL {
                    Section {
                        Link(destination: demoURL) {
                            Label(NSLocalizedString("Watch a demo", comment: "Exercise info: opens a video search"),
                                  systemImage: "play.rectangle.fill")
                                .foregroundStyle(Theme.accent)
                        }
                        .accessibilityIdentifier("exerciseInfo.demo")
                    } footer: {
                        Text(guide == nil
                             ? NSLocalizedString("No tips for this exercise yet. The demo opens a YouTube search for it.", comment: "Exercise info: footer when there's no how-to")
                             : NSLocalizedString("Opens a YouTube search for this exercise.", comment: "Exercise info: demo link footer"))
                    }
                }
            }
            .navigationTitle(info.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(NSLocalizedString("Done", comment: "")) { dismiss() }
                        .bold()
                }
            }
        }
        // Without a how-to there's only the header and the demo link.
        .presentationDetents(guide == nil ? [.medium] : [.large])
    }

    private var header: some View {
        HStack(spacing: Spacing.m) {
            ExerciseSymbolImage(name: info.symbol)
                .frame(width: 30, height: 30)
                .padding(10)
                .background(Theme.accentTint, in: RoundedRectangle(cornerRadius: 12))
            VStack(alignment: .leading, spacing: 2) {
                Text(guide.flatMap { $0.main.isEmpty ? nil : $0.main.map(\.displayName).joined(separator: " · ") }
                     ?? WorkoutCategory.getCategoryName(from: info.muscleGroup))
                    .font(.headline)
                Text(([info.difficulty] + info.equipment.compactMap { Equipment(rawValue: $0)?.displayName })
                    .joined(separator: " · "))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

/// The ⓘ that opens an exercise's info.
struct ExerciseInfoButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "info.circle")
        }
        .accessibilityLabel(Text(NSLocalizedString("Exercise info", comment: "Button: open how to do an exercise")))
    }
}
