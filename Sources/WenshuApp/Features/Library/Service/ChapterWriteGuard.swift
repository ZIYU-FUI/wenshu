//
//  ChapterWriteGuard.swift
//
//  Who wrote this chapter body, = and may this writer write it?
//
//  **⇒ THE QUESTION.** = One chapter body has two writers: = the user
//  (= the editor) and the agents (= the chapter tools). = The user's
//  write wins. = An agent may replace the text the agent itself
//  wrote, = may add to text it does not own, = and may never replace
//  text it does not own. = The main agent is not refused over the
//  text of a sub-agent it dispatched.
//
//  **⇒ AND THE WITNESS.** = A write record sits beside the body: = =
//  the owner (= agent or user), = = the agent's role, = = and the
//  SHA-256 of the body that writer left there. = Both writers record
//  themselves, = so the record names the owner without a clock. = The
//  record's file name is the body's own file name without its
//  extension, = so a body no index row describes (= an imported
//  chapter) is arbitrated by the same witness as an indexed one.
//
//  **⇒ AND THE OWNERSHIP.** = The record's owner owns the body only
//  while the record's hash still matches the body on disk: = a body
//  that changed under its writer holds text the writer cannot prove
//  it wrote, = and it reads as the user's. = A body with no record
//  reads as the user's, = because no witness says otherwise.
//
//  **⇒ AND THE TWO WRITE SHAPES.** = A whole-body write (= the write
//  proposes a body for the path) is arbitrated by the reference
//  family's rule: = the agent may write the body's own text, = may
//  add to it, = and is refused when the body holds text the writer
//  does not own. = A span write (= the write substitutes one named
//  span of the body) keeps every byte outside that span, = but it
//  still asks the ownership question, = because the whole-body
//  write's rule applies to it, = = and the additive escape does not
//  carry over. = Its base is the body the RECORD names (= = not a
//  caller's re-read), = = so it lands when that body is still the
//  body on disk, = and is refused when it is not, = = because the
//  write would then drop what changed.
//
//  **⇒ AND THE VOCABULARY.** = The owner, = = the role, = = the
//  hash, = = and the additive test are the reference family's (= =
//  `ReferenceWriteGuard`), = = so the two families answer the same
//  question the same way, = = and one question has one answer in this
//  codebase.
//
//  **⇒ WHERE THE GATE IS ASKED.** = Every agent write of a chapter
//  body passes it: = the chapter tool's draft write, = the edit tool's
//  span write, = and the store's write. = = The order is the guard's
//  own (= = the gate answers, = = the body lands, = = the record names
//  the writer), = = so a path cannot write a body and skip the
//  record. = The user's write is not arbitrated; = it records the
//  user, = so the next agent write is the one that is held to the
//  rule.
//

import Foundation
import WenshuAgent

// MARK: - The record

/// The write record of one chapter body.
///
/// = = The reference family's record (= one vocabulary for one
/// question): = = the owner, = = the agent's role, = = and the hash
/// of the body that writer left there.
typealias ChapterWriteRecord = ReferenceWriteRecord

// MARK: - The guard

/// The chapter family's second-writer rule, = and the gate that
/// enforces it.
///
/// = = The reference family's rule (= `ReferenceWriteGuard`), = =
/// asked of the chapter family's two write shapes. = = The reference
/// family asks over a corpus copy; = = the chapter family has no
/// second copy of a body's text, = = so the record is the witness,
/// = = and a body with no record reads as the user's.
enum ChapterWriteGuard {
    // MARK: - What a write proposes for the body

    /// The shape of an agent write.
    enum WriteShape {
        /// The write proposes a body for the path (= the body is
        /// replaced as a whole).
        case replacing
        /// The write proposes the body it read with one named span
        /// replaced (= the write touches that span, = and nothing
        /// else).
        case span
    }

    // MARK: - Where the record lives

