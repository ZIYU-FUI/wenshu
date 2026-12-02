// EditorScrollMemoryTests.swift · Wenshu
//
// The editor's scroll memory: the map is the app's own state, and the
// file is written off the main thread.
//
// ⇒ ⇒ ⇒ AND THE SUITE IS SERIALIZED: = = the storage's URL is the app's
// own file, = = so a test points it at a temporary one, = = and two
// tests must not point it at two files at once.
//
// Coverage (= 4 tests):
//   1.  a persisted offset is restored
//   2.  the persist path does not write the file
//   3.  the flush writes the file
//   4.  the file's shape is unchanged (= a JSON map of id to offset)
//      = = and it holds that test's document only

import Foundation
import Testing
@testable import WenshuApp

@Suite("the editor's scroll memory", .serialized)
struct EditorScrollMemoryTests {
    /// The storage's own file for the duration of the body (= a
    /// temporary one; = = the app's own file is never written by a
    /// test).
    ///
    /// ⇒ The flush runs before the URL is restored, = = so a pending
    /// write lands in the temporary file and not in the app's.
    private func withTemporaryStorage(_ body: (URL) throws -> Void) throws {
        let url = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("wenshu-scroll-memory-\(UUID().uuidString).json")
        EditorScrollMemory.storageURL = url
        defer {
            EditorScrollMemory.flush()
            EditorScrollMemory.storageURL = EditorScrollMemory.fileURL()
            try? FileManager.default.removeItem(at: url)
        }
        try body(url)
    }

    /// ⇒ THE MAP IS THE APP'S OWN STATE: = = a persisted offset comes
    /// back without the file being read.
    @Test("a persisted offset is restored")
    func aPersistedOffsetIsRestored() throws {
        try withTemporaryStorage { _ in
            EditorScrollMemory.persist(412.5, for: "doc-restore")
            #expect(EditorScrollMemory.restore(for: "doc-restore") == 412.5)
            #expect(EditorScrollMemory.restore(for: "doc-never-seen") == nil,
                    "an offset for a document the app never opened must not appear")
        }
    }

    /// ⇒ THE PERSIST PATH DOES NO FILE I/O: = = the file is written
    /// once the offsets have settled, = = and not on the path the
    /// engine posts on.
    @Test("the persist path does not write the file")
    func thePersistPathDoesNotWriteTheFile() throws {
        try withTemporaryStorage { url in
            EditorScrollMemory.persist(12, for: "doc-deferred")
            #expect(
                !FileManager.default.fileExists(atPath: url.path),
                "the persist path must not write the file (= the write is coalesced and off the main thread)"
            )
        }
    }

    /// ⇒ THE FLUSH WRITES THE FILE: = = the app's own shutdown path
    /// calls it, = = so the file holds the last position the reader
    /// reached.
    @Test("the flush writes the file")
    func theFlushWritesTheFile() throws {
        try withTemporaryStorage { url in
            EditorScrollMemory.persist(77, for: "doc-flush")
            EditorScrollMemory.flush()
            #expect(FileManager.default.fileExists(atPath: url.path),
                    "the flush must write the file")
        }
    }

    /// ⇒ THE FILE'S SHAPE IS UNCHANGED: = = a JSON map of the
    /// document's id to its offset, = = so the file the app already
    /// wrote still reads back.
    @Test("the file's shape is unchanged")
    func theFilesShapeIsUnchanged() throws {
        try withTemporaryStorage { url in
            EditorScrollMemory.persist(31.25, for: "doc-shape")
            EditorScrollMemory.flush()
            let data = try Data(contentsOf: url)
            let stored = try JSONDecoder().decode([String: Double].self, from: data)
            #expect(stored["doc-shape"] == 31.25,
                    "the file must hold the document id and its offset (= the shape the app already writes)")
            // ⇒ ⇒ ⇒ AND IT HOLDS THIS TEST'S DOCUMENT ONLY: = = the map
            // and the file's URL reset together, = = so a test cannot
            // read another test's offsets out of the file it flushed.
            #expect(stored.count == 1,
                    "the file a test flushes must hold that test's document only (= the map carries no other test's offsets); got \(stored.keys.sorted())")
        }
    }
}
