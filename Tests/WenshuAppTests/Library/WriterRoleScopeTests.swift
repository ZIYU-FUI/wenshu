//
//  WriterRoleScopeTests.swift
//
//  **⇒ WHO IS WRITING.** = The reference write path records an owner
//  (= the user or an agent), = and before the role travelled, = every
//  agent was ONE actor to it. = So a researcher and a librarian writing
//  the same document were indistinguishable, = = and the guard could
//  not tell them apart.
//
//  **⇒ What these tests pin.** = The role travels on the turn's scope
//  (= `TurnScope`), = = it reaches the write path (= the one
//  chokepoint every agent write passes), = = it lands in the record
//  beside the fact, = = and a second agent's write is refused by the
//  existing guard.
//
//  **⇒ WHY A TEST AT ALL.** = The scope is a task local, = = and a
//  task local is invisible to a reader: = = the code compiles whether
//  or not it travels, = = and the write still lands. = **⇒ So the
//  tests below drive the REAL path (= the actor's create / upsert) = =
//  and read what the RECORD says, = = which is the only place the
//  role can be observed.
//

import Foundation
import Testing
import WenshuAgent
@testable import WenshuApp

@Suite("The writer's role reaches the reference write path")
@MainActor
struct WriterRoleScopeTests {
    // MARK: - The harness

    /// A `.ws` root with a reference library under it.
    private static func makeLibrary() throws -> URL {
        let wsRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("wenshu-writer-role-\(UUID().uuidString)", isDirectory: true)
        let libraryRoot = wsRoot.appendingPathComponent("reference-library", isDirectory: true)
        for layer in ReferenceLayer.allCases {
            try FileManager.default.createDirectory(
                at: libraryRoot.appendingPathComponent(layer.directoryName),
                withIntermediateDirectories: true
            )
        }
        try FileManager.default.createDirectory(
            at: wsRoot.appendingPathComponent("references"),
            withIntermediateDirectories: true
        )
        return libraryRoot
    }

    /// The record beside the fact (= the only place the role is
    /// observable).
    private static func record(
        id: UUID,
        referenceLibraryRoot: URL
    ) -> ReferenceWriteRecord? {
        ReferenceWriteGuard.readRecord(id: id, referenceLibraryRoot: referenceLibraryRoot)
    }

    /// Write one document into a layer's index (= the way the store
    /// writes it), = = so the store's upsert finds it and takes the
    /// update branch.
    ///
    /// = = The tool's create returns a descriptor (= the LLM's shape),
    /// = = and the index holds the model, = = so the model is built
    /// = = from the descriptor's id and title.
    private static func writeIndex(
        id: UUID,
        title: String,
        layer: ReferenceLayer,
        referenceLibraryRoot: URL
    ) throws {
        let reference = Reference(id: id, title: title, layer: layer)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode([reference])
        try data.write(
            to: referenceLibraryRoot
                .appendingPathComponent(layer.directoryName)
                .appendingPathComponent("\(layer.directoryName).json"),
            options: .atomic
        )
    }

    // MARK: - 1. The role lands in the record

    @Test("A write inside a scope records that scope's role beside the fact")
    func theRoleLandsInTheRecord() async throws {
        let root = try Self.makeLibrary()
        let store = FileSystemReferenceStore(referenceLibraryRoot: root)
        let actor = ReferenceLibraryActor(referenceStore: store)

        let created = try await TurnScope.withScope(
            sessionID: "session-role-proof",
            bookID: nil,
            writerRole: "librarian"
        ) {
            try await actor.createReference(
                title: "Ming tax system",
                bodyMarkdown: "the body the LIBRARIAN wrote",
                layer: "entities"
            )
        }

        // **⇒ The record names the role.** = The owner is still the
        // agent (= the backward-compatible value), = and the role is
        // beside it.
        let record = Self.record(id: created.id, referenceLibraryRoot: root)
        #expect(record?.owner == .agent)
        #expect(record?.writerRole == "librarian")
    }

    @Test("A write with no scope records no role (= the old record reads as it did)")
    func aWriteWithNoScopeRecordsNoRole() async throws {
        let root = try Self.makeLibrary()
        let store = FileSystemReferenceStore(referenceLibraryRoot: root)
        let actor = ReferenceLibraryActor(referenceStore: store)

        let created = try await actor.createReference(
            title: "Ming tax system",
            bodyMarkdown: "the body written with NO scope",
            layer: "entities"
        )

        let record = Self.record(id: created.id, referenceLibraryRoot: root)
        #expect(record?.owner == .agent)
        #expect(record?.writerRole == nil)
    }

    @Test("An old record (= no role key) still reads (= the owner's question is answered)")
    func anOldRecordStillReads() throws {
        // **⇒ The record's shape grew a field.** = A record written
        // before the role travelled carries no role, = = and it must
        // still decode (= = and still answer whose text the truth
        // holds).
        let oldJSON = """
        {"owner":"agent","hash":"\(ReferenceWriteGuard.hash("the body"))"}
        """
        let decoded = try JSONDecoder().decode(
            ReferenceWriteRecord.self,
            from: Data(oldJSON.utf8)
        )
        #expect(decoded.owner == .agent)
        #expect(decoded.writerRole == nil)
    }

    // MARK: - 2. The guard tells two agents apart

