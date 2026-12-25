//
//  HistoryImportView.swift
//  TrainingLab
//
//  Copyright © 2026 Justus Besser. All rights reserved.
//
//  What a history file from Strong or Hevy holds, before it's imported:
//  how many workouts are new, and which exercise here each of its names
//  becomes. Names that aren't clearly the same are only suggested; left
//  alone they become the user's own exercises.
//

import SwiftData
import SwiftUI

/// A file read and waiting for the user's go-ahead.
struct PendingImport: Identifiable {
    let id = UUID()
    let file: HistoryImport

    /// Reads the shared file off the main thread: years of training can
    /// take a moment.
    static func read(_ url: URL) async throws -> PendingImport {
        let file = try await Task.detached(priority: .userInitiated) {
            let access = url.startAccessingSecurityScopedResource()
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            let size = (try? url.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0
            guard size <= HistoryImport.maxBytes else { throw HistoryImportError.tooLarge }
            guard let data = try? Data(contentsOf: url) else { throw HistoryImportError.unreadable }
            return try HistoryImport.parse(data)
        }.value
        return PendingImport(file: file)
    }
}

struct HistoryImportView: View {
    let file: HistoryImport

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @State private var unit = SettingsManager.shared.weightUnit
    @State private var names: [HistoryImport.ExerciseName] = []
    @State private var matches: [String: ExerciseNameMatcher.Match] = [:]
    @State private var choices: [String: HistoryImport.Choice] = [:]
    @State private var newWorkouts: Int?
    @State private var picking: HistoryImport.ExerciseName?
    @State private var result: String?

    private var toCheck: [HistoryImport.ExerciseName] { names.filter { !isSame($0) } }
    private var matched: [HistoryImport.ExerciseName] { names.filter(isSame) }

    private func isSame(_ name: HistoryImport.ExerciseName) -> Bool {
        if case .same = matches[name.name] { true } else { false }
    }

