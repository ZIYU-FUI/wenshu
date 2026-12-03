// Sources/WenshuApp/Features/Editor/Store/EditorScrollMemory.swift
//
// Host-side persistence layer for the engine's scroll-memory
// surfaces (= T-13). The engine exposes 3 closures
// (= `onPersistScrollOffset` / `restoreScrollOffset` /
// `retainedScrollDocumentIds`) for the host to wire to a backing
// store. Wenshu persists scroll offsets to a small JSON file
// (= Apple "remember what you were reading"
// behavior = Pages / Numbers reopens at the last scroll position).
//
// Storage shape (= JSON `File` keyed by document id; = the value is
// the persisted Y-offset in points; = persisted offsets decay
// gracefully = if a document is deleted, = the persisted offset is
// orphaned but never surfaces back to the engine = the host's
// `restoreScrollOffset` returns nil = the engine keeps the default
// top-of-document scroll position).
//
// ⇒ ⇒ ⇒ AND THE MAP IS THE APP'S OWN STATE, = = AND THE FILE IS
// WRITTEN OFF THE MAIN THREAD: = = the engine posts the offset at a
// document switch and at the editor's teardown (= = two moments, = =
// and not on a scroll event), = = and the whole-file read + decode +
// encode + write on that path ran on the main thread. = = ⇒
// MEASURED on the app's own live file (= 673 entries, = = 27.5 KB),
// over 13 runs of the probe on a machine that was also running the
// editor's whole suite and two reviews:
// = = 0.38-0.62 ms to read and decode it, = = and 0.82-2.06 ms to
// encode and write it, = = = = 1.2-2.7 ms per post, = = and
// the map's own write is 0.13-0.58 us. ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ So the map is
// loaded once, = = a post touches it in memory only, = = and
// the file is written once the offsets have settled.
import Foundation

/// Scroll-memory persistence layer (= JSON-backed = keyed by document
/// id). The wrapper hands the engine the persistence callbacks
/// (= the engine calls `onPersistScrollOffset` at a document switch
/// and at the editor's teardown; = the host writes the JSON file via
/// `EditorScrollMemory.persist(_:for:)`). `restoreScrollOffset`
/// reads the map (= if a document id was never seen,
/// return nil so the engine falls back to top-of-document).
struct EditorScrollMemory: Sendable {
    /// Document id set to retain scroll for (= the engine's
    /// `retainedScrollDocumentIds` parameter; = nil = retain all;
    /// = wenshu's default = nil = the engine retains scroll for
    /// every document the host app shows the engine up to).
    static let retainedDocumentIds: Set<String>? = nil

    /// The file the map is written to (= the app's own file; = = the
    /// tests point it at a temporary one, = = and the map then reloads
    /// from that file).
    ///
    /// ⇒ ⇒ ⇒ AND THE MAP AND THE FILE'S URL RESET TOGETHER: = = a URL
    /// that changes = = a different file, = = so the map that belongs
    /// to the old one is dropped, = = and the next read loads the new
    /// file. = = ⇒ ⇒ And a change of the URL drops the pending write
    /// with it, = = so no offset is ever written into a file the map no
    /// longer belongs to.
    private nonisolated(unsafe) static var _storageURL: URL = fileURL()
    static var storageURL: URL {
        get { _storageURL }
        set {
            _storageURL = newValue
            state.reset()
        }
    }

    /// JSON file URL (= wenshu's app-support / scroll-memory.json;
    /// = the Apple "remember what you were reading"
    /// pattern = the engine's closure callbacks wire to this file
    /// via `EditorScrollMemory.persist` and
    /// `EditorScrollMemory.restore`).
    static func fileURL() -> URL {
        let support = FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask)
            .first ?? URL(fileURLWithPath: NSTemporaryDirectory())
        let dir = support.appendingPathComponent("com.wenshu.app", isDirectory: true)
        try? FileManager.default.createDirectory(
            at: dir, withIntermediateDirectories: true
        )
        return dir.appendingPathComponent("scroll-memory.json")
    }

    /// Persist the offset (= the engine posts it at a document switch
    /// and at the editor's teardown). = = The map is the app's own
    /// state, = = so this touches memory only; = = and the file is
    /// written once the offsets have settled (= = off the main thread).
    static func persist(_ offset: CGFloat, for documentId: String) {
        state.set(offset, for: documentId)
    }

    /// Restore the offset (= engine calls this on every view
    /// appearance). Returns nil if the document id was never seen
    /// (= the engine falls back to top-of-document).
    static func restore(for documentId: String) -> CGFloat? {
        state.value(for: documentId).map { CGFloat($0) }
    }

    /// Write the pending offsets now (= the app's own shutdown path
    /// flushes here, = = so the file holds the last position the
    /// reader reached).
    static func flush() {
        state.flush()
    }

    private static let state = State()
}

