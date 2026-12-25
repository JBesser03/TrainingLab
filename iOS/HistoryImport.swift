//
//  HistoryImport.swift
//  TrainingLab
//
//  Copyright © 2026 Justus Besser. All rights reserved.
//
//  Reads the workout history other apps export as CSV (Strong and Hevy) and
//  turns it into backup records, so it goes into the store the way a backup
//  does: it adds, and never deletes or overwrites.
//
//  Neither app documents its file. The layouts here come from public
//  exports and other apps' importers (checked December 2026):
//
//    Strong, current  ";"  Workout #;Date;Workout Name;Duration (sec);Exercise Name;Set Order;
//                          Weight (kg);Reps;RPE;Distance (meters);Seconds;Notes;Workout Notes
//    Strong, older    ","  Date,Workout Name,Duration,Exercise Name,Set Order,Weight,Reps,
//                          Distance,Seconds,Notes,Workout Notes,RPE      (no unit in the file)
//    Hevy             ","  title,start_time,end_time,description,exercise_title,superset_id,
//                          exercise_notes,set_index,set_type,weight_kg,reps,distance_km,
//                          duration_seconds,rpe
//
//  Columns are found by name, in any order, with the unit read from the
//  name; anything missing is left out. Both apps write local time.
//

import CryptoKit
import Foundation
import HealthKit

enum HistoryImportError: Error, Equatable {
    case notRecognized, tooLarge, unreadable, empty

    var message: String {
        switch self {
        case .notRecognized:
            NSLocalizedString("This isn't a workout export from Strong or Hevy. Export your workouts there as a CSV file.",
                              comment: "History import: wrong file")
        case .tooLarge:
            NSLocalizedString("This file is too large to import.", comment: "History import: file too large")
        case .unreadable:
            NSLocalizedString("The file couldn't be read.", comment: "Restore backup: file can't be opened")
        case .empty:
            NSLocalizedString("There are no workouts in this file.", comment: "History import: nothing in the file")
        }
    }
}

struct HistoryImport: Equatable, Sendable {
    enum Source: String, Sendable {
        case strong, hevy
        var name: String { self == .strong ? "Strong" : "Hevy" }
    }

    struct LoggedSet: Equatable, Sendable {
        /// In the import's `unit`.
        var weight: Double
        var reps: Int
        var detail: SetDetail
    }

    struct LoggedExercise: Equatable, Sendable {
        let name: String
        var sets: [LoggedSet] = []
        var notes: [String] = []
        var meters = 0.0
    }

    struct Session: Equatable, Sendable {
        let id: String
        let name: String
        let start: Date
        var end: Date
        var note: String
        var exercises: [LoggedExercise] = []
    }

    /// One exercise name of the file and how often it was done.
    struct ExerciseName: Equatable, Sendable, Identifiable {
        let name: String
        var sets = 0
        var usesWeight = false
        var usesReps = false
        var id: String { name }
    }

    let source: Source
    /// The weights' unit; nil when the file doesn't say and has weights.
    let unit: WeightUnit?
    let sessions: [Session]
    /// Rows left out because their date couldn't be read.
    let skippedRows: Int

    /// Most used first.
    var exerciseNames: [ExerciseName] {
        var names: [String: ExerciseName] = [:]
        for exercise in sessions.flatMap(\.exercises) {
            var entry = names[exercise.name] ?? ExerciseName(name: exercise.name)
            entry.sets += exercise.sets.count
            entry.usesWeight = entry.usesWeight || exercise.sets.contains { $0.weight > 0 }
            entry.usesReps = entry.usesReps || exercise.sets.contains { $0.reps > 0 }
            names[exercise.name] = entry
        }
        return names.values.sorted { ($1.sets, $0.name) < ($0.sets, $1.name) }
    }

    /// Ids of imported records start with this.
    static let idPrefix = "import-"

    static func id(_ parts: String...) -> String {
        let digest = SHA256.hash(data: Data(parts.joined(separator: "\u{1F}").utf8))
        return idPrefix + digest.prefix(12).map { String(format: "%02x", $0) }.joined()
    }

    /// The id of the exercise made for a name nothing here matches: the same
    /// from both apps and in every import.
    static func ownExerciseID(_ name: String) -> String {
        id("exercise", name.trimmingCharacters(in: .whitespaces).lowercased())
    }
}

// MARK: - Reading