    var body: some View {
        NavigationStack {
            StyledList {
                summary
                if file.unit == nil { unitSection }
                if newWorkouts ?? 0 > 0 {
                    if !toCheck.isEmpty { checkSection }
                    if !matched.isEmpty {
                        Section(NSLocalizedString("Matched exercises", comment: "History import: exercises found here")) {
                            ForEach(matched) { row($0) }
                        }
                    }
                }
            }
            .navigationTitle(NSLocalizedString("Import", comment: "History import: title and confirm button"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(NSLocalizedString("Cancel", comment: "")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(NSLocalizedString("Import", comment: "History import: title and confirm button")) { save() }
                        .disabled(newWorkouts ?? 0 == 0)
                        .accessibilityIdentifier("import.save")
                }
            }
        }
        .task { prepare() }
        .sheet(item: $picking) { name in
            ExercisePickerView(mode: .single, title: name.name) { picked in
                guard let exercise = picked.first else { return }
                choices[name.name] = .existing(ExerciseNameMatcher.candidate(for: exercise))
            }
        }
        .alert(NSLocalizedString("Workouts imported", comment: "History import: done"),
               isPresented: Binding(get: { result != nil }, set: { if !$0 { result = nil; dismiss() } })) {
            Button(NSLocalizedString("OK", comment: "")) {}
        } message: {
            Text(result ?? "")
        }
        .interactiveDismissDisabled()
    }

    // MARK: Sections

    private var summary: some View {
        Section {
            LabeledContent(NSLocalizedString("From", comment: "History import: the app the file comes from"), value: file.source.name)
            if let first = file.sessions.first, let last = file.sessions.last {
                LabeledContent(NSLocalizedString("Period", comment: "History import: first to last workout"),
                               value: "\(first.start.formatted(date: .abbreviated, time: .omitted)) – \(last.start.formatted(date: .abbreviated, time: .omitted))")
            }
            if let newWorkouts {
                LabeledContent(NSLocalizedString("New workouts", comment: "History import: number of workouts to add"),
                               value: newWorkouts.formatted())
                    .accessibilityIdentifier("import.new")
                if newWorkouts < file.sessions.count {
                    LabeledContent(NSLocalizedString("Already in your history", comment: "History import: number of workouts skipped"),
                                   value: (file.sessions.count - newWorkouts).formatted())
                }
            }
            if file.skippedRows > 0 {
                LabeledContent(NSLocalizedString("Unreadable rows", comment: "History import: number of lines left out"),
                               value: file.skippedRows.formatted())
            }
        } footer: {
            Text(NSLocalizedString("Importing only adds. Nothing in your history is deleted or changed.", comment: "History import: footer"))
        }
    }

    private var unitSection: some View {
        Section {
            Picker(NSLocalizedString("Weight unit", comment: ""), selection: $unit) {
                ForEach(WeightUnit.allCases) { Text($0.displayName).tag($0) }
            }
            .pickerStyle(.segmented)
        } header: {
            Text(NSLocalizedString("Weight unit", comment: ""))
        } footer: {
            Text(String(format: NSLocalizedString("The file doesn't say which unit its weights are in. Choose the one you used in %@.",
                                                  comment: "History import: weight unit question; %@ is the other app's name"), file.source.name))
        }
    }

    private var suggestions: [(name: String, candidate: ExerciseNameMatcher.Candidate)] {
        toCheck.compactMap { name in
            guard case .own = choices[name.name], case .similar(let candidate) = matches[name.name] else { return nil }
            return (name.name, candidate)
        }
    }

    private var checkSection: some View {
        Section {
            ForEach(toCheck) { row($0) }
            if suggestions.count > 1 {
                Button(NSLocalizedString("Use all suggestions", comment: "History import: take every suggested exercise")) {
                    for suggestion in suggestions { choices[suggestion.name] = .existing(suggestion.candidate) }
                }
                .accessibilityIdentifier("import.useAll")
            }
        } header: {
            Text(NSLocalizedString("Please check", comment: "History import: exercises without a clear match"))
        } footer: {
            Text(NSLocalizedString("These are added as your own exercises. Tap one to use an exercise from the library instead, so its history continues there.",
                                   comment: "History import: footer under the exercises to check"))
        }
    }

    private func row(_ name: HistoryImport.ExerciseName) -> some View {
        Menu {
            if case .similar(let candidate) = matches[name.name] {
                Button(candidate.displayName, systemImage: "sparkles") { choices[name.name] = .existing(candidate) }
            }
            Button(NSLocalizedString("Choose exercise", comment: "History import: pick from the library"),
                   systemImage: "magnifyingglass") { picking = name }
            Button(NSLocalizedString("Keep as my own exercise", comment: "History import: add the exercise under its name"),
                   systemImage: "person") { choices[name.name] = .own(like: matches[name.name]?.candidate) }
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(name.name)
                        .foregroundStyle(Color.themePrimary)
                    detail(name)
                        .font(.subheadline)
                        .foregroundStyle(Color.themeSecondary)
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 8)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.footnote)
                    .foregroundStyle(Color.themeSecondary)
                    .accessibilityHidden(true)
            }
            .contentShape(Rectangle())
        }
        .accessibilityIdentifier("import.exercise")
    }

    @ViewBuilder
    private func detail(_ name: HistoryImport.ExerciseName) -> some View {
        switch choices[name.name] {
        case .existing(let candidate):
            Label(candidate.displayName, systemImage: "arrow.right")
        default:
            VStack(alignment: .leading, spacing: 2) {
                Label(NSLocalizedString("My own exercise", comment: "History import: the exercise is added under its own name"),
                      systemImage: "person")
                if case .similar(let candidate) = matches[name.name] {
                    Text(String(format: NSLocalizedString("Similar: %@", comment: "History import: a suggested exercise"), candidate.displayName))
                }
            }
        }
    }

    // MARK: Actions

    private var history: [HistoryImport.Span] {
        ((try? modelContext.fetch(FetchDescriptor<FinishedWorkout>())) ?? []).map { .init(start: $0.startDate, end: $0.endDate) }
    }

    private func prepare() {
        guard newWorkouts == nil else { return }
        names = file.exerciseNames
        let matcher = ExerciseNameMatcher(exercises: (try? modelContext.fetch(FetchDescriptor<Exercise>())) ?? [])
        for name in names {
            let match = matcher.match(name.name)
            matches[name.name] = match
            if case .same(let candidate) = match {
                choices[name.name] = .existing(candidate)
            } else {
                choices[name.name] = .own(like: match.candidate)
            }
        }
        newWorkouts = file.newSessions(besides: history).count
    }

    private func save() {
        let summary = file.backup(choices: choices, unit: file.unit ?? unit, besides: history).restore(into: modelContext)
        guard modelContext.saveOrAlert("the imported workouts") else {
            modelContext.rollback()
            return
        }
        result = String(format: NSLocalizedString("Added %@.", comment: "Restore backup: what was added (\"12 workouts and 3 plans\")"), summary.text)
        let context = modelContext
        Task { @MainActor in
            await GoalReminderScheduler.shared.refresh(context: context)
            WatchConnectivityManager.shared.sendWorkoutLibrary(context: context)
        }
    }
}
