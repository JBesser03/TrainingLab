//
//  SettingsView.swift
//  Workout in CoreData
//
//  Created by Justus Besser on 26.12.21.
//

import SwiftUI
import HealthKit
import SwiftData
import UniformTypeIdentifiers

struct SettingsView: View {

    @StateObject private var settings = SettingsManager.shared

    @EnvironmentObject private var healthManager: HealthKitManager

    @State private var showGymEquipmentPicker = false
    @State private var showDisclaimer = false

    @Environment(\.modelContext) private var modelContext
    @State private var showRestoreConfirm = false
    @State private var showDeleteCustomConfirm = false

    @StateObject private var watchConnectivity = WatchConnectivityManager.shared
    @State private var pingResult: String = "—"
    @State private var pingInFlight = false

    /// Apple Health's latest body weight; it wins over the typed one.
    @State private var healthBodyWeightKg: Double?
    @State private var showBodyWeightEntry = false
    @State private var bodyWeightText = ""
    @State private var exportFile: ExportFile?
    @State private var showBackupImporter = false
    /// What the one file picker is open for: two on a view don't work.
    @State private var picksHistory = false
    @State private var pendingImport: PendingImport?
    @State private var importError: String?
    @State private var pendingRestore: PendingRestore?
    @State private var restoreResult: String?
    @State private var restoreError: String?

    /// Legal document URLs. Point these at wherever the HTML pages in the repo
    /// (privacy-policy.html / impressum.html) are hosted.
    private enum Legal {
        static let privacyPolicy = URL(string: "https://traininglab.besser-siegen.de/privacy-policy.html")!
        static let imprint = URL(string: "https://traininglab.besser-siegen.de/impressum.html")!
    }

