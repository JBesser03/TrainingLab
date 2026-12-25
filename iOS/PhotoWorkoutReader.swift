//
//  PhotoWorkoutReader.swift
//  TrainingLab
//
//  Copyright © 2026 Justus Besser. All rights reserved.
//
//  Reads a workout off a photo — a gym's whiteboard, a printed plan, a
//  screenshot — with the on-device model (iOS 27: image input, plus Vision's
//  OCR tool on devices). Two steps, because matching ~200 exercise names
//  straight from the image picked wrong ones ("BB Bench Press" → Barbell Row):
//  the model only transcribes the exercise lines, then each line is matched to
//  the catalog by its words, and only a line those don't settle goes back to
//  the model, as text, restricted to the catalog's names.
//

import CoreGraphics
import Foundation
import FoundationModels
import ImageIO
import Vision

@Generable(description: "The exercise lines of a workout shown in an image")
private struct PhotoWorkoutLines {
    @Guide(description: "Each exercise of the workout, in order, as written, without sets, reps or weights. Leave out headings, dates, notes, warm-up and cooldown lines.")
    var exercises: [String]
}

@MainActor
enum PhotoWorkoutReader {

    /// Apple Intelligence with a model that takes images (iOS 27).
    static var isAvailable: Bool {
        guard #available(iOS 27, *), AppleIntelligence.isAvailable else { return false }
        return SystemLanguageModel.default.capabilities.contains(.vision)
    }

    /// The catalog exercises the photo lists, in its order, each once. Empty
    /// when it shows none the app knows.
    @available(iOS 27, *)
    static func exercises(in image: CGImage, catalog: [GymExerciseDefinition]) async throws -> [GymExerciseDefinition] {
        let choices = choices(for: catalog)
        return await exercises(fromLines: try await lines(in: image), choices: choices) { line in
            await modelMatch(line, choices: choices)
        }
    }

    // MARK: Limits

    // A whiteboard workout lists about a dozen exercises. Without limits, a
    // page of text (or an image made to flood the app) meant one model call
    // per line and a workout holding the whole catalog.

    /// The lines of one photo that are read; the rest are dropped.
    static let maxLines = 30
    /// A line is cut to this many characters before it's matched or sent
    /// back to the model.
    static let maxLineLength = 80
    /// The most exercises one photo adds to a workout.
    static let maxExercises = 20

    /// The model's lines, trimmed, cut to `maxLineLength`, empty ones left
    /// out, at most `maxLines`.
    static func usableLines(_ lines: [String]) -> [String] {
        Array(lines.lazy
            .map { String($0.trimmingCharacters(in: .whitespacesAndNewlines).prefix(maxLineLength)) }
            .filter { !$0.isEmpty }
            .prefix(maxLines))
    }

    /// The catalog exercises `lines` name, in order, each once, at most
    /// `maxExercises`. A line the words don't settle goes to `fallback` (the
    /// model); once the workout is full, no more lines are matched.
    static func exercises(fromLines lines: [String], choices: [String: GymExerciseDefinition],
                          fallback: (String) async -> GymExerciseDefinition?) async -> [GymExerciseDefinition] {
        var matched: [GymExerciseDefinition] = []
        var seen = Set<String>()
        for line in usableLines(lines) {
            guard matched.count < maxExercises else { break }
            var exercise = match(line, choices: choices)
            if exercise == nil { exercise = await fallback(line) }
            if let exercise, seen.insert(exercise.id).inserted {
                matched.append(exercise)
            }
        }
        return matched
    }

    // MARK: Reading

    /// Longest side of the image the model gets: plenty for a whiteboard,
    /// and a fraction of a 48 MP photo's memory.
    nonisolated static let maxPixelSize = 2048

