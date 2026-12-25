//
//  TrainingLabWidget_iOSBundle.swift
//  TrainingLab
//
//  Created by Justus Besser on 21.09.26.
//  Copyright © 2026 Justus Besser. All rights reserved.
//

import WidgetKit
import SwiftUI

@main
struct TrainingLabWidget_iOSBundle: WidgetBundle {
    var body: some Widget {
        WorkoutLiveActivityWidget()
        WeeklyGoalsWidget()
        TodaysWorkoutControl()
        WorkoutPauseControl()
    }
}
