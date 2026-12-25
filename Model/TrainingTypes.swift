//
//  TrainingTypes.swift
//  TrainingLab
//
//  Copyright © 2026 Justus Besser. All rights reserved.
//
//  The fixed vocabularies plans, workouts and exercises are tagged with.
//  Each is stored by its raw value, so the values must not change.
//

import Foundation

enum PlanGoal: Int, CaseIterable {
    
    case muscleBuilding = 1
    case strengthTraining = 2
    case weightLoss = 3
    case enduranceAndStamina = 4
    case flexibilityAndMobility = 5
    case functionalFitness = 6
    case sportSpecificTraining = 7
    case rehabilitationAndInjuryPrevention = 8
    case mindBodyConnection = 9
    case overallHealthAndWellness = 10
    case other = 100
    
    var displayName: String {
        let name: String
        
        switch self {
        case .muscleBuilding:                       name = "Muscle Building"
        case .strengthTraining:                     name = "Strength Training"
        case .weightLoss:                           name = "Weight Loss"
        case .enduranceAndStamina:                  name = "Endurance and Stamina"
        case .flexibilityAndMobility:               name = "Flexibility and Mobility"
        case .functionalFitness:                    name = "Functional Fitness"
        case .sportSpecificTraining:                name = "Sport-Specific Training"
        case .rehabilitationAndInjuryPrevention:    name = "Rehabilitation and Injury Prevention"
        case .mindBodyConnection:                   name = "Mind-Body Connection"
        case .overallHealthAndWellness:             name = "Overall Health and Wellness"
        case .other:                                name = "Other"
        }
        
        return NSLocalizedString(name, comment: "\(self), goal")
    }
    
    static func getGoalName(from rawValue: Int) -> String {
        return PlanGoal(rawValue: rawValue)?.displayName ?? PlanGoal.other.displayName
    }
}

enum WorkoutCategory: Int, CaseIterable {
    case fullbody = 1
    case upperbody = 2
    case arms = 3
    case back = 4
    case legs = 5
    case core = 6
    case chest = 7
    case shoulders = 8
    case cardio = 9
    case hiit = 10
    case yoga = 11
    case mobilityFlexibility = 12
    case undefined = 100

    /// Cardio/HIIT intervals, yoga poses and mobility work: no weights, and
    /// their timed exercises run for the workout's own pose or interval length.
    static let nonWeighted: Set<Int> = [
        cardio.rawValue, hiit.rawValue, yoga.rawValue, mobilityFlexibility.rawValue
    ]

    /// The exercise groups the exercise library shows under this filter.
    /// Exercises are filed by the specific area they train, so "Upper body"
    /// gathers chest, back, shoulder and arm work rather than standing for a
    /// group of its own.
    var exerciseFilterGroups: Set<Int> {
        switch self {
        case .upperbody:
            return [WorkoutCategory.upperbody.rawValue, WorkoutCategory.chest.rawValue, WorkoutCategory.back.rawValue,
                    WorkoutCategory.shoulders.rawValue, WorkoutCategory.arms.rawValue]
        default:
            return [rawValue]
        }
    }

    /// Whether a workout of `muscleGroup` holds its timed exercises — a plank,
    /// a hang — for a length set per exercise (`ExercisePlan.seconds`).
    static func holdsTimedExercises(_ muscleGroup: Int) -> Bool {
        !nonWeighted.contains(muscleGroup)
    }
    
    var displayName: String {
        let name: String
        
        switch self {
        case .fullbody:             name = "Full body"
        case .upperbody:            name = "Upper body"
        case .cardio:               name = "Cardio"
        case .arms:                 name = "Arms"
        case .back:                 name = "Back"
        case .legs:                 name = "Legs"
        case .core:                 name = "Core"
        case .chest:                name = "Chest"
        case .shoulders:            name = "Shoulders"
        case .mobilityFlexibility:  name = "Mobility/Flexibility"
        case .undefined:            name = "Undefined"
        case .hiit:                 name = "HIIT"
        case .yoga:                 name = "Yoga"
        }
        
        return NSLocalizedString(name, comment: "\(self), muscleGroup")
    }
    
    var symbolName: String {
        switch self {
        case .fullbody:             return "figure.strengthtraining.functional"
        case .upperbody:            return "figure.arms.open"
        case .arms:                 return "dumbbell.fill"
        case .back:                 return "figure.rower"
        case .legs:                 return "figure.step.training"
        case .core:                 return "figure.core.training"
        case .chest:                return "figure.strengthtraining.traditional"
        case .shoulders:            return "figure.cooldown"
        case .cardio:               return "figure.mixed.cardio"
        case .hiit:                 return "figure.highintensity.intervaltraining"
        case .yoga:                 return "figure.yoga"
        case .mobilityFlexibility:  return "figure.flexibility"
        case .undefined:            return "questionmark"
        }
    }

    /// The category's shade of the accent (`Theme.tone`), the same wherever
    /// it shows, so lists of workouts aren't one color repeated.
    var tone: Int {
        switch self {
        case .fullbody, .undefined:         return 0
        case .upperbody, .core, .mobilityFlexibility: return 1
        case .arms, .chest, .hiit:          return 2
        case .back, .shoulders, .yoga:      return 3
        case .legs, .cardio:                return 4
        }
    }