extension HistoryImport {
    /// Far above any real export: ten years of training are a few MB.
    static let maxBytes = 50 * 1024 * 1024

    static func parse(_ data: Data, maxBytes: Int = maxBytes, timeZone: TimeZone = .current) throws -> HistoryImport {
        guard data.count <= maxBytes else { throw HistoryImportError.tooLarge }
        guard let text = text(of: data) else { throw HistoryImportError.unreadable }
        var rows = CSV.rows(text)
        // Hevy shares an empty file, without column names, when it has nothing
        // to export.
        guard !rows.isEmpty else { throw HistoryImportError.empty }
        let names = rows.removeFirst()
        // Strong names its columns in the app's language; their order stays.
        let header = Header(names, order: Header.strongOrder(names, firstRow: rows.first ?? []))
        var dates = DateReader(timeZone: timeZone)

        let source: Source
        if header.has("exercise name"), header.has("set order"), header.has("date") {
            source = .strong
        } else if header.has("exercise_title"), header.has("start_time") {
            source = .hevy
        } else {
            throw HistoryImportError.notRecognized
        }

        var order: [String] = []
        var sessions: [String: Session] = [:]
        var skipped = 0
        var hasWeights = false
        let fileUnit = header.weightUnit
        let rowUnits = header.has("weight unit")

        for row in rows where row.contains(where: { !$0.isEmpty }) {
            let cell = { (name: String) in header.value(name, in: row) }
            let isStrong = source == .strong
            let exerciseName = cell(isStrong ? "exercise name" : "exercise_title")
            let marker = cell(isStrong ? "set order" : "set_type").lowercased()
            if marker == "rest timer" { continue }
            let startText = cell(isStrong ? "date" : "start_time")
            guard let start = dates.date(startText) else { skipped += 1; continue }
            let title = cell(isStrong ? "workout name" : "title")

            // From the text, not the date: the same file gives the same ids
            // in every time zone.
            let id = Self.id(source.rawValue, startText, title)
            if sessions[id] == nil {
                order.append(id)
                let end = isStrong ? duration(cell("duration")).map { start.addingTimeInterval($0) }
                                   : dates.date(cell("end_time"))
                sessions[id] = Session(id: id, name: title.isEmpty ? source.name : title, start: start, end: end ?? start,
                                       note: cell(isStrong ? "workout notes" : "description"))
            }
            guard !exerciseName.isEmpty else { continue }

            var index = sessions[id]!.exercises.firstIndex { $0.name == exerciseName }
            if index == nil {
                sessions[id]!.exercises.append(LoggedExercise(name: exerciseName))
                index = sessions[id]!.exercises.count - 1
            }
            let note = cell(isStrong ? "notes" : "exercise_notes")
            if !note.isEmpty, !sessions[id]!.exercises[index!].notes.contains(note) {
                sessions[id]!.exercises[index!].notes.append(note)
            }
            if marker == "note" { continue }
            // "Rest Timer" and "Note" in another language: sets are numbered,
            // or marked with a letter.
            if isStrong, marker.count > 2, Int(marker) == nil, !["warmup", "warm-up", "dropset", "drop", "failure"].contains(marker) { continue }

            var weight = min(max(number(cell("weight")) ?? 0, 0), 2_000)
            if rowUnits, weight > 0 {
                // A unit on each row: kept in kilograms, as rows could differ.
                weight = (WeightUnit(label: cell("weight unit")) ?? .kilograms).toKilograms(weight)
            }
            let reps = Int(min(max(number(cell("reps")) ?? 0, 0), 1_000))
            let seconds = Int(min(max(number(cell(isStrong ? "seconds" : "duration_seconds")) ?? 0, 0), 86_400))
            let meters = max(number(cell("distance")) ?? 0, 0) * (header.metersPerDistance ?? 0)
            // A set that was planned but not done.
            guard weight > 0 || reps > 0 || seconds > 0 || meters > 0 else { continue }

            var detail = SetDetail()
            switch marker {
            case "w", "warmup", "warm-up": detail.kind = .warmup
            case "d", "dropset", "drop":   detail.kind = .drop
            // Taken to failure: nothing was left.
            case "f", "failure":           detail.repsInReserve = 0
            default: break
            }
            // RPE 8 is two reps left; half steps round down. Below 5 it says
            // how easy a set was, not how many reps were left.
            if detail.repsInReserve == nil, reps > 0, let rpe = number(cell("rpe")), (5...10).contains(rpe) {
                detail.repsInReserve = Int(10 - rpe)
            }
            if reps == 0, seconds > 0 { detail.seconds = seconds }
            if weight > 0 { hasWeights = true }
            sessions[id]!.exercises[index!].sets.append(LoggedSet(weight: weight, reps: reps, detail: detail))
            sessions[id]!.exercises[index!].meters += meters
        }

        let finished = order.compactMap { id -> Session? in
            guard var session = sessions[id] else { return nil }
            session.exercises.removeAll { $0.sets.isEmpty }
            guard !session.exercises.isEmpty else { return nil }
            // No length, or a workout someone forgot to end: about 2.5
            // minutes a set, with its rest.
            let length = session.end.timeIntervalSince(session.start)
            if length <= 0 || length > 8 * 3600 {
                let sets = session.exercises.reduce(0) { $0 + $1.sets.count }
                session.end = session.start.addingTimeInterval(max(Double(sets) * 150, 300))
            }
            return session
        }
        guard !finished.isEmpty else {
            throw skipped > 0 ? HistoryImportError.unreadable : HistoryImportError.empty
        }
        return HistoryImport(source: source,
                             unit: rowUnits || !hasWeights ? .kilograms : fileUnit,
                             sessions: finished.sorted { $0.start < $1.start },
                             skippedRows: skipped)
    }