    private var appVersion: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }

    var body: some View {
        StyledList {
            // First, so picking a color — which rebuilds the app — doesn't
            // scroll the list back up under the user.
            Section {
                stylePicker
                // Graphite looks the same either way.
                if settings.appTheme.followsColorIntensity {
                    Picker(NSLocalizedString("Color", comment: "Settings: how much of the app the style colors"),
                           selection: $settings.colorIntensity) {
                        ForEach(ColorIntensity.allCases) { intensity in
                            Text(intensity.name).tag(intensity)
                        }
                    }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("settings.colorIntensity")
                    .sensoryFeedback(.selection, trigger: settings.colorIntensity)
                }
                Toggle(NSLocalizedString("App icon in style colors", comment: "Settings: the home screen icon follows the chosen style"),
                       isOn: $settings.appIconMatchesStyle)
                    .accessibilityIdentifier("settings.appIcon")
            } header: {
                Text(NSLocalizedString("Appearance", comment: "Settings: section"))
            } footer: {
                Text(NSLocalizedString("Each style sets the colors, the shapes and the font of titles and numbers. Subtle keeps cards and text neutral, Vivid colors them too. The widget and Apple Watch take on its accent.",
                                       comment: "Settings: style picker footer"))
            }

            Section {
                Toggle("Enable Notifications", isOn: $settings.notifications)
                    .onChange(of: settings.notifications) {
                        // Master switch for weekly-goal reminders. Plan
                        // reminders are left alone — they are scheduled and
                        // cancelled from the plan screens themselves.
                        Task {
                            if settings.notifications {
                                await GoalReminderScheduler.shared.requestAuthorization()
                                await GoalReminderScheduler.shared.refresh(context: modelContext)
                            } else {
                                await GoalReminderScheduler.shared.cancelAll()
                            }
                        }
                    }
            } header: {
                Text("Notifications")
            } footer: {
                Text("Turning this off also stops weekly-goal reminders.")
            }
            
            Section {
                Picker(NSLocalizedString("Rest timer", comment: "Settings: rest between the sets of a strength workout"),
                       selection: $settings.restTimerSeconds) {
                    Text(NSLocalizedString("Off", comment: "Settings: rest timer off")).tag(0)
                    ForEach([60, 90, 120, 180], id: \.self) { seconds in
                        Text(Duration.seconds(seconds).formatted(.units(allowed: [.minutes, .seconds], width: .abbreviated))).tag(seconds)
                    }
                }
                .accessibilityIdentifier("settings.restTimer")
                .onChange(of: settings.restTimerSeconds) { old, new in
                    if old == 0, new > 0 { Task { await RestNotification.requestPermission() } }
                }

                Picker(NSLocalizedString("Rest between circuit rounds", comment: "Settings: default rest of new cardio/HIIT workouts"),
                       selection: $settings.pauseTime) {
                    Text("No Pause").tag(0)
                    Text("5 Seconds").tag(5)
                    Text("10 Seconds").tag(10)
                    Text("15 Seconds").tag(15)
                    Text("30 Seconds").tag(30)
                    Text("45 Seconds").tag(45)
                    Text("60 Seconds").tag(60)
                }

                Picker("Weight unit", selection: $settings.weightUnit) {
                    ForEach(WeightUnit.allCases) { unit in
                        Text(unit.displayName).tag(unit)
                    }
                }
            } header: {
                Text("Workout")
            } footer: {
                Text(NSLocalizedString("The rest timer starts after each set of a strength workout, also on your Lock Screen and Apple Watch. Circuit rest is the default for new cardio and HIIT workouts; each workout can change it on its detail screen.",
                                       comment: "Settings: workout section footer"))
            }
            
            Section(NSLocalizedString("Apple Health", comment: "Settings: section")) {
                Toggle(NSLocalizedString("Connect Apple Health", comment: "Settings: HealthKit toggle"), isOn: $settings.tryEnableHealthKit)
                    .onChange(of: settings.tryEnableHealthKit) {
                        
                        if settings.tryEnableHealthKit {
                            if !settings.accessHealthKitSucceeded {
                                Task {
                                    do {
                                        try await healthManager.requestAuthorization()
                                        settings.accessHealthKitSucceeded = true
                                    } catch {
                                        appLog("error requesting healthkit authorization: \(error)")
                                    }
                                }
                            }
                        }
                    }
            }
            
            Section {
                Toggle(NSLocalizedString("Use Apple Watch", comment: "Settings: watch toggle"),
                       isOn: Binding(get: { settings.appleWatchUsage }, set: { settings.setAppleWatchUsage($0) }))
            } header: {
                Text(NSLocalizedString("Apple Watch", comment: "Settings: section"))
            } footer: {
                Text(NSLocalizedString("Turns on by itself once TrainingLab is installed on your Apple Watch.", comment: "Settings: watch footer"))
            }

            #if DEBUG
            // Internal tooling — only visible in dev builds. Don't ship
            // raw WCSession diagnostics to end users; they're noise and
            // expose implementation details (activation state, error
            // strings) that don't help a customer.
            Section {
                LabeledContent("State", value: watchConnectivity.connectionState)
                LabeledContent("Reachable", value: watchConnectivity.isWatchReachable ? "yes" : "no")
                #if os(iOS)
                LabeledContent("App installed", value: watchConnectivity.isWatchAppInstalled ? "yes" : "no")
                #endif
                LabeledContent("Last error", value: watchConnectivity.lastError ?? "—")
                LabeledContent("Last ping", value: pingResult)

                Button {
                    Task { await runPing() }
                } label: {
                    HStack {
                        Text("Ping watch")
                        Spacer()
                        if pingInFlight {
                            ProgressView()
                        }
                    }
                }
                .disabled(pingInFlight)
            } header: {
                Text("Watch diagnostics")
            } footer: {
                Text("Internal diagnostics (DEBUG builds only).")
            }
            #endif

            Section {
                Button {
                    showGymEquipmentPicker = true
                } label: {
                    HStack {
                        Text("My gym equipment")
                            .foregroundColor(.themePrimary)
                        Spacer()
                        Text("\(settings.availableGymEquipment.count)")
                            .foregroundColor(.themeSecondary)
                        Image(systemName: "chevron.right")
                            .font(.footnote)
                            .foregroundColor(.themeSecondary)
                    }
                }

                Picker(NSLocalizedString("Barbell", comment: "Settings: weight of the bar for the plate calculator"),
                       selection: $settings.barbellWeightKg) {
                    ForEach(PlateCalculator.barOptionsKg(for: settings.weightUnit, current: settings.barbellWeightKg), id: \.self) { kg in
                        Text(settings.weightUnit.format(kilograms: kg)).tag(kg)
                    }
                }

                Button {
                    bodyWeightText = settings.bodyWeightKg.map { settings.weightUnit.displayNumber(kilograms: $0) } ?? ""
                    showBodyWeightEntry = true
                } label: {
                    HStack {
                        Text(NSLocalizedString("Body weight", comment: "Settings: the user's body weight"))
                            .foregroundColor(.themePrimary)
                        Spacer()
                        Text(bodyWeightSummary)
                            .foregroundColor(.themeSecondary)
                    }
                }
                .accessibilityIdentifier("settings.bodyWeight")
            } header: {
                Text("Gym")
            } footer: {
                Text(NSLocalizedString("Generated gym plans only use exercises your equipment allows. The barbell weight is used by the plate calculator. Bodyweight exercises count your body weight toward a session's total weight — Apple Health's latest weight when there is one.",
                                       comment: "Settings: gym section footer"))
            }

            Section {
                Button {
                    exportFile = ExportFile.backup(context: modelContext)
                } label: {
                    Label(NSLocalizedString("Back up all data", comment: "Settings row: save everything as a backup file"),
                          systemImage: "externaldrive.badge.plus")
                        .foregroundColor(.themePrimary)
                }
                .accessibilityIdentifier("settings.backup")
                Button {
                    picksHistory = false
                    showBackupImporter = true
                } label: {
                    Label(NSLocalizedString("Restore from backup", comment: "Settings row: read a backup file back in"),
                          systemImage: "arrow.down.doc")
                        .foregroundColor(.themePrimary)
                }
                .accessibilityIdentifier("settings.restoreBackup")
                Button {
                    #if DEBUG
                    // UI tests can't drive the system's file picker.
                    if let path = UserDefaults.standard.string(forKey: "UITestImportFile") {
                        readHistory(at: URL(fileURLWithPath: path))
                        return
                    }
                    #endif
                    picksHistory = true
                    showBackupImporter = true
                } label: {
                    Label(NSLocalizedString("Import from Strong or Hevy (Beta)", comment: "Settings row: read another app's exported history"),
                          systemImage: "square.and.arrow.down.on.square")
                        .foregroundColor(.themePrimary)
                }
                .accessibilityIdentifier("settings.importHistory")
                Button {
                    exportFile = ExportFile.history(context: modelContext)
                } label: {
                    Label(NSLocalizedString("Export workout history", comment: "Settings row: save the history as a CSV file"),
                          systemImage: "square.and.arrow.up")
                        .foregroundColor(.themePrimary)
                }
                .accessibilityIdentifier("settings.export")
                Button {
                    showRestoreConfirm = true
                } label: {
                    Label(NSLocalizedString("Restore preloaded workouts & plans", comment: "Settings row"),
                          systemImage: "arrow.counterclockwise")
                        .foregroundColor(.themePrimary)
                }
                Button(role: .destructive) {
                    showDeleteCustomConfirm = true
                } label: {
                    Label(NSLocalizedString("Delete all custom workouts & plans", comment: "Settings row"),
                          systemImage: "trash")
                }
            } header: {
                Text("Data")
            } footer: {
                Text(NSLocalizedString("A backup holds your workouts, plans, history and settings, to bring them back on this or another iPhone; restoring one only adds what's missing. The history export is a CSV file with every set you logged, for a spreadsheet or another app. Restoring the preloaded content resets it to its original state without touching your own workouts. Deleting removes everything you created — your workout history stays.",
                                       comment: "Settings: data section footer"))
            }

            Section {
                Button {
                    showDisclaimer = true
                } label: {
                    Label(NSLocalizedString("Health & fitness disclaimer", comment: "Settings row"),
                          systemImage: "heart.text.square")
                        .foregroundColor(.themePrimary)
                }
                Link(destination: Legal.privacyPolicy) {
                    Label(NSLocalizedString("Privacy Policy", comment: "Settings row"),
                          systemImage: "hand.raised")
                }
                Link(destination: Legal.imprint) {
                    Label(NSLocalizedString("Impressum", comment: "Settings row"),
                          systemImage: "info.circle")
                }
                LabeledContent(NSLocalizedString("Version", comment: "Settings row"), value: appVersion)
            } header: {
                Text("About & Legal")
            }
        }
        .navigationTitle("Settings")
        .sheet(isPresented: $showGymEquipmentPicker) {
            GymEquipmentPickerView()
        }
        .sheet(isPresented: $showDisclaimer) {
            HealthDisclaimerSheet()
        }
        .sheet(item: $exportFile, onDismiss: ExportFile.discardExports) { file in
            ShareSheet(items: [file.url])
        }
        .fileImporter(isPresented: $showBackupImporter,
                      allowedContentTypes: picksHistory ? [.commaSeparatedText, .plainText] : [.json]) { result in
            switch result {
            case .success(let url):
                if picksHistory { readHistory(at: url) } else { readBackup(at: url) }
            case .failure(let error) where picksHistory:
                appLog("Picking a history file failed: \(error)")
                importError = HistoryImportError.unreadable.message
            case .failure(let error):
                appLog("Picking a backup failed: \(error)")
                restoreError = BackupError.unreadable.message
            }
        }
        .sheet(item: $pendingImport) { HistoryImportView(file: $0.file) }
        .alert(NSLocalizedString("Couldn't import the file", comment: "History import: error title"),
               isPresented: Binding(get: { importError != nil }, set: { if !$0 { importError = nil } })) {
            Button(NSLocalizedString("OK", comment: "")) {}
        } message: {
            Text(importError ?? "")
        }
        .alert(NSLocalizedString("Restore this backup?", comment: "Restore backup: confirmation title"),
               isPresented: Binding(get: { pendingRestore != nil }, set: { if !$0 { pendingRestore = nil } }),
               presenting: pendingRestore) { pending in
            if pending.backup.settings != nil {
                if !pending.summary.isEmpty {
                    Button(NSLocalizedString("Restore with settings", comment: "Restore backup: also restore the settings")) {
                        restore(pending, withSettings: true)
                    }
                    Button(NSLocalizedString("Restore without settings", comment: "Restore backup: keep this iPhone's settings")) {
                        restore(pending, withSettings: false)
                    }
                } else {
                    Button(NSLocalizedString("Restore settings", comment: "Restore backup: only the settings, nothing else is new")) {
                        restore(pending, withSettings: true)
                    }
                }
            } else if !pending.summary.isEmpty {
                Button(NSLocalizedString("Restore", comment: "")) { restore(pending, withSettings: false) }
            }
            Button(NSLocalizedString("Cancel", comment: ""), role: .cancel) {}
        } message: { pending in
            Text(pending.message)
        }
        .alert(NSLocalizedString("Backup restored", comment: "Restore backup: done"),
               isPresented: Binding(get: { restoreResult != nil }, set: { if !$0 { restoreResult = nil } })) {
            Button(NSLocalizedString("OK", comment: "")) {}
        } message: {
            Text(restoreResult ?? "")
        }
        .alert(NSLocalizedString("Couldn't read the backup", comment: "Restore backup: error title"),
               isPresented: Binding(get: { restoreError != nil }, set: { if !$0 { restoreError = nil } })) {
            Button(NSLocalizedString("OK", comment: "")) {}
        } message: {
            Text(restoreError ?? "")
        }
        .alert(NSLocalizedString("Body weight", comment: "Settings: the user's body weight"), isPresented: $showBodyWeightEntry) {
            TextField(settings.weightUnit.abbreviation, text: $bodyWeightText)
                .keyboardType(.decimalPad)
            Button(NSLocalizedString("Save", comment: "")) {
                let text = bodyWeightText.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces)
                if let value = Double(text), value > 0 {
                    settings.bodyWeightKg = settings.weightUnit.toKilograms(value)
                } else if text.isEmpty {
                    settings.bodyWeightKg = nil
                }
            }
            Button(NSLocalizedString("Cancel", comment: "Cancel"), role: .cancel) {}
        } message: {
            if healthBodyWeightKg != nil {
                Text(NSLocalizedString("Used when Apple Health has no recent weight.", comment: "Settings: body weight entry hint"))
            }
        }
        .task {
            if settings.accessHealthKitSucceeded {
                healthBodyWeightKg = await BodyWeight.latestFromHealth()
            }
        }
        .confirmationDialog(NSLocalizedString("Restore preloaded content?", comment: "Settings: restore dialog title"),
                            isPresented: $showRestoreConfirm, titleVisibility: .visible) {
            Button(NSLocalizedString("Restore", comment: "Settings: restore confirm")) {
                restorePresetContent(modelContext: modelContext)
            }
            Button(NSLocalizedString("Cancel", comment: "Cancel"), role: .cancel) {}
        } message: {
            Text(NSLocalizedString("Preloaded workouts and plans are reset to their original state. Your own content is not affected.",
                                   comment: "Settings: restore dialog message"))
        }
        .confirmationDialog(NSLocalizedString("Delete all custom content?", comment: "Settings: delete dialog title"),
                            isPresented: $showDeleteCustomConfirm, titleVisibility: .visible) {
            Button(NSLocalizedString("Delete", comment: "Settings: delete confirm"), role: .destructive) {
                deleteCustomContent(modelContext: modelContext)
            }
            Button(NSLocalizedString("Cancel", comment: "Cancel"), role: .cancel) {}
        } message: {
            Text(NSLocalizedString("All workouts and plans you created will be deleted. Your workout history is kept. This cannot be undone.",
                                   comment: "Settings: delete dialog message"))
        }
    }

    /// The styles as tiles, three to a row — each in its own card color,
    /// corners, font and accent — above a preview of the chosen one.
    private var stylePicker: some View {
        VStack(spacing: 8) {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 14) {
                ForEach(AppTheme.allCases) { theme in
                    styleTile(theme)
                }
            }
            .padding(.vertical, 8)
            .sensoryFeedback(.selection, trigger: settings.appTheme)

            stylePreview
        }
        .padding(.bottom, 8)
    }

    private func styleTile(_ theme: AppTheme) -> some View {
        let isSelected = settings.appTheme == theme
        // The style's own corners, a little tighter to fit the tile.
        let tile = RoundedRectangle(cornerRadius: min(theme.geometry.cardRadius, 16), style: .continuous)
        return Button {
            settings.appTheme = theme
        } label: {
            VStack(spacing: 4) {
                tile
                    .fill(theme.color(.surface))
                    .frame(height: 58)
                    .overlay(alignment: .topLeading) {
                        // The style's title font, the way its cards set it.
                        Text(verbatim: "Aa")
                            .font(theme.typography.title(.title2))
                            .foregroundStyle(theme.color(.primaryText))
                            .padding(.leading, 9)
                            .padding(.top, 6)
                    }
                    .overlay(alignment: .bottomTrailing) {
                        // A small button: the style's accent, in its shape.
                        RoundedRectangle(cornerRadius: min(theme.geometry.controlRadius, 7), style: .continuous)
                            .fill(LinearGradient(colors: [theme.color(.fill), theme.color(.fillEnd)],
                                                 startPoint: .topLeading, endPoint: .bottomTrailing))
                            .frame(width: 30, height: 14)
                            .padding(7)
                    }
                    .overlay {
                        tile.strokeBorder(isSelected ? theme.color(.accent) : Theme.hairline,
                                          lineWidth: isSelected ? 2.5 : 1)
                    }
                Text(theme.name)
                    .font(.caption.weight(isSelected ? .semibold : .regular))
                    .foregroundStyle(isSelected ? Color.themePrimary : Color.themeSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text(theme.character)
                    .font(.caption)
                    .foregroundStyle(Color.themeSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("\(theme.name), \(theme.character)"))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("settings.theme.\(theme.rawValue)")
    }

    /// The chosen style on a card: a title and a number in its font, an icon,
    /// a selected chip and the main button. Decorative — the app around it
    /// changes too.
    private var stylePreview: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                IconBadge(systemName: "figure.strengthtraining.traditional", size: 40)
                VStack(alignment: .leading, spacing: 2) {
                    Text(NSLocalizedString("Push", comment: "Settings: style preview, a workout type"))
                        .displayFont(.headline)
                    Text(String(format: NSLocalizedString("%d min", comment: "Workout card: duration in minutes"), 45))
                        .font(.caption)
                        .foregroundStyle(Color.themeSecondary)
                }
                Spacer(minLength: 0)
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text(verbatim: "8")
                        .displayNumberFont(size: 30)
                    Text("reps")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color.themeSecondary)
                }
            }
            HStack(spacing: 10) {
                Chip(title: NSLocalizedString("Push", comment: "Settings: style preview, a workout type"),
                     systemImage: "arrow.up.right", isSelected: true)
                Spacer(minLength: 0)
                Label(NSLocalizedString("Start", comment: "Settings: style preview button"), systemImage: "play.fill")
                    .displayFont(.subheadline, weight: .semibold)
                    .foregroundStyle(Theme.onAccent)
                    .padding(.vertical, 8)
                    .padding(.horizontal, 14)
                    .controlBackground(.accent)
            }
        }
        .padding(12)
        // Inset: the row around it is in the card color already.
        .cardBackground(.inset)
        .accessibilityHidden(true)
        .animation(.easeInOut(duration: 0.2), value: settings.appTheme)
    }

    private var bodyWeightSummary: String {
        if let healthBodyWeightKg {
            return String(format: NSLocalizedString("%@ · Apple Health", comment: "Settings: body weight read from Apple Health"),
                          settings.weightUnit.format(kilograms: healthBodyWeightKg))
        }
        return settings.bodyWeightKg.map { settings.weightUnit.format(kilograms: $0) }
            ?? NSLocalizedString("Not set", comment: "Settings: no body weight")
    }

    private func runPing() async {
        pingInFlight = true
        pingResult = "Sending…"
        let result = await watchConnectivity.pingWatch()
        switch result {
        case .success(let rtt):
            pingResult = String(format: "%.0f ms", rtt * 1000)
        case .failure(let error):
            pingResult = "Failed: \(error.localizedDescription)"
        }
        pingInFlight = false
    }
}

