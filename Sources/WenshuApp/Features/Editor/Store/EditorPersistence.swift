//
//  EditorPersistence.swift · Wenshu
//
//  Extracted from `EditorView.swift`. Lives at the
//  module's Editor layer (= the same layer as `DraftPersistence`,
//  `WikiLinkNavigation`, `EditorFileWatcher`).
//
//  The disk-IO + auto-save-task lifecycle is one
//  responsibility (= save → reload → dirty state machine). The
//  DispatchSource watcher is a separate responsibility (= lives
//  in EditorFileWatcher from T1a).
//
//  Public surface (= 3 methods + 1 result struct):
//  - `save(tab:bookStore:)` writes the tab's draft to disk.
//      Three paths (= matches the SMC ticket 003):
//        1. tab.documentPath != nil → overwrite that path in place.
//        2. tab.documentPath == nil + bookStore proposed path available
//           → write to <book>/chapters/<uuid>.md + bind tab.documentPath.
//        3. tab.documentPath == nil + no bookStore → /tmp/wenshu-preview-sample.md
//           (= the legacy fallback; = keeps the dev inner loop working
//           when no .ws library is loaded).
//      Returns the final bound path (or nil if all paths failed
//      silently).
//  - `reloadFromDisk(tab:)` reads the on-disk file + (if dirty)
//      writes the user's draft to a .local-wenshu-conflict-<ts>.md
//      side file BEFORE clobbering. Returns the new content + the
//      conflict notice text (nil when the file is missing or the
//      tab was clean). Caller is responsible for writing the new
//      content back to the tab + posting the conflict notice to
//      the user (= the helper doesn't know about `EditorTab.draft =
//      ...` mutation in this signature; = it returns the values).
//  - `handleDirtyTransition(_:tab:bookStore:)` owns the 3-second
//      auto-save Task lifecycle (= matches the
//      spec). dirty=true starts ONE Task (= subsequent edits within
//      the debounce window don't spawn new Tasks); dirty=false
//      cancels the pending Task.
//
//  Internal (= not public) because `EditorTab` itself is internal
//  (= AppState.swift:487 = `final class` with no access modifier).
//  Swift refuses `public func f(tab: EditorTab)`. Matches the
// + T1a pattern.
//

import Foundation
import os
import WenshuData

/// Result of `EditorPersistence.reloadFromDisk(tab:)`. The
/// `newContent` field carries the on-disk file contents (for the
/// caller to write back to `tab.draft` + `tab.originalBody`). The
/// `externalChange` field says what the disk write did to the edits
/// that were still unsaved (= nil on a clean tab, = where nothing was
/// overwritten and there is nothing to say).
struct EditorPersistenceReloadResult: Equatable, Sendable {
    let newContent: String
    let externalChange: EditorExternalChange?
}

/// What an external write did to the tab's unsaved edits.
///
/// The reload keeps the disk version (= the TextEdit / Pages / Xcode
/// shape), = so an unsaved draft has to be moved aside first, = and the
/// reader has to be told where it went. = This is that fact as data
/// rather than as a finished sentence: = the status band builds its own
/// words from it, = and the same value points the reveal at the copy, =
/// so the sentence and the file it names cannot drift apart, = and a
/// message that lost its argument cannot survive.
enum EditorExternalChange: Equatable, Sendable {
    /// The draft was copied aside before the reload (= `path` is that
    /// copy's own path, = so the copy exists and the reader can be
    /// taken to it).
    case copied(path: String)
    /// The copy could not be written (= `reason` is the file system's
    /// own words, = and the unsaved draft is gone: = there is nothing
    /// to reveal).
    case copyFailed(reason: String)
}

/// What one save attempt did to the file.
///
/// The outcome is data rather than an optional path, = because a caller that reads
/// `nil` cannot tell a refusal from a failure, = and the two need different answers:
/// one is the document's own scope, = the other is the bytes that did not land and
/// that the reader is still holding.
enum EditorSaveOutcome: Equatable, Sendable {
    /// The draft's bytes are on disk at this path (= written now, = or already
    /// there with the same content).
    case written(path: String)
    /// The document belongs to a scope that refuses writes.
    case readOnly
    /// The write did not land. `reason` is the file system's own words.
    case failed(reason: String)
}