    /// The photo upright — as the camera's orientation tag says, which a plain
    /// `UIImage(data:).cgImage` drops, so portrait shots arrived sideways — and
    /// scaled down to `maxPixelSize`. Nil when the data isn't an image.
    nonisolated static func uprightImage(from data: Data, maxPixelSize: Int = maxPixelSize) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }

    /// The exercise lines in the image, as written.
    @available(iOS 27, *)
    private static func lines(in image: CGImage) async throws -> [String] {
        // Vision's OCR tool exists in the device SDK only; in the Simulator
        // the model reads the image by itself.
        #if targetEnvironment(simulator)
        let tools: [any Tool] = []
        #else
        let tools: [any Tool] = [OCRTool()]
        #endif
        let session = LanguageModelSession(
            tools: tools,
            instructions: """
            You read workouts from photos of whiteboards, printed plans and \
            screenshots. Read the text in the image (use the OCR tool when you \
            have it) and list the exercises exactly as written.
            """)
        let prompt = Prompt {
            "List the exercises of the workout in this image."
            Attachment(image)
        }
        let response = try await session.respond(to: prompt, generating: PhotoWorkoutLines.self,
                                                 options: GenerationOptions(samplingMode: .greedy))
        return response.content.exercises
    }

    // MARK: Matching

    /// The names a line may match, each mapped to its exercise: the catalog's
    /// English name and the one in the app's language, so a German whiteboard
    /// ("Bankdrücken") matches as well as an English one.
    static func choices(for catalog: [GymExerciseDefinition]) -> [String: GymExerciseDefinition] {
        var choices: [String: GymExerciseDefinition] = [:]
        for exercise in catalog {
            choices[exercise.name] = choices[exercise.name] ?? exercise
            let localized = NSLocalizedString(exercise.name, comment: "Gym exercise name")
            choices[localized] = choices[localized] ?? exercise
        }
        return choices
    }

    /// Below this word overlap a line isn't taken for an exercise.
    static let minimumOverlap = 0.5

    /// The exercise whose name shares the most words with `line` (Jaccard
    /// overlap of the word sets, at least `minimumOverlap`); ties go to the
    /// shorter, more general name. Nil when nothing is close enough.
    static func match(_ line: String, choices: [String: GymExerciseDefinition]) -> GymExerciseDefinition? {
        let lineWords = Set(words(line))
        guard !lineWords.isEmpty else { return nil }
        var best: (score: Double, length: Int, name: String, exercise: GymExerciseDefinition)?
        for (name, exercise) in choices {
            let nameWords = Set(words(name))
            guard !nameWords.isEmpty else { continue }
            let score = Double(lineWords.intersection(nameWords).count) / Double(lineWords.union(nameWords).count)
            if let current = best {
                let better = score > current.score
                    || (score == current.score && (nameWords.count, name) < (current.length, current.name))
                if better { best = (score, nameWords.count, name, exercise) }
            } else {
                best = (score, nameWords.count, name, exercise)
            }
        }
        guard let best, best.score >= minimumOverlap else { return nil }
        return best.exercise
    }

    /// A line's words for matching: lower-case, gym abbreviations spelled out,
    /// plurals made singular, and sets, reps, loads and times left out
    /// ("BB Bench Press 4x8" → barbell, bench, press).
    static func words(_ text: String) -> [String] {
        let abbreviations = ["bb": ["barbell"], "db": ["dumbbell"], "kb": ["kettlebell"],
                             "ohp": ["overhead", "press"], "rdl": ["romanian", "deadlift"]]
        let ignored: Set<String> = ["x", "reps", "rep", "sets", "set", "kg", "lb", "lbs", "sec", "s", "min",
                                    "amrap", "emom", "rounds", "round", "each", "side", "the", "with", "and"]
        return text.lowercased()
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
            .filter { token in !token.contains(where: \.isNumber) }   // 4x8, 3x45s, 60kg
            .flatMap { abbreviations[$0] ?? [$0] }
            .filter { !ignored.contains($0) }
            .map { token in
                // "curls" → "curl", "ups" → "up"; "press" stays.
                token.count > 2 && token.hasSuffix("s") && !token.hasSuffix("ss") ? String(token.dropLast()) : token
            }
    }

    /// The model's pick for a line the words didn't settle, from the
    /// catalog's names only (as text — far more reliable than from the image).
    private static func modelMatch(_ line: String, choices: [String: GymExerciseDefinition]) async -> GymExerciseDefinition? {
        let schema = DynamicGenerationSchema(
            name: "ExerciseName",
            description: "The exercise from the list that the line names, or Other",
            anyOf: choices.keys.sorted() + ["Other"])
        do {
            let session = LanguageModelSession(instructions: """
                Name the exercise a line of a workout plan refers to, using the \
                closest name from the allowed list. "BB" is barbell, "DB" is \
                dumbbell, "KB" is kettlebell. Answer Other when it isn't an exercise.
                """)
            let response = try await session.respond(to: "Line: \(line)",
                                                     schema: try GenerationSchema(root: schema, dependencies: []),
                                                     options: GenerationOptions(samplingMode: .greedy))
            return choices[try response.content.value(String.self)]
        } catch {
            appLog("Matching a photo line failed: \(error)")
            return nil
        }
    }
}
