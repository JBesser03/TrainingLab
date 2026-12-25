//
//  WorkoutParserEvaluation.swift
//  TrainingLab
//
//  Copyright © 2026 Justus Besser. All rights reserved.
//
//  Fixed sets of "Describe a workout" requests with what each should produce:
//   • `WorkoutParserEvalCase`: whole requests (areas, length, intensity,
//     equipment). Unit tests run the keyword parser against every case on
//     each build; `ModelEvaluationTests` runs the app's parser, on-device
//     model included (opt-in, Evaluations framework).
//   • `WorkoutAreaEvalCase`: unusual and vague wording, scored on the
//     training areas only — where the model has to help.
//
//  Cases compare what the request *does* — which muscle groups get trained,
//  for how long, how hard, with what equipment — not how the parser got
//  there, so "arm day" parsed as focus upperBody or push both pass as long as
//  the targets are arms.
//

#if DEBUG
import Foundation

struct WorkoutParserEvalCase: Identifiable {
    let prompt: String
    let expected: ParsedWorkoutRequest
    var id: String { prompt }

    /// Every piece of equipment, so "no restriction" and "dumbbells only"
    /// produce different allowed sets.
    static let allEquipment = Set(Equipment.allCases.map(\.rawValue))

    /// The parts of a request that change the generated workout.
    struct Outcome: Equatable {
        let groups: Set<Int>
        let durationMinutes: Int?
        let intensity: NLIntensity?
        let equipment: Set<Int>

        init(_ request: ParsedWorkoutRequest) {
            groups = Set(request.targetGroups)
            durationMinutes = request.durationMinutes
            intensity = request.intensity
            equipment = request.allowedEquipment(available: WorkoutParserEvalCase.allEquipment)
        }
    }

    /// Field-by-field comparison; empty when the parse is fully correct.
    func mismatches(in actual: ParsedWorkoutRequest) -> [String] {
        let want = Outcome(expected), got = Outcome(actual)
        var out: [String] = []
        if want.groups != got.groups {
            out.append("muscles \(names(want.groups)) ≠ \(names(got.groups))")
        }
        if want.durationMinutes != got.durationMinutes {
            out.append("duration \(want.durationMinutes.map(String.init) ?? "–") ≠ \(got.durationMinutes.map(String.init) ?? "–")")
        }
        if want.intensity != got.intensity {
            out.append("intensity \(want.intensity.map { "\($0)" } ?? "–") ≠ \(got.intensity.map { "\($0)" } ?? "–")")
        }
        if want.equipment != got.equipment {
            out.append("equipment differs")
        }
        return out
    }

    private func names(_ groups: Set<Int>) -> String {
        groups.compactMap { WorkoutCategory(rawValue: $0).map { "\($0)" } }.sorted().joined(separator: "+")
    }

    private static func request(_ focus: NLFocus, targets: [WorkoutCategory] = [], minutes: Int? = nil,
                                _ intensity: NLIntensity? = nil, bodyweight: Bool = false,
                                excluding: [WorkoutCategory] = [], only: [Equipment] = []) -> ParsedWorkoutRequest {
        ParsedWorkoutRequest(focus: focus,
                             targetMuscles: targets.flatMap { $0 == .cardio ? [$0.rawValue, WorkoutCategory.hiit.rawValue] : [$0.rawValue] },
                             durationMinutes: minutes,
                             intensity: intensity,
                             bodyweightOnly: bodyweight,
                             excluded: Set(excluding.map(\.rawValue)),
                             equipmentOnly: Set(only.map(\.rawValue)))
    }