/// What the reader is owed when an edit they hold did not reach the disk.
///
/// The fact, = not the sentence: the view builds the wording, = so the reason the
/// file system gave cannot be dropped between the write and the reader, = and a tab
/// that carries no report is a tab that has nothing to say.
enum EditorSaveFailure: Equatable, Sendable {
    /// The document's own scope refuses writes.
    case refusedByReadOnlyScope
    /// The write did not land. `reason` is the file system's words.
    case writeFailed(reason: String)

    /// The report an outcome owes the reader, = or nil when the bytes landed.
    init?(of outcome: EditorSaveOutcome) {
        switch outcome {
        case .written: return nil
        case .readOnly: self = .refusedByReadOnlyScope
        case let .failed(reason): self = .writeFailed(reason: reason)
        }
    }
}

/// Disk IO + auto-save-task lifecycle. Pure functions that mutate
/// the supplied `EditorTab` (= @Observable) and return result
/// structs for the caller to act on.
@MainActor
enum EditorPersistence {
    /// Save the tab's draft to disk. See the file header for the
    /// 3-path resolution.
    ///
    /// - Parameters:
    ///   - tab: the tab whose `draft` should be persisted. Mutated
    ///     in place when the propose-new-path branch binds
    ///     `tab.documentPath` (= subsequent saves reuse the same
    ///     path = the auto-bind invariant).
    ///   - bookStore: optional; = when tab.documentPath is nil,
    ///     the helper asks `DraftPersistence.proposedPath(...)` for
    ///     a `<book>/chapters/<uuid>.md` candidate. `nil` falls
    ///     through to the /tmp path.
    /// - Returns: an `EditorSaveOutcome` (= the path the bytes are on, = the
    ///   scope's refusal, = or the file system's reason). NOT discardable: =
    ///   a caller that drops it is a caller that marks a tab clean over an
    ///   edit that never reached the disk.
    static func save(tab: EditorTab, bookStore: BookStore?) -> EditorSaveOutcome {
        // The help book (= the app's own document) is read-only: the
        // editor's auto-save must not write into it.
        //
        // ⇒ THE KEY IS THE TAB'S OWN DOCUMENT, = and the ONE rule that
        // reads it lives in `EditorReadOnlyGuard`: = that guard asks the
        // tab's own SCOPE (= `tab.sourceScope`) AND the tab's own PATH
        // (= which names its book by the library's layout, = and which is
        // the one thing that survives a relaunch), = and it refuses when
        // either names the read-only book. = ⇒ AND NOT THE TREE'S
        // SELECTED BOOK: = the tab's document and the selected book are
        // two different books in the ordinary case, = and a refusal keyed
        // on the selection refuses the WRONG writes (= it drops an
        // ordinary book's unsaved edit when the user happens to have the
        // help book's row selected) while letting the help book's OWN
        // file through. = Both were measured.
        //
        // The editor's SURFACE refuses the edit for the same tab (= see
        // `EditorView`'s `isEditable` gate, = which asks this same
        // question), = so this is the second door: = the surface is a UI
        // gate, = and this one is the write path itself.
        if EditorReadOnlyGuard.isReadOnly(tab) {
            return .readOnly
        }
        // 2026-10-14 perf: the dirty-skip + content-
        // equality short-circuit is the primary
        // perf win for the auto-save path (= most
        // debounce ticks fire when the user has not
        // actually changed anything, = the engine
        // emits `onDirtyChange(true)` for transient
        // reasons like a `textContainer` size change
        // on a window resize). The IO that is left
        // (= a real draft change) is a single
        // `String.write(to:atomically:encoding:)`
        // call for ~10 KB of text. On the macOS
        // 27.0 AppleSSD the write throughput is
        // measured at ~3 GB/s, = 10 KB writes in
        // ~3 μs, = the write is dwarfed by the
        // syscall overhead (= ~50 μs for the
        // `write(2)` + ~50 μs for the atomic
        // `rename(2)`). The total cost of the write
        // path is well under 200 μs (= the user
        // does not perceive any UI hitch on a
        // 3-second debounce tick). This
        // function's skip-on-content-equal is the
        // secondary perf win (= no IO, no SwiftData
        // round-trip) and the primary correctness
        // win (= no spurious SwiftData body updates
        // for resize-induced `onDirtyChange`
        // events).
        if let path = tab.documentPath {
            let url = URL(fileURLWithPath: path)
            // 2026-10-14: the parent directory may
            // not exist yet (= the doc-truth-git
            // ticket introduced a per-reference
            // `<libraryRoot>/references/` directory
            // that did not exist in any prior build;
            // = the first `EditorPersistence.save` for
            // a reference tab = `String.write(to:
            // atomically:)` silently fails because
            // `String.write(to:atomically:)` does
            // not create the parent directory.
            // Create the parent directory with
            // `withIntermediateDirectories: true`
            // so the reference body file actually
            // lands on disk. The
            // `FileSystemReferenceStore.writeReferenceFileToFileSystem`
            // helper does the same thing for the
            // SwiftData-write path (= the LLM agent's
            // `ReferenceLibraryTool`); = this line
            // is the parallel fix for the
            // editor's `EditorPersistence.save`).
            let parent = url.deletingLastPathComponent()
            try? FileManager.default.createDirectory(
                at: parent, withIntermediateDirectories: true
            )
            // 2026-10-14 perf: skip the write when
            // the draft matches the file (= see the
            // note at the top of the function). A
            // missing or unreadable file is treated
            // as "always needs write" (= the early
            // return path is only taken when the
            // file is present AND the bytes match).
            // The early return also skips the
            // SwiftData `replaceReferenceByID`
            // round-trip below (= the
            // `if let id = ...` chain is only
            // reached on the actual-write path).
            if let existing = try? String(contentsOf: url, encoding: .utf8),
               existing == tab.draft
            {
                // Already on disk with the same
                // content. Skip the write AND the
                // SwiftData body update (= both
                // would be no-ops anyway, = the
                // early return saves a `String.write`
                // syscall + a SwiftData row fetch +
                // a `context.save`). The caller still
                // sets `tab.originalBody = tab.draft`
                // to mark the tab clean.
                return .written(path: path)
            }
            os_log("[wenshu.editor.save] tab.draft=%{public}d chars path=%{public}@",
                   tab.draft.count, path)
            let written: Bool
            var failureReason = ""
            do {
                try tab.draft.write(to: url, atomically: true, encoding: .utf8)
                written = true
            } catch {
                written = false
                failureReason = error.localizedDescription
            }
            os_log("[wenshu.editor.save] writeOk=%{public}@ bytes=%{public}d",
                   written ? "true" : "false",
                   (try? FileManager.default.attributesOfItem(atPath: path)[.size] as? Int) ?? -1)
            // ⇒ A WRITE THAT DID NOT LAND IS A FAILED SAVE. = The caller
            // marks the tab clean when the save says the bytes landed, = so
            // returning the path after a failed write would tell the
            // caller the edit is on disk (= it is not), = and the edit
            // would vanish. = MEASURED: a write into a read-only parent
            // fails (= a permission error), = and the save reported
            // success.
            if !written {
                return .failed(reason: failureReason)
            }
            // ⇒ THE WRITE LANDED: = = so the library changed, = = and the
            // library says so. = = The house's own contract (= =
            // `LibraryContentFingerprint`'s docblock): = = "The library
            // announces its own changes: = = `LibraryChangeNotifier` posts
            // `.wenshuLibraryDidChange` after every write that the app
            // makes ... = = A write path that does not announce is a
            // defect HERE, = = not a missing optimisation elsewhere."
            //
            // ⇒ ⇒ AND THE PRECEDENT IS DIRECT: = = the agent's book-doc
            // write already announces (= = `WriteBookDocTool`), = = and a
            // chapter body write is the same kind of write.
            //
            // ⇒ ⇒ AND WHAT IT BUYS: = = the material zone's ONE list is
            // keyed on this announcement (= = the scope, = = the tick and
            // the sort order), = = so without it an edited chapter's card
            // would keep its pre-edit summary and chip tag until the user
            // changed scope or sort order (= = the review's finding).
            announceLibraryChange(path: path, bookStore: bookStore)
            // 2026-10-14: doc-truth-git ticket. When the
            // path points inside the library's
            // `references/` directory (= a reference-
            // library tab that the user opened via
            // `CardOpenOps.openTab`; = see the
            // `path: bookStore.flatMap { ... }` there
            // that produces `<libraryRoot>/references
            // /<uuid>.md`), also update the SwiftData
            // `WSReference.body` column to keep the
            // in-memory cache consistent (= the
            // `ReferenceLibraryTool` for the LLM
            // agent's `find` tool reads SwiftData
            // directly, = without this write-through
            // the agent's view of the body would
            // diverge from the file). The id is
            // recovered from the trailing `<uuid>.md`
            // filename. The write is best-effort (= a
            // missing `bookStore` or a missing
            // SwiftData row is silently skipped; = the
            // file write above is the source of truth
            // and has already succeeded by the time we
            // get here).
            if let id = referenceUUIDFromReferencePath(path),
               let store = bookStore?.stores.referenceStore,
               (try? store.replaceReferenceByID(
                   id: id, bodyMarkdown: tab.draft
               )) != nil
            {
                // The SwiftData `body` cache is now
                // consistent with the on-disk file
                // (= the LLM agent's
                // `ReferenceLibraryTool` reads from
                // SwiftData; = without this write-through
                // the agent's view of the body would
                // diverge from the file). The
                // `try?` swallows the rare "row not
                // in SwiftData" path (= the file
                // write above still succeeded; =
                // SwiftData is a write-through cache;
                // = the file is the source of truth).
            }
            return .written(path: path)
        }
        // Path 2: no documentPath + bookStore proposed path → write
        // there + bind tab.documentPath (= auto-bind so subsequent
        // saves overwrite the same file).
        if let proposed = DraftPersistence.proposedPath(
            for: tab, bookStore: bookStore
        ) {
            // ⇒ THE RULE IS ABOUT THE PATH THE WRITE LANDS ON, = so
            // every path the write can take is asked. = (A tab with no
            // document yet writes to the proposed path, = so that path
            // is asked here, = and the tab's own path is asked by the
            // guard above.)
            if BookSessionLifecycle.isReadOnlyDocumentPath(proposed.path) {
                return .readOnly
            }
            do {
                let parent = proposed.deletingLastPathComponent()
                try FileManager.default.createDirectory(
                    at: parent, withIntermediateDirectories: true
                )
                try DraftPersistence.persist(text: tab.draft, to: proposed)
                tab.documentPath = proposed.path
                // ⇒ The write landed INSIDE the library (= = a book's
                // chapter), = = so the library says it changed (= = the
                // same announcement the overwrite path above makes).
                announceLibraryChange(path: proposed.path, bookStore: bookStore)
                return .written(path: proposed.path)
            } catch {
                // ⇒ THE CANDIDATE PATH REFUSED THE WRITE, = and the fallback
                // below is NOT taken from here: = a fresh document whose
                // book directory is unwritable reports that, = instead of
                // quietly landing its draft in /tmp where no reader looks.
                return .failed(reason: error.localizedDescription)
            }
        }
        // Path 3: no documentPath + no proposed path → legacy /tmp
        // fallback (= the dev inner-loop case = no .ws library).
        let url = URL(fileURLWithPath: "/tmp/wenshu-preview-sample.md")
        do {
            try tab.draft.write(to: url, atomically: true, encoding: .utf8)
            return .written(path: url.path)
        } catch {
            return .failed(reason: error.localizedDescription)
        }
    }

