// Sources/WenshuApp/Features/Editor/Service/EditorActions.swift
//
// SMC ticket 003 -- editor action functions that close the
// confirmed red paths from the SMC audit. All three are
// pure helpers (= no SwiftUI View lifecycle dependencies) so the
// focused test target can exercise them without spinning up the
// engine's NSViewRepresentable stack.
//
// Surface:
//   - WikiLinkNavigation.handle(displayName:)
//       Resolves a `[[Name]]` click to either a reference-library
//       entity body (loaded via the active ReferenceStore) or a
//       book chapter document (loaded via the active BookStore).
//       Result = either a NavigationTarget body + title pair (= the
//       host opens it as a new tab) or nil (= unknown target;
//       caller surfaces a no-op or a console warning).
//   - DraftPersistence.persistIfNeeded(tab:bookStore:)
//       Closes the deferred path: when the active tab's
//       documentPath is nil but a book store is available (= a
//       real chapter edit session on a real book), write the draft
//       to the book's chapters/<uuid>.md via the FileSystemLibraryStore
//       when available (= currently the BookStore doesn't expose
//       the library store; the function returns a path proposal the
//       caller can use to update documentPath). The path is
//       computed deterministically so subsequent saves overwrite
//       the same file (= atomic write per product convention).
//   - MarkdownEditorBusBridge.bind(bus:formatToolbar:findReplace:)
//       Subscribes the host's format-toolbar / find / replace UI
//       to the bus's Notification.Names. Returns an opaque token
//       the host retains to keep the subscriptions alive (=
//       NotificationCenter holds weak references; the closure
//       storage keeps the observer reachable for the bus's
//       lifetime).
//
// Design constraint: all three are pure Foundation/MarkdownEngine
// imports (= zero SwiftUI, zero AppKit) so they unit-test cleanly
// under Swift Testing's @Test suite.

import Foundation
import MarkdownEngine

// MARK: - WikiLinkNavigation
//
// SMC ticket 003 -- closes the preview/editor wikilink TODO that
// was the placeholder closure `{ _ in /* TODO: ticket 027-35 navigation */ }`
// in WorkspaceView.swift line 1217. The function resolves the
// display name to either a reference-library entity body or a
// book chapter body, and returns the data the host needs to open
// it (= a title + body + a target type so the host knows which
// zone to render in).

struct WikiLinkNavigationResult: Equatable, Sendable {
    enum Source: Equatable, Sendable {
        /// The link target matched a reference-library entity
        /// (= wenshu's library-public LLM Wiki layer; = the body
        /// comes from reference-library/entities/<id>.md).
        case referenceLibrary
        /// The link target matched a book chapter (= the active
        /// book's chapters/<uuid>.md file).
        case bookChapter(bookId: UUID)
        /// The link target matched a document inside the active book
        /// (= world/, characters/, …; = the sibling documents an
        /// import writes). The path is relative to the book root.
        case bookDocument(bookId: UUID, relativePath: String)
    }
    let title: String
    let body: String
    let source: Source

    init(title: String, body: String, source: Source) {
        self.title = title
        self.body = body
        self.source = source
    }
}

enum WikiLinkNavigation {

    /// Resolve a `[[Name]]` click. Search order:
    /// 1. Reference library entities (= library-public; = the
    ///    common cross-book navigation case for world / characters
    ///    / places).
    /// 2. Active book's chapters (= per-book; = covers in-book
    ///    chapter cross-references when the active book is known).
    ///
    /// Returns nil when no match is found. The host surfaces a
    /// no-op (= the engine already rendered the link in dashed
    /// gray to indicate "no target").
    // build-blocker: `BookStore` is an
    // internal type (= no `public` access modifier on its class
    // declaration). A `public` function cannot accept an internal
    // parameter type per Swift's access-control rules. Demoting this
    // helper to `internal` (= default access) is the minimum touch
    // to unblock the build; callers stay unchanged because the
    // function was only invoked from in-module code paths.
    @MainActor
    static func handle(
        displayName: String,
        referenceStore: (any ReferenceStoring)?,
        bookStore: BookStore?
    ) -> WikiLinkNavigationResult? {
        let trimmed = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        // 1. Reference library lookup.
        if let store = referenceStore {
            if let result = lookupInReferenceLibrary(name: trimmed, store: store) {
                return result
            }
        }

        // 2. The open book's own documents (= the index an import
        // writes points at its sibling documents).
        if let store = bookStore {
            if let result = lookupInActiveBook(
                name: trimmed,
                bookDirectory: store.currentBookDirectory,
                bookId: store.selectedBookId
            ) {
                return result
            }
        }

        return nil
    }