    @Test("A second agent's write is refused (= the first agent's text is not its own to overwrite)")
    func aSecondAgentsWriteIsRefused() async throws {
        let root = try Self.makeLibrary()
        let store = FileSystemReferenceStore(referenceLibraryRoot: root)
        let actor = ReferenceLibraryActor(referenceStore: store)

        // The researcher writes the document.
        let created = try await TurnScope.withScope(
            sessionID: "session-role-proof",
            bookID: nil,
            writerRole: "researcher"
        ) {
            try await actor.createReference(
                title: "Ming tax system",
                bodyMarkdown: "the body the RESEARCHER wrote",
                layer: "entities"
            )
        }
        try Self.writeIndex(
            id: created.id,
            title: created.title,
            layer: .layerEntities,
            referenceLibraryRoot: root
        )

        // **⇒ The librarian writes the SAME document.** = Before the
        // role travelled, = = this landed (= = every agent was one
        // actor). = Now the truth holds the researcher's text, = = and
        // the librarian is not its owner.
        await #expect(throws: ReferenceLibraryError.self) {
            try await TurnScope.withScope(
                sessionID: "session-role-proof",
                bookID: nil,
                writerRole: "librarian"
            ) {
                try await actor.upsertReference(
                    title: "Ming tax system",
                    bodyMarkdown: "the body the LIBRARIAN wants to write",
                    layer: "entities"
                )
            }
        }

        // **⇒ The researcher's text is still in the truth.**
        let truth = try? String(
            contentsOf: ReferenceBodyStore.truthURL(id: created.id, referenceLibraryRoot: root),
            encoding: .utf8
        )
        #expect(truth == "the body the RESEARCHER wrote")
    }

    @Test("The same agent's second write lands (= the role does not refuse itself)")
    func theSameAgentsWriteLands() async throws {
        let root = try Self.makeLibrary()
        let store = FileSystemReferenceStore(referenceLibraryRoot: root)
        let actor = ReferenceLibraryActor(referenceStore: store)

        let created = try await TurnScope.withScope(
            sessionID: "session-role-proof",
            bookID: nil,
            writerRole: "librarian"
        ) {
            try await actor.createReference(
                title: "Ming tax system",
                bodyMarkdown: "the body the LIBRARIAN wrote",
                layer: "entities"
            )
        }
        try Self.writeIndex(
            id: created.id,
            title: created.title,
            layer: .layerEntities,
            referenceLibraryRoot: root
        )

        // **⇒ The SAME role writes again** (= = the librarian's own
        // update, = = the normal path) = = and it lands.
        try await TurnScope.withScope(
            sessionID: "session-role-proof",
            bookID: nil,
            writerRole: "librarian"
        ) {
            try await actor.upsertReference(
                title: "Ming tax system",
                bodyMarkdown: "the body the LIBRARIAN wants to write",
                layer: "entities"
            )
        }

        let truth = try? String(
            contentsOf: ReferenceBodyStore.truthURL(id: created.id, referenceLibraryRoot: root),
            encoding: .utf8
        )
        #expect(truth == "the body the LIBRARIAN wants to write")
    }

    @Test("The main agent's write is not refused (= it dispatched the sub-agent)")
    func theMainAgentsWriteIsNotRefused() async throws {
        let root = try Self.makeLibrary()
        let store = FileSystemReferenceStore(referenceLibraryRoot: root)
        let actor = ReferenceLibraryActor(referenceStore: store)

        // A sub-agent writes the document.
        let created = try await TurnScope.withScope(
            sessionID: "session-role-proof",
            bookID: nil,
            writerRole: "librarian"
        ) {
            try await actor.createReference(
                title: "Ming tax system",
                bodyMarkdown: "the body the LIBRARIAN wrote",
                layer: "entities"
            )
        }
        try Self.writeIndex(
            id: created.id,
            title: created.title,
            layer: .layerEntities,
            referenceLibraryRoot: root
        )

        // **⇒ The MAIN agent writes the same document** (= = its own
        // work in progress, = = the sub-agent wrote it under it) = = and
        // the write lands.
        try await TurnScope.withScope(
            sessionID: "session-role-proof",
            bookID: nil,
            writerRole: TurnScope.mainWriterRole
        ) {
            try await actor.upsertReference(
                title: "Ming tax system",
                bodyMarkdown: "the body the MAIN agent wants to write",
                layer: "entities"
            )
        }

        let truth = try? String(
            contentsOf: ReferenceBodyStore.truthURL(id: created.id, referenceLibraryRoot: root),
            encoding: .utf8
        )
        #expect(truth == "the body the MAIN agent wants to write")
    }

    @Test("A second agent's ADDITIVE write lands (= the first agent's text survives)")
    func aSecondAgentsAdditiveWriteLands() async throws {
        let root = try Self.makeLibrary()
        let store = FileSystemReferenceStore(referenceLibraryRoot: root)
        let actor = ReferenceLibraryActor(referenceStore: store)

        let created = try await TurnScope.withScope(
            sessionID: "session-role-proof",
            bookID: nil,
            writerRole: "researcher"
        ) {
            try await actor.createReference(
                title: "Ming tax system",
                bodyMarkdown: "the body the RESEARCHER wrote",
                layer: "entities"
            )
        }
        try Self.writeIndex(
            id: created.id,
            title: created.title,
            layer: .layerEntities,
            referenceLibraryRoot: root
        )

        // **⇒ The librarian EXTENDS** (= = the proposed body starts
        // with the researcher's text) = = and it lands.
        try await TurnScope.withScope(
            sessionID: "session-role-proof",
            bookID: nil,
            writerRole: "librarian"
        ) {
            try await actor.upsertReference(
                title: "Ming tax system",
                bodyMarkdown: "the body the RESEARCHER wrote\n\n## Added by the librarian\nmore",
                layer: "entities"
            )
        }

        let truth = try? String(
            contentsOf: ReferenceBodyStore.truthURL(id: created.id, referenceLibraryRoot: root),
            encoding: .utf8
        )
        #expect(truth?.contains("the body the RESEARCHER wrote") == true)
    }
}