    /// Announce that the library changed (= = after a write that landed
    /// inside it).
    ///
    /// = = THE HOUSE'S OWN CONTRACT (= = `LibraryContentFingerprint`'s
    /// docblock): = = "The library announces its own changes: = =
    /// `LibraryChangeNotifier` posts `.wenshuLibraryDidChange` after every
    /// write that the app makes ... = = A write path that does not
    /// announce is a defect HERE, = = not a missing optimisation
    /// elsewhere."
    ///
    /// = = ⇒ AND A WRITE OUTSIDE THE LIBRARY IS NOT A LIBRARY CHANGE:
    /// = = the editor's `/tmp` fallback (= the dev inner loop's sample
    /// file) = = and a preview document outside every library root = =
    /// announce nothing (= = so the sidebar's tree is not reloaded for a
    /// write the library never saw).
    ///
    /// - Parameters:
    ///   - path: = = the path the write landed on.
    ///   - bookStore: = = the library the path may belong to (= = nil =
    ///     there is no library, = = so nothing is announced).
    private static func announceLibraryChange(path: String, bookStore: BookStore?) {
        guard let bookStore else { return }
        let roots = [
            bookStore.stores.shelvesRoot.path,
            bookStore.stores.referenceLibraryRoot.path,
        ]
        guard roots.contains(where: { path.hasPrefix($0) }) else { return }
        LibraryChangeNotifier.notifyLibraryChanged()
    }