    /// The directory holding one record per body.
    ///
    /// = `<tier>/.write-records/` (= the tier's own folder, = so the
    /// record sits beside the bodies it describes, = in a hidden
    /// folder no reader enumerates). = = The reference family's shape.
    static func recordDirectoryURL(bodyDirectory: URL) -> URL {
        bodyDirectory.appendingPathComponent(".write-records", isDirectory: true)
    }

    /// The record of one body.
    ///
    /// = = Named after the body it describes (= so the index row that
    /// names the body names the record too, = and a body no index row
    /// describes is arbitrated by the same witness).
    static func recordURL(bodyURL: URL) -> URL {
        recordDirectoryURL(bodyDirectory: bodyURL.deletingLastPathComponent())
            .appendingPathComponent(bodyFileStem(bodyURL: bodyURL) + ".json", isDirectory: false)
    }

    /// The body's own file name without its extension.
    ///
    /// = = The identity is the body's FILE, = = not an index row's
    /// id: = = an imported chapter has no index row, = = and its file
    /// is named after its title.
    static func bodyFileStem(bodyURL: URL) -> String {
        let name = bodyURL.lastPathComponent
        guard name.hasSuffix(".md") else { return name }
        return String(name.dropLast(3))
    }

    // MARK: - The gate

    /// Whether the agent may write `proposedBody` over the body at
    /// `bodyURL`.
    ///
    /// - Parameters:
    ///   - bodyURL: = the body the write lands on.
    ///   - proposedBody: = the body the write proposes.
    ///   - shape: = what the write proposes.
    ///   - writerRole: = the writing agent's role, = or nil when the
    ///     write carries no role.
    /// - Returns: = whose text the body holds after the write (= = the
    ///   user's, = = when the write added to the user's text, = = so the
    ///   next agent write is held to the same rule).
    @discardableResult
    static func assertWritable(
        bodyURL: URL,
        proposedBody: String,
        shape: WriteShape,
        writerRole: String?
    ) throws -> ReferenceWriteGuard.Ownership {
        guard let current = try? String(contentsOf: bodyURL, encoding: .utf8) else {
            // Nothing on disk = there is nothing to destroy.
            return .agent
        }
        let record = readRecord(bodyURL: bodyURL)
        let held = resolveOwnership(current: current, record: record)

        switch shape {
        case .replacing:
            if held.ownership == .user {
                guard ReferenceWriteGuard.addsTo(current: current, proposed: proposedBody) else {
                    throw ChapterWriteError.userOwnsTheBody(bodyURL: bodyURL)
                }
                // The body still holds the user's text: = the next
                // agent write is held to the same rule.
                return .user
            }
            // **⇒ THE ROLE'S REFUSAL.** = The body holds one agent's
            // text, = and a DIFFERENT agent's write would replace it.
            // = = The main agent is NOT refused: = = it is the one
            // that dispatched the sub-agent, = = and the sub-agent's
            // text is the main agent's own work in progress.
            if let ownerRole = held.writerRole,
               let writerRole,
               ownerRole != writerRole,
               writerRole != TurnScope.mainWriterRole,
               !ReferenceWriteGuard.addsTo(current: current, proposed: proposedBody)
            {
                throw ChapterWriteError.anotherAgentOwnsTheBody(
                    bodyURL: bodyURL,
                    ownerRole: ownerRole,
                    writerRole: writerRole
                )
            }
            return .agent

        case .span:
            // **⇒ THE SPAN'S BASE IS THE BODY THE RECORD NAMES.** = = A
            // span write substitutes one named span and keeps every
            // other byte, = = so it cannot drop the text around the
            // span the way a whole-body write can. = = What it must
            // not do is land on a body that MOVED under it: = = then
            // the write drops what changed, = = and that IS a silent
            // overwrite. = = So the body on disk must still be the
            // body the last write left there.
            //
            // **⇒ AND THE WITNESS IS READ HERE, = = NOT TAKEN FROM THE
            // CALLER.** = = A caller that re-reads the body microseconds
            // before the write holds the body that is already on the
            // disk, = = so comparing that read with the disk is true by
            // construction: = = the comparison can only fire if the body
            // moved inside that window, = = which is not what this
            // question is about. = = The record names the body as of the
            // LAST WRITE, = = and that is the body a write is based on:
            // = = the chapter family has no corpus copy beside the
            // truth, = = so the record is the only witness of it.
            guard let record else {
                // **⇒ NO WITNESS = = THE BODY READS AS THE USER'S.** =
                // = = The family rule for a body with no record, = =
                // and a body nobody can vouch for is not the agent's
                // to overwrite.
                throw ChapterWriteError.userOwnsTheBody(bodyURL: bodyURL)
            }
            if record.hash != ReferenceWriteGuard.hash(current) {
                // **⇒ AND THE MOVEMENT QUESTION COMES FIRST.** = = A
                // body that moved under the write is the more precise
                // fact, = and the ownership question below would
                // answer it with the user's text: = = a body whose
                // content changed under its last writer reads as the
                // user's, = = so asking about ownership first would
                // hide the movement behind the wrong refusal. = = The
                // body that moved is named by the record's hash, = =
                // and the record's hash is the answer.
                throw ChapterWriteError.bodyChangedUnderTheWrite(bodyURL: bodyURL)
            }
            // **⇒ AND THE USER'S TEXT WINS, = = THE WHOLE-BODY
            // WRITE'S OWN RULE.** = A span write substitutes one
            // named span of the body, = and the witness names the
            // owner of the WHOLE body: = = it cannot say which bytes
            // inside that body are the user's, = = so a span of a
            // user-owned body IS a write over the user's text. = = It
            // is refused, = = and the refusal is the whole-body
            // write's own named error, = = so the LLM reads the same
            // sentence and the same next step.
            //
            // = = The whole-body write's additive escape (= the
            // proposal that keeps the user's bytes and adds after
            // them) = = does NOT carry over here: = = that escape is
            // the WHOLE body's proposal, = = and a span write proposes
            // one substitution inside it. = = So the span shape has no
            // way to say "I only added", = = and a span of the user's
            // body is refused.
            if held.ownership == .user {
                throw ChapterWriteError.userOwnsTheBody(bodyURL: bodyURL)
            }
            // **⇒ AND THE ROLE'S REFUSAL, = for the same reason the
            // whole-body write has it:** = another agent's text is not
            // this writer's to replace.
            if let ownerRole = held.writerRole,
               let writerRole,
               ownerRole != writerRole,
               writerRole != TurnScope.mainWriterRole
            {
                throw ChapterWriteError.anotherAgentOwnsTheBody(
                    bodyURL: bodyURL,
                    ownerRole: ownerRole,
                    writerRole: writerRole
                )
            }
            // **⇒ AND THE WITNESS NAMES THE WRITER THAT LANDED.** = =
            // The span write landed, = = so the body now holds THIS
            // writer's text, = = and the record must say so: = = the
            // owner is `.agent` and the role is the one that wrote it.
            // = = Handing back the held ownership here would let a
            // user-owned body keep a `.user` record over the AGENT's
            // text, = = and that record is a POSITIVE false claim (= =
            // it says the user owns a body that holds only the
            // agent's text, = = and it locks the agent out of its own
            // body). = = The reference family can afford to hand back
            // the held ownership (= = it keeps a corpus copy beside the
            // truth), = = and the chapter family has no second copy: = =
            // so the record names the writer that wrote the body.
            return .agent
        }
    }

