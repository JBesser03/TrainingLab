//
//  BackgroundWork.swift
//  TrainingLab
//
//  Copyright © 2026 Justus Besser. All rights reserved.
//
//  Work that has to finish after the user leaves the app: the Health workout
//  and the GPS route written when a workout ends. Locking the phone right
//  after tapping Finish is common, and without a background task iOS suspends
//  the app within seconds, cutting the write off.
//

import UIKit

@MainActor
enum BackgroundWork {

    /// Runs `work` off the main actor, asking iOS for time to finish it if
    /// the app goes to the background meanwhile. The system grants about
    /// half a minute; when that runs out, the task is ended and the app may
    /// be suspended mid-work, as it would have been without it.
    static func run(_ name: String, _ work: @escaping @Sendable () async -> Void) {
        let token = Token()
        token.id = UIApplication.shared.beginBackgroundTask(withName: name) {
            token.end()
        }
        Task.detached {
            await work()
            await token.end()
        }
    }

    @MainActor
    private final class Token {
        var id: UIBackgroundTaskIdentifier = .invalid

        func end() {
            guard id != .invalid else { return }
            UIApplication.shared.endBackgroundTask(id)
            id = .invalid
        }
    }
}