    /// UTF-8, or what a spreadsheet may have saved it as.
    private static func text(of data: Data) -> String? {
        if data.starts(with: [0xFF, 0xFE]) || data.starts(with: [0xFE, 0xFF]) {
            return String(data: data, encoding: .utf16)
        }
        return String(data: data, encoding: .utf8) ?? String(data: data, encoding: .windowsCP1252)
    }

    /// "82.5" or "82,5"; with both signs, the last one is the decimal point.
    static func number(_ text: String) -> Double? {
        var text = text.trimmingCharacters(in: .whitespaces)
        if let comma = text.lastIndex(of: ",") {
            if let point = text.lastIndex(of: "."), point > comma {
                text.removeAll { $0 == "," }
            } else {
                text.removeAll { $0 == "." }
                text = text.replacingOccurrences(of: ",", with: ".")
            }
        }
        guard let value = Double(text), value.isFinite else { return nil }
        return value
    }

    /// "4419" (seconds), "1h 8m", "38min" or "45s".
    static func duration(_ text: String) -> TimeInterval? {
        if let seconds = number(text) { return seconds }
        var total = 0.0
        for match in text.lowercased().matches(of: /(\d+)\s*(h|m|s)/) {
            let value = Double(match.1) ?? 0
            total += value * (match.2 == "h" ? 3600 : match.2 == "m" ? 60 : 1)
        }
        return total > 0 ? total : nil
    }
}

/// The columns by name, without their unit: "Weight (kg)" and "weight_kg"
/// are both `weight`.
private struct Header {
    private var columns: [String: Int] = [:]
    private var units: [String: String] = [:]

    /// Strong's layouts, for a file whose names are in another language.
    private static let strongLayouts: [[String]] = {
        let start = ["date", "workout name", "duration", "exercise name", "set order", "weight", "reps", "distance", "seconds"]
        return [
            start + ["rpe"],
            start + ["notes", "workout notes", "rpe"],
            ["workout #", "date", "workout name", "duration", "exercise name", "set order", "weight", "reps", "rpe",
             "distance", "seconds", "notes", "workout notes"]
        ]
    }()

    /// The columns by position when the names aren't English but the file is
    /// built like Strong's: as many columns, with a time, a set and numbers
    /// where they belong. Nil for anything else.
    static func strongOrder(_ names: [String], firstRow row: [String]) -> [String]? {
        let known = Header(names)
        guard !known.has("exercise name"), !known.has("exercise_title"), row.count == names.count,
              let layout = strongLayouts.first(where: { $0.count == names.count }) else { return nil }
        func cell(_ name: String) -> String { layout.firstIndex(of: name).map { row[$0] } ?? "" }
        func isNumber(_ text: String) -> Bool { text.isEmpty || HistoryImport.number(text) != nil }
        guard cell("date").wholeMatch(of: /\d{4}-\d\d-\d\d \d\d:\d\d(:\d\d)?/) != nil,
              !cell("exercise name").isEmpty, !cell("set order").isEmpty,
              ["weight", "reps", "distance", "seconds", "rpe"].allSatisfy({ isNumber(cell($0)) }) else { return nil }
        return layout
    }