    // MARK: - The write

    /// Write a body and record its writer, in the order the family
    /// requires: = = the gate is asked, = = the body lands, = = and the
    /// record names the writer.
    ///
    /// **⇒ THE ORDER LIVES HERE, = = NOT IN EACH CALLER.** = = The
    /// record is the truth about the write, = = and a record written
    /// before the body it describes names a writer whose text the body
    /// does not hold. = = So one function owns the order, = = and every
    /// path that writes a body reaches it.
    ///
    /// **⇒ AND THE ROLE IS READ HERE.** = = This is the one chokepoint
    /// every agent path reaches, = = so reading the writer's role here
    /// names the writer for every path (= = the reference family's own
    /// shape: = = the role travels on the turn, = = not on a caller's
    /// argument).
    ///
    /// - Parameters:
    ///   - bodyURL: = the body the write lands on.
    ///   - proposedBody: = the body the write proposes.
    ///   - shape: = = what the write proposes.
    ///   - bodyWriter: = = the caller's own write (= = each path writes
    ///     the bytes its own way).
    /// - Returns: = = whether the record landed (= = a record that could
    ///   not be written is a missing record, = = and a missing record
    ///   reads as the user's).
    @discardableResult
    static func writeBody(
        bodyURL: URL,
        proposedBody: String,
        shape: WriteShape,
        bodyWriter: () throws -> Void
    ) throws -> Bool {
        let writerRole = TurnScope.currentWriterRole
        let ownership = try assertWritable(
            bodyURL: bodyURL,
            proposedBody: proposedBody,
            shape: shape,
            writerRole: writerRole
        )
        try bodyWriter()
        return recordAgentWrite(
            bodyURL: bodyURL,
            bodyMarkdown: proposedBody,
            ownership: ownership,
            writerRole: writerRole
        )
    }

