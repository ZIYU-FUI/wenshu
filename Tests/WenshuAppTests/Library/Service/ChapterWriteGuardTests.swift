//
//  ChapterWriteGuardTests.swift
//
//  The chapter body has ONE owner at a time, = and the owner's write wins.
//
//  **⇒ The rule.** = The user's write wins. = An agent may REPLACE the
//  agent's own text, = may ADD to the user's text, = and may never
//  REPLACE any of the user's text. = A write that would replace the
//  user's text is REFUSED, = and the refusal is NAMED (= so the LLM
//  reads what happened and what to do next).
//
//  **⇒ Why this needs a test at all.** = Two writers reach a chapter
//  body: = the user (= the editor's save of an OPENED chapter) and the
//  agents (= the chapter tool and the edit tool). = **⇒ AND THE
//  USER'S WRITE CAN LAND ON THE SAME FILE AS THE AGENT'S** (= the
//  editor writes the tab's own document path, = and that path is the
//  chapter's own `.md`), = so the two writers contend for one file, =
//  and without a witness the second write wins silently.
//
//  **⇒ What each test pins:**
//
//  1. A user edit, THEN an agent write = = the write is refused, = and
//     the user's text is still in the body.
//  2. The refusal is a NAMED error (= not a stringified enum case),
//     with a message that says what to do.
//  3. Two agent writes in a row = = the second one lands (= the rule
//     does not refuse the agent's own text).
//  4. A write that ADDS to the user's text = = it lands, = and the
//     user's text stays.
//  5. A body with NO record = = it reads as the user's (= a body
//     written before the rule existed).
//  6. A DIFFERENT agent's write = = it is refused (= two agents are two
//     writers), = and the MAIN agent's write lands (= it dispatched the
//     sub-agent, = so the sub-agent's text is its own work in progress).
//  7. A span write over a body that CHANGED under it = = it is refused
//     (= it would drop what changed).
//  8. A delete takes the record with it.
//  9. The record is bookkeeping, = not chapter content (= the readers
//     never see it).
//

import Foundation
import Testing
import WenshuAgent
@testable import WenshuApp

@Suite("The chapter body has one owner, and the owner's write wins")
@MainActor
struct ChapterWriteGuardTests {
    // MARK: - The harness

    /// A book's `chapters/` folder under a temp root.
    ///
    /// = = The folder's own name is the book's id (= a UUID), = = so
    /// the guard's own test (= "is this a chapter family's body?") = =
    /// answers the way it answers in the app.
    private static func makeBook(
        tier: String = "chapters"
    ) throws -> (chaptersDir: URL, indexURL: URL, root: URL) {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent(
                "wenshu-chapter-guard-\(UUID().uuidString)",
                isDirectory: true
            )
        let bookDir = root
            .appendingPathComponent("books", isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        let tierDir = bookDir.appendingPathComponent(tier, isDirectory: true)
        try FileManager.default.createDirectory(
            at: tierDir,
            withIntermediateDirectories: true
        )
        return (tierDir, bookDir.appendingPathComponent("\(tier).json"), root)
    }

    /// One body's file inside a tier.
    private static func bodyURL(
        in tierDir: URL,
        stem: String = "chapter-1"
    ) -> URL {
        tierDir.appendingPathComponent("\(stem).md", isDirectory: false)
    }

    /// Put text on the disk (= the body a writer leaves there).
    private static func write(
        _ text: String,
        to bodyURL: URL
    ) throws {
        try text.write(to: bodyURL, atomically: true, encoding: .utf8)
    }

    /// What the body on the disk holds.
    private static func bodyText(_ bodyURL: URL) -> String? {
        try? String(contentsOf: bodyURL, encoding: .utf8)
    }

    /// The user's own write: = the editor writes the body, = and the
    /// write records that the body now holds the USER's text.
    ///
    /// = = This is the one path the agent's gate must NOT block: = the
    /// user is the writer here.
    private static func userWrites(
        _ text: String,
        to bodyURL: URL
    ) throws {
        try write(text, to: bodyURL)
        ChapterWriteGuard.recordUserWrite(bodyURL: bodyURL, bodyMarkdown: text)
    }

    // MARK: - 1. The conflict

    @Test("A user edit, THEN an agent write: the write is refused and the user's text survives")
    func userEditThenAgentWriteIsRefused() throws {
        let book = try Self.makeBook()
        defer { try? FileManager.default.removeItem(at: book.root) }
        let bodyURL = Self.bodyURL(in: book.chaptersDir)

        // The agent writes the body (= the chapter tool's write).
        try Self.write("the body the AGENT wrote", to: bodyURL)
        #expect(ChapterWriteGuard.recordAgentWrite(
            bodyURL: bodyURL,
            bodyMarkdown: "the body the AGENT wrote",
            ownership: .agent,
            writerRole: "writer"
        ))