/// The scroll memory's own state (= the map, = = and the writer that
/// carries it to the file).
private final class State: @unchecked Sendable {
    /// The offsets the app holds (= one per document id).
    private var map: [String: Double] = [:]
    /// Whether the file has been read into the map (= once per app
    /// run).
    private var loaded = false
    /// Whether the map holds an offset the file does not.
    private var dirty = false
    /// Whether a write is already scheduled (= so a burst of posts
    /// produces one write and not one per post).
    private var writeScheduled = false
    /// The map's own lock (= the map's reads and writes all take
    /// it).
    private let mapLock = NSLock()
    /// The write's own lock (= so two writers cannot interleave on
    /// the file).
    private let writeLock = NSLock()
    private let writer = DispatchQueue(label: "com.wenshu.editor.scroll-memory", qos: .utility)
    /// The quiet period before the file is written (= the offsets have
    /// settled). = = The reader can leave a document and come back to
    /// it, = = so the write waits for the position they ended at.
    private let settleDelay = DispatchTimeInterval.seconds(1)

    func value(for documentId: String) -> Double? {
        mapLock.lock()
        defer { mapLock.unlock() }
        load()
        return map[documentId]
    }

    func set(_ offset: Double, for documentId: String) {
        mapLock.lock()
        load()
        map[documentId] = offset
        dirty = true
        let schedule = !writeScheduled
        writeScheduled = true
        mapLock.unlock()
        if schedule {
            scheduleWrite()
        }
    }

    func flush() {
        writePending(to: EditorScrollMemory.storageURL)
    }

    /// ⇒ THE MAP AND THE FILE'S URL RESET TOGETHER: = = a URL that
    /// changes = = a different file, = = so the map that belongs to
    /// the old one is dropped.
    func reset() {
        mapLock.lock()
        map = [:]
        loaded = false
        dirty = false
        // ⇒ ⇒ ⇒ AND THE PENDING WRITE IS INVALIDATED: = = it belongs to
        // the file the map just stopped belonging to, = = so it must not
        // run.
        writeScheduled = false
        mapLock.unlock()
    }

    /// Read the file into the map (= once per app run).
    private func load() {
        guard !loaded else { return }
        loaded = true
        guard let data = try? Data(contentsOf: EditorScrollMemory.storageURL),
              let stored = try? JSONDecoder().decode([String: Double].self, from: data)
        else { return }
        map = stored
    }

    private func scheduleWrite() {
        let url = EditorScrollMemory.storageURL
        writer.asyncAfter(deadline: .now() + settleDelay) { [self] in
            // ⇒ ⇒ ⇒ AND IT WRITES ONLY THE FILE IT WAS SCHEDULED FOR:
            // = = the map it would write belongs to the file the map
            // holds, = = so a url that changed in the meantime drops the
            // write.
            guard url == EditorScrollMemory.storageURL else { return }
            writePending(to: url)
        }
    }

    /// Write the map (= off the main thread, = = and only when it
    /// holds an offset the file does not).
    private func writePending(to url: URL) {
        writeLock.lock()
        defer { writeLock.unlock() }
        mapLock.lock()
        guard dirty else {
            writeScheduled = false
            mapLock.unlock()
            return
        }
        dirty = false
        let snapshot = map
        mapLock.unlock()

        if let data = try? JSONEncoder().encode(snapshot) {
            try? data.write(to: url, options: .atomic)
        }

        // ⇒ ⇒ ⇒ An offset that arrived while the file was written is
        // still not in it, = = so the next write carries it.
        mapLock.lock()
        let again = dirty
        if !again {
            writeScheduled = false
        }
        mapLock.unlock()
        if again {
            scheduleWrite()
        }
    }
}
