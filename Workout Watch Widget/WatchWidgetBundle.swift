//
//  WatchWidgetBundle.swift
//  TrainingLab
//
//  Copyright © 2026 Justus Besser. All rights reserved.
//
//  Watch face complications and Smart Stack widgets: this week's goals and
//  the next workout of a plan. Both render files the watch app keeps in the
//  watch's App Group container (`WeeklyGoalsSnapshot`, `WatchPlanProgress`).
//

import SwiftUI
import WidgetKit

@main
struct WatchWidgetBundle: WidgetBundle {
    var body: some Widget {
        WatchGoalsWidget()
        WatchNextWorkoutWidget()
    }
}
