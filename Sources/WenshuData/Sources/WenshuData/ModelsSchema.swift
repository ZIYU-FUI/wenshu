//
//  Persistence/ModelsSchema.swift
//
//  SwiftData VersionedSchema namespace for wenshu.
//
//  Per the library upgrade arc (see OOB.md #2026-10-06): = = the upgrade
//  shows visible progress and retries itself.
//  Container.swift previously used a bare Schema([21 classes]) without
//  versioning (= no migration path; = SwiftData would fatal on any
//  schema field change). VersionedSchema namespaces give SwiftData a
//  per-stage checksum so it can drive SchemaMigrationPlan and route
//  lightweight or custom migrations.
//
//  Two schema snapshots (= the 21 @Model classes of v1, and the 14 that
//  hold rows):
//  - ModelsSchemaV1 = the 21-class schema the stores on disk carry
//    (= the 1.0.0 stamp in NSStoreModelVersionIdentifiers). Persistent
//    on user disks today.
//  - ModelsSchemaV2 = the same schema minus the seven shell classes
//    (= WSBook / WSBookShelf / WSCardCover / WSChapter / WSEntity /
//    WSBody / WSReference). = = The seven were DECLARED and never
//    CONSTRUCTED on a live path: = = three had no production constructor
//    at all, and four were constructed only inside a `guard let context
//    = modelContext` branch that no production code reaches (= no
//    production code passes a modelContainer to the store that owns the
//    file tier). = = MEASURED on the real library's warehouse store
//    (= /Users/anbaiqiang/Documents/anbaiqiang.ws/WenshuStore.store):
//    all seven tables hold ZERO rows, while the tables both schemas share
//    hold the conversation (16), the todo list (8), the memory (7) and
//    the session list (2). = = So V2 is the 14 classes that hold rows,
//    and the migration between the two versions is a table drop, not a
//    data move.
//
//  Per Apple WWDC24 'Model your schema with SwiftData' + WWDC23 sample
//  (SampleTripsSchemaV1/V2/V3 pattern), each VersionedSchema is a
//  top-level enum that namespaces its model list. The @Model classes
//  themselves stay file-scope (= in Sources/WenshuData/Sources/WenshuData/
//  WS*.swift). Each VersionedSchema references the file-scope types via
//  .self = distinct Swift type identity from each schema's namespace per
//  Apple guidance (github.com/awizermann/harness/wiki/SwiftData-Migrations).
//
//  WHY THE PLAN DECLARES BOTH SNAPSHOTS: = = the stores on disk carry
//  a 1.0.0 stamp (= NSStoreModelVersionIdentifiers), = = and that stamp
//  is the key SwiftData routes a migration on; = = so the plan declares
//  the 21-class snapshot beside the 14-class one and gives the pair an
//  explicit stage. = = The drop itself is Core Data's own inferred
//  removal (= the entities the new schema does not name go with it,
//  = = and the persistent history is truncated with them): = = the seven
//  tables hold zero rows on every measured library, = = so nothing
//  moves. = = MEASURED: opening the real 21-entity store under this
//  plan drops the seven empty tables, keeps all 16 messages and 8
//  todos, and re-stamps the store to 2.0.0; a second launch reopens it
//  clean.
//

import Foundation
import SwiftData

/// VersionedSchema snapshot of the 21 @Model classes the stores on
/// disk carry.
///
/// This is the schema the migration plan declares as its source, so a
/// store written before the seven shell classes left the schema opens
/// against the shape it was written with.
public enum ModelsSchemaV1: VersionedSchema {
    public static var versionIdentifier: Schema.Version {
        Schema.Version(1, 0, 0)
    }

    /// The 21 @Model class types the stores on disk carry: = = the 14
    /// that hold rows, = = plus the seven shell classes (= WSBook /
    /// WSBookShelf / WSCardCover / WSChapter / WSEntity / WSBody /
    /// WSReference). = = Their tables hold zero rows on every measured
    /// library, so the migration to V2 drops them and moves nothing.
    public static var models: [any PersistentModel.Type] {
        ModelsSchemaV2.models + [
            WSBook.self, WSBookShelf.self, WSCardCover.self,
            WSChapter.self, WSEntity.self, WSBody.self, WSReference.self,
        ]
    }
}

/// VersionedSchema snapshot of the 14 @Model classes that hold rows.
///
/// This is the schema the app opens its store with. The classes that
/// were dropped between v1 and v2 (the seven shell classes) held zero
/// rows on every measured library, so the move from the 21-class v1
/// schema to this one is a table drop.
public enum ModelsSchemaV2: VersionedSchema {
    public static var versionIdentifier: Schema.Version {
        Schema.Version(2, 0, 0)
    }

    /// The 14 @Model class types at v2. Order is informational
    /// (= matches the tier grouping in Container.swift:63-99). SwiftData
    /// computes its per-stage checksum from the type set, not the order.
    public static var models: [any PersistentModel.Type] {
        [
            // Tier 1: leaf entities (= no relationships)
            WSMemory.self,
            WSTodo.self,
            WSLink.self,
            WSPreference.self,
            WSProviderKey.self,
            // Tier 2: chat session + children
            WSSession.self,
            WSChatMessage.self,
            WSSummary.self,
            WSSubAgentRun.self,
            // Tier 3: the book's own rows
            WSKanbanTask.self,
            // Tier 4: workspace layout tree (= 2026-10-05 #9 commit 1)
            WSLayoutTreeState.self,
            WSLayoutNode.self,
            WSPaneNode.self,
            WSTabSpec.self,
        ]
    }
}

/// The migration that opens a store written by a build that declared
/// the seven shell classes.
///
/// The stage is declared so the version bump routes the migration: = =
/// the store on disk carries the 1.0.0 stamp, = = and that stamp is the
/// key SwiftData routes on. = = The drop is a table drop, not a data
/// move: the seven tables hold zero rows, so the migration removes them
/// and leaves the fourteen tables both schemas share untouched. = = The
/// removal is Core Data's own inferred one (= the entities the new
/// schema does not name go with it, = = and the persistent history is
/// truncated with them).
public enum WenshuSchemaMigrationPlan: SchemaMigrationPlan {
    public static var schemas: [any VersionedSchema.Type] {
        [ModelsSchemaV1.self, ModelsSchemaV2.self]
    }

    public static var stages: [MigrationStage] {
        [
            MigrationStage.custom(
                fromVersion: ModelsSchemaV1.self,
                toVersion: ModelsSchemaV2.self,
                willMigrate: { _ in
                    // The seven shell tables hold zero rows on every measured
                    // library, so the migration moves nothing: = = Core Data
                    // removes the entities the new schema does not name (= and
                    // the persistent history with them).
                },
                didMigrate: nil
            ),
        ]
    }
}