// MARK: - Health disclaimer

/// In-app health/fitness disclaimer, mirroring the website's disclaimer page.
struct HealthDisclaimerSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(NSLocalizedString("TrainingLab is not a medical device and does not provide medical advice. Its readiness score, recovery estimate, difficulty prediction and workout suggestions are informational fitness guidance only.", comment: "Disclaimer intro"))
                        .font(.callout)

                    disclaimerBlock(
                        NSLocalizedString("Estimates, not measurements", comment: "Disclaimer heading"),
                        NSLocalizedString("Readiness and recovery are calculated from signals like heart-rate variability, resting heart rate, sleep, training load and your own check-in. These signals are noisy and vary between individuals, so the results are approximate indicators — not clinical measurements — and may be inaccurate.", comment: "Disclaimer body"))

                    disclaimerBlock(
                        NSLocalizedString("Consult a professional", comment: "Disclaimer heading"),
                        NSLocalizedString("Consult your physician before starting any exercise program, especially if you are pregnant, have a heart condition, an injury, or another medical concern. Stop and seek medical attention if you feel pain, dizziness or shortness of breath.", comment: "Disclaimer body"))

                    disclaimerBlock(
                        NSLocalizedString("Assumption of risk", comment: "Disclaimer heading"),
                        NSLocalizedString("Exercise carries inherent risks. You use TrainingLab at your own risk. To the fullest extent permitted by law, the provider is not liable for injury or damage arising from use of the app.", comment: "Disclaimer body"))
                }
                .padding()
            }
            .pageTint()
            .navigationTitle(NSLocalizedString("Disclaimer", comment: "Disclaimer screen title"))
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(NSLocalizedString("Done", comment: "")) { dismiss() }
                }
            }
        }
    }

    private func disclaimerBlock(_ title: String, _ body: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.headline)
            Text(body).font(.callout).foregroundStyle(.secondary)
        }
    }
}

