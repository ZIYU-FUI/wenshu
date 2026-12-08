//
//  BookChapterFileSystem.swift
//
//  File-system chapter helpers extracted from BookChapterTool.swift
//  in A100 (= §6.6 600-LOC cap god-class split).
//
//  Why a separate file (= and not in BookChapterTool.swift):
//  BookChapterTool.swift is 1164 LOC = 1.94x the 600-LOC cap.
//  The 120-LOC `extension BookChapterActor { ... }` block
//  (= the static saveFileSystemChapter / writeFileSystemChapter /
//  deleteFileSystemChapter / ensureChaptersDirectoryExists /
//  atomicWrite helpers) is purely a file-system adapter layer;
//  = it doesn't touch the actor's instance state; = it can
//  live in its own file as a pure namespace extension.
//
//  Per the §6.2 4-slot spec: this belongs in Service/ (= already
//  is; = sibling of BookChapterTool.swift in the same Service/
//  dir). File naming follows the §6.5 actual-suffix rule
//  (= Tool/Ops naming; = "FileSystem" suffix describes the
//  file-system adapter concern).
//
//  Privacy note (= the original used `internal static func`
//  for ensureChaptersDirectoryExists + atomicWrite; = now
//  internal `static func` so the new file's extension can
//  reach them; = they're only called by sibling static funcs
//  in the same extension anyway; = no security boundary
//  change).
//

import Foundation
// file hosts the helpers here (= duplicates the storage layer) so the actor doesn't
// need a separate extension file.
extension BookChapterActor {
    /// Write a NEW chapter to the legacy FileSystem path (.md file +
    /// chapters.json index update).
    static func saveFileSystemChapter(
        chapter: Document,
        bodyMarkdown: String,
        bookDirectory: URL,
        chaptersDirectory: URL,
        indexURL: URL
    ) throws {
        try ensureChaptersDirectoryExists(at: chaptersDirectory)
        var chapter = chapter
        chapter.category = .chapter

        let chapterURL = chaptersDirectory
            .appendingPathComponent("\(chapter.id.uuidString).md")
        if FileManager.default.fileExists(atPath: chapterURL.path) {
            throw BookChapterError.entryNotFound(id: chapter.id)
        }
        // **⇒ THE SECOND-WRITER RULE IS ASKED HERE.** = A new body has
        // nothing to destroy, = and the guard answers that = = so every
        // agent write of a chapter body passes the one gate.
        //
        // **⇒ AND THE ORDER IS THE GUARD'S.** = The gate answers, = =
        // the body lands, = = and the record names the writer = = and
        // the index row below is the projection of that record.
        let recorded = try ChapterWriteGuard.writeBody(
            bodyURL: chapterURL,
            proposedBody: bodyMarkdown,
            shape: .replacing
        ) {
            try atomicWrite(bodyMarkdown.data(using: .utf8) ?? Data(), to: chapterURL)
        }

        // Append to the chapters.json index (= the legacy list path callers read via
        // loadChaptersFromFileSystem).
        var current = (try? FileSystemChapterStore.loadChaptersFromFileSystem(
            bookDirectory: bookDirectory,
            chaptersDirectory: chaptersDirectory,
            indexURL: indexURL
        )) ?? []
        current.append(chapter)
        if recorded {
            try writeIndex(current, to: indexURL)
        }
    }

    /// Replace an EXISTING chapter (.md body + index row update).
    ///
    /// **⇒ The SECOND-WRITER RULE IS ASKED HERE.** = A whole-body
    /// write proposes a body for the path, = so it lands when the
    /// writer holds the body or when it adds to it, = and it is refused
    /// when the body holds text the writer does not own.
    static func writeFileSystemChapter(
        chapter: Document,
        bodyMarkdown: String,
        bookDirectory: URL,
        chaptersDirectory: URL,
        indexURL: URL
    ) throws {
        try ensureChaptersDirectoryExists(at: chaptersDirectory)
        var chapter = chapter
        chapter.category = .chapter

        let chapterURL = chaptersDirectory
            .appendingPathComponent("\(chapter.id.uuidString).md")
        guard FileManager.default.fileExists(atPath: chapterURL.path) else {
            throw BookChapterError.entryNotFound(id: chapter.id)
        }
        let recorded = try ChapterWriteGuard.writeBody(
            bodyURL: chapterURL,
            proposedBody: bodyMarkdown,
            shape: .replacing
        ) {
            try atomicWrite(bodyMarkdown.data(using: .utf8) ?? Data(), to: chapterURL)
        }

        // Update the chapters.json index row.
        var current = (try? FileSystemChapterStore.loadChaptersFromFileSystem(
            bookDirectory: bookDirectory,
            chaptersDirectory: chaptersDirectory,
            indexURL: indexURL
        )) ?? []
        guard let idx = current.firstIndex(where: { $0.id == chapter.id }) else {
            throw BookChapterError.entryNotFound(id: chapter.id)
        }
        current[idx] = chapter
        if recorded {
            try writeIndex(current, to: indexURL)
        }
    }