    /// `order`: the names to use instead, column by column. The unit still
    /// comes from the file's own ("Gewicht (kg)").
    init(_ names: [String], order: [String]? = nil) {
        for (index, raw) in names.enumerated() {
            var name = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if let match = name.wholeMatch(of: /(.+?)\s*\(([^)]*)\)/) {
                units[String(match.1)] = String(match.2)
                name = String(match.1)
            } else if let match = name.wholeMatch(of: /(weight|distance)_(.+)/) {
                units[String(match.1)] = String(match.2)
                name = String(match.1)
            }
            if let order {
                units[order[index]] = units[name]
                name = order[index]
            }
            // "Workout Duration" is "Duration" in one layout.
            if name == "workout duration" { name = "duration" }
            if columns[name] == nil { columns[name] = index }
        }
    }

    func has(_ name: String) -> Bool { columns[name] != nil }

    func value(_ name: String, in row: [String]) -> String {
        guard let index = columns[name], index < row.count else { return "" }
        return row[index].trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var weightUnit: WeightUnit? { units["weight"].flatMap(WeightUnit.init(label:)) }

    /// Nil when the file doesn't say what its distances are in.
    var metersPerDistance: Double? {
        switch units["distance"] {
        case "m", "meters", "metres":     1
        case "km", "kilometers":          1_000
        case "mi", "miles":               1_609.344
        case "yd", "yards":               0.9144
        default:                          nil
        }
    }
}

extension WeightUnit {
    /// The unit a file names: "kg", "lbs", "pounds".
    init?(label: String) {
        switch label.trimmingCharacters(in: .whitespaces).lowercased() {
        case "kg", "kgs", "kilograms": self = .kilograms
        case "lb", "lbs", "pounds":    self = .pounds
        default: return nil
        }
    }
}

/// Reads the dates of an export: "2026-03-02 17:44:10" (Strong), "29 May
/// 2026, 16:26" (Hevy, its month in the app's language), or ISO 8601.
private struct DateReader {
    private var formatters: [DateFormatter]
    /// Every row of a session repeats its dates.
    private var known: [String: Date?] = [:]

    init(timeZone: TimeZone) {
        func formatter(_ format: String, _ locale: String) -> DateFormatter {
            let formatter = DateFormatter()
            formatter.calendar = Calendar(identifier: .gregorian)
            formatter.locale = Locale(identifier: locale)
            formatter.timeZone = timeZone
            formatter.isLenient = false
            formatter.dateFormat = format
            return formatter
        }
        formatters = ["yyyy-MM-dd HH:mm:ss", "yyyy-MM-dd HH:mm", "yyyy-MM-dd'T'HH:mm:ssXXX", "yyyy-MM-dd'T'HH:mm:ss",
                      "d MMM yyyy, h:mm a", "MMM d, yyyy, h:mm a", "MMM d, yyyy, HH:mm"].map { formatter($0, "en_US_POSIX") }
        for locale in ["en_US_POSIX", "en_GB", "de_DE", "es_ES", "fr_FR"] {
            formatters += ["d MMM yyyy, HH:mm", "d. MMM yyyy, HH:mm", "d MMMM yyyy, HH:mm"].map { formatter($0, locale) }
        }
    }

    mutating func date(_ text: String) -> Date? {
        if let date = known[text] { return date }
        let found = parse(text) ?? parse(Self.plainMonth(text))
        known[text] = .some(found)
        return found
    }

    /// Month names the formatters don't know: "Mär" and "Mrz" for "März",
    /// and a dot after any of them ("Jul.").
    private static func plainMonth(_ text: String) -> String {
        text.replacing(/(\p{L})\./) { String($0.1) }
            .replacing(/\b(mär|mrz)\b/.ignoresCase(), with: "März")
    }

    private mutating func parse(_ text: String) -> Date? {
        var found: Date?
        for (index, formatter) in formatters.enumerated() {
            guard let date = formatter.date(from: text) else { continue }
            found = date
            // The rest of the file is written the same way.
            if index > 0 { formatters.swapAt(0, index) }
            break
        }
        return found
    }
}