    /// The tail an external-write backup gets (= `<document>.md` + this marker +
    /// `<unix time>` + `.md`). The status band strips the same marker to name the
    /// document a copy belongs to, = so the marker is written here once (= the
    /// writer of the name and the reader of it cannot drift apart).
    static let conflictBackupMarker = ".local-wenshu-conflict-"

    /// Read the on-disk file at `tab.documentPath`. If the tab
    /// is dirty (= draft != originalBody), write the in-memory
    /// draft to a `.local-wenshu-conflict-<unix-timestamp>.md`
    /// side file BEFORE clobbering (= the user's in-progress
    /// edits survive the external reload = product conflict-
    /// backup convention).
    ///
    /// - Parameter tab: the tab whose documentPath is the source.
    ///   NOT mutated by this method (= caller writes the result
    ///   back to `tab.draft` + `tab.originalBody` + `tab.externalChange`).
    /// - Returns: the new content + what the overwrite did to the edits
    ///   that were still unsaved (= nil for the content on a missing
    ///   file). The caller stores the change on the tab, and the status
    ///   band renders from it (= the sentence naming the copy, and the
    /// way to it).
    static func reloadFromDisk(tab: EditorTab) -> EditorPersistenceReloadResult? {
        guard let path = tab.documentPath else { return nil }
        let url = URL(fileURLWithPath: path)
        guard let newContent = try? String(contentsOf: url, encoding: .utf8) else {
            return nil
        }
        // matching TextEdit / Pages / Xcode behavior: clean state
        // = silent reload; dirty state = save user edits to a
        // .local-wenshu-conflict-<ts>.md BEFORE clobbering.
        let externalChange: EditorExternalChange? = {
            guard tab.draft != tab.originalBody else { return nil }
            let timestamp = Int(Date().timeIntervalSince1970)
            let conflictPath = path + "\(conflictBackupMarker)\(timestamp).md"
            do {
                try tab.draft.write(
                    toFile: conflictPath,
                    atomically: true,
                    encoding: .utf8
                )
                return .copied(path: conflictPath)
            } catch {
                return .copyFailed(reason: error.localizedDescription)
            }
        }()
        return EditorPersistenceReloadResult(
            newContent: newContent,
            externalChange: externalChange
        )
    }