#Preview {
    SettingsView()
}

// MARK: - Backup

/// A backup picked in Files, read and waiting for the user's go-ahead.
struct PendingRestore {
    let backup: TrainingLabBackup
    /// What it would add here.
    let summary: BackupSummary

    var message: String {
        let date = backup.createdAt.formatted(date: .abbreviated, time: .shortened)
        if summary.isEmpty {
            return String(format: NSLocalizedString("Backup from %@. Everything in it is already on this iPhone.",
                                                    comment: "Restore backup: nothing to add; %@ is the backup's date"), date)
        }
        return String(format: NSLocalizedString("Backup from %@. Adds %@. Nothing on this iPhone is deleted or overwritten.",
                                                comment: "Restore backup: confirmation; the backup's date, then what it adds (\"12 workouts and 3 plans\")"),
                      date, summary.text)
    }
}

extension SettingsView {
    /// Reads another app's history; the import sheet shows what's in it.
    fileprivate func readHistory(at url: URL) {
        Task {
            do {
                pendingImport = try await PendingImport.read(url)
            } catch {
                importError = (error as? HistoryImportError ?? .unreadable).message
            }
        }
    }

    /// Reads the picked file; a backup goes to the confirmation, anything
    /// else to an error.
    fileprivate func readBackup(at url: URL) {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        do {
            let size = (try? url.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0
            guard size <= TrainingLabBackup.maxBytes else { throw BackupError.tooLarge }
            let backup = try TrainingLabBackup.decode(Data(contentsOf: url))
            pendingRestore = PendingRestore(backup: backup, summary: backup.preview(in: modelContext))
        } catch let error as BackupError {
            restoreError = error.message
        } catch {
            appLog("Reading a backup failed: \(error)")
            restoreError = BackupError.unreadable.message
        }
    }

    fileprivate func restore(_ pending: PendingRestore, withSettings: Bool) {
        let summary = pending.backup.restore(into: modelContext)
        if modelContext.hasChanges {
            // All or nothing: a half-restored backup would be hard to make sense of.
            guard modelContext.saveOrAlert("the restored backup") else {
                modelContext.rollback()
                return
            }
        }
        let restoresSettings = withSettings && pending.backup.settings != nil
        if restoresSettings { pending.backup.settings?.apply(to: settings) }

        var lines: [String] = []
        if summary.isEmpty {
            if !restoresSettings {
                lines.append(NSLocalizedString("Nothing new to add.", comment: "Restore backup: everything was already here"))
            }
        } else {
            lines.append(String(format: NSLocalizedString("Added %@.", comment: "Restore backup: what was added (\"12 workouts and 3 plans\")"),
                                summary.text))
        }
        if restoresSettings {
            lines.append(NSLocalizedString("Settings restored.", comment: "Restore backup: the settings were restored too"))
        }
        restoreResult = lines.joined(separator: " ")

        // What depends on the library: reminders, goals, Spotlight, the watch.
        let context = modelContext
        Task { @MainActor in
            await NotificationManager.shared.refreshPlanReminders(context: context)
            await GoalReminderScheduler.shared.refresh(context: context)
            try? await WorkoutSpotlight.reindex()
            WatchConnectivityManager.shared.sendWorkoutLibrary(context: context)
        }
    }
}

// MARK: - Export

/// A file to hand to the share sheet.
struct ExportFile: Identifiable {
    let url: URL
    var id: URL { url }