/// RFC 4180 with the delimiter taken from the header line. Works on bytes:
/// quotes, delimiters and line ends are single ones in UTF-8, and a long
/// history is read in a moment.
enum CSV {
    static func rows(_ text: String) -> [[String]] {
        var bytes = Array(text.utf8)
        if bytes.starts(with: [0xEF, 0xBB, 0xBF]) { bytes.removeFirst(3) }
        let quote = UInt8(ascii: "\""), cr = UInt8(ascii: "\r"), lf = UInt8(ascii: "\n")
        let headerLine = bytes.prefix { $0 != lf && $0 != cr }
        let delimiter = [UInt8(ascii: ","), UInt8(ascii: ";"), UInt8(ascii: "\t")]
            .max { a, b in headerLine.count { $0 == a } < headerLine.count { $0 == b } }!

        var rows: [[String]] = []
        var row: [String] = []
        var field: [UInt8] = []
        var quoted = false
        func endField() {
            row.append(String(decoding: field, as: UTF8.self))
            field.removeAll(keepingCapacity: true)
        }
        func endRow() {
            endField()
            if row.count > 1 || !row[0].isEmpty { rows.append(row) }
            row.removeAll(keepingCapacity: true)
        }
        var i = 0
        while i < bytes.count {
            let byte = bytes[i]
            if quoted {
                if byte != quote {
                    field.append(byte)
                } else if i + 1 < bytes.count, bytes[i + 1] == quote {
                    field.append(quote)
                    i += 1
                } else {
                    quoted = false
                }
            } else if byte == quote, field.isEmpty {
                quoted = true
            } else if byte == delimiter {
                endField()
            } else if byte == lf || byte == cr {
                endRow()
            } else {
                field.append(byte)
            }
            i += 1
        }
        if !field.isEmpty || !row.isEmpty { endRow() }
        return rows
    }
}

// MARK: - Matching exercises

/// Finds the exercise here that a name from another app means.
@MainActor
struct ExerciseNameMatcher {
    struct Candidate: Equatable {
        let id: String
        let name: String
        let displayName: String
        let equipment: Set<Int>
        let muscleGroup: Int
        let symbol: String
    }

    enum Match: Equatable {
        /// The same exercise: taken without asking.
        case same(Candidate)
        /// Close, and maybe not the same: only offered.
        case similar(Candidate)
        case none

        var candidate: Candidate? {
            switch self {
            case .same(let candidate), .similar(let candidate): candidate
            case .none: nil
            }
        }
    }

    private let candidates: [(candidate: Candidate, words: [Set<String>])]
    private let byID: [String: Candidate]
    private let byText: [String: Candidate]

    init(_ library: [Candidate]) {
        // Built-in exercises first, so they win a tie.
        let sorted = library.filter { !$0.name.trimmingCharacters(in: .whitespaces).isEmpty }
            .sorted { ($0.id.hasPrefix("seed-") ? 0 : 1, $0.name, $0.id) < ($1.id.hasPrefix("seed-") ? 0 : 1, $1.name, $1.id) }
        candidates = sorted.map { ($0, [Self.words($0.name), Self.words($0.displayName)]) }
        byID = Dictionary(sorted.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        byText = Dictionary(sorted.flatMap { [($0.name.lowercased(), $0), ($0.displayName.lowercased(), $0)] },
                            uniquingKeysWith: { first, _ in first })
    }

    init(exercises: [Exercise]) {
        self.init(exercises.map(Self.candidate))
    }

    static func candidate(for exercise: Exercise) -> Candidate {
        Candidate(id: exercise.id, name: exercise.name, displayName: exercise.displayName,
                  equipment: Set(exercise.equipment), muscleGroup: exercise.muscleGroup, symbol: exercise.symbol)
    }

    func match(_ name: String) -> Match {
        let text = name.trimmingCharacters(in: .whitespaces).lowercased()
        if let exact = byText[text] { return .same(exact) }
        // Imported before, kept as the user's own, and renamed since.
        if let own = byID[HistoryImport.ownExerciseID(name)] { return .same(own) }

        // A name with a machine number or an @ is the user's own wording:
        // their "G80 Bench Press (@Machine)" isn't silently the plain one.
        let isStandard = !text.contains("@") && !text.contains(where: \.isNumber)
        let words = Self.words(name)
        guard !words.isEmpty else { return .none }
        let tools = Self.equipment(in: name)
        let base = Self.words(name.replacing(/\([^)]*\)/, with: ""))
        if isStandard {
            if let id = Self.aliases[words], let known = byID[id] { return .same(known) }
            for (candidate, names) in candidates {
                if names.contains(words) { return .same(candidate) }
                if let tools, names.contains(base), Self.fits(candidate, tools) { return .same(candidate) }
            }
        }

        // The name with and without what's in its brackets.
        let readings = [words, base, base.union(Self.toolWords.filter { name.lowercased().contains($0) })]
        var best: (score: Double, candidate: Candidate)?
        for (candidate, names) in candidates {
            if let tools, !Self.fits(candidate, tools) { continue }
            for other in names where !other.isEmpty {
                let score = readings.map { Double($0.intersection(other).count) / Double(max($0.union(other).count, 1)) }.max() ?? 0
                if score >= PhotoWorkoutReader.minimumOverlap, score > best?.score ?? 0 { best = (score, candidate) }
            }
        }
        return best.map { .similar($0.candidate) } ?? .none
    }