    /// What a Save that landed owes its tab.
    ///
    /// ⇒ ONE WRITE, = ONE ANSWER CONSUMED: = the caller has already written the
    /// bytes (= `save` answered `.written`), = so this statement writes nothing
    /// again. = The ticket this file carries exists because an answer got dropped;
    /// a second `save` whose result nobody reads is that same shape wearing a
    /// different hat, = and the compiler has been left to point at it.
    ///
    /// ⇒ BOTH REPORTS DIE HERE: = each is a statement about bytes that are not on
    /// the disk, = and this is the moment they are (= the failure the alert reads, =
    /// and the copy the status band names). = The auto-save tick already
    /// retires a report its own write resolved; = the Save command has to, = or the
    /// dialog goes on quoting a failure the reader has already corrected (= the
    /// tab is clean, = the file holds the edit, = and the words on screen say the
    /// opposite).
    static func commitLandedSave(tab: EditorTab, bookStore: BookStore?) {
        tab.saveFailure = nil
        // ⇒ THE COPY IS ANSWERED BY THE SAME WRITE: = the side file an external
        // change produced held the bytes this Save has just put in the document, =
        // so the band's pointer is now a duplicate, = and a pointer that outlives
        // its purpose teaches the reader to distrust the band.
        tab.externalChange = nil
        tab.originalBody = tab.draft
        // editor-mvvm T2b: B-22 dirty-transition cleanup = mark the document
        // clean (= cancels any pending auto-save Task).
        handleDirtyTransition(false, tab: tab, bookStore: bookStore)
    }