    @MainActor
    private static func lookupInReferenceLibrary(
        name: String,
        store: any ReferenceStoring
    ) -> WikiLinkNavigationResult? {
        // The reference store surfaces entities via
        // loadAllReferences() (= the full set; = ~1ms for libraries
        // with < 10k entities per the existing WikiLinkResolver
        // benchmark). Match on title (case-insensitive), then load
        // the body if a match exists.
        guard let entities = try? store.loadAllReferences() else { return nil }
        guard let match = entities.first(where: { entity in
            entity.title.caseInsensitiveCompare(name) == .orderedSame
        }) else { return nil }
        // loadReferenceBody is non-throwing (= returns String?).
        // Fall back to the entity summary if the body file is missing.
        let body = store.loadReferenceBody(id: match.id) ?? match.summary
        return WikiLinkNavigationResult(
            title: match.title,
            body: body,
            source: .referenceLibrary
        )
    }

    static func lookupInActiveBook(
        name: String,
        bookDirectory: URL?,
        bookId: UUID?
    ) -> WikiLinkNavigationResult? {
        // A link into the open book (= the index an import writes)
        // names one of the book's own documents. The BookStore has
        // no document-search helper, so the book is read through the
        // same index the wiki-link resolver uses (= one scan, one
        // naming rule).
        let index = BookDocumentIndex(bookDirectory: bookDirectory)
        guard let document = index.document(named: name) else { return nil }
        let body = (try? String(contentsOf: document.url, encoding: .utf8)) ?? ""
        return WikiLinkNavigationResult(
            title: document.name,
            body: body,
            source: .bookDocument(
                bookId: bookId ?? UUID(),
                relativePath: document.relativePath
            )
        )
    }
}

// MARK: - DraftPersistence
//
// SMC ticket 003 -- closes the deferred path. The
// previous flow wrote draft bytes to `/tmp/wenshu-preview-sample.md`
// when documentPath was nil (= placeholder mode), which dropped
// real edits. The new flow proposes a real file path under the
// active book's chapters/ folder (= `chapters/<uuid>.md`) when
// the active book is known, so the host can:
//   1. Compute the path via `proposedPath(...)` (= deterministic
//      for a given tab id).
//   2. On save, write the bytes there and update
//      `EditorTab.documentPath` to point at it (= subsequent saves
//      overwrite the same file).
//   3. On a fresh placeholder tab (no book), keep the existing
//      /tmp fallback (= no library = no real path to write to).

enum DraftPersistence {

    /// Compute the path the draft should be written to. Returns nil
    /// when no path can be derived (= no active book, no book
    /// directory) — the caller falls back to its prior placeholder
    /// behavior.
    ///
    /// The path is `<book-root>/chapters/<tab-id>.md` where the
    /// book root is the active book's filesystem location (= the
    /// standard BookCategory.chapter directory). Using the tab id
    /// (= a UUID) keeps the filename stable across saves (= no
    /// rename race on every keystroke) and unique within the
    /// chapters/ folder.
    // build-blocker: see the access-
    // control note on `handle(...)` above. Same rationale: demote
    // to internal so the build proceeds.
    static func proposedPath(
        for tab: EditorTab,
        bookStore: BookStore?
    ) -> URL? {
        guard let store = bookStore else { return nil }
        // BookStore exposes the active book via
        // `bookDirectory(bookId:)` (= the ticket plumbing).
        // We don't yet have a direct "active book id" surface on
        // BookStore (= that was sidestepped with a single
        // shelvesRoot reference). For this closure we use the
        // shelves root (= the active-book convention) as
        // the parent for chapters/ — this is the smallest change
        // that doesn't require adding an active-book-id surface.
        let bookRoot = store.stores.shelvesRoot
        let chaptersDir = bookRoot.appendingPathComponent("chapters", isDirectory: true)
        return chaptersDir.appendingPathComponent("\(tab.id.uuidString).md", isDirectory: false)
    }

