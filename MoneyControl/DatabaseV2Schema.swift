import Foundation
import SwiftData

/// Canonical V2 schema shared by production and isolated contract tests.
/// V1 entities are intentionally absent; legacy backup conversion is isolated
/// from the normal application container.
enum SpendWiseSchemaV2Preview: VersionedSchema {
    static let versionIdentifier = Schema.Version(2, 0, 0)

    static var models: [any PersistentModel.Type] {
        [
            MonthlyPeriodV2.self,
            RecurringTransactionV2.self,
            MonthlyTransactionV2.self,
            MonthlySummaryV2.self,
            RecurrenceGenerationMarkerV2.self,
            SpendAccountV2.self,
            AccountMovementV2.self,
            CreditAccountV2.self,
            SavingAccountV2.self,
            CreditMovementV2.self,
            SavingMovementV2.self,
            PlanningV2.self,
            PlanningItemTypeV2.self,
            PlanningItemV2.self,
            PlanningMovementV2.self,
            PaymentHistoryEntryV2.self,
            RecurrenceExclusionV2.self,
            AuditLogEntryV2.self
        ]
    }
}

/// Production V2 schema. It intentionally shares the model contract with the
/// isolated schema used by tests, while keeping the production container
/// creation explicit and independent from the legacy V1 models.
enum SpendWiseSchemaV2: VersionedSchema {
    static let versionIdentifier = Schema.Version(2, 0, 0)

    static var models: [any PersistentModel.Type] {
        SpendWiseSchemaV2Preview.models
    }
}

enum SpendWiseV2PreviewContainer {
    static func makeInMemory() throws -> ModelContainer {
        let schema = Schema(versionedSchema: SpendWiseSchemaV2Preview.self)
        let configuration = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: true,
            cloudKitDatabase: .none
        )
        return try ModelContainer(for: schema, configurations: [configuration])
    }

    /// Creates an isolated on-disk V2 store. It never references the active V1 container.
    static func makePersistent(at url: URL) throws -> ModelContainer {
        let schema = Schema(versionedSchema: SpendWiseSchemaV2Preview.self)
        let configuration = ModelConfiguration(
            schema: schema,
            url: url,
            cloudKitDatabase: .none
        )
        return try ModelContainer(for: schema, configurations: [configuration])
    }
}

enum SpendWiseV2ProductionContainer {
    static func makePersistent() throws -> ModelContainer {
        let schema = Schema(versionedSchema: SpendWiseSchemaV2.self)
        let fileManager = FileManager.default
        let applicationSupport = try fileManager.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        let v2Directory = applicationSupport
            .appendingPathComponent("SpendWise", isDirectory: true)
            .appendingPathComponent("V2", isDirectory: true)
        try fileManager.createDirectory(at: v2Directory, withIntermediateDirectories: true)

        let canonicalURL = v2Directory.appendingPathComponent("SpendWiseV2.sqlite")
        let developmentURL = applicationSupport
            .appendingPathComponent("SpendWise", isDirectory: true)
            .appendingPathComponent("V2Development", isDirectory: true)
            .appendingPathComponent("SpendWiseV2.sqlite")
        let storeURL = fileManager.fileExists(atPath: canonicalURL.path)
            ? canonicalURL
            : (fileManager.fileExists(atPath: developmentURL.path) ? developmentURL : canonicalURL)
        let configuration = ModelConfiguration(
            schema: schema,
            url: storeURL,
            cloudKitDatabase: .none
        )
        return try ModelContainer(for: schema, configurations: [configuration])
    }
}