    private static let toolWords = ["barbell", "dumbbell", "kettlebell", "cable", "machine", "smith"]

    private static func words(_ text: String) -> Set<String> { Set(PhotoWorkoutReader.words(text)) }

    private static func fits(_ candidate: Candidate, _ tools: Set<Int>) -> Bool {
        tools.isEmpty ? candidate.equipment.isDisjoint(with: Exercise.loadingEquipment)
                      : !candidate.equipment.isDisjoint(with: tools)
    }

    /// The equipment a name mentions, as `Equipment` raw values; empty for
    /// "(Bodyweight)", nil when it says nothing.
    nonisolated static func equipment(in name: String) -> Set<Int>? {
        let text = name.lowercased()
        if text.contains("bodyweight") { return [] }
        if text.contains("smith") { return [Equipment.smithMaschine.rawValue] }
        let tools: [(String, [Equipment])] = [
            ("barbell", [.barbells, .ezBar]), ("langhantel", [.barbells, .ezBar]),
            ("dumbbell", [.dumbbells]), ("kurzhantel", [.dumbbells]), ("kettlebell", [.kettlebells]),
            ("cable", [.cableMaschine]), ("kabel", [.cableMaschine]), ("band", [.resistanceBands]),
            ("machine", [.cableMaschine, .legPressMaschine]), ("maschine", [.cableMaschine, .legPressMaschine])
        ]
        let found = tools.filter { text.contains($0.0) }.flatMap(\.1).map(\.rawValue)
        return found.isEmpty ? nil : Set(found)
    }

    /// Names Strong and Hevy use for a built-in exercise called something
    /// else here.
    static let aliasNames: [(String, String)] = [
        ("Squat (Barbell)", "back-squat"), ("Squat (Bodyweight)", "squats"),
        ("Bent Over Row (Barbell)", "barbell-row"), ("Bent Over Row (Dumbbell)", "dumbbell-row"),
        ("Bent Over One Arm Row (Dumbbell)", "dumbbell-row"),
        ("Strict Military Press (Barbell)", "overhead-press"), ("Standing Military Press (Barbell)", "overhead-press"),
        ("Overhead Press (Dumbbell)", "shoulder-press"), ("Seated Overhead Press (Dumbbell)", "shoulder-press"),
        ("Seated Shoulder Press (Dumbbell)", "shoulder-press"),
        ("Seated Shoulder Press (Machine)", "machine-shoulder-press"),
        ("Bicep Curl (Barbell)", "barbell-curl"), ("Bicep Curl (Cable)", "cable-curl"),
        ("Incline Bench Press (Dumbbell)", "incline-dumbbell-press"), ("Incline Curl (Dumbbell)", "incline-dumbbell-curl"),
        ("Push Up", "pushups"), ("Sit Up", "situps"), ("Triceps Dip", "dips"),
        ("Triceps Pushdown (Cable - Straight Bar)", "tricep-pushdown"), ("Triceps Rope Pushdown", "tricep-pushdown"),
        ("Skullcrusher (Barbell)", "skullcrushers"), ("Skullcrusher (Dumbbell)", "skullcrushers"),
        ("Chest Fly", "dumbbell-fly"), ("Chest Fly (Dumbbell)", "dumbbell-fly"),
        ("Chest Fly (Machine)", "pec-deck"), ("Butterfly (Pec Deck)", "pec-deck"), ("Pec Deck (Machine)", "pec-deck"),
        ("Seated Leg Curl (Machine)", "leg-curl"), ("Lying Leg Curl (Machine)", "leg-curl"),
        ("Leg Press Horizontal (Machine)", "leg-press"), ("Lunge (Bodyweight)", "lunges"), ("Lunge (Dumbbell)", "lunges"),
        ("Reverse Fly (Dumbbell)", "rear-delt-fly"), ("Rear Delt Reverse Fly (Dumbbell)", "rear-delt-fly"),
        ("Reverse Fly (Machine)", "reverse-pec-deck"), ("Rear Delt Reverse Fly (Machine)", "reverse-pec-deck"),
        ("Shrug (Barbell)", "shrugs"), ("Shrug (Dumbbell)", "shrugs"),
        ("Hip Adductor (Machine)", "hip-adduction"), ("Hip Abductor (Machine)", "hip-abduction"),
        ("Ab Wheel", "ab-wheel-rollout"), ("Running (Treadmill)", "treadmill-run"), ("Treadmill", "treadmill-run"),
        ("Cycling (Indoor)", "cycling"), ("Rowing (Machine)", "rowing"), ("Elliptical Machine", "elliptical"),
        ("Elliptical Trainer", "elliptical"), ("Stair Machine", "stair-climber"), ("Walking", "walking")
    ]

