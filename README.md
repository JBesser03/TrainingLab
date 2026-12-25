# TrainingLab

TrainingLab is a native workout tracker for iPhone and Apple Watch. It adapts workouts to how recovered you are, and all of its analysis runs on the device.

TrainingLab is designed and developed by **Justus Besser**, an independent developer in Germany.

[Website](https://traininglab.besser-siegen.de) · [App Store](https://apps.apple.com/app/id6762905533) · [Justus Besser on LinkedIn](https://www.linkedin.com/in/justus-besser-bonn)

## Features

- **Build or generate workouts.** Write your own workouts and multi-week plans, or generate them. The generator builds gym splits (Push, Pull, Legs and hybrids) around your equipment, and running plans with intervals. You can also describe a session in plain language, like "45-min upper body, dumbbells only", or, with iOS 27 and Apple Intelligence, read one from a photo.
- **Recovery-aware training.** A daily readiness score combines heart-rate variability, resting heart rate, sleep and recent training load. A short morning check-in adds how you feel, and gives a score even without an Apple Watch. You can see which data the score rests on, how complete it is and what's missing. A second estimate shows how rested each muscle is. When strength drops or sessions feel harder, the app can suggest an easier week. Suggestions favor your freshest muscle groups and go easier on tired ones, and each workout gets a predicted difficulty.
- **Detailed logging.** Log sets and reps, supersets, warm-up and drop sets, reps in reserve, notes and a rest timer, with suggested warm-up weights and a plate calculator. After each workout you see your results and personal records. Progress charts track your weight or estimated one-rep max, weekly sets per muscle and training load.
- **Your data stays yours.** Import your history from Strong or Hevy (beta) by sharing the exported CSV file with TrainingLab. Export it as CSV, or back up everything to a file and restore it.
- **Apple Watch.** Start a workout on the watch itself, or let it follow the iPhone: workouts you start there mirror to the watch in real time, with countdowns, pause from either device, rest periods and live heart rate, calories and distance. In endurance sports, the watch taps your wrist when you change heart rate zone.
- **System integration.** A Live Activity on the Lock Screen and Dynamic Island, Home Screen, Lock Screen and watch face widgets, Control Center controls, Siri and Shortcuts, HealthKit, WorkoutKit and iCloud sync through CloudKit.
- **Private by design.** The intelligence features run on device through Apple's Foundation Models, and a deterministic fallback takes over where they're unavailable. The app has no account, no analytics and no server.
- **Six visual styles**, each with a matching app icon.
- **Localized** in English, German, Spanish and French.

## Project layout

| Path | Contents |
| --- | --- |
| `TrainingLab.xcodeproj` | Xcode project |
| repo root, `Model/`, `Plans/`, `Workout/`, `Exercise/`, `iOS/` | iOS app (SwiftUI and SwiftData) |
| `Workout Watch App/` | watchOS app |
| `TrainingLabWidget-iOS/` | iOS widgets, Control Center controls and Live Activity |
| `Workout Watch Widget/` | Watch face widgets |
| `WorkoutAppTests/`, `Tests iOS/` | iOS unit and UI tests (including the App Store screenshot tests) |
| `Workout Watch AppTests/`, `Workout Watch AppUITests/` | watchOS unit and UI tests |
| `Localizable.xcstrings`, `InfoPlist.xcstrings` | String catalogs (en, de, es, fr) |
| `AppIcon*.icon` | The default app icon and one per style |

## Requirements

- Xcode 27 or later (iOS 27 SDK), Swift 6
- iOS 26.0 or later; watchOS 10.0 or later
- Readiness and workout data need a real device with Apple Health data. The on-device language model needs an Apple Intelligence–capable device, or an iOS 27 Simulator on a Mac with Apple Intelligence; everywhere else the app uses the fallback.

## Building

1. Open `TrainingLab.xcodeproj`.
2. Under **Signing & Capabilities**, select your own development team for every target. Change the bundle identifiers (`Besser.Workout-Justus…`), the App Group (`group.Besser.Workout-Justus`) and the iCloud container (`iCloud.com.traininglab`) to identifiers your team owns. These are set in the build settings and in the `.entitlements` files.
3. Run the **Workout App (iOS)** scheme on an iPhone or simulator. The watch app is embedded in it. You can also run the **Workout Watch App** scheme on its own.

## Tests

```sh
xcodebuild test -project TrainingLab.xcodeproj -scheme "Workout App (iOS)" \
  -destination "platform=iOS Simulator,name=iPhone 17"

xcodebuild test -project TrainingLab.xcodeproj -scheme "Workout Watch App" \
  -destination "platform=watchOS Simulator,name=Apple Watch Series 9 (45mm)"
```

The UI tests accept the launch argument `-UITestSkipHealthKit`, which skips the HealthKit permission sheet and the first-run setup. Run them on a clean simulator: a history left over from earlier runs can change what they find. The App Store screenshot tests are skipped unless `TEST_RUNNER_SCREENSHOT_LANG` is set.

## Disclaimer

The readiness and recovery features give general fitness guidance. They are not medical advice.

## Copyright

Copyright © 2021–2026 Justus Besser. All rights reserved.

The source code is public so that you can read it and learn from it. It isn't open source: please ask before you reuse, change or redistribute any of it.