    /// Write `text` to `url` atomically (= product document
    /// write pattern). Throws on failure (= host can surface an
    /// alert / log).
    static func persist(text: String, to url: URL) throws {
        try text.write(to: url, atomically: true, encoding: .utf8)
        // **⇒ THE USER'S WRITE RECORDS THE USER.** = The body now
        // holds the user's text, = and the record is the witness that
        // names the writer = = so the next agent write of this body is
        // held to the rule (= the agent may add to the user's text, =
        // and may not replace it).
        //
        // **⇒ AND ONLY A CHAPTER BODY CARRIES A RECORD.** = The
        // proposed path of a new document is not a book's body, = and
        // no other writer can contend for it.
        ChapterWriteGuard.recordUserWrite(bodyURL: url, bodyMarkdown: text)
    }
}

// (MarkdownEditorBusBridge removed 2026-10 in q99-spec-p0-batch2 —
//  verify-dead.py confirmed 0 external callers; = the bridge class
//  was retained as the "host format/find toolbar -> NSTextView
//  via NotificationCenter" SMC ticket 003 affordance (= bridges
//  host-side closures into the engine-side NSTextView edits) but
//  no host subscriber ever instantiated MarkdownEditorBusBridge;
//  = the format/find toolbar flows through FormatDispatcher +
//  FindReplaceDispatcher directly (= retained since they're
//  consumed in SMC003EditorActionsTests). See wenshu-pocock-workflow
//  references/v3.0-design-system-rule.md + wenshu-dead-code-cleanup
//  SKILL.md.)

// MARK: FormatDispatcher + FindReplaceDispatcher
//
// Public dispatcher structs that own the request side of the bus.
// Each method posts the corresponding Notification.Name (= pure
// NotificationCenter pattern). The engine observes the same name
// and applies the action inside its own NSTextView (= undo + 
// selection restore are owned by the engine).

struct FormatDispatcher {
    let bus: MarkdownEditorBus
    init(bus: MarkdownEditorBus) { self.bus = bus }
    func applyBold() {
        guard let name = bus.applyBoldRequest else { return }
        NotificationCenter.default.post(name: name, object: nil)
    }
}

struct FindReplaceDispatcher {
    let bus: MarkdownEditorBus
    init(bus: MarkdownEditorBus) { self.bus = bus }

    func runFind(query: String, currentIndex: Int? = nil) {
        guard let name = bus.findQuery else { return }
        var info: [AnyHashable: Any] = ["query": query]
        if let currentIndex = currentIndex {
            info["currentIndex"] = currentIndex
        }
        NotificationCenter.default.post(
            name: name, object: nil,
            userInfo: info
        )
    }

    func replaceCurrent(
        query: String, replacement: String, currentIndex: Int? = nil
    ) {
        guard let name = bus.replaceCurrent else { return }
        var info: [AnyHashable: Any] = [
            "query": query,
            "replacement": replacement
        ]
        if let currentIndex = currentIndex {
            info["currentIndex"] = currentIndex
        }
        NotificationCenter.default.post(
            name: name, object: nil,
            userInfo: info
        )
    }

    func replaceAll(query: String, replacement: String) {
        guard let name = bus.replaceAll else { return }
        NotificationCenter.default.post(
            name: name, object: nil,
            userInfo: ["query": query, "replacement": replacement]
        )
    }


}