    private static let aliases: [Set<String>: String] =
        Dictionary(aliasNames.map { (words($0.0), "seed-exercise-" + $0.1) }, uniquingKeysWith: { first, _ in first })
}

// MARK: - Turning it into records

extension HistoryImport {
    /// What an exercise name of the file becomes.
    enum Choice: Equatable {
        case existing(ExerciseNameMatcher.Candidate)
        /// Kept as the user's own exercise; a similar one gives its muscle
        /// group and symbol.
        case own(like: ExerciseNameMatcher.Candidate?)
    }

    /// When a workout already in the history took place.
    struct Span: Equatable, Sendable {
        let start: Date
        let end: Date
    }

    /// The sessions the history doesn't have yet. By time and not only by
    /// id: Hevy can import from Strong, so both files may hold a workout.
    func newSessions(besides history: [Span]) -> [Session] {
        var spans = history.sorted { $0.start < $1.start }
        return sessions.filter { session in
            let isKnown = spans.contains { span in
                abs(span.start.timeIntervalSince(session.start)) < 60
                    || TrainingLoad.overlapsMostly(span.start, span.end, session.start, session.end)
            }
            if !isKnown { spans.append(Span(start: session.start, end: session.end)) }
            return !isKnown
        }
    }

    /// The new sessions and the exercises they need, as a backup to restore.
    @MainActor
    func backup(choices: [String: Choice], unit: WeightUnit, besides history: [Span], now: Date = .now) -> TrainingLabBackup {
        let names = Dictionary(exerciseNames.map { ($0.name, $0) }, uniquingKeysWith: { first, _ in first })
        var own: [String: ExerciseRecord] = [:]
        let records = newSessions(besides: history).map { session -> SessionRecord in
            var record = SessionRecord(id: session.id, name: session.name, startDate: session.start, endDate: session.end,
                                       duration: session.end.timeIntervalSince(session.start))
            record.log.sessionNote = session.note
            var groups: [Int] = []
            var meters = 0.0
            for exercise in session.exercises {
                let id: String
                switch choices[exercise.name] ?? .own(like: nil) {
                case .existing(let candidate):
                    id = candidate.id
                    groups.append(candidate.muscleGroup)
                case .own(let similar):
                    let made = own[Self.ownExerciseID(exercise.name)]
                        ?? Self.ownExercise(names[exercise.name] ?? ExerciseName(name: exercise.name), like: similar)
                    own[made.id] = made
                    id = made.id
                    groups.append(made.muscleGroup)
                }
                // Two names may be given the same exercise: its sets go on.
                if !record.exerciseIDs.contains(id) { record.exerciseIDs.append(id) }
                record.setWeights[id, default: []] += exercise.sets.map { unit.toKilograms($0.weight) }
                record.setReps[id, default: []] += exercise.sets.map(\.reps)
                record.log.setDetails[id, default: []] += exercise.sets.map(\.detail)
                let notes = ([record.log.exerciseNotes[id]].compactMap { $0 } + exercise.notes)
                if !notes.isEmpty { record.log.exerciseNotes[id] = notes.joined(separator: "\n") }
                meters += exercise.meters
            }
            record.muscleGroup = Self.muscleGroup(of: groups)
            let sport = Self.sport(record.exerciseIDs, meters: meters)
            record.activityType = Int((sport?.type ?? .traditionalStrengthTraining).rawValue)
            record.additionalData = sport?.data ?? .none
            return record
        }
        return TrainingLabBackup(createdAt: now, appVersion: "", exercises: own.values.sorted { $0.id < $1.id },
                                 workouts: [], plans: [], history: records, settings: nil)
    }