    static let all: [WorkoutParserEvalCase] = [
        // English
        .init(prompt: "45 min upper body, dumbbells only", expected: request(.upperBody, minutes: 45, only: [.dumbbells])),
        .init(prompt: "quick core session at home", expected: request(.core, targets: [.core], minutes: 20, bodyweight: true)),
        .init(prompt: "hard leg day", expected: request(.legs, targets: [.legs], .hard)),
        .init(prompt: "30 minute full body, no equipment", expected: request(.fullBody, minutes: 30, bodyweight: true)),
        .init(prompt: "arm day", expected: request(.upperBody, targets: [.arms])),
        .init(prompt: "chest and triceps, heavy", expected: request(.push, targets: [.chest, .arms], .hard)),
        .init(prompt: "easy recovery session, 20 minutes", expected: request(.fullBody, minutes: 20, .easy)),
        .init(prompt: "push day without shoulders", expected: request(.push, excluding: [.shoulders])),
        .init(prompt: "upper body but skip arms, one hour", expected: request(.upperBody, minutes: 60, excluding: [.arms])),
        .init(prompt: "just kettlebells, full body, 40 min", expected: request(.fullBody, minutes: 40, only: [.kettlebells])),
        .init(prompt: "back and biceps", expected: request(.pull, targets: [.back, .arms])),
        .init(prompt: "shoulder workout, light", expected: request(.upperBody, targets: [.shoulders], .easy)),
        .init(prompt: "5x5 strength, legs", expected: request(.legs, targets: [.legs])),
        .init(prompt: "hiit 25 min", expected: request(.cardio, targets: [.cardio], minutes: 25)),
        .init(prompt: "pull day with a barbell", expected: request(.pull)),
        .init(prompt: "an hour of full body, intense", expected: request(.fullBody, minutes: 60, .hard)),
        .init(prompt: "3 sets of 10, chest", expected: request(.push, targets: [.chest])),
        .init(prompt: "at home with dumbbells only", expected: request(.fullBody, bodyweight: true, only: [.dumbbells])),
        // German
        .init(prompt: "30 Minuten Ganzkörper ohne Geräte", expected: request(.fullBody, minutes: 30, bodyweight: true)),
        .init(prompt: "Beintraining, hart", expected: request(.legs, targets: [.legs], .hard)),
        .init(prompt: "Schultern und Arme, locker", expected: request(.upperBody, targets: [.shoulders, .arms], .easy)),
        .init(prompt: "Oberkörper nur mit Kurzhanteln, 45 Minuten", expected: request(.upperBody, minutes: 45, only: [.dumbbells])),
        .init(prompt: "Oberkörper nur mit Kurzhanteln", expected: request(.upperBody, only: [.dumbbells])),
        .init(prompt: "kurzes Bauchtraining zu Hause", expected: request(.core, targets: [.core], minutes: 20, bodyweight: true)),
        .init(prompt: "Rücken ohne Bizeps", expected: request(.pull, targets: [.back], excluding: [.arms])),
        .init(prompt: "eine Stunde Push", expected: request(.push, minutes: 60)),
        .init(prompt: "lockeres Cardio, 20 min", expected: request(.cardio, targets: [.cardio], minutes: 20, .easy)),
        .init(prompt: "Brust und Trizeps, schwer", expected: request(.push, targets: [.chest, .arms], .hard)),
        // Spanish (the app's example prompts first)
        .init(prompt: "30 minutos de cuerpo completo, sin material", expected: request(.fullBody, minutes: 30, bodyweight: true)),
        .init(prompt: "45 min de tren superior, solo mancuernas", expected: request(.upperBody, minutes: 45, only: [.dumbbells])),
        .init(prompt: "día de pierna duro", expected: request(.legs, targets: [.legs], .hard)),
        .init(prompt: "sesión rápida de core en casa", expected: request(.core, targets: [.core], minutes: 20, bodyweight: true)),
        .init(prompt: "pecho y tríceps, pesado", expected: request(.push, targets: [.chest, .arms], .hard)),
        .init(prompt: "espalda sin bíceps", expected: request(.pull, targets: [.back], excluding: [.arms])),
        .init(prompt: "una hora de empuje", expected: request(.push, minutes: 60)),
        .init(prompt: "cardio suave, 20 minutos", expected: request(.cardio, targets: [.cardio], minutes: 20, .easy)),
        .init(prompt: "4 series de 12, hombros", expected: request(.upperBody, targets: [.shoulders])),
        // French (the app's example prompts first)
        .init(prompt: "30 minutes corps entier, sans matériel", expected: request(.fullBody, minutes: 30, bodyweight: true)),
        .init(prompt: "45 min haut du corps, haltères uniquement", expected: request(.upperBody, minutes: 45, only: [.dumbbells])),
        .init(prompt: "séance jambes intense", expected: request(.legs, targets: [.legs], .hard)),
        .init(prompt: "séance de gainage rapide à la maison", expected: request(.core, targets: [.core], minutes: 20, bodyweight: true)),
        .init(prompt: "pectoraux et triceps, lourd", expected: request(.push, targets: [.chest, .arms], .hard)),
        .init(prompt: "tirage sans biceps", expected: request(.pull, excluding: [.arms])),
        .init(prompt: "une heure de poussée", expected: request(.push, minutes: 60)),
        .init(prompt: "cardio facile, 20 min", expected: request(.cardio, targets: [.cardio], minutes: 20, .easy))
    ]
}