    /// Whose text the body holds.
    ///
    /// = = The reference family's witnesses, = = with the corpus copy
    /// left out: = = a chapter body has no second copy of its text.
    static func resolveOwnership(
        current: String,
        record: ChapterWriteRecord?
    ) -> ReferenceWriteGuard.Held {
        guard let record else {
            return ReferenceWriteGuard.Held(ownership: .user, writerRole: nil)
        }
        guard record.owner == .agent else {
            return ReferenceWriteGuard.Held(ownership: .user, writerRole: nil)
        }
        guard record.hash == ReferenceWriteGuard.hash(current) else {
            return ReferenceWriteGuard.Held(ownership: .user, writerRole: nil)
        }
        return ReferenceWriteGuard.Held(ownership: .agent, writerRole: record.writerRole)
    }

    // MARK: - The record's own writes

    /// Record an agent's write (= the body now holds the agent's text,
    /// = or the user's text the write added to).
    ///
    /// - Returns: = whether the record landed (= a record that cannot
    ///   be written is a missing record, = and a missing record reads
    ///   as the user's).
    @discardableResult
    static func recordAgentWrite(
        bodyURL: URL,
        bodyMarkdown: String,
        ownership: ReferenceWriteGuard.Ownership,
        writerRole: String?
    ) -> Bool {
        let owner: ChapterWriteRecord.Owner = (ownership == .user) ? .user : .agent
        return writeRecord(
            ChapterWriteRecord(
                owner: owner,
                hash: ReferenceWriteGuard.hash(bodyMarkdown),
                writerRole: writerRole
            ),
            bodyURL: bodyURL
        )
    }

    /// Record the user's own write (= the body now holds the user's
    /// text).
    ///
    /// = = The body on the disk is the authority on what the user
    /// wrote, = = and the caller's word is the fallback for a body
    /// that is not there.
    ///
    /// = = Only a chapter family's body carries a record: = = the
    /// proposed path of a new document is not a book's body, = = and
    /// no other writer can contend for it.
    @discardableResult
    static func recordUserWrite(bodyURL: URL, bodyMarkdown: String) -> Bool {
        guard isChapterFamilyBody(bodyURL: bodyURL) else { return false }
        let onDisk = (try? String(contentsOf: bodyURL, encoding: .utf8)) ?? bodyMarkdown
        return writeRecord(
            ChapterWriteRecord(
                owner: .user,
                hash: ReferenceWriteGuard.hash(onDisk),
                writerRole: nil
            ),
            bodyURL: bodyURL
        )
    }

