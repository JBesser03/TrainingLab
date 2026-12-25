//
//  Logger.swift
//  TrainingLab
//
//  Created by Justus Besser on 18.10.23.
//  Copyright © 2023 Justus Besser. All rights reserved.
//

import Foundation
import os

extension Logger {
    private static let subsystem = Bundle.main.bundleIdentifier!
    #if os(watchOS)
    static let shared = Logger(subsystem: subsystem, category: "TrainingLabWatch")
    #else
    static let shared = Logger(subsystem: subsystem, category: "TrainingLab")
    #endif
}

/// Debug-only logging shim. Mirrors `print`'s variadic signature so it's a
/// drop-in replacement, but routes to the unified log and compiles to a no-op
/// in release builds — so diagnostic output (including any health details)
/// never ships to end users.
func appLog(_ items: Any..., separator: String = " ") {
    #if DEBUG
    let message = items.map { String(describing: $0) }.joined(separator: separator)
    Logger.shared.debug("\(message, privacy: .public)")
    #endif
}

/// A failure that may cost the user data (a save, a migration, a Health
/// write), logged in every build so a device's logs show it — `appLog` is
/// gone in release builds. Error level, and the message is private: without
/// a logging profile installed the log shows `<private>` in its place, so no
/// health details leave the device in readable form.
func appLogError(_ message: String) {
    Logger.shared.error("\(message, privacy: .private)")
}