    static func tone(from rawValue: Int) -> Int {
        WorkoutCategory(rawValue: rawValue)?.tone ?? 0
    }
    
    static func getCategoryName(from rawValue: Int) -> String {
        return WorkoutCategory(rawValue: rawValue)?.displayName ?? WorkoutCategory.undefined.displayName
    }
    
    static func getSymbolName(from rawValue: Int) -> String {
        return WorkoutCategory(rawValue: rawValue)?.symbolName ?? WorkoutCategory.undefined.symbolName
    }
}

enum Equipment: Int, CaseIterable {
    case exerciseMat = 1
    case dumbbells = 2
    case kettlebells = 3
    case resistanceBands = 4
    case battleRopes = 5
    case barbells = 6
    case weightBench = 7
    case jumpRope = 8
    case pullUpBar = 9
    case medicineBall = 10
    case yogaBlocks = 11
    case yogaStrap = 12
    case stabilityBall = 13
    case foamRoller = 14
    case boxStepPlatform = 15
    case glovesWristWraps = 16
    case boxingGlovesPunchingBag = 17
    case ezBar = 18
    case cableMaschine = 19
    case legPressMaschine = 20
    case rowingMaschine = 21
    case stationaryBike = 22
    case treadmill = 23
    case stairClimber = 24
    case elliptical = 25
    case sled = 26
    case smithMaschine = 27
    case skiErg = 28
    case other = 100
    
    var displayName: String {
        let name: String
        
        switch self {
        case .exerciseMat:               name = "Exercise Mat"
        case .dumbbells:                 name = "Dumbbells"
        case .kettlebells:               name = "Kettlebells"
        case .resistanceBands:           name = "Resistance Bands"
        case .battleRopes:               name = "Battle Ropes"
        case .barbells:                  name = "Barbells"
        case .weightBench:               name = "Weight Bench"
        case .jumpRope:                  name = "Jump Rope"
        case .pullUpBar:                 name = "Pull-up Bar"
        case .medicineBall:              name = "Medicine Ball"
        case .yogaBlocks:                name = "Yoga Blocks"
        case .yogaStrap:                 name = "Yoga Strap"
        case .stabilityBall:             name = "Stability Ball"
        case .foamRoller:                name = "Foam Roller"
        case .boxStepPlatform:           name = "Box/Step Platform"
        case .glovesWristWraps:          name = "Gloves/Wrist Wraps"
        case .boxingGlovesPunchingBag:   name = "Boxing Gloves/Punching Bag"
        case .ezBar:                     name = "Ez Bar"
        case .cableMaschine:             name = "Cable Maschine"
        case .legPressMaschine:          name = "Leg Press Maschine"
        case .rowingMaschine:            name = "Rowing Maschine"
        case .stationaryBike:            name = "Stationary Bike"
        case .treadmill:                 name = "Treadmill"
        case .stairClimber:              name = "Stair Climber"
        case .elliptical:                name = "Elliptical"
        case .sled:                      name = "Sled"
        case .smithMaschine:             name = "Smith Maschine"
        case .skiErg:                    name = "Ski Erg"
        case .other:                     name = "Other"
        }
        
        return NSLocalizedString(name, comment: "\(self), equipment")
    }
    
    var symbolName: String {
        switch self {
        case .dumbbells:
            return "dumbbells"
        case .kettlebells:
            return "kettlebells"
        case .resistanceBands:
            return "resistanceBands"
        case .battleRopes:
            return "battleRopes"
        case .exerciseMat:
            return "exerciseMat"
        case .barbells:
            return "barbells"
        case .weightBench:
            return "weightBench"
        case .jumpRope:
            return "jumpRope"
        case .pullUpBar:
            return "pullUpBar"
        case .medicineBall:
            return "medicineBall"
        case .yogaBlocks:
            return "yogaBlocks"
        case .yogaStrap:
            return "yogaStrap"
        case .stabilityBall:
            return "stabilityBall"
        case .foamRoller:
            return "foamRoller"
        case .boxStepPlatform:
            return "yogaBlocks"
        case .glovesWristWraps:
            return "glovesAndWristWraps"
        case .boxingGlovesPunchingBag:
            return "boxingGlovesAndPunchingBag"
        case .ezBar:
            return "ezBar"
        case .cableMaschine:
            return "cableMaschine"
        case .legPressMaschine:
            return "legPressMaschine"
        case .rowingMaschine:
            return "rowingMaschine"
        case .stationaryBike:
            return "stationaryBike"
        case .treadmill:
            return "stationaryBike"
        case .stairClimber:
            return "stationaryBike"
        case .elliptical:
            return "stationaryBike"
        case .sled:
            return "battleRopes"
        case .smithMaschine:
            return "barbells"
        case .skiErg:
            return "rowingMaschine"
        case .other:
            return "questionmark"
        }
    }
    
    static func getEquipmentName(from rawValue: Int) -> String {
        return Equipment(rawValue: rawValue)?.displayName ?? Equipment.other.displayName
    }
    
    static func getEquipmentNames(from rawValues: [Int]) -> [String] {
        return rawValues.map { Equipment(rawValue: $0)?.displayName ?? Equipment.other.displayName }
    }
}