        // The user edits it in the editor (= the body now holds the
        // user's text, = and the write records that it does).
        try Self.userWrites("the body the USER typed", to: bodyURL)

        // **⇒ The agent writes the SAME body again.**
        #expect(throws: ChapterWriteError.userOwnsTheBody(bodyURL: bodyURL)) {
            try ChapterWriteGuard.assertWritable(
                bodyURL: bodyURL,
                proposedBody: "the body the AGENT wants to write",
                shape: .replacing,
                writerRole: "writer"
            )
        }

        // **⇒ The user's text is STILL in the body.** = The whole
        // point: = the agent's write did not land, = and nothing the
        // user typed is gone.
        #expect(Self.bodyText(bodyURL) == "the body the USER typed")
    }

    @Test("The refusal reaches the LLM as a named error that says what to do")
    func refusalIsANamedErrorWithAnActionableMessage() throws {
        let book = try Self.makeBook()
        defer { try? FileManager.default.removeItem(at: book.root) }
        let bodyURL = Self.bodyURL(in: book.chaptersDir)
        try Self.userWrites("the body the USER typed", to: bodyURL)

        var caught: ChapterWriteError?
        do {
            try ChapterWriteGuard.assertWritable(
                bodyURL: bodyURL,
                proposedBody: "the body the AGENT wants to write",
                shape: .replacing,
                writerRole: "writer"
            )
        } catch let error as ChapterWriteError {
            caught = error
        }
        let error = try #require(caught)
        #expect(error == .userOwnsTheBody(bodyURL: bodyURL))
        let message = try #require(error.errorDescription)
        #expect(
            message.contains("refused"),
            Comment(rawValue: "the message says the write was refused: \(message)")
        )
        #expect(
            message.contains("the user's text was not overwritten"),
            Comment(rawValue: "the message says the user's text survived: \(message)")
        )
    }

    // MARK: - 2. The agent's own text

    @Test("Two agent writes in a row: the second one lands")
    func twoAgentWritesInARowLand() throws {
        let book = try Self.makeBook()
        defer { try? FileManager.default.removeItem(at: book.root) }
        let bodyURL = Self.bodyURL(in: book.chaptersDir)
        try Self.write("the body the AGENT wrote", to: bodyURL)
        _ = ChapterWriteGuard.recordAgentWrite(
            bodyURL: bodyURL,
            bodyMarkdown: "the body the AGENT wrote",
            ownership: .agent,
            writerRole: "writer"
        )

        let ownership = try ChapterWriteGuard.assertWritable(
            bodyURL: bodyURL,
            proposedBody: "the body the AGENT rewrote",
            shape: .replacing,
            writerRole: "writer"
        )
        #expect(ownership == .agent)
    }

    @Test("A write that ADDS to the user's text lands, and the user's text stays")
    func additiveWriteOverUserTextLands() throws {
        let book = try Self.makeBook()
        defer { try? FileManager.default.removeItem(at: book.root) }
        let bodyURL = Self.bodyURL(in: book.chaptersDir)
        try Self.userWrites("the body the USER typed", to: bodyURL)

        let ownership = try ChapterWriteGuard.assertWritable(
            bodyURL: bodyURL,
            proposedBody: "the body the USER typed\nand the line the AGENT added",
            shape: .replacing,
            writerRole: "writer"
        )
        // **⇒ The body still holds the user's text**, = so the next
        // agent write is held to the same rule.
        #expect(ownership == .user)
    }

    @Test("A body with no record reads as the user's")
    func aBodyWithNoRecordReadsAsTheUsers() throws {
        let book = try Self.makeBook()
        defer { try? FileManager.default.removeItem(at: book.root) }
        let bodyURL = Self.bodyURL(in: book.chaptersDir)
        try Self.write("a body written before the rule existed", to: bodyURL)

        #expect(ChapterWriteGuard.readRecord(bodyURL: bodyURL) == nil)
        #expect(throws: ChapterWriteError.userOwnsTheBody(bodyURL: bodyURL)) {
            try ChapterWriteGuard.assertWritable(
                bodyURL: bodyURL,
                proposedBody: "the body the AGENT wants to write",
                shape: .replacing,
                writerRole: "writer"
            )
        }
    }

    // MARK: - 3. Two agents

    @Test("A different agent's write is refused, and the main agent's write lands")
    func twoAgentsAreTwoWriters() throws {
        let book = try Self.makeBook()
        defer { try? FileManager.default.removeItem(at: book.root) }
        let bodyURL = Self.bodyURL(in: book.chaptersDir)
        try Self.write("the body the WRITER agent wrote", to: bodyURL)
        _ = ChapterWriteGuard.recordAgentWrite(
            bodyURL: bodyURL,
            bodyMarkdown: "the body the WRITER agent wrote",
            ownership: .agent,
            writerRole: "writer"
        )

        // **⇒ A DIFFERENT sub-agent's write would replace that text.**
        #expect(
            throws: ChapterWriteError.anotherAgentOwnsTheBody(
                bodyURL: bodyURL,
                ownerRole: "writer",
                writerRole: "librarian"
            )
        ) {
            try ChapterWriteGuard.assertWritable(
                bodyURL: bodyURL,
                proposedBody: "the body the LIBRARIAN agent wants to write",
                shape: .replacing,
                writerRole: "librarian"
            )
        }

        // **⇒ AND THE MAIN AGENT IS NOT REFUSED** (= it dispatched the
        // sub-agent, = so the sub-agent's text is its own work in
        // progress).
        let ownership = try ChapterWriteGuard.assertWritable(
            bodyURL: bodyURL,
            proposedBody: "the body the MAIN agent wants to write",
            shape: .replacing,
            writerRole: TurnScope.mainWriterRole
        )
        #expect(ownership == .agent)
    }

    // MARK: - 4. The span write

    @Test("A span write over a body that changed under it is refused")
    func spanWriteOverAChangedBodyIsRefused() throws {
        let book = try Self.makeBook()
        defer { try? FileManager.default.removeItem(at: book.root) }
        let bodyURL = Self.bodyURL(in: book.chaptersDir)
        try Self.write("the body the AGENT read", to: bodyURL)
        _ = ChapterWriteGuard.recordAgentWrite(
            bodyURL: bodyURL,
            bodyMarkdown: "the body the AGENT read",
            ownership: .agent,
            writerRole: "writer"
        )

        // **⇒ THE BODY MOVED UNDER THE WRITE.** = The body on the disk
        // is no longer the body the last write left there, = and the
        // record's hash is the witness of what that body was.
        try Self.write("the body that MOVED under the write", to: bodyURL)

        #expect(throws: ChapterWriteError.bodyChangedUnderTheWrite(bodyURL: bodyURL)) {
            try ChapterWriteGuard.assertWritable(
                bodyURL: bodyURL,
                proposedBody: "the body that MOVED under the write, with the AGENT's span",
                shape: .span,
                writerRole: "writer"
            )
        }
        #expect(Self.bodyText(bodyURL) == "the body that MOVED under the write")
    }

    @Test("A span write over the USER's body is refused, and the user's text survives")
    func spanWriteOverTheUsersBodyIsRefused() throws {
        let book = try Self.makeBook()
        defer { try? FileManager.default.removeItem(at: book.root) }
        let bodyURL = Self.bodyURL(in: book.chaptersDir)
        let userText = "the body the USER typed"
        try Self.userWrites(userText, to: bodyURL)

        // **⇒ THE SPAN WRITE IS A WRITE OVER THE USER'S TEXT.** = The
        // user's save recorded the user, = = so the body holds the
        // user's text, = = and a span of that body is a second write
        // over it. = = The whole-body write's additive escape does not
        // carry over here: = = a span write proposes one substitution
        // inside the body, = = so it cannot say "I only added".
        var bodyLanded = false
        #expect(throws: ChapterWriteError.userOwnsTheBody(bodyURL: bodyURL)) {
            try ChapterWriteGuard.writeBody(
                bodyURL: bodyURL,
                proposedBody: "the body the USER typed, with the AGENT's span",
                shape: .span
            ) {
                bodyLanded = true
                try Self.write("the body the USER typed, with the AGENT's span", to: bodyURL)
            }
        }

        // **⇒ AND THE USER'S TEXT IS STILL THE BODY.** = The refusal
        // stops before the body, = and nothing the user typed is gone.
        #expect(!bodyLanded)
        #expect(Self.bodyText(bodyURL) == userText)
        // **⇒ AND THE WITNESS STILL NAMES THE WRITER THAT WROTE IT.**
        // = = The record did not move, = = so the body still holds the
        // user's text, = = and the record still says so.
        let record = try #require(ChapterWriteGuard.readRecord(bodyURL: bodyURL))
        #expect(record.owner == .user)
        #expect(record.hash == ReferenceWriteGuard.hash(userText))
    }

    @Test("A span write that lands records the AGENT, not the user")
    func aLandedSpanWriteRecordsTheAgent() throws {
        let book = try Self.makeBook()
        defer { try? FileManager.default.removeItem(at: book.root) }
        let bodyURL = Self.bodyURL(in: book.chaptersDir)
        let agentText = "the body the AGENT wrote"
        try Self.write(agentText, to: bodyURL)
        _ = ChapterWriteGuard.recordAgentWrite(
            bodyURL: bodyURL,
            bodyMarkdown: agentText,
            ownership: .agent,
            writerRole: "writer"
        )

        let proposed = "the body the AGENT wrote, with the AGENT's span"
        let recorded = try ChapterWriteGuard.writeBody(
            bodyURL: bodyURL,
            proposedBody: proposed,
            shape: .span
        ) {
            try Self.write(proposed, to: bodyURL)
        }

        // **⇒ THE WITNESS NAMES THE WRITER THAT LANDED.** = The span
        // write landed, = = so the body holds the agent's text, = = and
        // the record must say so: = = a `.user` record over the agent's
        // text is a positive false claim, = = and it locks the agent
        // out of its own body.
        #expect(recorded)
        #expect(Self.bodyText(bodyURL) == proposed)
        let record = try #require(ChapterWriteGuard.readRecord(bodyURL: bodyURL))
        #expect(record.owner == .agent)
        #expect(record.hash == ReferenceWriteGuard.hash(proposed))
    }

    // MARK: - 5. The record's own life

    @Test("A delete takes the record with it")
    func deleteTakesTheRecordWithIt() throws {
        let book = try Self.makeBook()
        defer { try? FileManager.default.removeItem(at: book.root) }
        let bodyURL = Self.bodyURL(in: book.chaptersDir)
        try Self.write("the body the AGENT wrote", to: bodyURL)
        _ = ChapterWriteGuard.recordAgentWrite(
            bodyURL: bodyURL,
            bodyMarkdown: "the body the AGENT wrote",
            ownership: .agent,
            writerRole: "writer"
        )
        #expect(ChapterWriteGuard.readRecord(bodyURL: bodyURL) != nil)

        try FileManager.default.removeItem(at: bodyURL)
        ChapterWriteGuard.removeRecord(bodyURL: bodyURL)

        #expect(ChapterWriteGuard.readRecord(bodyURL: bodyURL) == nil)
    }

    @Test("The record is bookkeeping, not chapter content")
    func theRecordIsBookkeepingNotContent() throws {
        let book = try Self.makeBook()
        defer { try? FileManager.default.removeItem(at: book.root) }
        let bodyURL = Self.bodyURL(in: book.chaptersDir)
        try Self.write("the body the AGENT wrote", to: bodyURL)
        _ = ChapterWriteGuard.recordAgentWrite(
            bodyURL: bodyURL,
            bodyMarkdown: "the body the AGENT wrote",
            ownership: .agent,
            writerRole: "writer"
        )

        // **⇒ The record sits in a HIDDEN folder beside the bodies**, =
        // so a reader that enumerates the tier's visible `.md` files
        // never sees it.
        let visible = try FileManager.default.contentsOfDirectory(
            at: book.chaptersDir,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        )
        #expect(
            visible.map(\.lastPathComponent) == ["chapter-1.md"],
            Comment(rawValue: "the tier's visible entries are the bodies only: "
                + "\(visible.map(\.lastPathComponent).sorted())")
        )
        #expect(
            !visible.contains { $0.lastPathComponent == ".write-records" },
            Comment(rawValue: "the record's folder is not a visible chapter")
        )
    }

    @Test("The record is named after the body's own file")
    func theRecordIsNamedAfterTheBodyFile() throws {
        let book = try Self.makeBook()
        defer { try? FileManager.default.removeItem(at: book.root) }
        let bodyURL = Self.bodyURL(in: book.chaptersDir, stem: "an-imported-chapter")
        try Self.write("an imported body", to: bodyURL)
        _ = ChapterWriteGuard.recordAgentWrite(
            bodyURL: bodyURL,
            bodyMarkdown: "an imported body",
            ownership: .agent,
            writerRole: "writer"
        )

        // **⇒ AN IMPORTED CHAPTER HAS NO INDEX ROW**, = and its record
        // is keyed by its FILE, = so it is arbitrated by the same
        // witness as an indexed one.
        let recordURL = ChapterWriteGuard.recordURL(bodyURL: bodyURL)
        #expect(recordURL.lastPathComponent == "an-imported-chapter.json")
        #expect(FileManager.default.fileExists(atPath: recordURL.path))
    }

    @Test("The record carries the owner, the role and the hash")
    func theRecordCarriesOwnerRoleAndHash() throws {
        let book = try Self.makeBook()
        defer { try? FileManager.default.removeItem(at: book.root) }
        let bodyURL = Self.bodyURL(in: book.chaptersDir)
        let text = "the body the AGENT wrote"
        try Self.write(text, to: bodyURL)
        _ = ChapterWriteGuard.recordAgentWrite(
            bodyURL: bodyURL,
            bodyMarkdown: text,
            ownership: .agent,
            writerRole: "writer"
        )

        let record = try #require(ChapterWriteGuard.readRecord(bodyURL: bodyURL))
        #expect(record.owner == .agent)
        #expect(record.writerRole == "writer")
        #expect(record.hash == ReferenceWriteGuard.hash(text))
    }

    @Test("The user's write records the user")
    func theUsersWriteRecordsTheUser() throws {
        let book = try Self.makeBook()
        defer { try? FileManager.default.removeItem(at: book.root) }
        let bodyURL = Self.bodyURL(in: book.chaptersDir)
        let text = "the body the USER typed"
        try Self.userWrites(text, to: bodyURL)

        let record = try #require(ChapterWriteGuard.readRecord(bodyURL: bodyURL))
        #expect(record.owner == .user)
        #expect(record.hash == ReferenceWriteGuard.hash(text))
    }

    @Test("The write order is the guard's: the body lands, and then the record names its writer")
    func theWriteOrderIsTheGuards() throws {
        let book = try Self.makeBook()
        defer { try? FileManager.default.removeItem(at: book.root) }
        let bodyURL = Self.bodyURL(in: book.chaptersDir)
        let text = "the body the AGENT wrote"

        // **⇒ ONE FUNCTION OWNS THE ORDER**, = and every path that
        // writes a body reaches it: = = the gate answers, = = the body
        // lands, = = and the record names the writer.
        let recorded = try ChapterWriteGuard.writeBody(
            bodyURL: bodyURL,
            proposedBody: text,
            shape: .replacing
        ) {
            try text.write(to: bodyURL, atomically: true, encoding: .utf8)
        }

        #expect(recorded)
        #expect(Self.bodyText(bodyURL) == text)
        let record = try #require(ChapterWriteGuard.readRecord(bodyURL: bodyURL))
        #expect(record.owner == .agent)
        #expect(record.hash == ReferenceWriteGuard.hash(text))
    }

    @Test("A write the guard refuses does not land the body")
    func aRefusedWriteDoesNotLandTheBody() throws {
        let book = try Self.makeBook()
        defer { try? FileManager.default.removeItem(at: book.root) }
        let bodyURL = Self.bodyURL(in: book.chaptersDir)
        let userText = "the body the USER typed"
        try Self.userWrites(userText, to: bodyURL)

        var bodyLanded = false
        #expect(throws: ChapterWriteError.self) {
            try ChapterWriteGuard.writeBody(
                bodyURL: bodyURL,
                proposedBody: "the body the AGENT would have written",
                shape: .replacing
            ) {
                bodyLanded = true
            }
        }

        // **⇒ THE REFUSAL STOPS BEFORE THE BODY**, = so the user's text
        // is still the text on the disk.
        #expect(!bodyLanded)
        #expect(Self.bodyText(bodyURL) == userText)
    }

    @Test("The writer's role reaches the chapter body's record")
    func theWritersRoleReachesTheRecord() async throws {
        let book = try Self.makeBook()
        defer { try? FileManager.default.removeItem(at: book.root) }
        let bodyURL = Self.bodyURL(in: book.chaptersDir)
        let text = "the body the LIBRARIAN wrote"

        // **⇒ THE ROLE TRAVELS ON THE TURN**, = = the way the reference
        // family's write path reads it: = = the write names the writer
        // without the caller passing a role.
        try await TurnScope.withScope(
            sessionID: "session-chapter-role-proof",
            bookID: nil,
            writerRole: "librarian"
        ) {
            _ = try ChapterWriteGuard.writeBody(
                bodyURL: bodyURL,
                proposedBody: text,
                shape: .replacing
            ) {
                try text.write(to: bodyURL, atomically: true, encoding: .utf8)
            }
        }

        // **⇒ The record names the role**, = = and the owner stays the
        // backward-compatible value (= the agent).
        let record = try #require(ChapterWriteGuard.readRecord(bodyURL: bodyURL))
        #expect(record.owner == .agent)
        #expect(record.writerRole == "librarian")
    }

    @Test("A write with no scope records no role (= the old record reads as it did)")
    func aWriteWithNoScopeRecordsNoRole() throws {
        let book = try Self.makeBook()
        defer { try? FileManager.default.removeItem(at: book.root) }
        let bodyURL = Self.bodyURL(in: book.chaptersDir)
        let text = "the body written with NO scope"

        _ = try ChapterWriteGuard.writeBody(
            bodyURL: bodyURL,
            proposedBody: text,
            shape: .replacing
        ) {
            try text.write(to: bodyURL, atomically: true, encoding: .utf8)
        }

        let record = try #require(ChapterWriteGuard.readRecord(bodyURL: bodyURL))
        #expect(record.owner == .agent)
        #expect(record.writerRole == nil)
    }
}