    /// Read one body's record (= nil when there is none).
    static func readRecord(bodyURL: URL) -> ChapterWriteRecord? {
        guard let data = try? Data(contentsOf: recordURL(bodyURL: bodyURL)) else { return nil }
        return try? JSONDecoder().decode(ChapterWriteRecord.self, from: data)
    }

    /// Forget one body's record (= the body is gone).
    static func removeRecord(bodyURL: URL) {
        let url = recordURL(bodyURL: bodyURL)
        guard FileManager.default.fileExists(atPath: url.path) else { return }
        try? FileManager.default.removeItem(at: url)
    }

    /// Write one body's record.
    private static func writeRecord(
        _ record: ChapterWriteRecord,
        bodyURL: URL
    ) -> Bool {
        let directory = recordDirectoryURL(bodyDirectory: bodyURL.deletingLastPathComponent())
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let data = try JSONEncoder().encode(record)
            try AtomicFileWrite.write(data, to: recordURL(bodyURL: bodyURL))
            return true
        } catch {
            return false
        }
    }

    /// Whether the body is one of the chapter family's bodies (= the
    /// confirmed tier or the draft tier).
    static func isChapterFamilyBody(bodyURL: URL) -> Bool {
        let tier = bodyURL.deletingLastPathComponent()
        let tierName = tier.lastPathComponent
        guard tierName == "chapters" || tierName == "drafts" else { return false }
        return BookSessionLifecycle.bookID(inBookDirectory: tier.deletingLastPathComponent()) != nil
    }
}

// MARK: - The refusal

/// A chapter write the guard refused.
///
/// **⇒ The refusal is NAMED**, = so the tool that carries it can
/// report it in words the caller can act on (= and not as a
/// stringified enum case).
///
/// **⇒ AND THE TOOLS THAT WRAP IT KEEP THOSE WORDS.** = A tool that
/// catches this error and re-throws it as a string would otherwise
/// hand the LLM `userOwnsTheBody(file:///…)` = = the case name and a
/// path, = = and not the sentence that says what to do next. = = So
/// this error's own `description` IS that sentence, = and every
/// `String(describing:)` of it reads as the sentence.
enum ChapterWriteError: Error, Equatable, LocalizedError, CustomStringConvertible {
    /// The body holds the user's text, = and the write would have
    /// replaced it.
    case userOwnsTheBody(bodyURL: URL)
    /// The body holds another agent's text, = and the write would have
    /// replaced it.
    case anotherAgentOwnsTheBody(bodyURL: URL, ownerRole: String, writerRole: String)
    /// The body changed while the write was being prepared, = so the
    /// write would have dropped what changed.
    case bodyChangedUnderTheWrite(bodyURL: URL)

    var errorDescription: String? {
        switch self {
        case let .userOwnsTheBody(bodyURL):
            return "ChapterWriteGuard: \(bodyURL.lastPathComponent) holds text the user wrote, so the write was refused and the user's text was not overwritten. Add to the body instead, or ask the user what to do with it."
        case let .anotherAgentOwnsTheBody(bodyURL, ownerRole, writerRole):
            return "ChapterWriteGuard: \(bodyURL.lastPathComponent) holds text the '\(ownerRole)' agent wrote, so the '\(writerRole)' agent's write was refused and that text was not overwritten. Add to the body instead, or ask the user what to do with it."
        case let .bodyChangedUnderTheWrite(bodyURL):
            return "ChapterWriteGuard: \(bodyURL.lastPathComponent) changed while the write was being prepared, so the write was refused rather than dropping what changed. Read the body again and write against what it says now."
        }
    }

    /// The refusal in words (= = the same sentence the localized
    /// description carries).
    ///
    /// = = ⇒ A TOOL THAT WRAPS THIS ERROR AS A STRING MUST NOT LOSE
    /// = = THE SENTENCE: = = the case name and a path are not an
    /// = = answer the LLM can act on.
    var description: String {
        errorDescription ?? "ChapterWriteGuard: the write was refused."
    }
}