    /// Where the history export is written. It holds the whole training
    /// history, so it lives only while the share sheet is open.
    static let historyURL = FileManager.default.temporaryDirectory.appendingPathComponent("TrainingLab history.csv")

    /// Deletes the history export and the backup once the share sheet is
    /// gone, and at launch for a file left behind. Not when one share
    /// completes: after AirDrop or a cancelled Mail draft the sheet stays
    /// open for another one.
    static func discardExports() {
        try? FileManager.default.removeItem(at: historyURL)
        try? FileManager.default.removeItem(at: backupDirectory)
    }

    /// The backup's folder: its file is named after the day, so a fixed
    /// folder is what the cleanup can find.
    static let backupDirectory = FileManager.default.temporaryDirectory.appendingPathComponent("Backup", isDirectory: true)

    /// Everything as a backup file, protected like the history export.
    @MainActor
    static func backup(context: ModelContext) -> ExportFile? {
        let backup = TrainingLabBackup.make(context: context, settings: .shared)
        let day = backup.createdAt.formatted(.iso8601.year().month().day())
        let url = backupDirectory.appendingPathComponent("TrainingLab backup \(day).json")
        do {
            try? FileManager.default.removeItem(at: backupDirectory)
            try FileManager.default.createDirectory(at: backupDirectory, withIntermediateDirectories: true)
            try backup.encoded().write(to: url, options: [.atomic, .completeFileProtection])
            return ExportFile(url: url)
        } catch {
            appLogError("Backup failed: \(error)")
            return nil
        }
    }

