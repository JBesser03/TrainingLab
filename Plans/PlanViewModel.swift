//
//  PlanViewModel.swift
//  TrainingLab
//
//  Created by Justus Besser on 20.01.24.
//  Copyright © 2024 Justus Besser. All rights reserved.
//

import SwiftUI
import SwiftData
import Combine

/// A workout at its place in a plan's sequence, for `ForEach`. A plan can
/// hold a workout twice, so the id alone isn't unique. Keyed by the index
/// alone, removing a card animated the last one away instead, and a card
/// could read its id past the end of the shortened list.
struct PlanSequenceEntry: Hashable {
    let index: Int
    let workoutID: String

    static func entries(_ ids: [String]) -> [PlanSequenceEntry] {
        ids.enumerated().map { PlanSequenceEntry(index: $0.offset, workoutID: $0.element) }
    }
}

// MARK: - AddPlanViewModel
class AddPlanViewModel: ObservableObject {
    
    @Published var name: String = ""
    @Published var difficultyInt: Int = 2
    @Published var goal = PlanGoal.other.rawValue
    @Published var muscleGroup = WorkoutCategory.undefined.rawValue
    @Published var infoText = ""
    @Published var interval: [String: Date] = [:]
    @Published var intervalType: PlanReminderType = .none
    
    @Published var selectedWorkoutForDetail: Workout? = nil
    @Published var showDetail = false
    @Published var workoutsSequenceIDs: [String] = []
    @Published var workouts: [Workout] = []
    
    func removeWorkoutSelection(id string: String, atIndex index: Int) {
        if workoutsSequenceIDs[index] == string {
            workoutsSequenceIDs.remove(at: index)
        } else {
            appLog("String not at given index; string: \(string), index: \(index)")
        }
    }
    
    func addWorkoutSelection(_ string: String) {
        workoutsSequenceIDs.append(string)
    }
    
    func showWorkoutDetail(_ workout: Workout) {
        if !showDetail {
            selectedWorkoutForDetail = workout
            withAnimation {
                showDetail = true
            }
        }
    }
}

// MARK: - EditPlanViewModel
class EditPlanViewModel: ObservableObject {
        
    @Published var unEditedName = ""
    
    @Published var name = ""
    @Published var difficultyInt: Int = 2
    @Published var goal = PlanGoal.other.rawValue
    @Published var muscleGroup = WorkoutCategory.undefined.rawValue
    @Published var infoText = ""
    @Published var interval: [String: Date] = [:]
    @Published var intervalType: PlanReminderType = .none
    @Published var workoutsSequenceIDs: [String] = []
    
    @Published var selectedWorkoutForDetail: Workout? = nil
    
    @Published var showDetail = false
    @Published var showNameAlreadyExisting = false
    
    func removeWorkoutSelection(id string: String, atIndex index: Int) {
        if workoutsSequenceIDs[index] == string {
            workoutsSequenceIDs.remove(at: index)
        } else {
            appLog("String not at given index; string: \(string), index: \(index)")
        }
    }
    
    func addWorkoutSelection(_ string: String) {
        workoutsSequenceIDs.append(string)
    }
    
    func showWorkoutDetail(_ workout: Workout) {
        if !showDetail {
            selectedWorkoutForDetail = workout
            withAnimation {
                showDetail = true
            }
        }
    }
    
    func initValues(_ plan: Plan) {
        unEditedName = plan.name
        
        name = plan.name
        difficultyInt = plan.difficultyInt
        goal = plan.goal
        muscleGroup = plan.muscleGroup
        infoText = plan.infoText
        // Shown and edited in the current zone; saving stamps it.
        interval = PlanWeekday.normalized(PlanReminderZone.inZone(plan.interval))
        intervalType = plan.reminderType
        workoutsSequenceIDs = plan.workoutsSequenceIDs
    }
}
