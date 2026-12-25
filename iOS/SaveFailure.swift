//
//  SaveFailure.swift
//  TrainingLab
//
//  Copyright © 2026 Justus Besser. All rights reserved.
//
//  Saves that fail no longer vanish: `try? save()` dropped the error, and
//  `appLog` is gone in release builds, so an edit could be lost on the next
//  launch with nothing in the logs and nothing on screen.
//

import SwiftData
import UIKit

extension ModelContext {
    /// Saves, and logs a failure in every build (`appLogError`). For saves
    /// the user didn't ask for: migrations, dedups, cached Health links.
    /// `what` names the data in the log ("the edited workout").
    @discardableResult
    func saveOrLog(_ what: String) -> Bool {
        do {
            try save()
            return true
        } catch {
            appLogError("Saving \(what) failed: \(error)")
            return false
        }
    }

    /// Saves a change the user made. A failure is logged and shown as an
    /// alert, so the user knows the change may not last and can try again.
    @MainActor
    @discardableResult
    func saveOrAlert(_ what: String) -> Bool {
        guard saveOrLog(what) else {
            SaveFailureAlert.show()
            return false
        }
        return true
    }
}

/// The "Couldn't save" alert. It's presented by UIKit on the topmost view
/// controller, so it shows above sheets as well; a SwiftUI `.alert` on the
/// root view stays hidden under them.
@MainActor
enum SaveFailureAlert {
    /// True while an alert is shown or waiting, so a burst of failures shows
    /// one alert.
    private(set) static var isPending = false

    static func show() {
        guard !isPending else { return }
        isPending = true
        Task { await present() }
    }

    /// Waits while a sheet or dialog is still animating, for example the
    /// confirmation dialog whose button started the save.
    private static func present() async {
        for _ in 0..<10 {
            if let presenter = topViewController(), presenter.transitionCoordinator == nil {
                presenter.present(makeAlert(), animated: true)
                return
            }
            try? await Task.sleep(for: .milliseconds(300))
        }
        // No window to show it in, for example in the background. The log
        // still has the failure.
        isPending = false
    }

    private static func makeAlert() -> UIAlertController {
        let alert = UIAlertController(
            title: NSLocalizedString("Couldn't save", comment: "Alert title: a change couldn't be saved"),
            message: NSLocalizedString("Your last change couldn't be saved. Please try again. If this keeps happening, restart the app.",
                                       comment: "Alert message: a change couldn't be saved"),
            preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: NSLocalizedString("OK", comment: "Alert dismiss"), style: .default) { _ in
            isPending = false
        })
        return alert
    }

    /// Also where a shared history is shown (`SharedHistoryImport`).
    static func topViewController() -> UIViewController? {
        let scene = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first { $0.activationState == .foregroundActive }
        guard var top = scene?.keyWindow?.rootViewController else { return nil }
        while let presented = top.presentedViewController, !presented.isBeingDismissed {
            top = presented
        }
        return top
    }
}
