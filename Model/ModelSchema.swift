//
//  ModelSchema.swift
//  TrainingLab
//
//  Copyright © 2026 Justus Besser. All rights reserved.
//
//  The SwiftData schema the iPhone and the watch open their store with.
//

import Foundation
import SwiftData

/// The store's schema as released up to 1.3.x: the four models as they are
/// now. Versioning it changes nothing about the store — the version is
/// matched by the models' hashes, which this leaves alone — but it's what a
/// change beyond adding an optional field needs: a `SchemaV2` and a migration
/// stage from this one.
///
/// To add one:
/// 1. Copy the four model classes, as they are here, into this enum as nested
///    types, and list those. V1 has to stay the released shape; with the
///    top-level types, it would change along with them.
/// 2. Change the top-level models, and list them in a `SchemaV2`.
/// 3. Append `SchemaV2` to `TrainingLabMigrationPlan.schemas`, and a
///    `MigrationStage` (lightweight, or custom with code) to its `stages`.
///
/// iCloud still limits what a new version may do: the CloudKit schema in
/// Production only ever gains fields, so a removed or renamed one lives on
/// there, and older app versions on the user's other devices keep writing
/// the old shape. Adding optional or defaulted fields stays the safe change;
/// deploy them to Production in the CloudKit console before release.
enum SchemaV1: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(1, 0, 0) }

    static var models: [any PersistentModel.Type] {
        [Exercise.self, Workout.self, Plan.self, FinishedWorkout.self]
    }
}

enum TrainingLabMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [SchemaV1.self] }
    static var stages: [MigrationStage] { [] }
}

extension ModelContainer {
    /// A container for the app's models in their current schema version,
    /// migrating an older store on the way. Every container the apps open
    /// for real data goes through here.
    static func trainingLab(_ configuration: ModelConfiguration) throws -> ModelContainer {
        try ModelContainer(
            for: Schema(versionedSchema: SchemaV1.self),
            migrationPlan: TrainingLabMigrationPlan.self,
            configurations: configuration
        )
    }
}
