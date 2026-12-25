//
//  ExerciseGuides.swift
//  TrainingLab
//
//  Copyright © 2026 Justus Besser. All rights reserved.
//
//  How to do every catalog exercise:
//  three cues, the common mistake and the muscles (`ExerciseInfoSheet`).
//  English here, translations in Localizable.xcstrings.
//

import Foundation

extension ExerciseGuide {

    /// By catalog exercise id. Built once: iOS relaunches the app when its
    /// language changes, so the text always matches it.
    static let all: [String: ExerciseGuide] = [
        // Dips
        "seed-exercise-dips": ExerciseGuide(
            cues: [NSLocalizedString("Grip parallel bars or two sturdy chairs, arms straight, body upright.", comment: "Exercise guide: Dips"),
                   NSLocalizedString("Lower until your upper arms are about level with the floor, elbows pointing back.", comment: "Exercise guide: Dips"),
                   NSLocalizedString("Press back up until your arms are straight.", comment: "Exercise guide: Dips")],
            mistake: NSLocalizedString("Don't let your shoulders creep up to your ears at the bottom; keep them down.", comment: "Exercise guide: Dips, common mistake"),
            main: [.triceps], also: [.chest, .frontDelts]),
        // Pushups
        "seed-exercise-pushups": ExerciseGuide(
            cues: [NSLocalizedString("Hands a little wider than your shoulders, body in one straight line.", comment: "Exercise guide: Pushups"),
                   NSLocalizedString("Lower your chest to just above the floor, elbows at about 45°.", comment: "Exercise guide: Pushups"),
                   NSLocalizedString("Push the floor away until your arms are straight.", comment: "Exercise guide: Pushups")],
            mistake: NSLocalizedString("Don't let your hips sag; keep your body in one straight line.", comment: "Exercise guide: common mistake, shared by several exercises"),
            main: [.chest, .triceps], also: [.frontDelts, .abs]),
        // Squats
        "seed-exercise-squats": ExerciseGuide(
            cues: [NSLocalizedString("Feet shoulder-width apart, toes turned out slightly.", comment: "Exercise guide: Squats"),
                   NSLocalizedString("Sit back and down, knees following your toes, chest up.", comment: "Exercise guide: Squats"),
                   NSLocalizedString("Go as low as you can with a flat back, then stand up through your whole foot.", comment: "Exercise guide: Squats")],
            mistake: NSLocalizedString("Don't let your knees cave inward; push them out over your toes.", comment: "Exercise guide: common mistake, shared by several exercises"),
            main: [.quads, .glutes], also: [.adductors, .hamstrings]),
        // Lat Pulldown
        "seed-exercise-lat-pulldown": ExerciseGuide(
            cues: [NSLocalizedString("Grip a little wider than your shoulders, thighs under the pad.", comment: "Exercise guide: Lat Pulldown"),
                   NSLocalizedString("Lead with your elbows and pull the bar to your upper chest.", comment: "Exercise guide: Lat Pulldown"),
                   NSLocalizedString("Let it rise slowly until your arms are straight.", comment: "Exercise guide: Lat Pulldown")],
            mistake: NSLocalizedString("Don't lean far back and swing the weight down; stay almost upright.", comment: "Exercise guide: Lat Pulldown, common mistake"),
            main: [.lats], also: [.upperBack, .biceps, .rearDelts]),
        // Pike Push-Up
        "seed-exercise-pike-push-up": ExerciseGuide(
            cues: [NSLocalizedString("Start in a push-up position, then walk your feet in until your hips are high, like an upside-down V.", comment: "Exercise guide: Pike Push-Up"),
                   NSLocalizedString("Lower the top of your head toward the floor between your hands.", comment: "Exercise guide: Pike Push-Up"),
                   NSLocalizedString("Press back up, keeping your hips high.", comment: "Exercise guide: Pike Push-Up")],
            mistake: NSLocalizedString("Don't let your hips drop, or it turns into a regular push-up.", comment: "Exercise guide: Pike Push-Up, common mistake"),
            main: [.frontDelts, .triceps], also: [.chest, .upperBack]),
        // Superman
        "seed-exercise-superman": ExerciseGuide(
            cues: [NSLocalizedString("Lie face down, arms stretched out in front.", comment: "Exercise guide: Superman"),
                   NSLocalizedString("Lift your arms, chest and legs a few centimeters off the floor at the same time.", comment: "Exercise guide: Superman"),
                   NSLocalizedString("Hold briefly, looking at the floor, then lower slowly.", comment: "Exercise guide: Superman")],
            mistake: NSLocalizedString("Don't throw your head back to get higher; keep looking at the floor.", comment: "Exercise guide: Superman, common mistake"),
            main: [.lowerBack], also: [.glutes, .hamstrings, .upperBack]),
        // Romanian Deadlift
        "seed-exercise-romanian-deadlift": ExerciseGuide(
            cues: [NSLocalizedString("Push your hips back and keep the bar close to your legs.", comment: "Exercise guide: Romanian Deadlift"),
                   NSLocalizedString("Knees slightly bent, back flat the whole way.", comment: "Exercise guide: Romanian Deadlift"),
                   NSLocalizedString("Lower until you feel your hamstrings stretch, then squeeze your glutes to stand up.", comment: "Exercise guide: Romanian Deadlift")],
            mistake: NSLocalizedString("Don't round your back to get lower; stop where it still stays flat.", comment: "Exercise guide: Romanian Deadlift, common mistake"),
            main: [.hamstrings, .glutes], also: [.lowerBack, .forearms]),
        // Bench Press
        "seed-exercise-bench-press": ExerciseGuide(
            cues: [NSLocalizedString("Lie on the bench with your eyes under the bar, shoulder blades pulled together and down, feet flat on the floor.", comment: "Exercise guide: Bench Press"),
                   NSLocalizedString("Lower the bar to mid-chest with elbows at about 45°.", comment: "Exercise guide: Bench Press"),
                   NSLocalizedString("Press up and slightly back, over your shoulders.", comment: "Exercise guide: Bench Press")],
            mistake: NSLocalizedString("Don't bounce the bar off your chest; touch it lightly, then press.", comment: "Exercise guide: common mistake, shared by several exercises"),
            main: [.chest], also: [.frontDelts, .triceps]),
        // Plank
        "seed-exercise-plank": ExerciseGuide(
            cues: [NSLocalizedString("Forearms on the floor, elbows under your shoulders.", comment: "Exercise guide: Plank"),
                   NSLocalizedString("Body in one straight line from head to heels.", comment: "Exercise guide: Plank"),
                   NSLocalizedString("Tense your stomach and glutes and keep breathing.", comment: "Exercise guide: Plank")],
            mistake: NSLocalizedString("Don't let your hips sag or stick up; keep them level with your shoulders.", comment: "Exercise guide: Plank, common mistake"),
            main: [.abs], also: [.obliques, .frontDelts, .glutes]),
        // Overhead Press
        "seed-exercise-overhead-press": ExerciseGuide(
            cues: [NSLocalizedString("Bar on your upper chest, hands just outside your shoulders.", comment: "Exercise guide: Overhead Press"),
                   NSLocalizedString("Tense your glutes and stomach, then press the bar straight up past your face.", comment: "Exercise guide: Overhead Press"),
                   NSLocalizedString("Finish with the bar over your mid-foot and your head between your arms.", comment: "Exercise guide: Overhead Press")],
            mistake: NSLocalizedString("Don't lean back into a hollow back; keep your stomach and glutes tight.", comment: "Exercise guide: common mistake, shared by several exercises"),
            main: [.frontDelts, .triceps], also: [.sideDelts, .upperBack, .abs]),
        // Seated Cable Row
        "seed-exercise-seated-cable-row": ExerciseGuide(
            cues: [NSLocalizedString("Sit tall, knees slightly bent, chest up.", comment: "Exercise guide: Seated Cable Row"),
                   NSLocalizedString("Pull the handle to your stomach, driving your elbows back.", comment: "Exercise guide: Seated Cable Row"),
                   NSLocalizedString("Squeeze your shoulder blades together, then let your arms straighten slowly.", comment: "Exercise guide: Seated Cable Row")],
            mistake: NSLocalizedString("Don't rock your torso back and forth; only your arms and shoulder blades move.", comment: "Exercise guide: Seated Cable Row, common mistake"),
            main: [.upperBack, .lats], also: [.rearDelts, .biceps]),
        // Barbell Row
        "seed-exercise-barbell-row": ExerciseGuide(
            cues: [NSLocalizedString("Hinge forward to about 45° with a flat back, the bar hanging below your shoulders.", comment: "Exercise guide: Barbell Row"),
                   NSLocalizedString("Pull the bar to your lower ribs, elbows close to your body.", comment: "Exercise guide: Barbell Row"),
                   NSLocalizedString("Lower it under control without standing up.", comment: "Exercise guide: Barbell Row")],
            mistake: NSLocalizedString("Don't stand up a little more with each rep; keep your torso at the same angle.", comment: "Exercise guide: Barbell Row, common mistake"),
            main: [.upperBack, .lats], also: [.rearDelts, .biceps, .lowerBack]),
        // Shoulder Press
        "seed-exercise-shoulder-press": ExerciseGuide(
            cues: [NSLocalizedString("Sit or stand tall, dumbbells at shoulder height, palms facing forward.", comment: "Exercise guide: Shoulder Press"),
                   NSLocalizedString("Press up until your arms are straight and the dumbbells are close together above your head.", comment: "Exercise guide: Shoulder Press"),
                   NSLocalizedString("Lower slowly back to shoulder height.", comment: "Exercise guide: Shoulder Press")],
            mistake: NSLocalizedString("Don't arch your lower back to push the weight up; take a lighter weight instead.", comment: "Exercise guide: common mistake, shared by several exercises"),
            main: [.frontDelts, .sideDelts], also: [.triceps, .upperBack]),
        // Machine Shoulder Press
        "seed-exercise-machine-shoulder-press": ExerciseGuide(
            cues: [NSLocalizedString("Set the seat so the handles start at shoulder height.", comment: "Exercise guide: Machine Shoulder Press"),
                   NSLocalizedString("With your back against the pad, press the handles up until your arms are almost straight.", comment: "Exercise guide: Machine Shoulder Press"),
                   NSLocalizedString("Lower slowly without letting the weights touch down.", comment: "Exercise guide: how-to step, shared by several exercises")],
            mistake: NSLocalizedString("Don't lift your hips off the seat to finish a rep; take a lighter weight instead.", comment: "Exercise guide: Machine Shoulder Press, common mistake"),
            main: [.frontDelts, .sideDelts], also: [.triceps]),
        // Lateral Raise
        "seed-exercise-lateral-raise": ExerciseGuide(
            cues: [NSLocalizedString("Stand tall, dumbbells at your sides, elbows slightly bent.", comment: "Exercise guide: Lateral Raise"),
                   NSLocalizedString("Raise your arms out to the sides to shoulder height, leading with the elbows.", comment: "Exercise guide: Lateral Raise"),
                   NSLocalizedString("Lower slowly; a light weight is enough.", comment: "Exercise guide: how-to step, shared by several exercises")],
            mistake: NSLocalizedString("Don't swing the weights up with your body; lift them slowly from your shoulders.", comment: "Exercise guide: common mistake, shared by several exercises"),
            main: [.sideDelts], also: [.frontDelts, .upperBack]),
        // Side Plank
        "seed-exercise-side-plank": ExerciseGuide(
            cues: [NSLocalizedString("Lie on your side, elbow under your shoulder, feet stacked.", comment: "Exercise guide: Side Plank"),
                   NSLocalizedString("Lift your hips until your body forms a straight line.", comment: "Exercise guide: Side Plank"),
                   NSLocalizedString("Hold, then switch sides.", comment: "Exercise guide: Side Plank")],
            mistake: NSLocalizedString("Don't let your hips drop toward the floor; keep them lifted.", comment: "Exercise guide: Side Plank, common mistake"),
            main: [.obliques], also: [.abs, .glutes]),
        // Rope Climb
        "seed-exercise-rope-climb": ExerciseGuide(
            cues: [NSLocalizedString("Grip the rope high, one hand above the other.", comment: "Exercise guide: Rope Climb"),
                   NSLocalizedString("Clamp the rope between your feet, push up with your legs and reach higher.", comment: "Exercise guide: Rope Climb"),
                   NSLocalizedString("Climb down hand under hand instead of sliding.", comment: "Exercise guide: Rope Climb")],
            mistake: NSLocalizedString("Don't climb with your arms only; push yourself up with your legs.", comment: "Exercise guide: Rope Climb, common mistake"),
            main: [.lats, .biceps], also: [.forearms, .upperBack, .abs]),
        // Bear Crawl
        "seed-exercise-bear-crawl": ExerciseGuide(
            cues: [NSLocalizedString("On hands and feet, knees bent and hovering a few centimeters above the floor.", comment: "Exercise guide: Bear Crawl"),
                   NSLocalizedString("Move the opposite hand and foot forward together in small steps.", comment: "Exercise guide: Bear Crawl"),
                   NSLocalizedString("Keep your back flat and your hips low.", comment: "Exercise guide: Bear Crawl")],
            mistake: NSLocalizedString("Don't push your hips high into the air; keep them low and your back flat.", comment: "Exercise guide: Bear Crawl, common mistake"),
            main: [.abs, .frontDelts], also: [.quads, .triceps]),
        // Back Squat
        "seed-exercise-back-squat": ExerciseGuide(
            cues: [NSLocalizedString("Bar on your upper back, feet shoulder-width, toes slightly out.", comment: "Exercise guide: Back Squat"),
                   NSLocalizedString("Brace your stomach, then bend your hips and knees together, knees tracking over your toes.", comment: "Exercise guide: Back Squat"),
                   NSLocalizedString("Go as deep as you can with a flat back, ideally until your thighs are level, then drive up.", comment: "Exercise guide: Back Squat")],
            mistake: NSLocalizedString("Don't let your heels lift or your knees cave in; keep your whole foot on the floor.", comment: "Exercise guide: Back Squat, common mistake"),
            main: [.quads, .glutes], also: [.adductors, .hamstrings, .lowerBack]),
        // Pull-ups
        "seed-exercise-pull-ups": ExerciseGuide(
            cues: [NSLocalizedString("Hang from the bar, hands a little wider than your shoulders, palms facing away.", comment: "Exercise guide: Pull-ups"),
                   NSLocalizedString("Pull your shoulder blades down, then pull until your chin is over the bar.", comment: "Exercise guide: Pull-ups"),
                   NSLocalizedString("Lower all the way down under control.", comment: "Exercise guide: how-to step, shared by several exercises")],
            mistake: NSLocalizedString("Don't kick or swing to get up; pull from a still hang.", comment: "Exercise guide: common mistake, shared by several exercises"),
            main: [.lats], also: [.biceps, .upperBack, .forearms]),
        // Barbell Curl
        "seed-exercise-barbell-curl": ExerciseGuide(
            cues: [NSLocalizedString("Stand tall, bar in front of your thighs, palms facing forward.", comment: "Exercise guide: Barbell Curl"),
                   NSLocalizedString("Curl the bar up, keeping your elbows at your sides.", comment: "Exercise guide: Barbell Curl"),
                   NSLocalizedString("Lower slowly until your arms are straight.", comment: "Exercise guide: how-to step, shared by several exercises")],
            mistake: NSLocalizedString("Don't swing your body to lift the weight; keep your torso still.", comment: "Exercise guide: common mistake, shared by several exercises"),
            main: [.biceps], also: [.forearms]),
        // Face Pull
        "seed-exercise-face-pull": ExerciseGuide(
            cues: [NSLocalizedString("Rope at face height, hold the ends with your palms facing each other.", comment: "Exercise guide: Face Pull"),
                   NSLocalizedString("Pull the rope toward your face, splitting the ends apart beside your ears.", comment: "Exercise guide: Face Pull"),
                   NSLocalizedString("Squeeze your shoulder blades together, then return slowly.", comment: "Exercise guide: how-to step, shared by several exercises")],
            mistake: NSLocalizedString("Don't take so much weight that you lean back; stay upright and pull with your shoulders.", comment: "Exercise guide: Face Pull, common mistake"),
            main: [.rearDelts, .upperBack], also: []),
        // Leg Press
        "seed-exercise-leg-press": ExerciseGuide(
            cues: [NSLocalizedString("Back and hips flat against the pad, feet shoulder-width on the platform.", comment: "Exercise guide: Leg Press"),
                   NSLocalizedString("Lower the platform until your knees are at about 90°.", comment: "Exercise guide: Leg Press"),
                   NSLocalizedString("Push through your whole foot without locking your knees at the top.", comment: "Exercise guide: how-to step, shared by several exercises")],
            mistake: NSLocalizedString("Don't go so deep that your hips roll off the pad; stop just before.", comment: "Exercise guide: Leg Press, common mistake"),
            main: [.quads, .glutes], also: [.adductors, .hamstrings]),
        // Dumbbell Floor Press
        "seed-exercise-dumbbell-floor-press": ExerciseGuide(
            cues: [NSLocalizedString("Lie on your back, knees bent, dumbbells above your chest.", comment: "Exercise guide: Dumbbell Floor Press"),
                   NSLocalizedString("Lower until your upper arms touch the floor, elbows at about 45°.", comment: "Exercise guide: Dumbbell Floor Press"),
                   NSLocalizedString("Pause briefly, then press back up.", comment: "Exercise guide: Dumbbell Floor Press")],
            mistake: NSLocalizedString("Don't drop your elbows onto the floor; set them down gently.", comment: "Exercise guide: Dumbbell Floor Press, common mistake"),
            main: [.chest, .triceps], also: [.frontDelts]),
        // Bicep Curl
        "seed-exercise-bicep-curl": ExerciseGuide(
            cues: [NSLocalizedString("Stand tall, dumbbells at your sides, palms facing forward.", comment: "Exercise guide: Bicep Curl"),
                   NSLocalizedString("Curl the weights up, keeping your elbows next to your body.", comment: "Exercise guide: Bicep Curl"),
                   NSLocalizedString("Lower slowly until your arms are straight.", comment: "Exercise guide: how-to step, shared by several exercises")],
            mistake: NSLocalizedString("Don't swing your body to lift the weight; keep your torso still.", comment: "Exercise guide: common mistake, shared by several exercises"),
            main: [.biceps], also: [.forearms]),
        // Dumbbell Bench Press
        "seed-exercise-dumbbell-bench-press": ExerciseGuide(
            cues: [NSLocalizedString("Lie on the bench, feet flat, dumbbells above your chest.", comment: "Exercise guide: Dumbbell Bench Press"),
                   NSLocalizedString("Lower them to the sides of your chest, elbows at about 45°.", comment: "Exercise guide: Dumbbell Bench Press"),
                   NSLocalizedString("Press up and slightly together over your chest.", comment: "Exercise guide: Dumbbell Bench Press")],
            mistake: NSLocalizedString("Don't let the dumbbells drift toward your face; press them up over your chest.", comment: "Exercise guide: Dumbbell Bench Press, common mistake"),
            main: [.chest], also: [.frontDelts, .triceps]),
        // Hammer Curls
        "seed-exercise-hammer-curls": ExerciseGuide(
            cues: [NSLocalizedString("Dumbbells at your sides, palms facing each other.", comment: "Exercise guide: Hammer Curls"),
                   NSLocalizedString("Curl up without turning your wrists, elbows by your sides.", comment: "Exercise guide: Hammer Curls"),
                   NSLocalizedString("Lower slowly until your arms are straight.", comment: "Exercise guide: how-to step, shared by several exercises")],
            mistake: NSLocalizedString("Don't swing your body to lift the weight; keep your torso still.", comment: "Exercise guide: common mistake, shared by several exercises"),
            main: [.biceps, .forearms], also: []),
        // Dead Bug
        "seed-exercise-dead-bug": ExerciseGuide(
            cues: [NSLocalizedString("Lie on your back, arms pointing at the ceiling, knees bent at 90° above your hips.", comment: "Exercise guide: Dead Bug"),
                   NSLocalizedString("Press your lower back into the floor.", comment: "Exercise guide: Dead Bug"),
                   NSLocalizedString("Slowly stretch out one arm and the opposite leg, then switch.", comment: "Exercise guide: Dead Bug")],
            mistake: NSLocalizedString("Don't let your lower back lift off the floor; make the movement smaller if it does.", comment: "Exercise guide: common mistake, shared by several exercises"),
            main: [.abs], also: [.obliques, .hipFlexors]),
        // Wrist Curl
        "seed-exercise-wrist-curl": ExerciseGuide(
            cues: [NSLocalizedString("Sit with your forearms on your thighs, palms up, wrists over your knees.", comment: "Exercise guide: Wrist Curl"),
                   NSLocalizedString("Let the dumbbell roll down toward your fingers.", comment: "Exercise guide: Wrist Curl"),
                   NSLocalizedString("Curl it back up with your wrists only.", comment: "Exercise guide: Wrist Curl")],
            mistake: NSLocalizedString("Don't lift your forearms off your thighs; only your wrists move.", comment: "Exercise guide: Wrist Curl, common mistake"),
            main: [.forearms], also: []),
        // Lunges
        "seed-exercise-lunges": ExerciseGuide(
            cues: [NSLocalizedString("Stand tall, then take a big step forward.", comment: "Exercise guide: Lunges"),
                   NSLocalizedString("Lower until both knees are at about 90°, the back knee just above the floor.", comment: "Exercise guide: Lunges"),
                   NSLocalizedString("Push through the front heel back to standing, then switch legs.", comment: "Exercise guide: how-to step, shared by several exercises")],
            mistake: NSLocalizedString("Don't let your front knee cave inward; keep it over your foot.", comment: "Exercise guide: common mistake, shared by several exercises"),
            main: [.quads, .glutes], also: [.hamstrings, .adductors]),
        // Leg Curl
        "seed-exercise-leg-curl": ExerciseGuide(
            cues: [NSLocalizedString("Set the pad so it sits just above your heels.", comment: "Exercise guide: Leg Curl"),
                   NSLocalizedString("Curl your heels toward your glutes.", comment: "Exercise guide: Leg Curl"),
                   NSLocalizedString("Return slowly until your legs are almost straight.", comment: "Exercise guide: Leg Curl")],
            mistake: NSLocalizedString("Don't lift your hips to swing the weight; keep them pressed into the pad.", comment: "Exercise guide: Leg Curl, common mistake"),
            main: [.hamstrings], also: [.calves]),
        // Goblet Squat
        "seed-exercise-goblet-squat": ExerciseGuide(
            cues: [NSLocalizedString("Hold a dumbbell upright at your chest, elbows pointing down.", comment: "Exercise guide: Goblet Squat"),
                   NSLocalizedString("Squat down between your knees, keeping your chest up.", comment: "Exercise guide: Goblet Squat"),
                   NSLocalizedString("Drive up through your whole foot.", comment: "Exercise guide: Goblet Squat")],
            mistake: NSLocalizedString("Don't round your back as you go down; keep your chest up.", comment: "Exercise guide: Goblet Squat, common mistake"),
            main: [.quads, .glutes], also: [.adductors, .abs]),
        // Flutter Kicks
        "seed-exercise-flutter-kicks": ExerciseGuide(
            cues: [NSLocalizedString("Lie on your back, hands under your hips, legs straight.", comment: "Exercise guide: how-to step, shared by several exercises"),
                   NSLocalizedString("Lift your legs a little off the floor.", comment: "Exercise guide: Flutter Kicks"),
                   NSLocalizedString("Kick them up and down in small, quick movements.", comment: "Exercise guide: Flutter Kicks")],
            mistake: NSLocalizedString("Don't let your lower back lift off the floor; make the movement smaller if it does.", comment: "Exercise guide: common mistake, shared by several exercises"),
            main: [.abs, .hipFlexors], also: []),
        // Hollow Body Hold
        "seed-exercise-hollow-body-hold": ExerciseGuide(
            cues: [NSLocalizedString("Lie on your back, arms stretched overhead.", comment: "Exercise guide: Hollow Body Hold"),
                   NSLocalizedString("Press your lower back into the floor and lift your arms, shoulders and legs.", comment: "Exercise guide: Hollow Body Hold"),
                   NSLocalizedString("Hold this position and keep breathing.", comment: "Exercise guide: how-to step, shared by several exercises")],
            mistake: NSLocalizedString("Don't let your lower back lift off the floor; make the movement smaller if it does.", comment: "Exercise guide: common mistake, shared by several exercises"),
            main: [.abs], also: [.hipFlexors, .obliques]),
        // Inverted Row
        "seed-exercise-inverted-row": ExerciseGuide(
            cues: [NSLocalizedString("Hang under a bar at hip height, body straight, heels on the floor.", comment: "Exercise guide: Inverted Row"),
                   NSLocalizedString("Pull your chest to the bar, squeezing your shoulder blades together.", comment: "Exercise guide: Inverted Row"),
                   NSLocalizedString("Lower yourself slowly until your arms are straight.", comment: "Exercise guide: Inverted Row")],
            mistake: NSLocalizedString("Don't let your hips sag; keep your body in one straight line.", comment: "Exercise guide: common mistake, shared by several exercises"),
            main: [.upperBack, .lats], also: [.biceps, .rearDelts]),
        // V-Ups
        "seed-exercise-v-ups": ExerciseGuide(
            cues: [NSLocalizedString("Lie flat, arms stretched overhead, legs straight.", comment: "Exercise guide: V-Ups"),
                   NSLocalizedString("Lift your arms and legs at the same time and reach for your toes.", comment: "Exercise guide: V-Ups"),
                   NSLocalizedString("Lower back down slowly.", comment: "Exercise guide: V-Ups")],
            mistake: NSLocalizedString("Don't swing up and drop back down; move slowly both ways.", comment: "Exercise guide: V-Ups, common mistake"),
            main: [.abs], also: [.hipFlexors]),
        // Mountain Climbers
        "seed-exercise-mountain-climbers": ExerciseGuide(
            cues: [NSLocalizedString("Start in a push-up position, hands under your shoulders.", comment: "Exercise guide: Mountain Climbers"),
                   NSLocalizedString("Drive one knee toward your chest, then switch legs quickly.", comment: "Exercise guide: Mountain Climbers"),
                   NSLocalizedString("Keep your hips level with your shoulders.", comment: "Exercise guide: how-to step, shared by several exercises")],
            mistake: NSLocalizedString("Don't let your hips bounce up and down; keep them steady.", comment: "Exercise guide: common mistake, shared by several exercises"),
            main: [.abs, .hipFlexors], also: [.frontDelts, .quads]),
        // Thruster
        "seed-exercise-thruster": ExerciseGuide(
            cues: [NSLocalizedString("Dumbbells at your shoulders, feet shoulder-width.", comment: "Exercise guide: Thruster"),
                   NSLocalizedString("Squat down, then stand up explosively.", comment: "Exercise guide: Thruster"),
                   NSLocalizedString("Use that drive to press the dumbbells overhead in one movement.", comment: "Exercise guide: Thruster")],
            mistake: NSLocalizedString("Don't stop at the top of the squat and press with your arms only; make it one movement.", comment: "Exercise guide: Thruster, common mistake"),
            main: [.quads, .glutes, .frontDelts], also: [.triceps, .abs]),
        // Chin-Ups
        "seed-exercise-chin-ups": ExerciseGuide(
            cues: [NSLocalizedString("Hang from the bar, hands shoulder-width, palms facing you.", comment: "Exercise guide: Chin-Ups"),
                   NSLocalizedString("Pull until your chin is over the bar, driving your elbows down.", comment: "Exercise guide: Chin-Ups"),
                   NSLocalizedString("Lower all the way down under control.", comment: "Exercise guide: how-to step, shared by several exercises")],
            mistake: NSLocalizedString("Don't kick or swing to get up; pull from a still hang.", comment: "Exercise guide: common mistake, shared by several exercises"),
            main: [.lats, .biceps], also: [.upperBack, .forearms]),
        // Tricep Pushdown
        "seed-exercise-tricep-pushdown": ExerciseGuide(
            cues: [NSLocalizedString("Stand close to the cable, elbows tucked at your sides.", comment: "Exercise guide: Tricep Pushdown"),
                   NSLocalizedString("Push the bar or rope down until your arms are straight.", comment: "Exercise guide: Tricep Pushdown"),
                   NSLocalizedString("Let it come back up to about chest height without moving your elbows.", comment: "Exercise guide: Tricep Pushdown")],
            mistake: NSLocalizedString("Don't lean over the weight and push with your shoulders; stand tall and move only your forearms.", comment: "Exercise guide: Tricep Pushdown, common mistake"),
            main: [.triceps], also: []),
        // Ab Wheel Rollout
        "seed-exercise-ab-wheel-rollout": ExerciseGuide(
            cues: [NSLocalizedString("Kneel with the wheel under your shoulders.", comment: "Exercise guide: Ab Wheel Rollout"),
                   NSLocalizedString("Roll forward slowly, back flat and stomach tight.", comment: "Exercise guide: Ab Wheel Rollout"),
                   NSLocalizedString("Go only as far as you can hold the position, then pull back with your abs.", comment: "Exercise guide: Ab Wheel Rollout")],
            mistake: NSLocalizedString("Don't let your lower back sag; roll out only as far as you can keep it flat.", comment: "Exercise guide: Ab Wheel Rollout, common mistake"),
            main: [.abs], also: [.lats, .obliques]),
        // Incline Dumbbell Press
        "seed-exercise-incline-dumbbell-press": ExerciseGuide(
            cues: [NSLocalizedString("Set the bench to about 30°, dumbbells above your upper chest.", comment: "Exercise guide: Incline Dumbbell Press"),
                   NSLocalizedString("Lower them to the sides of your upper chest, elbows at about 45°.", comment: "Exercise guide: Incline Dumbbell Press"),
                   NSLocalizedString("Press up and slightly together.", comment: "Exercise guide: Incline Dumbbell Press")],
            mistake: NSLocalizedString("Don't set the bench too steep, or your shoulders take over; about 30° is enough.", comment: "Exercise guide: Incline Dumbbell Press, common mistake"),
            main: [.chest], also: [.frontDelts, .triceps]),
        // Incline Bench Press
        "seed-exercise-incline-bench-press": ExerciseGuide(
            cues: [NSLocalizedString("Bench at about 30°, shoulder blades pulled together.", comment: "Exercise guide: Incline Bench Press"),
                   NSLocalizedString("Lower the bar to your upper chest.", comment: "Exercise guide: Incline Bench Press"),
                   NSLocalizedString("Press it up over your shoulders.", comment: "Exercise guide: Incline Bench Press")],
            mistake: NSLocalizedString("Don't bounce the bar off your chest; touch it lightly, then press.", comment: "Exercise guide: common mistake, shared by several exercises"),
            main: [.chest], also: [.frontDelts, .triceps]),
        // Assisted Pull-Up
        "seed-exercise-assisted-pull-up": ExerciseGuide(
            cues: [NSLocalizedString("Choose enough assistance to do every rep cleanly: more weight means more help.", comment: "Exercise guide: Assisted Pull-Up"),
                   NSLocalizedString("Kneel or stand on the platform and pull until your chin is over the bar.", comment: "Exercise guide: Assisted Pull-Up"),
                   NSLocalizedString("Lower all the way down under control.", comment: "Exercise guide: how-to step, shared by several exercises")],
            mistake: NSLocalizedString("Don't let the platform bounce you up; pull yourself up and lower slowly.", comment: "Exercise guide: Assisted Pull-Up, common mistake"),
            main: [.lats], also: [.biceps, .upperBack]),
        // Deadlifts
        "seed-exercise-deadlifts": ExerciseGuide(
            cues: [NSLocalizedString("Bar over your mid-foot, shins close, hands just outside your legs.", comment: "Exercise guide: Deadlifts"),
                   NSLocalizedString("Flat back, chest up, then push the floor away and stand up.", comment: "Exercise guide: Deadlifts"),
                   NSLocalizedString("Keep the bar close to your legs on the way up and down.", comment: "Exercise guide: Deadlifts")],
            mistake: NSLocalizedString("Don't pull with a rounded back; take a lighter weight if it won't stay flat.", comment: "Exercise guide: Deadlifts, common mistake"),
            main: [.glutes, .hamstrings, .lowerBack], also: [.quads, .upperBack, .forearms]),
        // Calf Raise
        "seed-exercise-calf-raise": ExerciseGuide(
            cues: [NSLocalizedString("Stand on the balls of your feet, ideally on a step so your heels can drop lower.", comment: "Exercise guide: Calf Raise"),
                   NSLocalizedString("Rise as high as you can onto your toes.", comment: "Exercise guide: how-to step, shared by several exercises"),
                   NSLocalizedString("Lower your heels slowly until you feel a stretch in your calves.", comment: "Exercise guide: how-to step, shared by several exercises")],
            mistake: NSLocalizedString("Don't bounce through short reps; go all the way up and down slowly.", comment: "Exercise guide: common mistake, shared by several exercises"),
            main: [.calves], also: []),
        // Reverse Crunch
        "seed-exercise-reverse-crunch": ExerciseGuide(
            cues: [NSLocalizedString("Lie on your back, knees bent at 90° above your hips, hands by your sides.", comment: "Exercise guide: Reverse Crunch"),
                   NSLocalizedString("Curl your hips off the floor, bringing your knees toward your chest.", comment: "Exercise guide: Reverse Crunch"),
                   NSLocalizedString("Lower your legs slowly back to the start.", comment: "Exercise guide: Reverse Crunch")],
            mistake: NSLocalizedString("Don't swing your legs to get your hips up; lift them with your abs.", comment: "Exercise guide: Reverse Crunch, common mistake"),
            main: [.abs], also: [.hipFlexors, .obliques]),
        // Crunch
        "seed-exercise-crunch": ExerciseGuide(
            cues: [NSLocalizedString("Lie on your back, knees bent, feet flat, hands at your temples.", comment: "Exercise guide: Crunch"),
                   NSLocalizedString("Curl your shoulders off the floor by tightening your stomach.", comment: "Exercise guide: Crunch"),
                   NSLocalizedString("Lower slowly without resting your head.", comment: "Exercise guide: Crunch")],
            mistake: NSLocalizedString("Don't pull on your head with your hands; they only rest at your temples.", comment: "Exercise guide: common mistake, shared by several exercises"),
            main: [.abs], also: [.obliques]),
        // Dumbbell Row
        "seed-exercise-dumbbell-row": ExerciseGuide(
            cues: [NSLocalizedString("One knee and one hand on the bench, back flat.", comment: "Exercise guide: Dumbbell Row"),
                   NSLocalizedString("Pull the dumbbell toward your hip, elbow close to your body.", comment: "Exercise guide: Dumbbell Row"),
                   NSLocalizedString("Lower it slowly until your arm is straight, then switch sides.", comment: "Exercise guide: Dumbbell Row")],
            mistake: NSLocalizedString("Don't twist your torso to lift the weight; keep your shoulders level.", comment: "Exercise guide: Dumbbell Row, common mistake"),
            main: [.lats, .upperBack], also: [.biceps, .rearDelts]),
        // Chest Dip
        "seed-exercise-chest-dip": ExerciseGuide(
            cues: [NSLocalizedString("Grip the bars and lean your torso forward.", comment: "Exercise guide: Chest Dip"),
                   NSLocalizedString("Lower until you feel a stretch in your chest, elbows slightly out.", comment: "Exercise guide: Chest Dip"),
                   NSLocalizedString("Press back up while staying leaned forward.", comment: "Exercise guide: Chest Dip")],
            mistake: NSLocalizedString("Don't go so deep that your shoulders roll forward; stop when you feel the stretch.", comment: "Exercise guide: Chest Dip, common mistake"),
            main: [.chest], also: [.triceps, .frontDelts]),
        // Sumo Squat
        "seed-exercise-sumo-squat": ExerciseGuide(
            cues: [NSLocalizedString("Feet wide, toes turned out, a dumbbell hanging between your legs.", comment: "Exercise guide: Sumo Squat"),
                   NSLocalizedString("Squat straight down, pushing your knees out over your toes.", comment: "Exercise guide: Sumo Squat"),
                   NSLocalizedString("Stand up through your whole foot, chest up.", comment: "Exercise guide: Sumo Squat")],
            mistake: NSLocalizedString("Don't let your knees cave inward; push them out over your toes.", comment: "Exercise guide: common mistake, shared by several exercises"),
            main: [.glutes, .adductors], also: [.quads, .hamstrings]),
        // Hip Thrust
        "seed-exercise-hip-thrust": ExerciseGuide(
            cues: [NSLocalizedString("Upper back against the bench, bar over your hips, feet flat.", comment: "Exercise guide: Hip Thrust"),
                   NSLocalizedString("Drive your hips up until your body is straight from shoulders to knees.", comment: "Exercise guide: Hip Thrust"),
                   NSLocalizedString("Squeeze your glutes at the top, then lower slowly.", comment: "Exercise guide: how-to step, shared by several exercises")],
            mistake: NSLocalizedString("Don't arch your lower back to get higher; the movement comes from your hips.", comment: "Exercise guide: common mistake, shared by several exercises"),
            main: [.glutes], also: [.hamstrings, .quads]),
        // Leg Extension
        "seed-exercise-leg-extension": ExerciseGuide(
            cues: [NSLocalizedString("Set the pad so it rests on your lower shins, knees in line with the machine's pivot.", comment: "Exercise guide: Leg Extension"),
                   NSLocalizedString("Straighten your legs fully.", comment: "Exercise guide: Leg Extension"),
                   NSLocalizedString("Lower slowly without letting the weight touch down.", comment: "Exercise guide: Leg Extension")],
            mistake: NSLocalizedString("Don't kick the weight up; lift it smoothly and lower it slowly.", comment: "Exercise guide: Leg Extension, common mistake"),
            main: [.quads], also: []),
        // Glute Bridge
        "seed-exercise-glute-bridge": ExerciseGuide(
            cues: [NSLocalizedString("Lie on your back, knees bent, feet flat and close to your hips.", comment: "Exercise guide: Glute Bridge"),
                   NSLocalizedString("Push through your heels and lift your hips until your body is straight from shoulders to knees.", comment: "Exercise guide: Glute Bridge"),
                   NSLocalizedString("Squeeze your glutes at the top, then lower slowly.", comment: "Exercise guide: how-to step, shared by several exercises")],
            mistake: NSLocalizedString("Don't arch your lower back to get higher; the movement comes from your hips.", comment: "Exercise guide: common mistake, shared by several exercises"),
            main: [.glutes], also: [.hamstrings]),
        // Seated Calf Raise
        "seed-exercise-seated-calf-raise": ExerciseGuide(
            cues: [NSLocalizedString("Sit with the pad on your thighs and the balls of your feet on the platform.", comment: "Exercise guide: Seated Calf Raise"),
                   NSLocalizedString("Raise your heels as high as you can.", comment: "Exercise guide: Seated Calf Raise"),
                   NSLocalizedString("Lower your heels slowly until you feel a stretch in your calves.", comment: "Exercise guide: how-to step, shared by several exercises")],
            mistake: NSLocalizedString("Don't bounce through short reps; go all the way up and down slowly.", comment: "Exercise guide: common mistake, shared by several exercises"),
            main: [.calves], also: []),
        // Bicycle Crunches
        "seed-exercise-bicycle-crunches": ExerciseGuide(
            cues: [NSLocalizedString("Lie on your back, hands at your temples, legs lifted.", comment: "Exercise guide: Bicycle Crunches"),
                   NSLocalizedString("Bring one elbow toward the opposite knee while stretching the other leg.", comment: "Exercise guide: Bicycle Crunches"),
                   NSLocalizedString("Switch sides in a slow, controlled rhythm.", comment: "Exercise guide: Bicycle Crunches")],
            mistake: NSLocalizedString("Don't pull on your head with your hands; they only rest at your temples.", comment: "Exercise guide: common mistake, shared by several exercises"),
            main: [.obliques, .abs], also: [.hipFlexors]),
        // Russian Twists
        "seed-exercise-russian-twists": ExerciseGuide(
            cues: [NSLocalizedString("Sit with your knees bent and lean back slightly with a straight back.", comment: "Exercise guide: Russian Twists"),
                   NSLocalizedString("Rotate your torso to one side, then the other.", comment: "Exercise guide: Russian Twists"),
                   NSLocalizedString("Lift your feet off the floor to make it harder.", comment: "Exercise guide: Russian Twists")],
            mistake: NSLocalizedString("Don't move only your arms; turn your whole torso.", comment: "Exercise guide: Russian Twists, common mistake"),
            main: [.obliques], also: [.abs, .hipFlexors]),
        // Bulgarian Split Squat
        "seed-exercise-bulgarian-split-squat": ExerciseGuide(
            cues: [NSLocalizedString("Rear foot on the bench, a dumbbell in each hand, front foot far enough forward that your knee stays over it.", comment: "Exercise guide: Bulgarian Split Squat"),
                   NSLocalizedString("Lower straight down until the back knee nearly touches the floor.", comment: "Exercise guide: how-to step, shared by several exercises"),
                   NSLocalizedString("Drive up through the front heel; switch legs after your reps.", comment: "Exercise guide: how-to step, shared by several exercises")],
            mistake: NSLocalizedString("Don't stand too close to the bench, or your front heel lifts; step further forward.", comment: "Exercise guide: Bulgarian Split Squat, common mistake"),
            main: [.quads, .glutes], also: [.adductors, .hamstrings, .calves]),
        // Skullcrushers
        "seed-exercise-skullcrushers": ExerciseGuide(
            cues: [NSLocalizedString("Lie on the bench, the bar above your chest with your arms straight.", comment: "Exercise guide: Skullcrushers"),
                   NSLocalizedString("Bend only at the elbows and lower the bar toward your forehead.", comment: "Exercise guide: Skullcrushers"),
                   NSLocalizedString("Straighten your arms again, elbows pointing up.", comment: "Exercise guide: how-to step, shared by several exercises")],
            mistake: NSLocalizedString("Don't let your elbows flare out to the sides; keep them pointing up.", comment: "Exercise guide: common mistake, shared by several exercises"),
            main: [.triceps], also: []),
        // Jump Rope
        "seed-exercise-jump-rope": ExerciseGuide(
            cues: [NSLocalizedString("Hold the handles at hip height, elbows close to your body.", comment: "Exercise guide: Jump Rope"),
                   NSLocalizedString("Turn the rope with your wrists, not your arms.", comment: "Exercise guide: Jump Rope"),
                   NSLocalizedString("Make small, light jumps on the balls of your feet.", comment: "Exercise guide: Jump Rope")],
            mistake: NSLocalizedString("Don't jump too high or land on your heels; small hops on the balls of your feet are enough.", comment: "Exercise guide: Jump Rope, common mistake"),
            main: [.calves], also: [.quads, .forearms]),
        // Decline Bench Press
        "seed-exercise-decline-bench-press": ExerciseGuide(
            cues: [NSLocalizedString("Hook your feet under the pads and lie back on the decline bench.", comment: "Exercise guide: Decline Bench Press"),
                   NSLocalizedString("Lower the bar to your lower chest, elbows at about 45°.", comment: "Exercise guide: Decline Bench Press"),
                   NSLocalizedString("Press it back up over your chest.", comment: "Exercise guide: Decline Bench Press")],
            mistake: NSLocalizedString("Don't bounce the bar off your chest; touch it lightly, then press.", comment: "Exercise guide: common mistake, shared by several exercises"),
            main: [.chest], also: [.triceps, .frontDelts]),
        // Machine Chest Press
        "seed-exercise-machine-chest-press": ExerciseGuide(
            cues: [NSLocalizedString("Set the seat so the handles are at mid-chest height.", comment: "Exercise guide: Machine Chest Press"),
                   NSLocalizedString("Press the handles forward until your arms are almost straight.", comment: "Exercise guide: Machine Chest Press"),
                   NSLocalizedString("Let them come back slowly until you feel a stretch in your chest.", comment: "Exercise guide: how-to step, shared by several exercises")],
            mistake: NSLocalizedString("Don't let your shoulders roll forward as you press; keep your back against the pad.", comment: "Exercise guide: common mistake, shared by several exercises"),
            main: [.chest], also: [.triceps, .frontDelts]),
        // Machine Incline Chest Press
        "seed-exercise-machine-incline-chest-press": ExerciseGuide(
            cues: [NSLocalizedString("Set the seat so the handles start at upper-chest height.", comment: "Exercise guide: Machine Incline Chest Press"),
                   NSLocalizedString("Press up and forward until your arms are almost straight.", comment: "Exercise guide: Machine Incline Chest Press"),
                   NSLocalizedString("Let them come back slowly until you feel a stretch in your chest.", comment: "Exercise guide: how-to step, shared by several exercises")],
            mistake: NSLocalizedString("Don't let your shoulders roll forward as you press; keep your back against the pad.", comment: "Exercise guide: common mistake, shared by several exercises"),
            main: [.chest], also: [.frontDelts, .triceps]),
        // Diamond Push-Up
        "seed-exercise-diamond-push-up": ExerciseGuide(
            cues: [NSLocalizedString("Hands together under your chest, thumbs and index fingers forming a diamond.", comment: "Exercise guide: Diamond Push-Up"),
                   NSLocalizedString("Lower your chest to your hands, elbows close to your body.", comment: "Exercise guide: Diamond Push-Up"),
                   NSLocalizedString("Push back up until your arms are straight.", comment: "Exercise guide: how-to step, shared by several exercises")],
            mistake: NSLocalizedString("Don't let your hips sag; keep your body in one straight line.", comment: "Exercise guide: common mistake, shared by several exercises"),
            main: [.triceps, .chest], also: [.frontDelts]),
        // Dumbbell Fly
        "seed-exercise-dumbbell-fly": ExerciseGuide(
            cues: [NSLocalizedString("Lie on the bench, dumbbells above your chest, palms facing each other.", comment: "Exercise guide: Dumbbell Fly"),
                   NSLocalizedString("With a slight bend in your elbows, open your arms until you feel a stretch in your chest.", comment: "Exercise guide: Dumbbell Fly"),
                   NSLocalizedString("Bring the dumbbells back together in an arc, as if hugging a tree.", comment: "Exercise guide: Dumbbell Fly")],
            mistake: NSLocalizedString("Don't lower the dumbbells too far or turn it into a press; keep the elbow angle fixed.", comment: "Exercise guide: Dumbbell Fly, common mistake"),
            main: [.chest], also: [.frontDelts]),
        // Cable Crossover
        "seed-exercise-cable-crossover": ExerciseGuide(
            cues: [NSLocalizedString("Stand between the cables, handles set high, one foot slightly forward.", comment: "Exercise guide: Cable Crossover"),
                   NSLocalizedString("Bring the handles down and together in front of your hips, elbows slightly bent.", comment: "Exercise guide: Cable Crossover"),
                   NSLocalizedString("Let your arms open slowly until you feel a stretch in your chest.", comment: "Exercise guide: Cable Crossover")],
            mistake: NSLocalizedString("Don't bend and straighten your arms like a press; keep the elbow angle fixed.", comment: "Exercise guide: Cable Crossover, common mistake"),
            main: [.chest], also: [.frontDelts]),
        // Pec Deck
        "seed-exercise-pec-deck": ExerciseGuide(
            cues: [NSLocalizedString("Set the seat so the handles are at chest height.", comment: "Exercise guide: Pec Deck"),
                   NSLocalizedString("Bring the handles together in front of your chest, elbows slightly bent.", comment: "Exercise guide: Pec Deck"),
                   NSLocalizedString("Let them open slowly until you feel a stretch in your chest.", comment: "Exercise guide: Pec Deck")],
            mistake: NSLocalizedString("Don't let the weight pull your arms back too far; stop at a comfortable stretch.", comment: "Exercise guide: Pec Deck, common mistake"),
            main: [.chest], also: [.frontDelts]),
        // Dumbbell Pullover
        "seed-exercise-dumbbell-pullover": ExerciseGuide(
            cues: [NSLocalizedString("Lie on the bench and hold one dumbbell with both hands above your chest.", comment: "Exercise guide: Dumbbell Pullover"),
                   NSLocalizedString("With slightly bent elbows, lower it behind your head until you feel a stretch.", comment: "Exercise guide: Dumbbell Pullover"),
                   NSLocalizedString("Pull it back over your chest in the same arc.", comment: "Exercise guide: Dumbbell Pullover")],
            mistake: NSLocalizedString("Don't arch your lower back to get the weight further back; keep your ribs down.", comment: "Exercise guide: Dumbbell Pullover, common mistake"),
            main: [.chest, .lats], also: [.triceps]),
        // Incline Push-Up
        "seed-exercise-incline-push-up": ExerciseGuide(
            cues: [NSLocalizedString("Hands on a bench or sturdy edge, a little wider than your shoulders.", comment: "Exercise guide: Incline Push-Up"),
                   NSLocalizedString("Lower your chest to the edge, body in one straight line.", comment: "Exercise guide: Incline Push-Up"),
                   NSLocalizedString("Push away until your arms are straight; the lower the edge, the harder it gets.", comment: "Exercise guide: Incline Push-Up")],
            mistake: NSLocalizedString("Don't let your hips sag; keep your body in one straight line.", comment: "Exercise guide: common mistake, shared by several exercises"),
            main: [.chest], also: [.triceps, .frontDelts]),
        // Sumo Deadlift
        "seed-exercise-sumo-deadlift": ExerciseGuide(
            cues: [NSLocalizedString("Feet wide, toes turned out, hands on the bar inside your knees.", comment: "Exercise guide: Sumo Deadlift"),
                   NSLocalizedString("Push your knees out, chest up, back flat.", comment: "Exercise guide: Sumo Deadlift"),
                   NSLocalizedString("Push the floor apart with your feet and stand up, the bar close to your body.", comment: "Exercise guide: Sumo Deadlift")],
            mistake: NSLocalizedString("Don't let your hips shoot up first; hips and chest rise together.", comment: "Exercise guide: Sumo Deadlift, common mistake"),
            main: [.glutes, .adductors, .hamstrings], also: [.quads, .lowerBack, .upperBack]),
        // Trap Bar Deadlift
        "seed-exercise-trap-bar-deadlift": ExerciseGuide(
            cues: [NSLocalizedString("Stand in the middle of the bar, feet hip-width.", comment: "Exercise guide: Trap Bar Deadlift"),
                   NSLocalizedString("Grip the handles, chest up, back flat, hips lower than in a normal deadlift.", comment: "Exercise guide: Trap Bar Deadlift"),
                   NSLocalizedString("Push through your whole foot and stand up tall.", comment: "Exercise guide: Trap Bar Deadlift")],
            mistake: NSLocalizedString("Don't round your back at the start; take a lighter weight if it won't stay flat.", comment: "Exercise guide: Trap Bar Deadlift, common mistake"),
            main: [.quads, .glutes], also: [.hamstrings, .lowerBack, .forearms]),
        // Rack Pull
        "seed-exercise-rack-pull": ExerciseGuide(
            cues: [NSLocalizedString("Set the bar on the safety pins at about knee height.", comment: "Exercise guide: Rack Pull"),
                   NSLocalizedString("Grip just outside your legs, back flat, shoulders over the bar.", comment: "Exercise guide: Rack Pull"),
                   NSLocalizedString("Drive your hips forward to stand tall, then lower the bar to the pins under control.", comment: "Exercise guide: Rack Pull")],
            mistake: NSLocalizedString("Don't lean back at the top; just stand up straight.", comment: "Exercise guide: Rack Pull, common mistake"),
            main: [.lowerBack, .glutes, .upperBack], also: [.hamstrings, .forearms]),
        // Pendlay Row
        "seed-exercise-pendlay-row": ExerciseGuide(
            cues: [NSLocalizedString("Bar on the floor, torso almost parallel to it, back flat.", comment: "Exercise guide: Pendlay Row"),
                   NSLocalizedString("Pull the bar explosively to your lower chest.", comment: "Exercise guide: Pendlay Row"),
                   NSLocalizedString("Set it back on the floor every rep and reset.", comment: "Exercise guide: Pendlay Row")],
            mistake: NSLocalizedString("Don't raise your torso to move the bar; only your arms and back move.", comment: "Exercise guide: Pendlay Row, common mistake"),
            main: [.upperBack, .lats], also: [.rearDelts, .biceps, .lowerBack]),
        // T-Bar Row
        "seed-exercise-t-bar-row": ExerciseGuide(
            cues: [NSLocalizedString("Straddle the bar, hinge forward with a flat back and grip the handle.", comment: "Exercise guide: T-Bar Row"),
                   NSLocalizedString("Pull the handle to your chest, squeezing your shoulder blades together.", comment: "Exercise guide: T-Bar Row"),
                   NSLocalizedString("Lower it until your arms are straight, keeping your back flat.", comment: "Exercise guide: T-Bar Row")],
            mistake: NSLocalizedString("Don't stand up as you pull; keep your torso at the same angle.", comment: "Exercise guide: T-Bar Row, common mistake"),
            main: [.upperBack, .lats], also: [.rearDelts, .biceps, .lowerBack]),
        // Machine Row
        "seed-exercise-machine-row": ExerciseGuide(
            cues: [NSLocalizedString("Set the seat so the handles are at chest height, chest against the pad.", comment: "Exercise guide: Machine Row"),
                   NSLocalizedString("Pull the handles back, driving your elbows past your body.", comment: "Exercise guide: Machine Row"),
                   NSLocalizedString("Squeeze your shoulder blades together, then let the handles go forward slowly.", comment: "Exercise guide: Machine Row")],
            mistake: NSLocalizedString("Don't lean back off the pad to move the weight; stay against it.", comment: "Exercise guide: Machine Row, common mistake"),
            main: [.upperBack, .lats], also: [.rearDelts, .biceps]),
        // Chest-Supported Row
        "seed-exercise-chest-supported-row": ExerciseGuide(
            cues: [NSLocalizedString("Lie face down on an incline bench, a dumbbell in each hand.", comment: "Exercise guide: Chest-Supported Row"),
                   NSLocalizedString("Pull the dumbbells toward your hips, elbows close to your body.", comment: "Exercise guide: Chest-Supported Row"),
                   NSLocalizedString("Lower slowly until your arms are straight.", comment: "Exercise guide: how-to step, shared by several exercises")],
            mistake: NSLocalizedString("Don't lift your chest off the bench to swing the weights; keep it on the pad.", comment: "Exercise guide: Chest-Supported Row, common mistake"),
            main: [.upperBack, .lats], also: [.rearDelts, .biceps]),
        // Straight-Arm Pulldown
        "seed-exercise-straight-arm-pulldown": ExerciseGuide(
            cues: [NSLocalizedString("Stand facing the cable, bar set high, arms straight in front.", comment: "Exercise guide: Straight-Arm Pulldown"),
                   NSLocalizedString("Lean forward slightly and pull the bar down to your thighs in an arc, arms almost straight.", comment: "Exercise guide: Straight-Arm Pulldown"),
                   NSLocalizedString("Let it rise slowly to about eye level.", comment: "Exercise guide: Straight-Arm Pulldown")],
            mistake: NSLocalizedString("Don't bend your elbows and turn it into a pushdown; your arms stay almost straight.", comment: "Exercise guide: Straight-Arm Pulldown, common mistake"),
            main: [.lats], also: [.triceps]),
        // Cable Pullover
        "seed-exercise-cable-pullover": ExerciseGuide(
            cues: [NSLocalizedString("Kneel or stand facing a high cable, rope or bar in both hands.", comment: "Exercise guide: Cable Pullover"),
                   NSLocalizedString("Keep your arms almost straight and pull down in an arc to your hips.", comment: "Exercise guide: Cable Pullover"),
                   NSLocalizedString("Return slowly until you feel a stretch under your arms.", comment: "Exercise guide: Cable Pullover")],
            mistake: NSLocalizedString("Don't rock your torso to move the weight; only your arms move.", comment: "Exercise guide: Cable Pullover, common mistake"),
            main: [.lats], also: [.triceps, .chest]),
        // Back Extension
        "seed-exercise-hyperextension": ExerciseGuide(
            cues: [NSLocalizedString("Hips on the pad, heels under the foot rests, arms crossed on your chest.", comment: "Exercise guide: Back Extension"),
                   NSLocalizedString("Lower your torso slowly with a flat back.", comment: "Exercise guide: Back Extension"),
                   NSLocalizedString("Raise it until your body is in a straight line, squeezing your glutes.", comment: "Exercise guide: Back Extension")],
            mistake: NSLocalizedString("Don't swing up past a straight line into a hollow back; stop when your body is straight.", comment: "Exercise guide: Back Extension, common mistake"),
            main: [.lowerBack, .glutes], also: [.hamstrings]),
        // Good Morning
        "seed-exercise-good-morning": ExerciseGuide(
            cues: [NSLocalizedString("Bar on your upper back, feet hip-width, knees slightly bent.", comment: "Exercise guide: Good Morning"),
                   NSLocalizedString("Push your hips back and lower your chest with a flat back.", comment: "Exercise guide: Good Morning"),
                   NSLocalizedString("Go until you feel your hamstrings stretch, then drive your hips forward to stand up.", comment: "Exercise guide: Good Morning")],
            mistake: NSLocalizedString("Don't round your back to go lower; start light, this lift isn't for heavy weights.", comment: "Exercise guide: Good Morning, common mistake"),
            main: [.hamstrings, .lowerBack], also: [.glutes]),
        // Dead Hang
        "seed-exercise-dead-hang": ExerciseGuide(
            cues: [NSLocalizedString("Grip the bar a little wider than your shoulders, palms facing away.", comment: "Exercise guide: Dead Hang"),
                   NSLocalizedString("Hang with straight arms and let your body relax.", comment: "Exercise guide: Dead Hang"),
                   NSLocalizedString("Breathe calmly and hold for the time.", comment: "Exercise guide: Dead Hang")],
            mistake: NSLocalizedString("Don't just drop from a high bar when your grip gives out; put a box underneath to step down onto.", comment: "Exercise guide: Dead Hang, common mistake"),
            main: [.forearms], also: [.lats, .upperBack]),
        // Negative Pull-Up
        "seed-exercise-negative-pull-up": ExerciseGuide(
            cues: [NSLocalizedString("Jump or step up until your chin is over the bar.", comment: "Exercise guide: Negative Pull-Up"),
                   NSLocalizedString("Lower yourself as slowly as you can, about 3–5 seconds.", comment: "Exercise guide: Negative Pull-Up"),
                   NSLocalizedString("Step back up and repeat.", comment: "Exercise guide: Negative Pull-Up")],
            mistake: NSLocalizedString("Don't drop through the last part; stay in control until your arms are straight.", comment: "Exercise guide: Negative Pull-Up, common mistake"),
            main: [.lats], also: [.biceps, .upperBack, .forearms]),
        // Resistance Band Row
        "seed-exercise-resistance-band-row": ExerciseGuide(
            cues: [NSLocalizedString("Anchor the band at chest height, or loop it around your feet while sitting.", comment: "Exercise guide: Resistance Band Row"),
                   NSLocalizedString("Pull the ends toward your stomach, elbows close to your body.", comment: "Exercise guide: Resistance Band Row"),
                   NSLocalizedString("Squeeze your shoulder blades together, then return slowly.", comment: "Exercise guide: how-to step, shared by several exercises")],
            mistake: NSLocalizedString("Don't let the band snap your arms forward; control the return.", comment: "Exercise guide: Resistance Band Row, common mistake"),
            main: [.upperBack, .lats], also: [.biceps, .rearDelts]),
        // Arnold Press
        "seed-exercise-arnold-press": ExerciseGuide(
            cues: [NSLocalizedString("Sit tall, dumbbells in front of your shoulders, palms facing you.", comment: "Exercise guide: Arnold Press"),
                   NSLocalizedString("Press up while turning your palms forward.", comment: "Exercise guide: Arnold Press"),
                   NSLocalizedString("Reverse the turn on the way down.", comment: "Exercise guide: Arnold Press")],
            mistake: NSLocalizedString("Don't arch your lower back to push the weight up; take a lighter weight instead.", comment: "Exercise guide: common mistake, shared by several exercises"),
            main: [.frontDelts, .sideDelts], also: [.triceps]),
        // Push Press
        "seed-exercise-push-press": ExerciseGuide(
            cues: [NSLocalizedString("Bar on your upper chest, feet hip-width.", comment: "Exercise guide: Push Press"),
                   NSLocalizedString("Dip your knees slightly, then drive up with your legs.", comment: "Exercise guide: Push Press"),
                   NSLocalizedString("Use that drive to press the bar overhead until your arms are straight.", comment: "Exercise guide: Push Press")],
            mistake: NSLocalizedString("Don't dip too deep or lean back; it's a short, straight dip and drive.", comment: "Exercise guide: Push Press, common mistake"),
            main: [.frontDelts, .triceps], also: [.quads, .glutes, .upperBack]),
        // Landmine Press
        "seed-exercise-landmine-press": ExerciseGuide(
            cues: [NSLocalizedString("Hold the end of the bar at your shoulder, feet in a split stance.", comment: "Exercise guide: Landmine Press"),
                   NSLocalizedString("Press it up and forward until your arm is straight.", comment: "Exercise guide: Landmine Press"),
                   NSLocalizedString("Lower it slowly back to your shoulder, then switch sides.", comment: "Exercise guide: Landmine Press")],
            mistake: NSLocalizedString("Don't twist your torso to push the bar; keep your hips and shoulders facing forward.", comment: "Exercise guide: Landmine Press, common mistake"),
            main: [.frontDelts], also: [.chest, .triceps, .abs]),
        // Cable Lateral Raise
        "seed-exercise-cable-lateral-raise": ExerciseGuide(
            cues: [NSLocalizedString("Stand side-on to a low cable, the handle in your far hand.", comment: "Exercise guide: Cable Lateral Raise"),
                   NSLocalizedString("Raise your arm out to the side to shoulder height, elbow slightly bent.", comment: "Exercise guide: Cable Lateral Raise"),
                   NSLocalizedString("Lower it slowly, then switch sides.", comment: "Exercise guide: Cable Lateral Raise")],
            mistake: NSLocalizedString("Don't lean away to swing the weight up; stand still and lift from the shoulder.", comment: "Exercise guide: Cable Lateral Raise, common mistake"),
            main: [.sideDelts], also: [.upperBack]),
        // Machine Lateral Raise
        "seed-exercise-machine-lateral-raise": ExerciseGuide(
            cues: [NSLocalizedString("Set the seat so your shoulders line up with the machine's pivot.", comment: "Exercise guide: Machine Lateral Raise"),
                   NSLocalizedString("Push the pads out to the sides up to shoulder height.", comment: "Exercise guide: Machine Lateral Raise"),
                   NSLocalizedString("Lower slowly without letting the weights touch down.", comment: "Exercise guide: how-to step, shared by several exercises")],
            mistake: NSLocalizedString("Don't shrug your shoulders up to your ears; keep them down.", comment: "Exercise guide: common mistake, shared by several exercises"),
            main: [.sideDelts], also: [.upperBack]),
        // Front Raise
        "seed-exercise-front-raise": ExerciseGuide(
            cues: [NSLocalizedString("Stand tall, dumbbells in front of your thighs.", comment: "Exercise guide: Front Raise"),
                   NSLocalizedString("Raise your arms forward to shoulder height, elbows slightly bent.", comment: "Exercise guide: Front Raise"),
                   NSLocalizedString("Lower them slowly back down.", comment: "Exercise guide: Front Raise")],
            mistake: NSLocalizedString("Don't swing the weights up with your body; lift them slowly from your shoulders.", comment: "Exercise guide: common mistake, shared by several exercises"),
            main: [.frontDelts], also: [.sideDelts]),
        // Rear Delt Fly
        "seed-exercise-rear-delt-fly": ExerciseGuide(
            cues: [NSLocalizedString("Hinge forward with a flat back, dumbbells hanging below your chest.", comment: "Exercise guide: Rear Delt Fly"),
                   NSLocalizedString("Raise your arms out to the sides, elbows slightly bent, until they're level with your back.", comment: "Exercise guide: Rear Delt Fly"),
                   NSLocalizedString("Lower slowly; a light weight is enough.", comment: "Exercise guide: how-to step, shared by several exercises")],
            mistake: NSLocalizedString("Don't stand up as you lift; keep your torso still.", comment: "Exercise guide: Rear Delt Fly, common mistake"),
            main: [.rearDelts], also: [.upperBack]),
        // Reverse Pec Deck
        "seed-exercise-reverse-pec-deck": ExerciseGuide(
            cues: [NSLocalizedString("Sit facing the pad, handles at shoulder height.", comment: "Exercise guide: Reverse Pec Deck"),
                   NSLocalizedString("Pull the handles back and out until your arms are level with your shoulders.", comment: "Exercise guide: Reverse Pec Deck"),
                   NSLocalizedString("Return slowly without letting the weights touch down.", comment: "Exercise guide: how-to step, shared by several exercises")],
            mistake: NSLocalizedString("Don't shrug your shoulders up to your ears; keep them down.", comment: "Exercise guide: common mistake, shared by several exercises"),
            main: [.rearDelts], also: [.upperBack]),
        // Upright Row
        "seed-exercise-upright-row": ExerciseGuide(
            cues: [NSLocalizedString("Stand tall, the bar in front of your thighs, hands about shoulder-width.", comment: "Exercise guide: Upright Row"),
                   NSLocalizedString("Pull the bar up along your body, elbows leading, to about chest height.", comment: "Exercise guide: Upright Row"),
                   NSLocalizedString("Lower it slowly.", comment: "Exercise guide: Upright Row")],
            mistake: NSLocalizedString("Don't pull higher than your chest or use a narrow grip; both strain the shoulders.", comment: "Exercise guide: Upright Row, common mistake"),
            main: [.sideDelts, .upperBack], also: [.biceps, .frontDelts]),
        // Shrugs
        "seed-exercise-shrugs": ExerciseGuide(
            cues: [NSLocalizedString("Stand tall, dumbbells at your sides, arms straight.", comment: "Exercise guide: Shrugs"),
                   NSLocalizedString("Lift your shoulders straight up toward your ears.", comment: "Exercise guide: Shrugs"),
                   NSLocalizedString("Hold briefly at the top, then lower slowly.", comment: "Exercise guide: Shrugs")],
            mistake: NSLocalizedString("Don't roll your shoulders in circles; move them straight up and down.", comment: "Exercise guide: Shrugs, common mistake"),
            main: [.upperBack], also: [.forearms]),
        // Band Pull-Apart
        "seed-exercise-band-pull-apart": ExerciseGuide(
            cues: [NSLocalizedString("Hold the band in front of you at shoulder height, arms straight.", comment: "Exercise guide: Band Pull-Apart"),
                   NSLocalizedString("Pull it apart until it touches your chest, squeezing your shoulder blades together.", comment: "Exercise guide: Band Pull-Apart"),
                   NSLocalizedString("Return slowly.", comment: "Exercise guide: Band Pull-Apart")],
            mistake: NSLocalizedString("Don't arch your back or shrug to pull further; take a lighter band.", comment: "Exercise guide: Band Pull-Apart, common mistake"),
            main: [.rearDelts, .upperBack], also: []),
        // Band External Rotation
        "seed-exercise-band-external-rotation": ExerciseGuide(
            cues: [NSLocalizedString("Anchor the band at elbow height and stand side-on to it.", comment: "Exercise guide: Band External Rotation"),
                   NSLocalizedString("With your elbow bent at 90° and tucked to your side, rotate your forearm outward.", comment: "Exercise guide: Band External Rotation"),
                   NSLocalizedString("Return slowly, then switch sides.", comment: "Exercise guide: how-to step, shared by several exercises")],
            mistake: NSLocalizedString("Don't let your elbow drift away from your side; a small towel under the arm helps.", comment: "Exercise guide: Band External Rotation, common mistake"),
            main: [.rearDelts], also: [.upperBack]),
        // Preacher Curl
        "seed-exercise-preacher-curl": ExerciseGuide(
            cues: [NSLocalizedString("Sit at the preacher bench, upper arms flat on the pad.", comment: "Exercise guide: Preacher Curl"),
                   NSLocalizedString("Curl the bar up toward your shoulders.", comment: "Exercise guide: Preacher Curl"),
                   NSLocalizedString("Lower it slowly until your arms are almost straight.", comment: "Exercise guide: Preacher Curl")],
            mistake: NSLocalizedString("Don't let the bar drop at the bottom; control it all the way down.", comment: "Exercise guide: Preacher Curl, common mistake"),
            main: [.biceps], also: [.forearms]),
        // Incline Dumbbell Curl
        "seed-exercise-incline-dumbbell-curl": ExerciseGuide(
            cues: [NSLocalizedString("Sit back on an incline bench, arms hanging straight down.", comment: "Exercise guide: Incline Dumbbell Curl"),
                   NSLocalizedString("Curl the dumbbells up without moving your upper arms.", comment: "Exercise guide: Incline Dumbbell Curl"),
                   NSLocalizedString("Lower slowly until your arms are straight.", comment: "Exercise guide: how-to step, shared by several exercises")],
            mistake: NSLocalizedString("Don't bring your elbows forward as you curl; they keep pointing down.", comment: "Exercise guide: Incline Dumbbell Curl, common mistake"),
            main: [.biceps], also: [.forearms]),
        // Concentration Curl
        "seed-exercise-concentration-curl": ExerciseGuide(
            cues: [NSLocalizedString("Sit with your elbow braced against the inside of your thigh.", comment: "Exercise guide: Concentration Curl"),
                   NSLocalizedString("Curl the dumbbell up toward your shoulder.", comment: "Exercise guide: Concentration Curl"),
                   NSLocalizedString("Lower it slowly, then switch arms.", comment: "Exercise guide: Concentration Curl")],
            mistake: NSLocalizedString("Don't swing your torso to help; only your forearm moves.", comment: "Exercise guide: Concentration Curl, common mistake"),
            main: [.biceps], also: [.forearms]),
        // Cable Curl
        "seed-exercise-cable-curl": ExerciseGuide(
            cues: [NSLocalizedString("Stand facing a low cable, bar or rope in your hands, palms up.", comment: "Exercise guide: Cable Curl"),
                   NSLocalizedString("Curl it up, keeping your elbows at your sides.", comment: "Exercise guide: Cable Curl"),
                   NSLocalizedString("Lower it slowly until your arms are straight.", comment: "Exercise guide: Cable Curl")],
            mistake: NSLocalizedString("Don't swing your body to lift the weight; keep your torso still.", comment: "Exercise guide: common mistake, shared by several exercises"),
            main: [.biceps], also: [.forearms]),
        // Machine Bicep Curl
        "seed-exercise-machine-bicep-curl": ExerciseGuide(
            cues: [NSLocalizedString("Set the seat so your elbows rest on the pad in line with the pivot.", comment: "Exercise guide: Machine Bicep Curl"),
                   NSLocalizedString("Curl the handles toward your shoulders.", comment: "Exercise guide: Machine Bicep Curl"),
                   NSLocalizedString("Lower slowly without letting the weights touch down.", comment: "Exercise guide: how-to step, shared by several exercises")],
            mistake: NSLocalizedString("Don't lift your elbows off the pad; they stay down.", comment: "Exercise guide: Machine Bicep Curl, common mistake"),
            main: [.biceps], also: [.forearms]),
        // Reverse Curl
        "seed-exercise-reverse-curl": ExerciseGuide(
            cues: [NSLocalizedString("Hold the bar with your palms facing down, hands shoulder-width.", comment: "Exercise guide: Reverse Curl"),
                   NSLocalizedString("Curl it up, keeping your elbows at your sides and your wrists straight.", comment: "Exercise guide: Reverse Curl"),
                   NSLocalizedString("Lower slowly until your arms are straight.", comment: "Exercise guide: how-to step, shared by several exercises")],
            mistake: NSLocalizedString("Don't swing your body to lift the weight; keep your torso still.", comment: "Exercise guide: common mistake, shared by several exercises"),
            main: [.forearms, .biceps], also: []),
        // Close-Grip Bench Press
        "seed-exercise-close-grip-bench-press": ExerciseGuide(
            cues: [NSLocalizedString("Lie on the bench, hands about shoulder-width on the bar.", comment: "Exercise guide: Close-Grip Bench Press"),
                   NSLocalizedString("Lower the bar to your lower chest, elbows close to your body.", comment: "Exercise guide: Close-Grip Bench Press"),
                   NSLocalizedString("Press it back up over your shoulders.", comment: "Exercise guide: Close-Grip Bench Press")],
            mistake: NSLocalizedString("Don't grip too narrow; shoulder-width is close enough and easier on the wrists.", comment: "Exercise guide: Close-Grip Bench Press, common mistake"),
            main: [.triceps], also: [.chest, .frontDelts]),
        // Bench Dips
        "seed-exercise-tricep-dips": ExerciseGuide(
            cues: [NSLocalizedString("Hands on the edge of a bench behind you, fingers forward, legs out in front.", comment: "Exercise guide: Bench Dips"),
                   NSLocalizedString("Lower your hips until your upper arms are about level with the floor.", comment: "Exercise guide: Bench Dips"),
                   NSLocalizedString("Push back up until your arms are straight.", comment: "Exercise guide: how-to step, shared by several exercises")],
            mistake: NSLocalizedString("Don't go lower than your shoulders allow; stop if you feel it in the front of the shoulder.", comment: "Exercise guide: Bench Dips, common mistake"),
            main: [.triceps], also: [.chest, .frontDelts]),
        // Overhead Tricep Extension
        "seed-exercise-overhead-tricep-extension": ExerciseGuide(
            cues: [NSLocalizedString("Hold one dumbbell with both hands above your head, arms straight.", comment: "Exercise guide: Overhead Tricep Extension"),
                   NSLocalizedString("Lower it behind your head by bending only your elbows.", comment: "Exercise guide: Overhead Tricep Extension"),
                   NSLocalizedString("Straighten your arms again, elbows pointing up.", comment: "Exercise guide: how-to step, shared by several exercises")],
            mistake: NSLocalizedString("Don't let your elbows flare out to the sides; keep them pointing up.", comment: "Exercise guide: common mistake, shared by several exercises"),
            main: [.triceps], also: []),
        // Tricep Kickback
        "seed-exercise-tricep-kickback": ExerciseGuide(
            cues: [NSLocalizedString("Hinge forward with a flat back, a dumbbell in one hand, upper arm parallel to the floor.", comment: "Exercise guide: Tricep Kickback"),
                   NSLocalizedString("Straighten your arm back until it's in line with your body.", comment: "Exercise guide: Tricep Kickback"),
                   NSLocalizedString("Bend it slowly back to 90° without moving your upper arm, then switch arms after your reps.", comment: "Exercise guide: Tricep Kickback")],
            mistake: NSLocalizedString("Don't swing the weight; your upper arm stays still.", comment: "Exercise guide: Tricep Kickback, common mistake"),
            main: [.triceps], also: []),
        // Overhead Cable Tricep Extension
        "seed-exercise-overhead-cable-tricep-extension": ExerciseGuide(
            cues: [NSLocalizedString("Face away from the cable, rope held behind your head, elbows pointing forward.", comment: "Exercise guide: Overhead Cable Tricep Extension"),
                   NSLocalizedString("Straighten your arms forward and up.", comment: "Exercise guide: Overhead Cable Tricep Extension"),
                   NSLocalizedString("Let your hands come back behind your head slowly without moving your elbows.", comment: "Exercise guide: Overhead Cable Tricep Extension")],
            mistake: NSLocalizedString("Don't let your elbows drift apart; keep them close together.", comment: "Exercise guide: Overhead Cable Tricep Extension, common mistake"),
            main: [.triceps], also: []),
        // Resistance Band Curl
        "seed-exercise-resistance-band-curl": ExerciseGuide(
            cues: [NSLocalizedString("Stand on the band, the ends in your hands, palms facing forward.", comment: "Exercise guide: Resistance Band Curl"),
                   NSLocalizedString("Curl your hands up, keeping your elbows at your sides.", comment: "Exercise guide: Resistance Band Curl"),
                   NSLocalizedString("Lower slowly against the band's pull.", comment: "Exercise guide: Resistance Band Curl")],
            mistake: NSLocalizedString("Don't let the band yank your arms down; control the way back.", comment: "Exercise guide: Resistance Band Curl, common mistake"),
            main: [.biceps], also: [.forearms]),
        // Front Squat
        "seed-exercise-front-squat": ExerciseGuide(
            cues: [NSLocalizedString("Bar on the front of your shoulders, elbows high.", comment: "Exercise guide: Front Squat"),
                   NSLocalizedString("Squat down between your knees, chest upright.", comment: "Exercise guide: Front Squat"),
                   NSLocalizedString("Drive up, keeping your elbows high so the bar doesn't roll forward.", comment: "Exercise guide: Front Squat")],
            mistake: NSLocalizedString("Don't let your elbows drop; that tips you forward.", comment: "Exercise guide: Front Squat, common mistake"),
            main: [.quads, .glutes], also: [.abs, .upperBack]),
        // Hack Squat
        "seed-exercise-hack-squat": ExerciseGuide(
            cues: [NSLocalizedString("Back flat against the pad, feet shoulder-width on the platform.", comment: "Exercise guide: Hack Squat"),
                   NSLocalizedString("Lower until your thighs are about parallel to the platform.", comment: "Exercise guide: Hack Squat"),
                   NSLocalizedString("Push through your whole foot without locking your knees at the top.", comment: "Exercise guide: how-to step, shared by several exercises")],
            mistake: NSLocalizedString("Don't let your heels lift; place your feet a little higher if they do.", comment: "Exercise guide: Hack Squat, common mistake"),
            main: [.quads], also: [.glutes, .adductors]),
        // Smith Machine Squat
        "seed-exercise-smith-machine-squat": ExerciseGuide(
            cues: [NSLocalizedString("Bar on your upper back, feet slightly in front of your body.", comment: "Exercise guide: Smith Machine Squat"),
                   NSLocalizedString("Lift the bar off the hooks and squat down until your thighs are about level.", comment: "Exercise guide: Smith Machine Squat"),
                   NSLocalizedString("Push back up through your whole foot.", comment: "Exercise guide: Smith Machine Squat")],
            mistake: NSLocalizedString("Don't skip the safety stops; set them just below your lowest point.", comment: "Exercise guide: Smith Machine Squat, common mistake"),
            main: [.quads, .glutes], also: [.adductors, .hamstrings]),
        // Pistol Squat
        "seed-exercise-pistol-squat": ExerciseGuide(
            cues: [NSLocalizedString("Stand on one leg, the other leg straight out in front.", comment: "Exercise guide: Pistol Squat"),
                   NSLocalizedString("Squat down on the standing leg, arms forward for balance.", comment: "Exercise guide: Pistol Squat"),
                   NSLocalizedString("Stand back up without putting the other foot down, then switch legs; hold on to a post at first if needed.", comment: "Exercise guide: Pistol Squat")],
            mistake: NSLocalizedString("Don't let the knee of your standing leg cave inward; keep it over your foot.", comment: "Exercise guide: Pistol Squat, common mistake"),
            main: [.quads, .glutes], also: [.adductors, .abs]),
        // Wall Sits
        "seed-exercise-wall-sits": ExerciseGuide(
            cues: [NSLocalizedString("Lean your back against a wall and slide down until your knees are at about 90°.", comment: "Exercise guide: Wall Sits"),
                   NSLocalizedString("Knees over your ankles, your whole back against the wall.", comment: "Exercise guide: Wall Sits"),
                   NSLocalizedString("Hold this position and keep breathing.", comment: "Exercise guide: how-to step, shared by several exercises")],
            mistake: NSLocalizedString("Don't press your hands on your thighs; let your legs do the work.", comment: "Exercise guide: Wall Sits, common mistake"),
            main: [.quads], also: [.glutes]),
        // Single-Leg Romanian Deadlift
        "seed-exercise-single-leg-rdl": ExerciseGuide(
            cues: [NSLocalizedString("Stand on one leg, a dumbbell in the hand opposite your standing leg.", comment: "Exercise guide: Single-Leg Romanian Deadlift"),
                   NSLocalizedString("Hinge forward, letting your free leg go back in line with your torso.", comment: "Exercise guide: Single-Leg Romanian Deadlift"),
                   NSLocalizedString("Stand back up by squeezing your glutes, then switch sides.", comment: "Exercise guide: Single-Leg Romanian Deadlift")],
            mistake: NSLocalizedString("Don't open your hips toward the ceiling; keep them level with the floor.", comment: "Exercise guide: common mistake, shared by several exercises"),
            main: [.hamstrings, .glutes], also: [.lowerBack, .abs]),
        // Hip Abduction
        "seed-exercise-hip-abduction": ExerciseGuide(
            cues: [NSLocalizedString("Sit with the pads on the outside of your knees.", comment: "Exercise guide: Hip Abduction"),
                   NSLocalizedString("Push your knees apart as far as is comfortable.", comment: "Exercise guide: Hip Abduction"),
                   NSLocalizedString("Bring them back together slowly without letting the weights touch down.", comment: "Exercise guide: Hip Abduction")],
            mistake: NSLocalizedString("Don't let the weights snap your legs back together; control the way back.", comment: "Exercise guide: Hip Abduction, common mistake"),
            main: [.glutes], also: []),
        // Hip Adduction
        "seed-exercise-hip-adduction": ExerciseGuide(
            cues: [NSLocalizedString("Sit with the pads on the inside of your knees.", comment: "Exercise guide: Hip Adduction"),
                   NSLocalizedString("Squeeze your legs together.", comment: "Exercise guide: Hip Adduction"),
                   NSLocalizedString("Let them open slowly to a comfortable stretch.", comment: "Exercise guide: Hip Adduction")],
            mistake: NSLocalizedString("Don't set the starting width wider than is comfortable; the stretch should never hurt.", comment: "Exercise guide: Hip Adduction, common mistake"),
            main: [.adductors], also: []),
        // Machine Glute Kickback
        "seed-exercise-machine-glute-kickback": ExerciseGuide(
            cues: [NSLocalizedString("Set up on the machine with the pad behind one heel or thigh.", comment: "Exercise guide: Machine Glute Kickback"),
                   NSLocalizedString("Push the leg back until your hip is straight, squeezing your glute.", comment: "Exercise guide: Machine Glute Kickback"),
                   NSLocalizedString("Return slowly, then switch sides.", comment: "Exercise guide: how-to step, shared by several exercises")],
            mistake: NSLocalizedString("Don't arch your lower back to get higher; the movement comes from your hips.", comment: "Exercise guide: common mistake, shared by several exercises"),
            main: [.glutes], also: [.hamstrings]),
        // Walking Lunge
        "seed-exercise-walking-lunge": ExerciseGuide(
            cues: [NSLocalizedString("Dumbbells at your sides, take a big step forward.", comment: "Exercise guide: Walking Lunge"),
                   NSLocalizedString("Lower until your back knee is just above the floor.", comment: "Exercise guide: Walking Lunge"),
                   NSLocalizedString("Push through the front heel and step straight into the next lunge.", comment: "Exercise guide: Walking Lunge")],
            mistake: NSLocalizedString("Don't let your front knee cave inward; keep it over your foot.", comment: "Exercise guide: common mistake, shared by several exercises"),
            main: [.quads, .glutes], also: [.hamstrings, .adductors]),
        // Reverse Lunge
        "seed-exercise-reverse-lunge": ExerciseGuide(
            cues: [NSLocalizedString("Stand tall, dumbbells at your sides.", comment: "Exercise guide: Reverse Lunge"),
                   NSLocalizedString("Step back with one foot and lower until both knees are at about 90°.", comment: "Exercise guide: Reverse Lunge"),
                   NSLocalizedString("Push through the front heel back to standing, then switch legs.", comment: "Exercise guide: how-to step, shared by several exercises")],
            mistake: NSLocalizedString("Don't let your front knee cave inward; keep it over your foot.", comment: "Exercise guide: common mistake, shared by several exercises"),
            main: [.quads, .glutes], also: [.hamstrings]),
        // Lateral Lunge
        "seed-exercise-lateral-lunge": ExerciseGuide(
            cues: [NSLocalizedString("Stand with your feet together, a dumbbell held at your chest.", comment: "Exercise guide: Lateral Lunge"),
                   NSLocalizedString("Take a wide step to the side and sit back into that hip, the other leg straight.", comment: "Exercise guide: Lateral Lunge"),
                   NSLocalizedString("Push back to the start, then switch sides.", comment: "Exercise guide: Lateral Lunge")],
            mistake: NSLocalizedString("Don't let your heel lift or your knee push far past your toes; sit back into the hip.", comment: "Exercise guide: Lateral Lunge, common mistake"),
            main: [.adductors, .glutes, .quads], also: [.hamstrings]),
        // Step-Ups
        "seed-exercise-step-ups": ExerciseGuide(
            cues: [NSLocalizedString("Place one whole foot on the box.", comment: "Exercise guide: Step-Ups"),
                   NSLocalizedString("Step up by pushing through that heel until you stand tall on the box.", comment: "Exercise guide: Step-Ups"),
                   NSLocalizedString("Lower yourself slowly back down, controlled by the leg on the box, then switch sides.", comment: "Exercise guide: Step-Ups")],
            mistake: NSLocalizedString("Don't push off with the foot on the floor; let the leg on the box do the work.", comment: "Exercise guide: Step-Ups, common mistake"),
            main: [.quads, .glutes], also: [.hamstrings, .calves]),
        // Nordic Hamstring Curl
        "seed-exercise-nordic-curl": ExerciseGuide(
            cues: [NSLocalizedString("Kneel on a mat with your heels anchored under something sturdy or held by a partner.", comment: "Exercise guide: Nordic Hamstring Curl"),
                   NSLocalizedString("Keeping your body straight from knees to head, lower yourself forward as slowly as you can.", comment: "Exercise guide: Nordic Hamstring Curl"),
                   NSLocalizedString("Catch yourself with your hands and push back up.", comment: "Exercise guide: Nordic Hamstring Curl")],
            mistake: NSLocalizedString("Don't bend at the hips to make it easier; your body stays in one line.", comment: "Exercise guide: Nordic Hamstring Curl, common mistake"),
            main: [.hamstrings], also: [.calves, .glutes]),
        // Standing Calf Raise
        "seed-exercise-standing-calf-raise": ExerciseGuide(
            cues: [NSLocalizedString("Shoulders under the pads, the balls of your feet on the platform.", comment: "Exercise guide: Standing Calf Raise"),
                   NSLocalizedString("Rise as high as you can onto your toes.", comment: "Exercise guide: how-to step, shared by several exercises"),
                   NSLocalizedString("Lower your heels slowly until you feel a stretch in your calves.", comment: "Exercise guide: how-to step, shared by several exercises")],
            mistake: NSLocalizedString("Don't bounce through short reps; go all the way up and down slowly.", comment: "Exercise guide: common mistake, shared by several exercises"),
            main: [.calves], also: []),
        // Split Squat
        "seed-exercise-split-squat": ExerciseGuide(
            cues: [NSLocalizedString("Take a long step forward and stay in that position.", comment: "Exercise guide: Split Squat"),
                   NSLocalizedString("Lower straight down until the back knee nearly touches the floor.", comment: "Exercise guide: how-to step, shared by several exercises"),
                   NSLocalizedString("Drive up through the front heel; switch legs after your reps.", comment: "Exercise guide: how-to step, shared by several exercises")],
            mistake: NSLocalizedString("Don't let your front knee cave inward; keep it over your foot.", comment: "Exercise guide: common mistake, shared by several exercises"),
            main: [.quads, .glutes], also: [.hamstrings, .adductors]),
        // Kettlebell Deadlift
        "seed-exercise-kettlebell-deadlift": ExerciseGuide(
            cues: [NSLocalizedString("Kettlebell between your feet, feet hip-width.", comment: "Exercise guide: Kettlebell Deadlift"),
                   NSLocalizedString("Push your hips back and grip the handle with a flat back.", comment: "Exercise guide: Kettlebell Deadlift"),
                   NSLocalizedString("Stand up by driving your hips forward, then lower it the same way.", comment: "Exercise guide: Kettlebell Deadlift")],
            mistake: NSLocalizedString("Don't round your back to reach the kettlebell; bend your knees a little more instead.", comment: "Exercise guide: Kettlebell Deadlift, common mistake"),
            main: [.glutes, .hamstrings], also: [.quads, .lowerBack, .forearms]),
        // Single-Leg Glute Bridge
        "seed-exercise-single-leg-glute-bridge": ExerciseGuide(
            cues: [NSLocalizedString("Lie on your back, one foot flat, the other leg straight in the air.", comment: "Exercise guide: Single-Leg Glute Bridge"),
                   NSLocalizedString("Push through the heel on the floor and lift your hips until your body is straight from shoulders to knee.", comment: "Exercise guide: Single-Leg Glute Bridge"),
                   NSLocalizedString("Lower slowly, then switch sides.", comment: "Exercise guide: Single-Leg Glute Bridge")],
            mistake: NSLocalizedString("Don't let your hips tilt to one side; keep them level.", comment: "Exercise guide: Single-Leg Glute Bridge, common mistake"),
            main: [.glutes], also: [.hamstrings]),
        // Stability Ball Hamstring Curl
        "seed-exercise-stability-ball-hamstring-curl": ExerciseGuide(
            cues: [NSLocalizedString("Lie on your back, heels on the ball, arms on the floor.", comment: "Exercise guide: Stability Ball Hamstring Curl"),
                   NSLocalizedString("Lift your hips, then pull the ball toward you with your heels.", comment: "Exercise guide: Stability Ball Hamstring Curl"),
                   NSLocalizedString("Roll it back out slowly, hips staying up.", comment: "Exercise guide: Stability Ball Hamstring Curl")],
            mistake: NSLocalizedString("Don't let your hips drop as you pull; keep them lifted.", comment: "Exercise guide: Stability Ball Hamstring Curl, common mistake"),
            main: [.hamstrings], also: [.glutes]),
        // Clamshell
        "seed-exercise-clamshell": ExerciseGuide(
            cues: [NSLocalizedString("Lie on your side, knees bent, the band just above your knees.", comment: "Exercise guide: Clamshell"),
                   NSLocalizedString("Keeping your feet together, open your top knee like a clamshell.", comment: "Exercise guide: Clamshell"),
                   NSLocalizedString("Close it slowly, then switch sides.", comment: "Exercise guide: Clamshell")],
            mistake: NSLocalizedString("Don't roll your hips back to open further; keep them stacked.", comment: "Exercise guide: Clamshell, common mistake"),
            main: [.glutes], also: []),
        // Banded Lateral Walk
        "seed-exercise-banded-lateral-walk": ExerciseGuide(
            cues: [NSLocalizedString("Band around your legs above the knees or at the ankles, knees slightly bent.", comment: "Exercise guide: Banded Lateral Walk"),
                   NSLocalizedString("Step sideways, keeping tension in the band.", comment: "Exercise guide: Banded Lateral Walk"),
                   NSLocalizedString("Take the same number of steps back the other way.", comment: "Exercise guide: Banded Lateral Walk")],
            mistake: NSLocalizedString("Don't let your feet come together between steps; the band stays tight.", comment: "Exercise guide: Banded Lateral Walk, common mistake"),
            main: [.glutes], also: []),
        // Single-Leg Calf Raise
        "seed-exercise-single-leg-calf-raise": ExerciseGuide(
            cues: [NSLocalizedString("Stand on one foot on the edge of a step, holding on for balance.", comment: "Exercise guide: Single-Leg Calf Raise"),
                   NSLocalizedString("Rise as high as you can onto your toes.", comment: "Exercise guide: how-to step, shared by several exercises"),
                   NSLocalizedString("Lower slowly until you feel a stretch, then switch sides.", comment: "Exercise guide: Single-Leg Calf Raise")],
            mistake: NSLocalizedString("Don't bounce through short reps; go all the way up and down slowly.", comment: "Exercise guide: common mistake, shared by several exercises"),
            main: [.calves], also: []),
        // Bird Dog
        "seed-exercise-bird-dog": ExerciseGuide(
            cues: [NSLocalizedString("On hands and knees, hands under your shoulders, knees under your hips.", comment: "Exercise guide: Bird Dog"),
                   NSLocalizedString("Stretch out one arm and the opposite leg until they're in line with your back.", comment: "Exercise guide: Bird Dog"),
                   NSLocalizedString("Hold briefly, return, then switch sides.", comment: "Exercise guide: Bird Dog")],
            mistake: NSLocalizedString("Don't arch your back or tilt your hips; keep your back flat like a table.", comment: "Exercise guide: Bird Dog, common mistake"),
            main: [.abs, .lowerBack], also: [.glutes]),
        // Situps
        "seed-exercise-situps": ExerciseGuide(
            cues: [NSLocalizedString("Lie on your back, knees bent, feet anchored or flat, hands at your temples.", comment: "Exercise guide: Situps"),
                   NSLocalizedString("Roll up until your chest is close to your knees.", comment: "Exercise guide: Situps"),
                   NSLocalizedString("Roll back down slowly, one vertebra at a time.", comment: "Exercise guide: Situps")],
            mistake: NSLocalizedString("Don't pull on your head with your hands; they only rest at your temples.", comment: "Exercise guide: common mistake, shared by several exercises"),
            main: [.abs], also: [.hipFlexors, .obliques]),
        // Hanging Leg Raise
        "seed-exercise-hanging-leg-raise": ExerciseGuide(
            cues: [NSLocalizedString("Hang from the bar, arms straight.", comment: "Exercise guide: how-to step, shared by several exercises"),
                   NSLocalizedString("Raise your straight legs to hip height or higher.", comment: "Exercise guide: Hanging Leg Raise"),
                   NSLocalizedString("Lower them slowly without swinging.", comment: "Exercise guide: how-to step, shared by several exercises")],
            mistake: NSLocalizedString("Don't swing to get your legs up; pause in a still hang between reps.", comment: "Exercise guide: common mistake, shared by several exercises"),
            main: [.abs, .hipFlexors], also: [.forearms, .obliques]),
        // Hanging Knee Raise
        "seed-exercise-hanging-knee-raise": ExerciseGuide(
            cues: [NSLocalizedString("Hang from the bar, arms straight.", comment: "Exercise guide: how-to step, shared by several exercises"),
                   NSLocalizedString("Pull your knees up toward your chest, rolling your hips up at the top.", comment: "Exercise guide: Hanging Knee Raise"),
                   NSLocalizedString("Lower them slowly without swinging.", comment: "Exercise guide: how-to step, shared by several exercises")],
            mistake: NSLocalizedString("Don't swing to get your legs up; pause in a still hang between reps.", comment: "Exercise guide: common mistake, shared by several exercises"),
            main: [.abs], also: [.hipFlexors, .forearms]),
        // Cable Crunch
        "seed-exercise-cable-crunch": ExerciseGuide(
            cues: [NSLocalizedString("Kneel facing a high cable, holding the rope beside your head.", comment: "Exercise guide: Cable Crunch"),
                   NSLocalizedString("Curl your chest down toward your knees by tightening your stomach.", comment: "Exercise guide: Cable Crunch"),
                   NSLocalizedString("Return slowly until your back is straight.", comment: "Exercise guide: Cable Crunch")],
            mistake: NSLocalizedString("Don't sit back onto your heels to pull with your hips; only your spine curls.", comment: "Exercise guide: Cable Crunch, common mistake"),
            main: [.abs], also: [.obliques]),
        // Machine Crunch
        "seed-exercise-machine-crunch": ExerciseGuide(
            cues: [NSLocalizedString("Set the seat so the pads rest on your chest or the handles are by your shoulders.", comment: "Exercise guide: Machine Crunch"),
                   NSLocalizedString("Curl forward by tightening your stomach.", comment: "Exercise guide: Machine Crunch"),
                   NSLocalizedString("Return slowly without letting the weights touch down.", comment: "Exercise guide: how-to step, shared by several exercises")],
            mistake: NSLocalizedString("Don't pull with your arms; they only hold on.", comment: "Exercise guide: Machine Crunch, common mistake"),
            main: [.abs], also: [.obliques]),
        // Rotary Torso
        "seed-exercise-rotary-torso": ExerciseGuide(
            cues: [NSLocalizedString("Sit with your chest against the pad and your feet secured.", comment: "Exercise guide: Rotary Torso"),
                   NSLocalizedString("Turn your upper body to one side using your stomach muscles.", comment: "Exercise guide: Rotary Torso"),
                   NSLocalizedString("Return slowly, then switch sides.", comment: "Exercise guide: how-to step, shared by several exercises")],
            mistake: NSLocalizedString("Don't jerk into the turn or go past a comfortable range; move slowly.", comment: "Exercise guide: Rotary Torso, common mistake"),
            main: [.obliques], also: [.abs]),
        // Pallof Press
        "seed-exercise-pallof-press": ExerciseGuide(
            cues: [NSLocalizedString("Stand side-on to a cable at chest height, the handle held at your chest.", comment: "Exercise guide: Pallof Press"),
                   NSLocalizedString("Press the handle straight out and hold it there without letting it turn you.", comment: "Exercise guide: Pallof Press"),
                   NSLocalizedString("Bring it back to your chest, then switch sides.", comment: "Exercise guide: Pallof Press")],
            mistake: NSLocalizedString("Don't twist toward the cable; resisting that turn is the whole exercise.", comment: "Exercise guide: Pallof Press, common mistake"),
            main: [.obliques, .abs], also: []),
        // Cable Woodchopper
        "seed-exercise-cable-woodchopper": ExerciseGuide(
            cues: [NSLocalizedString("Stand side-on to a high cable, the handle in both hands.", comment: "Exercise guide: Cable Woodchopper"),
                   NSLocalizedString("Pull it diagonally down across your body to the opposite hip, turning your torso.", comment: "Exercise guide: Cable Woodchopper"),
                   NSLocalizedString("Return slowly, then switch sides.", comment: "Exercise guide: how-to step, shared by several exercises")],
            mistake: NSLocalizedString("Don't pull with your arms only; the turn comes from your torso.", comment: "Exercise guide: Cable Woodchopper, common mistake"),
            main: [.obliques], also: [.abs, .frontDelts]),
        // Lying Leg Raise
        "seed-exercise-lying-leg-raise": ExerciseGuide(
            cues: [NSLocalizedString("Lie on your back, hands under your hips, legs straight.", comment: "Exercise guide: how-to step, shared by several exercises"),
                   NSLocalizedString("Raise your legs until they point at the ceiling.", comment: "Exercise guide: Lying Leg Raise"),
                   NSLocalizedString("Lower them slowly until they're just above the floor.", comment: "Exercise guide: Lying Leg Raise")],
            mistake: NSLocalizedString("Don't let your lower back lift off the floor; make the movement smaller if it does.", comment: "Exercise guide: common mistake, shared by several exercises"),
            main: [.abs, .hipFlexors], also: []),
        // Plank Shoulder Taps
        "seed-exercise-plank-shoulder-taps": ExerciseGuide(
            cues: [NSLocalizedString("Start in a high plank, hands under your shoulders, feet a little apart.", comment: "Exercise guide: Plank Shoulder Taps"),
                   NSLocalizedString("Tap one hand to the opposite shoulder, then switch sides.", comment: "Exercise guide: Plank Shoulder Taps"),
                   NSLocalizedString("Keep your hips still as you tap.", comment: "Exercise guide: Plank Shoulder Taps")],
            mistake: NSLocalizedString("Don't rock your hips from side to side; widen your feet if you do.", comment: "Exercise guide: Plank Shoulder Taps, common mistake"),
            main: [.abs, .obliques], also: [.frontDelts]),
        // Toes-to-Bar
        "seed-exercise-toes-to-bar": ExerciseGuide(
            cues: [NSLocalizedString("Hang from the bar, arms straight.", comment: "Exercise guide: how-to step, shared by several exercises"),
                   NSLocalizedString("Raise your toes until they touch the bar, keeping your arms straight.", comment: "Exercise guide: Toes-to-Bar"),
                   NSLocalizedString("Lower your legs under control.", comment: "Exercise guide: Toes-to-Bar")],
            mistake: NSLocalizedString("Don't swing to get your legs up; pause in a still hang between reps.", comment: "Exercise guide: common mistake, shared by several exercises"),
            main: [.abs, .hipFlexors], also: [.lats, .forearms]),
        // Kettlebell Swing
        "seed-exercise-kettlebell-swing": ExerciseGuide(
            cues: [NSLocalizedString("Kettlebell in both hands, feet a little wider than your hips.", comment: "Exercise guide: Kettlebell Swing"),
                   NSLocalizedString("Push your hips back and swing it between your legs, back flat.", comment: "Exercise guide: Kettlebell Swing"),
                   NSLocalizedString("Snap your hips forward to swing it to chest height; your arms only guide it.", comment: "Exercise guide: Kettlebell Swing")],
            mistake: NSLocalizedString("Don't squat it up or lift it with your arms; the power comes from your hips.", comment: "Exercise guide: Kettlebell Swing, common mistake"),
            main: [.glutes, .hamstrings], also: [.lowerBack, .abs, .forearms]),
        // Power Clean
        "seed-exercise-power-clean": ExerciseGuide(
            cues: [NSLocalizedString("Bar over your mid-foot, grip just outside your legs, back flat.", comment: "Exercise guide: Power Clean"),
                   NSLocalizedString("Lift it to your knees, then jump: drive your hips forward and shrug.", comment: "Exercise guide: Power Clean"),
                   NSLocalizedString("Pull yourself under and catch it on the front of your shoulders, elbows high.", comment: "Exercise guide: Power Clean")],
            mistake: NSLocalizedString("Don't pull with your arms early; they bend only after your hips have driven the bar up. Learn it with a coach.", comment: "Exercise guide: Power Clean, common mistake"),
            main: [.glutes, .hamstrings, .quads], also: [.upperBack, .calves, .frontDelts]),
        // Clean and Press
        "seed-exercise-clean-and-press": ExerciseGuide(
            cues: [NSLocalizedString("Bring the bar from the floor onto the front of your shoulders in one move.", comment: "Exercise guide: Clean and Press"),
                   NSLocalizedString("Brace, then press it overhead until your arms are straight.", comment: "Exercise guide: Clean and Press"),
                   NSLocalizedString("Lower it to your shoulders, then back to the floor under control.", comment: "Exercise guide: Clean and Press")],
            mistake: NSLocalizedString("Don't lean back into a hollow back; keep your stomach and glutes tight.", comment: "Exercise guide: common mistake, shared by several exercises"),
            main: [.frontDelts, .glutes, .hamstrings], also: [.quads, .triceps, .upperBack]),
        // Turkish Get-Up
        "seed-exercise-turkish-get-up": ExerciseGuide(
            cues: [NSLocalizedString("Lie on your back, the kettlebell held straight up above your shoulder, eyes on it.", comment: "Exercise guide: Turkish Get-Up"),
                   NSLocalizedString("Stand up step by step: elbow, hand, hips up, knee under you, then stand.", comment: "Exercise guide: Turkish Get-Up"),
                   NSLocalizedString("Reverse the steps to lie back down, the arm straight the whole time, then switch sides.", comment: "Exercise guide: Turkish Get-Up")],
            mistake: NSLocalizedString("Don't rush or bend the arm holding the weight; practice with a shoe balanced on your fist first.", comment: "Exercise guide: Turkish Get-Up, common mistake"),
            main: [.abs, .frontDelts, .glutes], also: [.obliques, .triceps, .quads]),
        // Farmer's Carry
        "seed-exercise-farmers-carry": ExerciseGuide(
            cues: [NSLocalizedString("Pick up heavy dumbbells with a flat back.", comment: "Exercise guide: Farmer's Carry"),
                   NSLocalizedString("Walk tall with short, steady steps, shoulders down.", comment: "Exercise guide: Farmer's Carry"),
                   NSLocalizedString("Set them down with a flat back when the time is up.", comment: "Exercise guide: Farmer's Carry")],
            mistake: NSLocalizedString("Don't lean to one side or shrug; stand as tall as if the weights weren't there.", comment: "Exercise guide: Farmer's Carry, common mistake"),
            main: [.forearms, .upperBack], also: [.abs, .obliques, .glutes]),
        // Sled Push
        "seed-exercise-sled-push": ExerciseGuide(
            cues: [NSLocalizedString("Hands on the poles, arms straight or slightly bent, body leaning forward.", comment: "Exercise guide: Sled Push"),
                   NSLocalizedString("Drive with short, powerful steps on the balls of your feet.", comment: "Exercise guide: Sled Push"),
                   NSLocalizedString("Keep your back flat and your head in line with it.", comment: "Exercise guide: Sled Push")],
            mistake: NSLocalizedString("Don't stand upright; lean in so your legs can push.", comment: "Exercise guide: Sled Push, common mistake"),
            main: [.quads, .glutes], also: [.calves, .hamstrings]),
        // Wall Ball
        "seed-exercise-wall-ball": ExerciseGuide(
            cues: [NSLocalizedString("Hold the ball at your chest, facing the wall about an arm's length away.", comment: "Exercise guide: Wall Ball"),
                   NSLocalizedString("Squat down, then stand up explosively and throw the ball to the target.", comment: "Exercise guide: Wall Ball"),
                   NSLocalizedString("Catch it and go straight into the next squat.", comment: "Exercise guide: Wall Ball")],
            mistake: NSLocalizedString("Don't throw with your arms only; the power comes from your legs.", comment: "Exercise guide: Wall Ball, common mistake"),
            main: [.quads, .glutes], also: [.frontDelts, .triceps]),
        // Battle Ropes
        "seed-exercise-battle-ropes": ExerciseGuide(
            cues: [NSLocalizedString("Hold one end of the rope in each hand, knees bent, chest up.", comment: "Exercise guide: Battle Ropes"),
                   NSLocalizedString("Make fast waves by moving your arms up and down, alternating or together.", comment: "Exercise guide: Battle Ropes"),
                   NSLocalizedString("Keep your stomach tight and breathe steadily.", comment: "Exercise guide: Battle Ropes")],
            mistake: NSLocalizedString("Don't stand up straight with locked knees; stay in a slight squat.", comment: "Exercise guide: Battle Ropes, common mistake"),
            main: [.frontDelts], also: [.forearms, .abs, .upperBack]),
        // Medicine Ball Slam
        "seed-exercise-medicine-ball-slam": ExerciseGuide(
            cues: [NSLocalizedString("Hold the ball overhead with straight arms, up on your toes.", comment: "Exercise guide: Medicine Ball Slam"),
                   NSLocalizedString("Throw it down hard in front of you with your whole body.", comment: "Exercise guide: Medicine Ball Slam"),
                   NSLocalizedString("Squat to pick it up with a flat back.", comment: "Exercise guide: Medicine Ball Slam")],
            mistake: NSLocalizedString("Don't use a ball that bounces back at your face; use a slam ball, which doesn't bounce.", comment: "Exercise guide: Medicine Ball Slam, common mistake"),
            main: [.lats, .abs], also: [.frontDelts, .glutes]),
        // Jumping Jacks
        "seed-exercise-jumping-jacks": ExerciseGuide(
            cues: [NSLocalizedString("Stand with your feet together, arms by your sides.", comment: "Exercise guide: Jumping Jacks"),
                   NSLocalizedString("Jump your feet out wide while raising your arms overhead.", comment: "Exercise guide: Jumping Jacks"),
                   NSLocalizedString("Jump back to the start and repeat at a steady rhythm.", comment: "Exercise guide: Jumping Jacks")],
            mistake: NSLocalizedString("Don't land with stiff legs; land softly on the balls of your feet.", comment: "Exercise guide: Jumping Jacks, common mistake"),
            main: [.calves], also: [.sideDelts, .quads]),
        // High Knees
        "seed-exercise-high-knees": ExerciseGuide(
            cues: [NSLocalizedString("Run on the spot, driving your knees up to hip height.", comment: "Exercise guide: High Knees"),
                   NSLocalizedString("Land on the balls of your feet and swing your arms.", comment: "Exercise guide: High Knees"),
                   NSLocalizedString("Keep your torso upright.", comment: "Exercise guide: High Knees")],
            mistake: NSLocalizedString("Don't lean back to get your knees higher; stay upright and go only as high as you can.", comment: "Exercise guide: High Knees, common mistake"),
            main: [.hipFlexors, .quads], also: [.calves, .abs]),
        // Butt Kicks
        "seed-exercise-butt-kicks": ExerciseGuide(
            cues: [NSLocalizedString("Run on the spot, kicking your heels up toward your glutes.", comment: "Exercise guide: Butt Kicks"),
                   NSLocalizedString("Stay on the balls of your feet with quick steps.", comment: "Exercise guide: Butt Kicks"),
                   NSLocalizedString("Swing your arms as you would when running.", comment: "Exercise guide: Butt Kicks")],
            mistake: NSLocalizedString("Don't lean forward; keep your torso upright.", comment: "Exercise guide: Butt Kicks, common mistake"),
            main: [.hamstrings], also: [.calves, .quads]),
        // Brisk Walking
        "seed-exercise-walking": ExerciseGuide(
            cues: [NSLocalizedString("Walk tall, looking ahead, shoulders relaxed.", comment: "Exercise guide: Brisk Walking"),
                   NSLocalizedString("Walk fast enough that you can still talk but not sing.", comment: "Exercise guide: Brisk Walking"),
                   NSLocalizedString("Swing your arms naturally and roll from heel to toe.", comment: "Exercise guide: Brisk Walking")],
            mistake: NSLocalizedString("Don't take overly long strides to go faster; take quicker steps instead.", comment: "Exercise guide: Brisk Walking, common mistake"),
            main: [.quads, .calves], also: [.glutes, .hamstrings]),
        // Running
        "seed-exercise-running": ExerciseGuide(
            cues: [NSLocalizedString("Run tall, leaning slightly forward from the ankles.", comment: "Exercise guide: Running"),
                   NSLocalizedString("Land with your foot under your body, not far in front of it.", comment: "Exercise guide: Running"),
                   NSLocalizedString("Keep a pace at which you can still speak in short sentences.", comment: "Exercise guide: Running")],
            mistake: NSLocalizedString("Don't start too fast; build up the pace over the first minutes.", comment: "Exercise guide: Running, common mistake"),
            main: [.quads, .calves], also: [.glutes, .hamstrings]),
        // Sprint
        "seed-exercise-sprint": ExerciseGuide(
            cues: [NSLocalizedString("Warm up well before your first sprint.", comment: "Exercise guide: Sprint"),
                   NSLocalizedString("Drive hard with your arms and knees, landing on the balls of your feet.", comment: "Exercise guide: Sprint"),
                   NSLocalizedString("Recover fully between sprints by walking.", comment: "Exercise guide: Sprint")],
            mistake: NSLocalizedString("Don't tense your shoulders and face; stay relaxed even at full speed.", comment: "Exercise guide: Sprint, common mistake"),
            main: [.quads, .hamstrings, .glutes], also: [.calves, .hipFlexors]),
        // Cycling
        "seed-exercise-cycling": ExerciseGuide(
            cues: [NSLocalizedString("Set the saddle so your knee is only slightly bent at the bottom of the pedal stroke.", comment: "Exercise guide: Cycling"),
                   NSLocalizedString("Pedal at a smooth, steady cadence.", comment: "Exercise guide: Cycling"),
                   NSLocalizedString("Raise the resistance rather than the cadence when you want it harder.", comment: "Exercise guide: Cycling")],
            mistake: NSLocalizedString("Don't set the saddle too low; it strains your knees.", comment: "Exercise guide: Cycling, common mistake"),
            main: [.quads], also: [.glutes, .hamstrings, .calves]),
        // Rowing
        "seed-exercise-rowing": ExerciseGuide(
            cues: [NSLocalizedString("Strap your feet in, push with your legs first, then lean back slightly and pull the handle to your lower ribs.", comment: "Exercise guide: Rowing"),
                   NSLocalizedString("On the way back: arms forward, then lean forward, then bend your knees.", comment: "Exercise guide: Rowing"),
                   NSLocalizedString("Keep a steady rhythm, slower on the way back than on the pull.", comment: "Exercise guide: Rowing")],
            mistake: NSLocalizedString("Don't pull mainly with your arms; most of the power comes from your legs.", comment: "Exercise guide: Rowing, common mistake"),
            main: [.quads, .upperBack, .lats], also: [.glutes, .hamstrings, .biceps]),
        // Treadmill Run
        "seed-exercise-treadmill-run": ExerciseGuide(
            cues: [NSLocalizedString("Start by walking, then raise the speed gradually.", comment: "Exercise guide: Treadmill Run"),
                   NSLocalizedString("Run in the middle of the belt, looking ahead.", comment: "Exercise guide: Treadmill Run"),
                   NSLocalizedString("Set a 1% incline to match running outdoors.", comment: "Exercise guide: Treadmill Run")],
            mistake: NSLocalizedString("Don't hold on to the handrails while running; slow down instead.", comment: "Exercise guide: Treadmill Run, common mistake"),
            main: [.quads, .calves], also: [.glutes, .hamstrings]),
        // Stair Climber
        "seed-exercise-stair-climber": ExerciseGuide(
            cues: [NSLocalizedString("Stand tall and put your whole foot on each step.", comment: "Exercise guide: Stair Climber"),
                   NSLocalizedString("Pick a speed you can hold without leaning on the rails.", comment: "Exercise guide: Stair Climber"),
                   NSLocalizedString("Rest your hands lightly on the rails, only for balance.", comment: "Exercise guide: Stair Climber")],
            mistake: NSLocalizedString("Don't lean your weight on the handrails; it takes the work away from your legs.", comment: "Exercise guide: Stair Climber, common mistake"),
            main: [.glutes, .quads], also: [.calves, .hamstrings]),
        // Elliptical
        "seed-exercise-elliptical": ExerciseGuide(
            cues: [NSLocalizedString("Stand tall with your feet flat on the pedals.", comment: "Exercise guide: Elliptical"),
                   NSLocalizedString("Push and pull the handles as you stride.", comment: "Exercise guide: Elliptical"),
                   NSLocalizedString("Raise the resistance rather than only the speed when you want it harder.", comment: "Exercise guide: Elliptical")],
            mistake: NSLocalizedString("Don't hunch over the console; keep your chest up.", comment: "Exercise guide: Elliptical, common mistake"),
            main: [.quads, .glutes], also: [.hamstrings, .calves]),
        // Ski Erg
        "seed-exercise-ski-erg": ExerciseGuide(
            cues: [NSLocalizedString("Stand facing the machine, handles above your head.", comment: "Exercise guide: Ski Erg"),
                   NSLocalizedString("Pull the handles down while bending at your hips and slightly at your knees.", comment: "Exercise guide: Ski Erg"),
                   NSLocalizedString("Stand back up tall as the handles return.", comment: "Exercise guide: Ski Erg")],
            mistake: NSLocalizedString("Don't pull with your arms only; your whole body bends into each pull.", comment: "Exercise guide: Ski Erg, common mistake"),
            main: [.lats, .triceps], also: [.abs, .glutes]),
        // Swimming
        "seed-exercise-swimming": ExerciseGuide(
            cues: [NSLocalizedString("Warm up with a few easy lengths.", comment: "Exercise guide: Swimming"),
                   NSLocalizedString("Breathe out under water and in with a quick turn of your head.", comment: "Exercise guide: Swimming"),
                   NSLocalizedString("Keep a pace you can hold for the whole session, resting at the wall when needed.", comment: "Exercise guide: Swimming")],
            mistake: NSLocalizedString("Don't hold your breath; breathe out steadily in the water.", comment: "Exercise guide: Swimming, common mistake"),
            main: [.lats, .frontDelts], also: [.triceps, .abs, .quads]),
        // Boxing
        "seed-exercise-boxing": ExerciseGuide(
            cues: [NSLocalizedString("Wrap your hands and wear gloves.", comment: "Exercise guide: Boxing"),
                   NSLocalizedString("Stand at an angle, lead foot forward, hands up by your chin, and punch from your feet through your hips.", comment: "Exercise guide: Boxing"),
                   NSLocalizedString("Bring your hand straight back to your chin after every punch.", comment: "Exercise guide: Boxing")],
            mistake: NSLocalizedString("Don't drop your guard between punches; your hands go straight back to your face.", comment: "Exercise guide: Boxing, common mistake"),
            main: [.frontDelts, .obliques], also: [.triceps, .calves, .chest]),
        // Shadow Boxing
        "seed-exercise-shadow-boxing": ExerciseGuide(
            cues: [NSLocalizedString("Stand at an angle, lead foot forward, hands up by your chin, knees soft.", comment: "Exercise guide: Shadow Boxing"),
                   NSLocalizedString("Throw punches into the air, turning your hips with each one.", comment: "Exercise guide: Shadow Boxing"),
                   NSLocalizedString("Keep your feet moving and bring your hands straight back to your chin.", comment: "Exercise guide: Shadow Boxing")],
            mistake: NSLocalizedString("Don't snap your elbows straight at full speed; keep a slight bend at the end of each punch.", comment: "Exercise guide: Shadow Boxing, common mistake"),
            main: [.frontDelts, .obliques], also: [.triceps, .calves]),
        // Incline Treadmill Walk
        "seed-exercise-incline-treadmill-walk": ExerciseGuide(
            cues: [NSLocalizedString("Set an incline of 6–12% and a speed you can walk at without holding on.", comment: "Exercise guide: Incline Treadmill Walk"),
                   NSLocalizedString("Walk tall, leaning only slightly into the hill.", comment: "Exercise guide: Incline Treadmill Walk"),
                   NSLocalizedString("Lower the incline gradually at the end to cool down.", comment: "Exercise guide: Incline Treadmill Walk")],
            mistake: NSLocalizedString("Don't hang on to the handrails; lower the incline or speed instead.", comment: "Exercise guide: Incline Treadmill Walk, common mistake"),
            main: [.glutes, .calves], also: [.hamstrings, .quads]),
        // Burpees
        "seed-exercise-burpees": ExerciseGuide(
            cues: [NSLocalizedString("From standing, squat down and put your hands on the floor.", comment: "Exercise guide: Burpees"),
                   NSLocalizedString("Jump your feet back into a plank, then jump them back to your hands.", comment: "Exercise guide: Burpees"),
                   NSLocalizedString("Stand up and jump with your arms overhead.", comment: "Exercise guide: Burpees")],
            mistake: NSLocalizedString("Don't let your hips sag in the plank; keep your body in one line.", comment: "Exercise guide: common mistake, shared by several exercises"),
            main: [.quads, .chest], also: [.glutes, .abs, .frontDelts]),
        // Burpees with Push-ups
        "seed-exercise-burpees-with-pushups": ExerciseGuide(
            cues: [NSLocalizedString("Squat down, put your hands on the floor and jump your feet back into a plank.", comment: "Exercise guide: Burpees with Push-ups"),
                   NSLocalizedString("Do one push-up, chest to the floor.", comment: "Exercise guide: Burpees with Push-ups"),
                   NSLocalizedString("Jump your feet to your hands, stand up and jump.", comment: "Exercise guide: Burpees with Push-ups")],
            mistake: NSLocalizedString("Don't let your hips sag in the plank; keep your body in one line.", comment: "Exercise guide: common mistake, shared by several exercises"),
            main: [.chest, .quads], also: [.triceps, .glutes, .abs]),
        // Squat Jumps
        "seed-exercise-squat-jumps": ExerciseGuide(
            cues: [NSLocalizedString("Feet shoulder-width, squat down until your thighs are nearly level.", comment: "Exercise guide: Squat Jumps"),
                   NSLocalizedString("Jump up explosively, swinging your arms.", comment: "Exercise guide: Squat Jumps"),
                   NSLocalizedString("Land softly on the balls of your feet and sink straight into the next squat.", comment: "Exercise guide: Squat Jumps")],
            mistake: NSLocalizedString("Don't land with straight, stiff legs; bend your knees as you land.", comment: "Exercise guide: common mistake, shared by several exercises"),
            main: [.quads, .glutes], also: [.calves, .hamstrings]),
        // Skater Jumps
        "seed-exercise-skater-jumps": ExerciseGuide(
            cues: [NSLocalizedString("Stand on one leg, knee slightly bent.", comment: "Exercise guide: Skater Jumps"),
                   NSLocalizedString("Leap sideways onto the other leg, swinging the free leg behind you.", comment: "Exercise guide: Skater Jumps"),
                   NSLocalizedString("Land softly, pause briefly, then leap back.", comment: "Exercise guide: Skater Jumps")],
            mistake: NSLocalizedString("Don't let your knee cave inward as you land; keep it over your foot.", comment: "Exercise guide: Skater Jumps, common mistake"),
            main: [.glutes, .quads], also: [.adductors, .calves]),
        // Box Jump
        "seed-exercise-box-jump": ExerciseGuide(
            cues: [NSLocalizedString("Stand facing the box, about a step away.", comment: "Exercise guide: Box Jump"),
                   NSLocalizedString("Swing your arms and jump up, landing softly with your whole feet on the box.", comment: "Exercise guide: Box Jump"),
                   NSLocalizedString("Stand up tall, then step back down rather than jumping.", comment: "Exercise guide: Box Jump")],
            mistake: NSLocalizedString("Don't pick a box so high that you land in a deep squat; choose one you clear easily.", comment: "Exercise guide: Box Jump, common mistake"),
            main: [.quads, .glutes], also: [.calves, .hamstrings]),
        // Assault Bike Sprints
        "seed-exercise-assault-bike-sprints": ExerciseGuide(
            cues: [NSLocalizedString("Set the seat as you would on a normal bike.", comment: "Exercise guide: Assault Bike Sprints"),
                   NSLocalizedString("Sprint with your arms and legs together for the work interval.", comment: "Exercise guide: Assault Bike Sprints"),
                   NSLocalizedString("Pedal easily to recover until the next sprint.", comment: "Exercise guide: Assault Bike Sprints")],
            mistake: NSLocalizedString("Don't go all-out in the first seconds and then fade; hold a pace you can keep to the end.", comment: "Exercise guide: Assault Bike Sprints, common mistake"),
            main: [.quads], also: [.glutes, .hamstrings, .upperBack]),
        // Jump Lunges
        "seed-exercise-jump-lunges": ExerciseGuide(
            cues: [NSLocalizedString("Start in a lunge, both knees at about 90°.", comment: "Exercise guide: Jump Lunges"),
                   NSLocalizedString("Jump up and switch legs in the air.", comment: "Exercise guide: Jump Lunges"),
                   NSLocalizedString("Land softly in a lunge on the other side.", comment: "Exercise guide: Jump Lunges")],
            mistake: NSLocalizedString("Don't slam your back knee into the floor; land softly and stop just above it.", comment: "Exercise guide: Jump Lunges, common mistake"),
            main: [.quads, .glutes], also: [.hamstrings, .calves]),
        // Tuck Jumps
        "seed-exercise-tuck-jumps": ExerciseGuide(
            cues: [NSLocalizedString("Stand with your feet hip-width, knees slightly bent.", comment: "Exercise guide: Tuck Jumps"),
                   NSLocalizedString("Jump up and pull your knees toward your chest.", comment: "Exercise guide: Tuck Jumps"),
                   NSLocalizedString("Land softly on the balls of your feet and go straight into the next jump.", comment: "Exercise guide: Tuck Jumps")],
            mistake: NSLocalizedString("Don't land with straight, stiff legs; bend your knees as you land.", comment: "Exercise guide: common mistake, shared by several exercises"),
            main: [.quads, .hipFlexors], also: [.calves, .abs]),
        // Plank Jacks
        "seed-exercise-plank-jacks": ExerciseGuide(
            cues: [NSLocalizedString("Start in a high plank, feet together.", comment: "Exercise guide: Plank Jacks"),
                   NSLocalizedString("Jump your feet wide and back together, like a jumping jack.", comment: "Exercise guide: Plank Jacks"),
                   NSLocalizedString("Keep your hips level with your shoulders.", comment: "Exercise guide: how-to step, shared by several exercises")],
            mistake: NSLocalizedString("Don't let your hips bounce up and down; keep them steady.", comment: "Exercise guide: common mistake, shared by several exercises"),
            main: [.abs], also: [.frontDelts, .calves]),
        // Sun Salutation
        "seed-exercise-sun-salutation": ExerciseGuide(
            cues: [NSLocalizedString("Start standing, then raise your arms and fold forward.", comment: "Exercise guide: Sun Salutation"),
                   NSLocalizedString("Step back into a plank, lower down, lift into cobra, then into downward dog.", comment: "Exercise guide: Sun Salutation"),
                   NSLocalizedString("Step forward, rise up, and link each move to a breath.", comment: "Exercise guide: Sun Salutation")],
            mistake: NSLocalizedString("Don't rush through the flow; move with your breath.", comment: "Exercise guide: Sun Salutation, common mistake"),
            main: [.hamstrings], also: [.abs, .frontDelts, .lowerBack]),
        // Cat-Cow
        "seed-exercise-cat-cow": ExerciseGuide(
            cues: [NSLocalizedString("On hands and knees, hands under your shoulders.", comment: "Exercise guide: Cat-Cow"),
                   NSLocalizedString("Breathe in, let your belly sink and look up.", comment: "Exercise guide: Cat-Cow"),
                   NSLocalizedString("Breathe out, round your back and tuck your chin.", comment: "Exercise guide: Cat-Cow")],
            mistake: NSLocalizedString("Don't move only your neck; let the movement flow through your whole spine.", comment: "Exercise guide: Cat-Cow, common mistake"),
            main: [.lowerBack], also: [.upperBack, .abs]),
        // Downward Facing Dog
        "seed-exercise-downward-facing-dog": ExerciseGuide(
            cues: [NSLocalizedString("From hands and knees, lift your hips up and back into an upside-down V.", comment: "Exercise guide: Downward Facing Dog"),
                   NSLocalizedString("Press your hands into the floor and lengthen your back.", comment: "Exercise guide: Downward Facing Dog"),
                   NSLocalizedString("Let your heels sink toward the floor; bend your knees if your back rounds.", comment: "Exercise guide: Downward Facing Dog")],
            mistake: NSLocalizedString("Don't force straight legs at the cost of a rounded back; a long back matters more.", comment: "Exercise guide: Downward Facing Dog, common mistake"),
            main: [.hamstrings, .calves], also: [.frontDelts, .lats]),
        // Warrior II
        "seed-exercise-warrior-two": ExerciseGuide(
            cues: [NSLocalizedString("Step your feet wide, front toes pointing to the front of the mat, back foot almost parallel to the back edge.", comment: "Exercise guide: Warrior II"),
                   NSLocalizedString("Bend your front knee over your ankle, arms stretched out at shoulder height.", comment: "Exercise guide: Warrior II"),
                   NSLocalizedString("Look over your front hand and hold, then switch sides.", comment: "Exercise guide: Warrior II")],
            mistake: NSLocalizedString("Don't let your front knee cave inward; keep it over your ankle.", comment: "Exercise guide: Warrior II, common mistake"),
            main: [.quads, .adductors], also: [.glutes, .sideDelts]),
        // Tree Pose
        "seed-exercise-tree-pose": ExerciseGuide(
            cues: [NSLocalizedString("Stand on one leg and place the other foot on your inner calf or thigh.", comment: "Exercise guide: Tree Pose"),
                   NSLocalizedString("Press foot and leg into each other, hands at your chest or overhead.", comment: "Exercise guide: Tree Pose"),
                   NSLocalizedString("Fix your eyes on one point and hold, then switch sides.", comment: "Exercise guide: Tree Pose")],
            mistake: NSLocalizedString("Don't press your foot against the side of your knee; place it above or below it.", comment: "Exercise guide: Tree Pose, common mistake"),
            main: [.glutes], also: [.calves, .abs, .adductors]),
        // Cobra Pose
        "seed-exercise-cobra-pose": ExerciseGuide(
            cues: [NSLocalizedString("Lie face down, hands under your shoulders, elbows close to your body.", comment: "Exercise guide: Cobra Pose"),
                   NSLocalizedString("Press gently into your hands and lift your chest, hips staying on the floor.", comment: "Exercise guide: Cobra Pose"),
                   NSLocalizedString("Keep your shoulders down and breathe calmly.", comment: "Exercise guide: Cobra Pose")],
            mistake: NSLocalizedString("Don't push up so far that your lower back pinches; lift only as high as is comfortable.", comment: "Exercise guide: Cobra Pose, common mistake"),
            main: [.abs, .chest], also: [.hipFlexors, .lowerBack]),
        // Bridge Pose
        "seed-exercise-bridge-pose": ExerciseGuide(
            cues: [NSLocalizedString("Lie on your back, knees bent, feet flat and hip-width.", comment: "Exercise guide: Bridge Pose"),
                   NSLocalizedString("Press into your feet and lift your hips, arms flat beside you.", comment: "Exercise guide: Bridge Pose"),
                   NSLocalizedString("Hold with your knees pointing forward, then roll down slowly.", comment: "Exercise guide: Bridge Pose")],
            mistake: NSLocalizedString("Don't let your knees fall apart; keep them in line with your hips.", comment: "Exercise guide: Bridge Pose, common mistake"),
            main: [.glutes], also: [.hamstrings, .hipFlexors, .chest]),
        // Pigeon Pose
        "seed-exercise-pigeon-pose": ExerciseGuide(
            cues: [NSLocalizedString("From hands and knees, bring one knee forward behind your wrist, shin across the mat.", comment: "Exercise guide: Pigeon Pose"),
                   NSLocalizedString("Stretch the other leg straight back and lower your hips.", comment: "Exercise guide: Pigeon Pose"),
                   NSLocalizedString("Stay upright or fold forward, then switch sides.", comment: "Exercise guide: Pigeon Pose")],
            mistake: NSLocalizedString("Don't force your hips down if your knee hurts; put a cushion under the hip instead.", comment: "Exercise guide: Pigeon Pose, common mistake"),
            main: [.glutes], also: [.hipFlexors]),
        // Child's Pose
        "seed-exercise-childs-pose": ExerciseGuide(
            cues: [NSLocalizedString("Kneel, big toes together, knees apart.", comment: "Exercise guide: Child's Pose"),
                   NSLocalizedString("Sit back toward your heels and stretch your arms forward on the floor.", comment: "Exercise guide: Child's Pose"),
                   NSLocalizedString("Rest your forehead on the floor and breathe into your back.", comment: "Exercise guide: Child's Pose")],
            mistake: NSLocalizedString("Don't hold your breath; this pose is for resting.", comment: "Exercise guide: Child's Pose, common mistake"),
            main: [.lowerBack], also: [.lats, .glutes]),
        // Seated Forward Bend
        "seed-exercise-seated-forward-bend": ExerciseGuide(
            cues: [NSLocalizedString("Sit with your legs straight out in front.", comment: "Exercise guide: Seated Forward Bend"),
                   NSLocalizedString("Lengthen your back, then fold forward from your hips.", comment: "Exercise guide: Seated Forward Bend"),
                   NSLocalizedString("Hold your shins or feet and breathe; bend your knees if needed.", comment: "Exercise guide: Seated Forward Bend")],
            mistake: NSLocalizedString("Don't round your back to get your head to your knees; fold from the hips instead.", comment: "Exercise guide: Seated Forward Bend, common mistake"),
            main: [.hamstrings], also: [.lowerBack, .calves]),
        // Mountain Pose
        "seed-exercise-mountain-pose": ExerciseGuide(
            cues: [NSLocalizedString("Stand with your feet together or hip-width, weight even on both feet.", comment: "Exercise guide: Mountain Pose"),
                   NSLocalizedString("Lengthen up through the top of your head, shoulders relaxed and down.", comment: "Exercise guide: Mountain Pose"),
                   NSLocalizedString("Let your arms hang by your sides and breathe calmly.", comment: "Exercise guide: Mountain Pose")],
            mistake: NSLocalizedString("Don't lock your knees; keep them soft.", comment: "Exercise guide: Mountain Pose, common mistake"),
            main: [], also: []),
        // Standing Forward Fold
        "seed-exercise-standing-forward-fold": ExerciseGuide(
            cues: [NSLocalizedString("Stand with your feet hip-width.", comment: "Exercise guide: Standing Forward Fold"),
                   NSLocalizedString("Fold forward from your hips, knees soft.", comment: "Exercise guide: Standing Forward Fold"),
                   NSLocalizedString("Let your head and arms hang and breathe.", comment: "Exercise guide: Standing Forward Fold")],
            mistake: NSLocalizedString("Don't bounce to get lower; let gravity do the work.", comment: "Exercise guide: Standing Forward Fold, common mistake"),
            main: [.hamstrings], also: [.lowerBack, .calves]),
        // Low Lunge
        "seed-exercise-low-lunge": ExerciseGuide(
            cues: [NSLocalizedString("Step one foot forward between your hands and lower the back knee to the mat.", comment: "Exercise guide: Low Lunge"),
                   NSLocalizedString("Shift your hips gently forward until you feel a stretch at the front of the back hip.", comment: "Exercise guide: Low Lunge"),
                   NSLocalizedString("Raise your arms or rest your hands on your knee, then switch sides.", comment: "Exercise guide: Low Lunge")],
            mistake: NSLocalizedString("Don't sink into your lower back; tuck your tailbone slightly under.", comment: "Exercise guide: Low Lunge, common mistake"),
            main: [.hipFlexors], also: [.quads, .glutes]),
        // Warrior I
        "seed-exercise-warrior-one": ExerciseGuide(
            cues: [NSLocalizedString("Step one foot back, turned out about 45°, front foot pointing forward.", comment: "Exercise guide: Warrior I"),
                   NSLocalizedString("Bend your front knee over your ankle, hips facing forward.", comment: "Exercise guide: Warrior I"),
                   NSLocalizedString("Raise your arms overhead and hold, then switch sides.", comment: "Exercise guide: Warrior I")],
            mistake: NSLocalizedString("Don't let your front knee push far past your toes; take a longer stance.", comment: "Exercise guide: Warrior I, common mistake"),
            main: [.quads, .hipFlexors], also: [.glutes, .calves, .frontDelts]),
        // Triangle Pose
        "seed-exercise-triangle-pose": ExerciseGuide(
            cues: [NSLocalizedString("Feet wide, front foot pointing forward, both legs straight.", comment: "Exercise guide: Triangle Pose"),
                   NSLocalizedString("Reach forward over your front leg, then lower that hand to your shin or a block.", comment: "Exercise guide: Triangle Pose"),
                   NSLocalizedString("Raise the other arm toward the ceiling and hold, then switch sides.", comment: "Exercise guide: Triangle Pose")],
            mistake: NSLocalizedString("Don't let your chest collapse toward the floor; keep it open to the side.", comment: "Exercise guide: Triangle Pose, common mistake"),
            main: [.hamstrings, .obliques], also: [.adductors]),
        // Chair Pose
        "seed-exercise-chair-pose": ExerciseGuide(
            cues: [NSLocalizedString("Feet together or hip-width, bend your knees as if sitting back on a chair.", comment: "Exercise guide: Chair Pose"),
                   NSLocalizedString("Raise your arms overhead, chest lifted.", comment: "Exercise guide: Chair Pose"),
                   NSLocalizedString("Keep your weight in your heels and hold.", comment: "Exercise guide: Chair Pose")],
            mistake: NSLocalizedString("Don't let your knees go far past your toes; sit further back.", comment: "Exercise guide: Chair Pose, common mistake"),
            main: [.quads], also: [.glutes, .abs]),
        // Warrior III
        "seed-exercise-warrior-three": ExerciseGuide(
            cues: [NSLocalizedString("Stand on one leg and hinge forward.", comment: "Exercise guide: Warrior III"),
                   NSLocalizedString("Lift the other leg back until your body and leg form a straight line.", comment: "Exercise guide: Warrior III"),
                   NSLocalizedString("Arms forward or by your sides; hold, then switch sides.", comment: "Exercise guide: Warrior III")],
            mistake: NSLocalizedString("Don't open your hips toward the ceiling; keep them level with the floor.", comment: "Exercise guide: common mistake, shared by several exercises"),
            main: [.glutes, .hamstrings], also: [.lowerBack, .abs]),
        // Boat Pose
        "seed-exercise-boat-pose": ExerciseGuide(
            cues: [NSLocalizedString("Sit and lean back slightly with a straight back, feet off the floor.", comment: "Exercise guide: Boat Pose"),
                   NSLocalizedString("Shins parallel to the floor, or legs straight to make it harder.", comment: "Exercise guide: Boat Pose"),
                   NSLocalizedString("Reach your arms forward; hold and keep breathing.", comment: "Exercise guide: Boat Pose")],
            mistake: NSLocalizedString("Don't round your back; bend your knees more if it does.", comment: "Exercise guide: Boat Pose, common mistake"),
            main: [.abs, .hipFlexors], also: [.obliques]),
        // Bound Angle Pose
        "seed-exercise-bound-angle-pose": ExerciseGuide(
            cues: [NSLocalizedString("Sit with the soles of your feet together, knees falling out to the sides.", comment: "Exercise guide: Bound Angle Pose"),
                   NSLocalizedString("Hold your feet and sit tall.", comment: "Exercise guide: Bound Angle Pose"),
                   NSLocalizedString("Let your knees sink with each breath out.", comment: "Exercise guide: Bound Angle Pose")],
            mistake: NSLocalizedString("Don't press your knees down with your hands; let them sink on their own.", comment: "Exercise guide: Bound Angle Pose, common mistake"),
            main: [.adductors], also: [.hipFlexors, .lowerBack]),
        // Supine Spinal Twist
        "seed-exercise-supine-spinal-twist": ExerciseGuide(
            cues: [NSLocalizedString("Lie on your back and pull one knee to your chest.", comment: "Exercise guide: Supine Spinal Twist"),
                   NSLocalizedString("Let it fall across your body to the other side, arms out wide.", comment: "Exercise guide: Supine Spinal Twist"),
                   NSLocalizedString("Keep both shoulders on the floor and breathe, then switch sides.", comment: "Exercise guide: Supine Spinal Twist")],
            mistake: NSLocalizedString("Don't force your knee to the floor; a cushion under it is fine.", comment: "Exercise guide: Supine Spinal Twist, common mistake"),
            main: [.lowerBack, .obliques], also: [.glutes]),
        // Happy Baby
        "seed-exercise-happy-baby": ExerciseGuide(
            cues: [NSLocalizedString("Lie on your back and pull your knees toward your armpits.", comment: "Exercise guide: Happy Baby"),
                   NSLocalizedString("Hold the outsides of your feet, soles pointing at the ceiling.", comment: "Exercise guide: Happy Baby"),
                   NSLocalizedString("Pull down gently and rock slowly from side to side if it feels good.", comment: "Exercise guide: Happy Baby")],
            mistake: NSLocalizedString("Don't lift your head and shoulders off the floor; hold your shins if you can't reach your feet.", comment: "Exercise guide: Happy Baby, common mistake"),
            main: [.adductors, .glutes], also: [.lowerBack, .hamstrings]),
        // Corpse Pose
        "seed-exercise-corpse-pose": ExerciseGuide(
            cues: [NSLocalizedString("Lie on your back, legs relaxed, arms slightly away from your body, palms up.", comment: "Exercise guide: Corpse Pose"),
                   NSLocalizedString("Close your eyes and let your body sink into the floor.", comment: "Exercise guide: Corpse Pose"),
                   NSLocalizedString("Breathe naturally and stay for a few minutes.", comment: "Exercise guide: Corpse Pose")],
            mistake: NSLocalizedString("Don't skip it at the end of a session; it helps you wind down.", comment: "Exercise guide: Corpse Pose, common mistake"),
            main: [], also: []),
        // World's Greatest Stretch
        "seed-exercise-worlds-greatest-stretch": ExerciseGuide(
            cues: [NSLocalizedString("Step into a long lunge and put both hands on the floor inside your front foot.", comment: "Exercise guide: World's Greatest Stretch"),
                   NSLocalizedString("Drop your inside elbow toward the floor, then rotate that arm up to the ceiling.", comment: "Exercise guide: World's Greatest Stretch"),
                   NSLocalizedString("Return, then switch sides.", comment: "Exercise guide: World's Greatest Stretch")],
            mistake: NSLocalizedString("Don't rush through it; take a breath in each position.", comment: "Exercise guide: World's Greatest Stretch, common mistake"),
            main: [.hipFlexors, .hamstrings], also: [.upperBack, .glutes]),
        // Hip Flexor Stretch
        "seed-exercise-hip-flexor-stretch": ExerciseGuide(
            cues: [NSLocalizedString("Kneel on one knee, the other foot flat in front.", comment: "Exercise guide: Hip Flexor Stretch"),
                   NSLocalizedString("Squeeze the glute of your back leg and shift your hips slightly forward.", comment: "Exercise guide: Hip Flexor Stretch"),
                   NSLocalizedString("Hold where you feel the stretch at the front of the hip, then switch sides.", comment: "Exercise guide: Hip Flexor Stretch")],
            mistake: NSLocalizedString("Don't arch your lower back to go further; the stretch comes from squeezing your glute.", comment: "Exercise guide: Hip Flexor Stretch, common mistake"),
            main: [.hipFlexors], also: [.quads]),
        // Hamstring Stretch
        "seed-exercise-hamstring-stretch": ExerciseGuide(
            cues: [NSLocalizedString("Lie on your back and raise one leg, holding it behind the thigh or with a band.", comment: "Exercise guide: Hamstring Stretch"),
                   NSLocalizedString("Straighten the leg until you feel a stretch at the back of the thigh.", comment: "Exercise guide: Hamstring Stretch"),
                   NSLocalizedString("Hold and breathe, then switch sides.", comment: "Exercise guide: how-to step, shared by several exercises")],
            mistake: NSLocalizedString("Don't pull hard into pain; a gentle stretch is enough.", comment: "Exercise guide: Hamstring Stretch, common mistake"),
            main: [.hamstrings], also: [.calves]),
        // Standing Quad Stretch
        "seed-exercise-quad-stretch": ExerciseGuide(
            cues: [NSLocalizedString("Stand on one leg, holding on to something if needed.", comment: "Exercise guide: Standing Quad Stretch"),
                   NSLocalizedString("Pull your other heel toward your glutes, knees side by side.", comment: "Exercise guide: Standing Quad Stretch"),
                   NSLocalizedString("Push your hips slightly forward and hold, then switch sides.", comment: "Exercise guide: Standing Quad Stretch")],
            mistake: NSLocalizedString("Don't arch your back or let the knee drift forward; keep your knees together.", comment: "Exercise guide: Standing Quad Stretch, common mistake"),
            main: [.quads], also: [.hipFlexors]),
        // 90/90 Hip Switch
        "seed-exercise-hip-ninety-ninety": ExerciseGuide(
            cues: [NSLocalizedString("Sit with both knees bent at 90°, one leg in front of you, one to the side.", comment: "Exercise guide: 90/90 Hip Switch"),
                   NSLocalizedString("Sit tall and lift both knees to turn them to the other side.", comment: "Exercise guide: 90/90 Hip Switch"),
                   NSLocalizedString("Switch back and forth slowly; use your hands behind you at first.", comment: "Exercise guide: 90/90 Hip Switch")],
            mistake: NSLocalizedString("Don't round your back as you switch; sit tall.", comment: "Exercise guide: 90/90 Hip Switch, common mistake"),
            main: [.glutes], also: [.hipFlexors, .adductors]),
        // Thoracic Rotation
        "seed-exercise-thoracic-rotation": ExerciseGuide(
            cues: [NSLocalizedString("On hands and knees, place one hand behind your head.", comment: "Exercise guide: Thoracic Rotation"),
                   NSLocalizedString("Turn that elbow toward the ceiling, following it with your eyes.", comment: "Exercise guide: Thoracic Rotation"),
                   NSLocalizedString("Turn back down toward your other arm, then switch sides.", comment: "Exercise guide: Thoracic Rotation")],
            mistake: NSLocalizedString("Don't shift your hips; the turn happens in your upper back.", comment: "Exercise guide: Thoracic Rotation, common mistake"),
            main: [.upperBack], also: [.obliques]),
        // Shoulder Dislocates
        "seed-exercise-shoulder-dislocates": ExerciseGuide(
            cues: [NSLocalizedString("Hold a band or stick with a wide grip in front of your hips.", comment: "Exercise guide: Shoulder Dislocates"),
                   NSLocalizedString("With straight arms, raise it over your head and behind you.", comment: "Exercise guide: Shoulder Dislocates"),
                   NSLocalizedString("Bring it back the same way; widen your grip if your arms bend.", comment: "Exercise guide: Shoulder Dislocates")],
            mistake: NSLocalizedString("Don't force it through a painful range; start with a wide grip.", comment: "Exercise guide: Shoulder Dislocates, common mistake"),
            main: [.frontDelts, .chest], also: [.rearDelts, .upperBack]),
        // Couch Stretch
        "seed-exercise-couch-stretch": ExerciseGuide(
            cues: [NSLocalizedString("Kneel with your back knee close to a wall or couch, the shin up against it.", comment: "Exercise guide: Couch Stretch"),
                   NSLocalizedString("Put your other foot flat on the floor in front of you.", comment: "Exercise guide: Couch Stretch"),
                   NSLocalizedString("Bring your torso upright, squeeze your glute and hold, then switch sides.", comment: "Exercise guide: Couch Stretch")],
            mistake: NSLocalizedString("Don't start fully upright if it's too intense; lean forward on your hands first.", comment: "Exercise guide: Couch Stretch, common mistake"),
            main: [.quads, .hipFlexors], also: []),
        // Foam Roll Upper Back
        "seed-exercise-foam-roll-back": ExerciseGuide(
            cues: [NSLocalizedString("Lie with the roller under your upper back, knees bent.", comment: "Exercise guide: Foam Roll Upper Back"),
                   NSLocalizedString("Support your head with your hands and lift your hips slightly.", comment: "Exercise guide: Foam Roll Upper Back"),
                   NSLocalizedString("Roll slowly between your shoulder blades and the middle of your back.", comment: "Exercise guide: Foam Roll Upper Back")],
            mistake: NSLocalizedString("Don't roll your lower back or neck; stay on your upper back.", comment: "Exercise guide: Foam Roll Upper Back, common mistake"),
            main: [.upperBack], also: [.lats]),
        // Foam Roll Quads
        "seed-exercise-foam-roll-quads": ExerciseGuide(
            cues: [NSLocalizedString("Lie face down with the roller under your thighs, resting on your forearms.", comment: "Exercise guide: Foam Roll Quads"),
                   NSLocalizedString("Roll slowly from just above the knee to the hip.", comment: "Exercise guide: Foam Roll Quads"),
                   NSLocalizedString("Pause on tender spots for a few breaths.", comment: "Exercise guide: Foam Roll Quads")],
            mistake: NSLocalizedString("Don't roll over your kneecap; stop above the knee.", comment: "Exercise guide: Foam Roll Quads, common mistake"),
            main: [.quads], also: [.hipFlexors]),
        // Leg Swings
        "seed-exercise-leg-swings": ExerciseGuide(
            cues: [NSLocalizedString("Stand side-on to a wall, one hand on it for balance.", comment: "Exercise guide: Leg Swings"),
                   NSLocalizedString("Swing your outside leg forward and back, gradually higher.", comment: "Exercise guide: Leg Swings"),
                   NSLocalizedString("Then swing it side to side in front of you, and switch legs.", comment: "Exercise guide: Leg Swings")],
            mistake: NSLocalizedString("Don't kick as high as you can from the start; build up the range slowly.", comment: "Exercise guide: Leg Swings, common mistake"),
            main: [.hamstrings, .hipFlexors], also: [.adductors, .glutes]),
        // Arm Circles
        "seed-exercise-arm-circles": ExerciseGuide(
            cues: [NSLocalizedString("Stand tall, arms stretched out to the sides.", comment: "Exercise guide: Arm Circles"),
                   NSLocalizedString("Make small circles, gradually getting bigger.", comment: "Exercise guide: Arm Circles"),
                   NSLocalizedString("Switch direction halfway through.", comment: "Exercise guide: Arm Circles")],
            mistake: NSLocalizedString("Don't shrug your shoulders up; keep them relaxed and down.", comment: "Exercise guide: Arm Circles, common mistake"),
            main: [.sideDelts], also: [.frontDelts, .rearDelts]),
        // Knee-to-Wall Ankle Mobility
        "seed-exercise-knee-to-wall-ankle-mobility": ExerciseGuide(
            cues: [NSLocalizedString("Stand facing a wall, one foot a hand's width from it.", comment: "Exercise guide: Knee-to-Wall Ankle Mobility"),
                   NSLocalizedString("Push your knee forward to touch the wall without lifting your heel.", comment: "Exercise guide: Knee-to-Wall Ankle Mobility"),
                   NSLocalizedString("Move the foot back a little when that's easy, then switch sides.", comment: "Exercise guide: Knee-to-Wall Ankle Mobility")],
            mistake: NSLocalizedString("Don't let your heel lift or your knee cave inward; keep it over your toes.", comment: "Exercise guide: Knee-to-Wall Ankle Mobility, common mistake"),
            main: [.calves], also: []),
        // Calf Stretch
        "seed-exercise-calf-stretch": ExerciseGuide(
            cues: [NSLocalizedString("Hands on a wall, one foot stepped back, both feet pointing forward.", comment: "Exercise guide: Calf Stretch"),
                   NSLocalizedString("Keep the back leg straight and the heel down, and lean in.", comment: "Exercise guide: Calf Stretch"),
                   NSLocalizedString("Hold, then bend the back knee slightly to stretch lower in the calf; switch sides.", comment: "Exercise guide: Calf Stretch")],
            mistake: NSLocalizedString("Don't let your back heel lift; step closer to the wall if it does.", comment: "Exercise guide: Calf Stretch, common mistake"),
            main: [.calves], also: []),
        // Doorway Chest Stretch
        "seed-exercise-doorway-chest-stretch": ExerciseGuide(
            cues: [NSLocalizedString("Place your forearm on a door frame, elbow at shoulder height.", comment: "Exercise guide: Doorway Chest Stretch"),
                   NSLocalizedString("Step forward gently until you feel a stretch across your chest.", comment: "Exercise guide: Doorway Chest Stretch"),
                   NSLocalizedString("Hold and breathe, then switch sides.", comment: "Exercise guide: how-to step, shared by several exercises")],
            mistake: NSLocalizedString("Don't push into pain at the front of the shoulder; ease off if you feel it there.", comment: "Exercise guide: Doorway Chest Stretch, common mistake"),
            main: [.chest], also: [.frontDelts]),
        // Cross-Body Shoulder Stretch
        "seed-exercise-cross-body-shoulder-stretch": ExerciseGuide(
            cues: [NSLocalizedString("Bring one arm straight across your chest.", comment: "Exercise guide: Cross-Body Shoulder Stretch"),
                   NSLocalizedString("Pull it gently closer with your other hand on the upper arm.", comment: "Exercise guide: Cross-Body Shoulder Stretch"),
                   NSLocalizedString("Hold with your shoulder relaxed and down, then switch sides.", comment: "Exercise guide: Cross-Body Shoulder Stretch")],
            mistake: NSLocalizedString("Don't pull at the elbow joint; hold the upper arm.", comment: "Exercise guide: Cross-Body Shoulder Stretch, common mistake"),
            main: [.rearDelts], also: [.upperBack]),
        // Figure-4 Glute Stretch
        "seed-exercise-figure-four-glute-stretch": ExerciseGuide(
            cues: [NSLocalizedString("Lie on your back, knees bent, and cross one ankle over the other knee.", comment: "Exercise guide: Figure-4 Glute Stretch"),
                   NSLocalizedString("Pull the lower leg toward your chest, holding behind the thigh.", comment: "Exercise guide: Figure-4 Glute Stretch"),
                   NSLocalizedString("Hold where you feel the stretch in your glute, then switch sides.", comment: "Exercise guide: Figure-4 Glute Stretch")],
            mistake: NSLocalizedString("Don't lift your head and shoulders to pull harder; use a towel if you can't reach.", comment: "Exercise guide: Figure-4 Glute Stretch, common mistake"),
            main: [.glutes], also: []),
        // Deep Squat Hold
        "seed-exercise-deep-squat-hold": ExerciseGuide(
            cues: [NSLocalizedString("Feet a little wider than your shoulders, toes turned out.", comment: "Exercise guide: Deep Squat Hold"),
                   NSLocalizedString("Sink into the deepest squat you can with your heels down.", comment: "Exercise guide: Deep Squat Hold"),
                   NSLocalizedString("Push your knees out with your elbows and hold, chest up.", comment: "Exercise guide: Deep Squat Hold")],
            mistake: NSLocalizedString("Don't let your heels lift; put something under them or hold on to a post at first.", comment: "Exercise guide: Deep Squat Hold, common mistake"),
            main: [.adductors, .glutes], also: [.calves, .lowerBack]),
    ]
}
