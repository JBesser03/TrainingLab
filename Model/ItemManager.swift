//
//  ItemManager.swift
//  Workout App
//
//  Created by Justus Besser on 05.10.21.
//

import Foundation
import SwiftUI
import SwiftData

// MARK: - Exercises

/// Saves and deletes the user's own exercises.
@MainActor
enum ExerciseItemManager {

    static func addItem(fromDummy dummy: AddExerciseDummy, in modelContext: ModelContext) {
        let exercise = Exercise(
            id: dummy.id,
            difficultyInt: dummy.difficultyInt,
            equipment: dummy.equipment,
            muscleGroup: dummy.muscleGroup,
            name: dummy.name
        )
        exercise.repCount = dummy.repCount
        exercise.targetWeightKg = dummy.targetWeightKg
        // Work duration (seconds) only matters for time-based exercises.
        exercise.duration = dummy.repCount == 0 ? dummy.duration : nil
        modelContext.insert(exercise)
        
        do {
            try modelContext.save()
        } catch {
            appLog("Error saving exercise: \(error)")
        }
    }
    
    static func delete(exercise: Exercise, in modelContext: ModelContext) {
        // Workouts reference exercises by id too; a stale id shows up as
        // "Exercise not found" in the active workout.
        let workouts = (try? modelContext.fetch(FetchDescriptor<Workout>())) ?? []
        for workout in workouts where workout.exercisesSequenceID.contains(exercise.id) {
            workout.exercisesSequenceID.removeAll { $0 == exercise.id }
        }
        modelContext.delete(exercise)
        do {
            try modelContext.save()
        } catch {
            appLog("Error saving after deleting Exercise: \(error)")
        }
    }
}

// MARK: - Workouts

/// Saves and deletes the user's own workouts.
@MainActor
enum WorkoutItemManager {

    static func addWorkout(fromDummy dummy: AddWorkoutDummy, in modelContext: ModelContext) {
        let workout = Workout(
            id: UUID().uuidString,
            infoText: dummy.infoText,
            isUserGenerated: dummy.isUserGenerated,
            muscleGroup: dummy.muscleGroup,
            setLength: dummy.setLength,
            straightSets: false,
            difficultyInt: dummy.workoutDifficultyInt,
            name: dummy.workoutName,
            duration: Int(dummy.workoutDuration), // Convert to Int
            exercisesSequenceID: dummy.exercisesSequenceID,
            finishedExercisesSequence: [],
            workoutActivityType: Int(dummy.workoutActivityType),
            workoutSessionLocation: dummy.workoutSessionLocation
        )
        
        // Set exercises relationship
        workout.exercises = dummy.exercises ?? []
        workout.exercisePlans = dummy.exercisePlans
        // Seed rest-between-rounds from the user's default (only matters for
        // cardio/HIIT; strength workouts never rest).
        workout.restSeconds = max(SettingsManager.shared.pauseTime, 0)
        
        modelContext.insert(workout)
        
        do {
            try modelContext.save()
        } catch {
            appLog("Error saving workout: \(error)")
        }
    }
    
    static func delete(workout: Workout, in modelContext: ModelContext) {
        // Plans reference workouts by id; a stale id leaves the plan stuck on
        // a workout that can't be started.
        let plans = (try? modelContext.fetch(FetchDescriptor<Plan>())) ?? []
        for plan in plans {
            plan.removeWorkoutID(workout.id)
        }
        modelContext.delete(workout)
        do {
            try modelContext.save()
        } catch {
            appLog("Error deleting workout: \(error)")
        }
    }
}