    /// Delete a chapter (.md body + index row remove).
    static func deleteFileSystemChapter(
        id: UUID,
        bookDirectory: URL,
        chaptersDirectory: URL,
        indexURL: URL
    ) throws {
        let chapterURL = chaptersDirectory
            .appendingPathComponent("\(id.uuidString).md")
        if FileManager.default.fileExists(atPath: chapterURL.path) {
            try FileManager.default.removeItem(at: chapterURL)
        }

        // **⇒ The record goes with the body.** = A record whose body
        // is gone would name a writer for a body nobody holds, = and
        // the next write of that path would ask it.
        ChapterWriteGuard.removeRecord(bodyURL: chapterURL)

        // Remove from chapters.json index.
        var current = (try? FileSystemChapterStore.loadChaptersFromFileSystem(
            bookDirectory: bookDirectory,
            chaptersDirectory: chaptersDirectory,
            indexURL: indexURL
        )) ?? []
        let before = current.count
        current.removeAll { $0.id == id }
        if current.count != before {
            try writeIndex(current, to: indexURL)
        }
    }

    internal static func writeIndex(_ chapters: [Document], to indexURL: URL) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(chapters)
        try atomicWrite(data, to: indexURL)
    }

    internal static func ensureChaptersDirectoryExists(at url: URL) throws {
        if !FileManager.default.fileExists(atPath: url.path) {
            try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        }
    }

    internal static func atomicWrite(_ data: Data, to url: URL) throws {
        let tmpURL = url.appendingPathExtension("tmp")
        try data.write(to: tmpURL, options: .atomic)
        if FileManager.default.fileExists(atPath: url.path) {
            try FileManager.default.removeItem(at: url)
        }
        try FileManager.default.moveItem(at: tmpURL, to: url)
        let fd = open(url.path, O_RDONLY)
        if fd >= 0 {
            fsync(fd)
            close(fd)
        }
    }

    /// One chapter tier on disk (= body directory + index file).
    struct ChapterTier: Sendable {
        let name: String
        let bookDirectory: URL
        let directory: URL
        let indexURL: URL

        /// Index rows for this tier (= empty when the index is missing or unreadable).
        func documents() -> [Document] {
            (try? FileSystemChapterStore.loadChaptersFromFileSystem(
                bookDirectory: bookDirectory,
                chaptersDirectory: directory,
                indexURL: indexURL
            )) ?? []
        }

        /// Body text for a chapter id (= nil when no body file exists).
        func body(id: UUID) -> String? {
            FileSystemChapterStore.loadChapterBodyFromFileSystem(id: id, chaptersDirectory: directory)
        }

        /// Whether a body file exists for a chapter id.
        func hasBody(id: UUID) -> Bool {
            FileManager.default.fileExists(
                atPath: directory.appendingPathComponent("\(id.uuidString).md").path
            )
        }
    }

    /// Every chapter across the tiers (= confirmed body first, then staging drafts).
    /// A chapter id present in more than one tier resolves to the earlier tier.
    static func chapterDocuments(across tiers: [ChapterTier]) -> [Document] {
        var seen = Set<UUID>()
        var documents: [Document] = []
        for tier in tiers {
            for document in tier.documents() {
                guard seen.insert(document.id).inserted else { continue }
                documents.append(document)
            }
        }
        return documents
    }

    /// Locate one chapter across the tiers.
    /// A tier holding the body file wins over a tier holding only an index row.
    static func locateChapter(id: UUID, across tiers: [ChapterTier]) -> (document: Document, tier: ChapterTier)? {
        var indexed: (document: Document, tier: ChapterTier)?
        for tier in tiers {
            guard let document = tier.documents().first(where: { $0.id == id }) else { continue }
            if tier.hasBody(id: id) { return (document, tier) }
            if indexed == nil { indexed = (document, tier) }
        }
        return indexed
    }

    /// The tier a chapter body lives in (= nil when the id is in no tier).
    static func tierName(for id: UUID, across tiers: [ChapterTier]) -> String? {
        locateChapter(id: id, across: tiers)?.tier.name
    }
}