    /// The whole workout history as CSV, written to a temporary file that
    /// can't be read while the phone is locked.
    @MainActor
    static func history(context: ModelContext) -> ExportFile? {
        let finished = (try? context.fetch(FetchDescriptor<FinishedWorkout>())) ?? []
        let exercises = (try? context.fetch(FetchDescriptor<Exercise>())) ?? []
        let names = Dictionary(exercises.map { ($0.id, $0.displayName) }, uniquingKeysWith: { first, _ in first })
        let sessions = finished.map { workout in
            // In the session's order, then anything logged outside it.
            var ids = workout.exercisesSequenceID
            ids += workout.setWeights.keys.filter { !ids.contains($0) }.sorted()
            var seen = Set<String>()
            let ordered = ids.filter { seen.insert($0).inserted }
            return HistoryCSV.Session(
                name: workout.name,
                start: workout.startDate,
                end: workout.endDate,
                activity: HKWorkoutActivityType(rawValue: UInt(workout.workoutType))?.name ?? "",
                calories: workout.caloriesBurned,
                note: workout.loggingDetails.sessionNote,
                exercises: ordered.map { (id: $0, name: names[$0] ?? $0) },
                setWeights: workout.setWeights,
                setReps: workout.setReps,
                log: workout.loggingDetails)
        }
        let csv = HistoryCSV.make(sessions, unit: SettingsManager.shared.weightUnit)
        do {
            try Data(csv.utf8).write(to: historyURL, options: [.atomic, .completeFileProtection])
            return ExportFile(url: historyURL)
        } catch {
            appLog("History export failed: \(error)")
            return nil
        }
    }
}

/// The system share sheet: AirDrop, Files, Mail, other apps.
struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