    /// Dirty-state machine (= the spec).
    ///
    /// - `dirty = true`: start ONE 3-second Task. The Task fires
    ///   `EditorPersistence.save(tab:bookStore:)` (= writes to
    ///   disk + sets `tab.originalBody = tab.draft` = the cycle
    ///   end). Subsequent edits within the debounce window reuse
    ///   the same Task (= at most 1 active Task per tab).
    /// - `dirty = false`: cancel the pending Task + nil it out
    ///   (= the document is already consistent with disk = no
    ///   more writes).
    ///
    /// Result: at most 1 active Task per tab (= matches the
    /// no wasteful Task creation per char' spec).
    static func handleDirtyTransition(
        _ isDirty: Bool,
        tab: EditorTab,
        bookStore: BookStore?
    ) {
        if isDirty {
            // User just started editing (= dirty → true). Start the
            // 3-second Task. If one was already pending (= e.g. user
            // typed, waited, saved, typed again quickly), reuse it:
            // a new Task replaces the old one (= Task.cancel + new
            // = 1 active Task).
            if tab.autoSaveTask == nil {
                tab.autoSaveTask = Task {
                    // 3-second debounce (= auto-save, 3 seconds
                    // after stopping'). the HIG publishes no canonical
                    // duration; = matches macOS TextEdit / Pages default.
                    try? await Task.sleep(for: .seconds(3))
                    if !Task.isCancelled {
                        // Already on @MainActor (= this enum is @MainActor-
                        // isolated; = Task runs on the cooperative pool
                        // but `await Task.sleep` resumes here on the main
                        // actor per the surrounding @MainActor context).
                        // No `MainActor.run` hop needed.
                        // after auto-save, mark the document as
                        // clean (= originalBody = draft = the cycle
                        // ends; = subsequent handleDirtyTransition
                        // calls find a clean state and skip).
                        //
                        // ⇒ ONLY WHEN THE SAVE HAPPENED. = A save
                        // that did NOT happen (= the read-only book's
                        // refusal, = or a write that failed) leaves the
                        // tab DIRTY, = so the edit is still pending
                        // (= it is not silently dropped, = and the
                        // next auto-save tick tries again).
                        if case .written = save(tab: tab, bookStore: bookStore) {
                            tab.originalBody = tab.draft
                            // A tick that lands answers the refusal it followed: =
                            // the report is about bytes that are not on disk, = so
                            // once they are, = the tab owes the reader nothing.
                            tab.saveFailure = nil
                            // ⇒ AND IT ANSWERS THE COPY THE SAME WAY: = that side
                            // file held the very bytes this write has now put in
                            // the document, = so the row would go on pointing the
                            // reader at a duplicate of what is in front of them.
                            tab.externalChange = nil
                        }
                    }
                    tab.autoSaveTask = nil
                }
            }
        } else {
            // dirty = false (= user just saved via Cmd+S, OR the
            // auto-save Task just completed and set originalBody =
            // draft above). Cancel any pending Task (= no more writes).
            tab.autoSaveTask?.cancel()
            tab.autoSaveTask = nil
        }
    }
}

/// 2026-10-14: recover the reference id (= the
/// `WSReference.id` UUID) from a
/// `<libraryRoot>/references/<uuid>.md` file path. Used by
/// the editor's auto-save path to call
/// `ReferenceStoring.replaceReferenceByID` (= updates the
/// SwiftData `body` cache after the file write). The
/// matcher checks the second-to-last path component (= the
/// literal `references` directory name, = case-sensitive)
/// so that a book chapter at
/// `<libraryRoot>/chapters/<uuid>.md` is correctly
/// identified as NOT a reference. A path that does not
/// match the `<uuid>.md` filename pattern returns nil (=
/// the editor's auto-save falls through to the
/// write-only-file path for non-reference tabs).
func referenceUUIDFromReferencePath(_ path: String) -> UUID? {
    let url = URL(fileURLWithPath: path)
    let parent = url.deletingLastPathComponent().lastPathComponent
    guard parent == "references" else { return nil }
    let stem = url.deletingPathExtension().lastPathComponent
    return UUID(uuidString: stem)
}
