//
//  SharedHistoryImport.swift
//  TrainingLab
//
//  Copyright © 2026 Justus Besser. All rights reserved.
//
//  Strong and Hevy export the history as a CSV file through the share
//  sheet. TrainingLab is listed there because it opens CSV files
//  (CFBundleDocumentTypes in the Info.plist); iOS then starts the app with a
//  copy of the file, and the import sheet shows what's in it.
//

import SwiftData
import SwiftUI

@MainActor
enum SharedHistoryImport {
    /// Reads a file shared to the app and shows the import, or what's wrong
    /// with the file. Presented by UIKit on the topmost view controller, so it
    /// also shows above an open sheet or a running workout.
    static func open(_ url: URL) async {
        let content: UIViewController
        do {
            content = sheet(for: try await PendingImport.read(url).file)
        } catch {
            appLog("Reading a shared history failed: \(error)")
            content = alert((error as? HistoryImportError ?? .unreadable).message)
        }
        discardCopy(url)
        // A cold start or a closing sheet can take a moment.
        for _ in 0..<100 {
            if let presenter = SaveFailureAlert.topViewController(), presenter.transitionCoordinator == nil {
                presenter.present(content, animated: true)
                return
            }
            try? await Task.sleep(for: .milliseconds(300))
        }
        appLogError("No window to show a shared history in")
    }

    /// iOS leaves the copy it made in an inbox folder of the app:
    /// Documents/Inbox, or tmp/<bundle id>-Inbox. Any other file is the user's
    /// own and stays.
    static func discardCopy(_ url: URL, home: URL = .homeDirectory) {
        let folder = url.resolvingSymlinksInPath().deletingLastPathComponent()
        guard folder.path.hasPrefix(home.resolvingSymlinksInPath().path + "/"),
              folder.lastPathComponent == "Inbox" || folder.lastPathComponent.hasSuffix("-Inbox") else { return }
        try? FileManager.default.removeItem(at: url)
    }

    private static func sheet(for file: HistoryImport) -> UIViewController {
        let settings = SettingsManager.shared
        let host = UIHostingController(rootView: HistoryImportView(file: file)
            .modelContainer(Workout_App.sharedContainer)
            .environment(\.appTheme, settings.appTheme)
            .environment(\.colorIntensity, settings.colorIntensity)
            .tint(Theme.accent))
        host.isModalInPresentation = true
        return host
    }

    private static func alert(_ message: String) -> UIViewController {
        let alert = UIAlertController(title: NSLocalizedString("Couldn't import the file", comment: "History import: error title"),
                                      message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: NSLocalizedString("OK", comment: "Alert dismiss"), style: .default))
        return alert
    }
}