    private static func ownExercise(_ name: ExerciseName, like similar: ExerciseNameMatcher.Candidate?) -> ExerciseRecord {
        var record = ExerciseRecord(id: ownExerciseID(name.name), name: name.name)
        record.muscleGroup = similar?.muscleGroup ?? guessedMuscleGroup(name.name)
        record.symbol = similar?.symbol ?? ""
        record.repCount = name.usesReps ? 10 : 0
        if let tools = ExerciseNameMatcher.equipment(in: name.name) {
            // "Machine" and "barbell" stand for two kinds; the first is enough.
            record.equipment = tools.min().map { [$0] } ?? []
        } else if let similar {
            record.equipment = similar.equipment.sorted()
        } else if name.usesWeight {
            // Without any, its weight would count as added to the body's.
            record.equipment = [Equipment.cableMaschine.rawValue]
        }
        return record
    }

    /// The muscle group from the words of a name, so its sets still count
    /// for something in Progress.
    static func guessedMuscleGroup(_ name: String) -> Int {
        let text = name.lowercased()
        let groups: [(WorkoutCategory, [String])] = [
            (.legs, ["squat", "leg", "lunge", "calf", "glute", "hip", "bein", "waden"]),
            (.core, ["crunch", "plank", "ab ", "abs", "sit up", "bauch"]),
            (.arms, ["curl", "tricep", "bicep", "skull", "trizeps", "bizeps"]),
            (.shoulders, ["shoulder", "lateral raise", "front raise", "overhead", "military", "delt", "schulter", "seitheben"]),
            (.back, ["row", "pulldown", "pull up", "pull-up", "chin", "deadlift", "lat ", "shrug", "rudern", "latzug", "rücken"]),
            (.chest, ["bench", "chest", "fly", "dip", "push up", "push-up", "pec", "brust", "bankdrücken"])
        ]
        // Short words only where a word starts: "machine" isn't a chin-up.
        let words = " " + text.map { $0.isLetter || $0 == "-" ? String($0) : " " }.joined()
        return (groups.first { $0.1.contains { words.contains($0.count < 5 ? " " + $0 : $0) } }?.0 ?? .undefined).rawValue
    }

    private static func muscleGroup(of groups: [Int]) -> Int {
        let distinct = Set(groups).subtracting([WorkoutCategory.undefined.rawValue])
        if distinct.count <= 1 { return distinct.first ?? WorkoutCategory.undefined.rawValue }
        return (distinct.contains(WorkoutCategory.legs.rawValue) ? WorkoutCategory.fullbody : .upperbody).rawValue
    }

    /// A workout of nothing but one endurance sport is one, with its
    /// distance, so it counts toward that sport's goal.
    private static func sport(_ exerciseIDs: [String], meters: Double) -> (type: HKWorkoutActivityType, data: WorkoutAdditionalData)? {
        guard exerciseIDs.count == 1, exerciseIDs[0].hasPrefix("seed-exercise-") else { return nil }
        let km = (meters / 10).rounded() / 100
        let some = meters > 0
        switch exerciseIDs[0].dropFirst("seed-exercise-".count) {
        case "running", "treadmill-run":
            return (.running, some ? .running(distance: km) : .none)
        case "cycling":       return (.cycling, some ? .cycling(distance: km) : .none)
        case "rowing":        return (.rowing, some ? .rowing(distance: km) : .none)
        case "swimming":      return (.swimming, some ? .swimming(swimmingDistance: meters) : .none)
        case "walking": return (.walking, some ? .walking(distance: km, steps: 0) : .none)
        case "elliptical":    return (.elliptical, .none)
        case "stair-climber": return (.stairClimbing, .none)
        default:              return nil
        }
    }
}