// MARK: - Training areas

/// A request scored on its training areas only. `required` must all be
/// trained and nothing outside `required` ∪ `allowed`; with `wholeBody`, the
/// request names no area and must stay a whole-body session (4+ groups).
struct WorkoutAreaEvalCase {
    let prompt: String
    var required: Set<WorkoutCategory> = []
    var allowed: Set<WorkoutCategory> = []
    var wholeBody = false

    /// The trained groups, without the "full body" / "upper body" tags.
    static func groups(of request: ParsedWorkoutRequest) -> Set<Int> {
        Set(request.targetGroups).subtracting([WorkoutCategory.fullbody.rawValue, WorkoutCategory.upperbody.rawValue])
    }

    func isMet(by request: ParsedWorkoutRequest) -> Bool {
        let groups = Self.groups(of: request)
        if wholeBody { return groups.count >= 4 }
        let required = Set(required.map(\.rawValue))
        let allowed = required.union(allowed.map(\.rawValue))
        return required.isSubset(of: groups) && groups.isSubset(of: allowed)
    }

    private static func area(_ prompt: String, _ required: Set<WorkoutCategory>,
                             allowed: Set<WorkoutCategory> = []) -> WorkoutAreaEvalCase {
        WorkoutAreaEvalCase(prompt: prompt, required: required, allowed: allowed)
    }
    private static func vague(_ prompt: String) -> WorkoutAreaEvalCase {
        WorkoutAreaEvalCase(prompt: prompt, wholeBody: true)
    }

    /// Wording the parser's prompt was tuned against (2026-11-29).
    static let tuned: [WorkoutAreaEvalCase] = [
        area("something for my booty", [.legs]),
        area("six pack workout", [.core]),
        area("work on my posture", [.back], allowed: [.core, .shoulders]),
        area("Waden und Schienbein", [.legs]),
        area("Training für einen starken Griff", [.arms], allowed: [.back]),
        area("get rid of my love handles", [.core], allowed: [.cardio, .hiit]),
        area("get better at pull-ups", [.back], allowed: [.arms, .shoulders]),
        area("make my delts pop", [.shoulders]),
        area("bigger lats", [.back]),
        area("pump up my pecs", [.chest], allowed: [.arms, .shoulders]),
        area("sleeve-busting guns", [.arms]),
        area("Nacken und Trapez", [.shoulders], allowed: [.back]),
        area("prep for ski season", [.legs], allowed: [.core, .cardio, .hiit]),
        area("Bauch weg", [.core], allowed: [.cardio, .hiit]),
        area("Hintern straffen", [.legs]),
        area("obliques and lower back", [.core], allowed: [.back]),
        vague("easy recovery session"),
        vague("at home with dumbbells only"),
        vague("gym session"),
        vague("surprise me"),
        vague("I only have 20 minutes"),
        vague("Training für heute"),
        vague("something quick before work"),
        vague("nothing too crazy today"),
    ]

    /// Written before any result of the prompt it checks, and never tuned
    /// against: the fair score. Add fresh wording here for each new prompt
    /// change rather than fixing these.
    static let fresh: [WorkoutAreaEvalCase] = [
        area("I want a bigger butt", [.legs]),
        area("abs of steel", [.core]),
        area("toned arms for summer", [.arms], allowed: [.shoulders]),
        area("Oberarme straffen", [.arms], allowed: [.shoulders]),
        area("hammies", [.legs]),
        area("V-taper", [.back], allowed: [.shoulders, .arms, .chest]),
        area("Sixpack bekommen", [.core]),
        area("stronger hips for running", [.legs], allowed: [.core]),
        area("Speckröllchen weg", [.core], allowed: [.cardio, .hiit]),
        area("tree-trunk thighs", [.legs]),
        area("Popo-Training", [.legs]),
        area("rotator cuff work", [.shoulders]),
        vague("just a regular session"),
        vague("kurzes Training"),
        vague("something light, I slept badly"),
        vague("45 minutes, whatever"),
        vague("hotel gym workout"),
        vague("Was Schnelles für zwischendurch"),
    ]
}
#endif
