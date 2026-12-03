// Sources/WenshuApp/State/AppState.swift
//
// App-wide observable state for cross-zone UI communication.
// Owned by `WenshuApp` (= the App struct, = per-window via
// `@State`), injected via `.environment(appState)` on
// WiredShell. Descendants read it with
// `@Environment(AppState.self) private var appState`.
//
// Per P2-06 split (= 2026-09-24): AppState now only holds
// cross-zone state (= searchText + openTabs + activeTabId +
// llmModel). Column-local UI state moved to WorkspaceUIState
// (= sidebarSelection + previewSortOrder + editMode +
// chatVisible). Sheet-request triggers
// (= newBook / newShelf / choice) moved to SheetRequestState.
// The editor's own counters live with the editor (= = the count the
// status bar renders is the editor's own state).
//
// Per-window ownership: each WindowGroup instance creates its own
// AppState via `@State private var appState = AppState()`.

import SwiftUI
import WenshuData

/// App-wide observable state for cross-zone UI communication.
/// All cross-zone UI state (= searchText + openTabs +
/// activeTabId + llmModel) lives here. Persistence is handled
/// at the observer (= typically WorkspaceView writes to
/// `@AppStorage` via `.onChange`).
@MainActor
@Observable
final class AppState {

    /// Shared search text across all `.searchable` modifiers.
    /// Per Apple SwiftUI docs (developer.apple.com/documentation/
    /// swiftui/view/searchable), multiple `.searchable` modifiers
    /// on the same binding reflect the same live value; = only
    /// the active-focused column's search field renders visible.
    var searchText: String = ""

    /// SwiftData library upgrade in flight. True while
    /// LibraryMigrationPanel is shown (= boss OOB 2026-10-06 on
    /// the FCP-style upgrade arc; = macOS system upgrade UX with
    /// visible progress + retry + auto-exit on 3 failures).
    /// LibraryRootView reads this flag (= renders an empty view
    /// when true) so the main app does not mount its NavigationSplitView
    /// before the migration finishes (= the SwiftData ModelContainer
    /// init that runs behind the panel would otherwise expose half-
    /// migrated state to the columns).
    ///
    /// Bridge (= single owner): WenshuAppDelegate.applicationDidFinishLaunching
    /// sets this to true after detecting needsMigration and
    /// opening the panel window; = the panel's complete() / fail() +
    /// resetForRetry() callbacks clear it (= along with the
    /// completion path that flips the AppState flag when the user
    /// presses the "quit" button so the app exits cleanly).
    var migrationInFlight: Bool = false

    /// The chat session the inspector's status page is scoped to.
    ///
    /// The delegation registry is ONE instance for the whole app, so a
    /// sub-agent task that does not say which chat asked for it belongs
    /// to every chat at once. This field carries the session half of
    /// that scope; `chatBookID` carries the book half. The status page
    /// builds the `AgentScope` from the pair and asks the registry for
    /// exactly that scope's tasks.
    ///
    /// Nil = no chat session is in focus (= the status page shows its
    /// empty state).
    var chatSessionID: SessionID?

    /// The book the focused chat session is reading. Nil = the session
    /// names no book (= a brand new chat).
    ///
    /// Travels beside the session id because the two id shapes carry
    /// different information: scoping by the session alone would lose
    /// the book boundary for a chat that is not book-scoped.
    var chatBookID: BookID?

    // open document tabs in the editor zone. Each tab = one
    // open document (= independent draft, mode, auto-save task,
    // file watcher). activeTabId identifies the currently focused
    // tab. Single source of truth across views.
    // Persisted across launches (= JSON in UserDefaults). Empty
    // array on launch
    // = no persisted tabs = editor zone shows an onboarding hint
    // instead of the samplePreviewBody.
    var openTabs: [EditorTab] = [] {
        didSet {
            persistOpenTabs()
        }
    }
    // chapter-focus-lock: single-focus source of truth
    // for chapter editing. nil = no tab is open OR the active tab
    // has no document (= LLM can edit). non-nil = the user has this
    // chapter's tab open AND that tab is the currently-active one
    // (= LLM tool calls into this path throw `chapterFocusedByBoss`).
    // chatVisible gate (= LLM can edit when the user is in chat)
    // lives at the call site (= EditorView computes the final
    // isChapterLockedByLLM using its @Environment(WorkspaceUIState.self)
    // because AppState cannot hold @Environment-bound state).
    var focusedChapterPath: String? {
        get {
            guard let tab = openTabs.first(where: { $0.id == activeTabId }) else { return nil }
            return tab.documentPath
        }
        // chapter-focus-lock 2026-09-28: setter exists so the
        // conductor's retry wrapper can clear the focus lock when
        // the chapter-edit gate fires (= auto-Allow path).
        // The setter is also used by the future Allow/Deny UI to
        // restore the prior value after a dialog decision. Production
        // code outside the focus-lock retry path does not write
        // focusedChapterPath (= the editor view's focus state drives
        // the getter via activeTabId updates).
        set {
            // activeTabId tracks the focused tab (= the active one).
            // Setting focusedChapterPath = nil means "no tab owns the
            // cursor"; = setting it to a non-nil path would require
            // switching activeTabId to the matching tab. The MVP path
            // only clears (= the retry wrapper sets nil), so this
            // setter accepts only nil assignment. Future ticket
            // (= Allow/Deny dialog) can extend it to accept path
            // strings and switch activeTabId.
            guard newValue == nil else {
                return
            }
            // The active user releases focus by either closing the active
            // tab or switching to chat. We pick the chat-switch path
            // because it preserves the tab (= the user can return).
            // chatVisible is owned by WorkspaceUIState (= the
            // chat-switch path triggers it there); = we simply clear
            // activeTabId so the active-tab lookup below returns
            // nil (= focusedChapterPath becomes nil on next read).
            // The activeTabId rewrite here is a DEFERRED clear, not
            // the durable one `closeTab` asks for: re-using the same
            // UUID does nothing (= oldValue == newValue), so we swap
            // to a fresh UUID to force a no-match and the hop writes
            // it a turn later. No flush here (= the tab stays open,
            // so an unwritten swap names a document still open).
            activeTabId = UUID()
        }
    }

    /// Where this session's tab state reaches disk (= the `openTabs`
    /// snapshot + the active-tab id pair; = the two keys
    /// `WenshuDefaultsKey.openTabs` / `.activeTabId`). Production
    /// passes nothing (= `UserDefaultsStore.shared`, the one record a
    /// real launch reads). The parameter exists because one
    /// process-global record is written by every suite that opens a tab,
    /// so a relaunch case reading it measures whoever wrote last (= the
    /// ActiveBookIdentityTests row in docs/agents/nfi.md; = measured
    /// 2026-11-19). A case that owns its own suite holds the whole
    /// write-and-restore contract without that race, and nothing about
    /// a real launch changes (= the same record, the same two keys).
    let tabDefaults: UserDefaultsStore

    /// The writer `activeTabId` hands its value to (= the persisted id
    /// is no longer written by the property itself; = see
    /// ActiveTabPersistence.swift for why, and for the two paths that
    /// flush the value early instead of waiting for the hop).
    let activeTabPersistence: ActiveTabPersistence

    var activeTabId: UUID = UUID() {
        didSet {
            // A discrete interaction gets no I/O in its own frame: this
            // block hands the id to `activeTabPersistence` and writes
            // nothing itself (= no `UserDefaultsStore.shared.setUUID` in
            // this block, so a tab-strip click / Cmd-Shift-Bracket pays
            // no defaults write in the click's own frame). The duplicate
            // guard below keeps a switch to the tab already active owing
            // nothing; any other switch owes ONE write of the newest id,
            // outside its own frame (= `markSwitched` coalesces a burst
            // into a single pending value; = no clock involved), and the
            // close path asks for its write by name.
            guard oldValue != activeTabId else { return }
            activeTabPersistence.markSwitched(to: activeTabId)
        }
    }

    /// UserDefaults keys for openTabs persistence.
    /// Mirrors the existing llmModel / sidebarSelection pattern in
    /// this same file (= small JSON-blob pattern; no SQLite needed
    /// since openTabs is bounded to the editor-zone session state).
    static let openTabsKey = "wenshu.editor.openTabs.v1"
    static let activeTabIdKey = "wenshu.editor.activeTabId.v1"

    /// Persist openTabs to UserDefaults as JSON.

    // MARK: - P2-06 extracted concerns (= openTabs persistence lives in AppState+Tabs.swift)

    /// 
    /// Settings), editortop bar (= openTabs default)'. Fix = inject a
    /// single default Welcome tab when openTabs is empty (= gives the
    /// editor top tab bar at least one tab to render so the bar is
    /// visually present at launch; = matches chat's fixed-tab-set
    /// pattern where the tab bar is always visible).
    ///
    /// Why a static welcome tab (= not a "no document" placeholder):
    /// - EditorView's tab strip iterates `appState.openTabs`;
    ///   = an empty list = zero tabs = no tab strip = the editor
    ///   top tab bar is invisible.
    /// - The welcome tab has `documentPath = nil` (= renders the
    ///   sample preview body; = the user sees a visible
    ///   "Welcome" tab + content; = clicking opens it as the active
    ///   tab; = deleting it (= the close button on the tab strip)
    ///   returns to the empty state, which is fine).
    ///
    /// Persistence interaction: if the user has persisted real tabs
    /// from a previous session, those take precedence and this
    /// welcome tab is NOT injected (= preserves the user's real
    /// open documents). The welcome tab only appears when the
    /// persisted tab list is empty (= first launch or after
    /// "close all tabs").
    var welcomeTab: EditorTab {
        EditorTab(
            id: UUID(),
            documentPath: nil,
            draft: "",
            originalBody: "",
            mode: .preview
        )
    }

    /// Called by WorkspaceView.body at first render if openTabs
    /// is empty (= injects one welcome tab so the editor top tab
    /// bar is visible at launch).
    ///
    /// RATIONALE: the empty state
    /// is truly empty (= no welcome
    /// tab is injected at launch; =
    /// the previous behavior added a
    /// placeholder document; = the
    /// function body is now a no-op).
    /// pass-through). The function is kept (not
    /// deleted) so the existing call site
    /// (= `WorkspaceView.body` calls this on
    /// first render) continues to compile (= the
    /// function is part of the public AppState
    /// surface used by other callers; = a future
    /// ticket can decide whether to delete the
    /// function entirely or repurpose it).
    func ensureWelcomeTabIfEmpty() {
        // No-op: the empty state is the empty state.
    }

    // Tab close button: the business entry point for the new X
    // button on the editor tab strip (= closes one tab by id; =
    // flushes dirty drafts synchronously so closing doesn't lose
    // pending edits).
    //
    // Auto-save guarantee (= the canonical invariant):
    // - dirty tab + pending auto-save Task (= 3-second debounce
    //   mid-flight): cancel the Task (= prevents it from resuming
    //   on a deleted tab = potential crash + stale write) + flush
    //   the draft synchronously via EditorPersistence.save (= no
    //   lost edits).
    // - dirty tab + no pending Task: sync save (= same path).
    // - clean tab: no save needed; just remove + stop watcher.
    //
    // After remove: if openTabs ends up empty, re-inject the
    // welcome tab (= matches the ensureWelcomeTabIfEmpty invariant;
    // = tab strip stays visible at all times). If the closed tab
    // was active, pick a neighbor: next tab preferred; = fall back
    // to previous; = fall back to the welcome tab if empty.
    //
    // BookStore is passed in (= the same pattern as
    // EditorPersistence.save); = AppState itself doesn't hold a
    // BookStore (the view layer does via @Environment).
    func closeTab(id: UUID, bookStore: BookStore?) {
        guard let idx = openTabs.firstIndex(where: { $0.id == id }) else {
            // Unknown id (= stale UI; = safe to ignore).
            return
        }
        let tab = openTabs[idx]

        // 1. Cancel any pending auto-save Task on this tab (= prevents
        // Task.resume on a deleted tab; = prevents the Task from
        // writing to a stale slot).
        tab.autoSaveTask?.cancel()
        tab.autoSaveTask = nil

        // 2. Stop the file watcher (= v1.70 T1a EditorFileWatcher;
        // = prevents zombie DispatchSource holding the fd).
        EditorFileWatcher.stop(tab: tab)

        // 3. Flush the dirty draft synchronously if needed (= the
        // canonical auto-save invariant). clean tabs compare
        // equal so the EditorPersistence.save is skipped (= idempotent).
        if tab.draft != tab.originalBody {
            EditorPersistence.save(tab: tab, bookStore: bookStore)
            // After sync save, mark the tab clean (= no further writes
            // will happen; = the doc is consistent on disk).
            tab.originalBody = tab.draft
        }

        // 4. Remove the tab (= didSet triggers persistOpenTabs; =
        // UserDefaults write is automatic).
        openTabs.remove(at: idx)

        // 5. If the closed tab was active, pick a neighbor.
        if activeTabId == id {
            if openTabs.isEmpty {
                // RATIONALE: closing the
                // last tab leaves the
                // editor column empty
                // (= no welcome tab is
                // re-injected; = the
                // empty state is truly
                // empty). The previous
                // round's `openTabs.append(welcome)`
                // is dropped; = this is the second
                // half of the same BUG = the
                // close-last-tab path was
                // also re-injecting the
                // welcome).
                //
                // The active-tab id must name a document that is OPEN,
                // or nothing at all. It used to be left pointing at the
                // closed tab (= a stale UUID), and that stale id was
                // PERSISTED (= `activeTabId.didSet` writes it), so the
                // next launch restored an id that named a document
                // which was no longer open.
                //
                // Why it matters beyond tidiness: the id decides which
                // VIEW the editor column renders. A stale id makes
                // `activeTab` resolve to nil (= the empty-state branch),
                // and the empty state is a DIFFERENT view with a
                // DIFFERENT intrinsic size. So the close of the last
                // document changed the column's size in the same layout
                // pass that the tab strip's segment count dropped (= the
                // strip's control collapses to a 0x0 intrinsic size when
                // its count reaches zero; = measured 2026-10-27). Two
                // size collapses in one pass is what the narrow-window
                // crash is made of.
                //
                // So the id is REWRITTEN to a fresh UUID (= a value that
                // names no open document, = the same "no match" idiom the
                // `focusedChapterPath` setter already uses for exactly
                // this purpose). The rewrite is durable: the close path
                // flushes it before it returns (= the `flush` at the end of
                // this method, = not the switch path's coalesced write), so
                // the next launch restores an id that names nothing rather
                // than one that names a closed document.
                activeTabId = UUID()
            } else if idx < openTabs.count {
                // Closed a non-last tab = next tab in the list wins.
                activeTabId = openTabs[idx].id
            } else {
                // Closed the last tab in the list = previous (now
                // last) tab wins (= Safari / Chrome convention).
                activeTabId = openTabs[idx - 1].id
            }
        }
        // Closing is a durability point, not a switch. The id rewritten
        // just above must not be left pending: a record that still names
        // a document the user has closed is a correctness bug, not a
        // stale one (= the next launch would try to restore it), and this
        // path has already paid for the draft flush and the snapshot write
        // in the same click, so asking for the one scalar now costs no
        // frame the user is waiting on.
        activeTabPersistence.flush()
    }

    // Single owner of the active LLM model id (= was previously
    // scattered as 4 separate @AppStorage("wenshu.llm.model")
    // declarations). AppState.llmModel is the only owner;
    // init seeds from the existing UserDefaults value (= preserves
    // existing user choice across launches; Swift `didSet` does NOT
    // fire during init so no redundant write happens on launch) and
    // didSet writes back on every subsequent change (= mirror of the
    // LayoutTreeStore UserDefaults pattern in this same State/ folder).
    // All callers now read/write `appState.llmModel` (= one path, no
    // synchronization drift across zones).
    var llmModel: String = "" {
        didSet {
            guard oldValue != llmModel else { return }
            UserDefaultsStore.shared.setString(llmModel, forKey: .llmModel)
        }
    }

    init(tabDefaults: UserDefaultsStore = .shared) {
        self.tabDefaults = tabDefaults
        activeTabPersistence = ActiveTabPersistence(store: tabDefaults)
        // useThreeColumnSplit seed block removed (= P2-06 audit 2026-09-24):
        // AppState no longer owns this flag. LayoutTreeState owns the
        // canonical flag (= Codable + UserDefaults-backed). The seed
        // lives in LayoutTreeState's own init.
        // seed from the existing UserDefaults value. didSet is
        // not called during init (= Swift property wrapper semantics),
        // so this assignment does NOT trigger a write back to
        // UserDefaults on launch (= pure read-side migration).
        self.llmModel = UserDefaultsStore.shared.string(forKey: .llmModel)
        //  — restore persisted open tabs BEFORE
        // any view reads appState.openTabs (= EditorView's
        // .onAppear reads it). Sets openTabs via the regular
        // assignment (= triggers didSet → persistOpenTabs = write
        // back the same data; = harmless redundant write).
        // Persisted open tabs (= the canonical restore path; = no need
        // to invoke WenshuDefaultsKey.openTabs from here; AppState
        // owns its own UserDefaults read/write for the openTabs +
        // activeTabId pair).
        restoreOpenTabs()
    }
}

/// JSON-friendly shape for persisting open
/// editor tabs to UserDefaults (= small, bounded session state;
/// not worth a SQLite table). EditorTab itself is not Codable
/// because it holds runtime-only state (= Tasks, DispatchSource
/// file-watcher, dirty flag) that doesn't survive a process exit.
/// PersistedEditorTab = the slice of EditorTab that does.
struct PersistedEditorTab: Codable {
    let id: UUID
    let documentPath: String?
    let draft: String
    let originalBody: String
    let mode: String // EditorMode.rawValue (= "preview" / "edit")
    /// Persist the card title (= 'Red Cliffs' / 'Du Fu' etc.) so the
    /// tab strip shows the real name after relaunch (= instead of
    /// 'preview-sample').
    let title: String?
    /// The scope the document was opened from, = carried across
    /// relaunch. It is the tab's own record of WHICH BOOK its document
    /// belongs to (= `PreviewScope.bookScope`), so the book a format
    /// page edits survives a restart (= without it a restored tab shows
    /// a document and no book, and the page has nothing to write to).
    /// Optional (= tabs persisted before this field existed decode as
    /// nil, which reads as "this tab names no book").
    var sourceScope: PreviewScope?
}

/// Per-tab editor state: the data a tab needs (= draft, originalBody, mode,
/// documentPath, autoSaveTask, fileWatcher) lives here rather than in EditorView's
/// own `@State`, so opening a second document gives it its own tab and leaves the
/// first tab's in-progress edits untouched.
///
/// Lives in AppState (= @Observable); = cross-view reactivity without
/// @Binding plumbing. SwiftUI redraws the editor zone whenever any
/// field on the active tab changes (= @Observable per-property tracking).
@MainActor
@Observable
final class EditorTab: Identifiable {
    let id: UUID
    var documentPath: String?
    /// The tab's own text (= = and the count that goes with it).
    ///
    /// The count belongs to the tab (= = the tab holds the text), = = and
    /// it is measured here, = = where the text changes, = = so no body
    /// pass walks the document to count it, = = and a tab switch shows the
    /// tab's own number without a second measure.
    var draft: String {
        didSet {
            wordCount = WordCounter.charactersNoSpaces(draft)
        }
    }
    /// The tab's count (= the characters, no spaces, = = of the text the
    /// tab holds).
    var wordCount: Int
    var originalBody: String
    var mode: EditorMode
    // when openCardInEditor opens a reference-library card (= no
    // documentPath = no absolute path = the deferred path-resolution
    // path), the tab strip used to render 'preview-sample' as a
    // placeholder (= ugly = the user sees a non-meaningful name in
    // the tab strip). Populate `title` at openCardInEditor time (=
    // the entity / book-doc title = 'Red Cliffs' / 'Du Fu' /
    // 'What is Wenshu' etc.) so `tabDisplayTitle` can show it instead
    // of 'preview-sample'. When the real documentPath lands, the
    // basename wins (= same precedence as the existing fallback
    // chain).
    var title: String?

    // capture the scope where this doc was opened
    // from (= drives sidebar selection + preview cards on
    // restore). = .referenceScope(cat) for library refs,
    // = .bookScope(bookId, folder) for book docs, etc. Optional
    // (= the placeholder tab + document-load path don't supply
    // it; = those default to nil = no restore behavior).
    var sourceScope: PreviewScope?

    // (per-tab): auto-save debounce Task. Replaces
    // EditorView's View-local autoSaveTask (= that pattern
    // worked for one tab but doesn't survive a tab switch; = the
    // 3-second timer must follow the active tab).
    var autoSaveTask: Task<Void, Never>?

    // (per-tab): file-system watcher (= DispatchSource).
    // Survives only while the tab is mounted (= cancelled on tab
    // close or documentPath change).
    var fileWatcher: DispatchSourceFileSystemObject?
    var watchedFD: Int32 = -1

    // local notification posted when an external file
    // change overwrites dirty user edits (= saves them to .local-wenshu-conflict-...md).
    var externalChangeNotice: String?

    // dirty-discard alert (= only relevant in edit mode).
    var showDirtyDiscardConfirm: Bool = false

    init(
        id: UUID,
        documentPath: String?,
        draft: String,
        originalBody: String,
        // default to `.edit` (= was `.preview` in v0.34; = the reason the
        // placeholder tab and any caller that uses the default init
        // landed users in raw-text preview mode rather than the
        // live-styling editor). openCardInEditor passes `.edit`
        // explicitly too, but this default is the one the placeholder
        // tab + 027-35 document-load path use, so it must match.
        mode: EditorMode = .edit,
        // when `documentPath` is nil (= reference-library entity; =
        // the deferred path-resolution path), the tab strip
        // displays `title` (= 'Red Cliffs' / 'Du Fu' etc.) instead
        // of the 'preview-sample' placeholder. Default nil = no
        // override (= the existing fallback chain shows
        // 'preview-sample').
        title: String? = nil
    ) {
        self.id = id
        self.documentPath = documentPath
        self.draft = draft
        self.wordCount = WordCounter.charactersNoSpaces(draft)
        self.originalBody = originalBody
        self.mode = mode
        self.sourceScope = nil
        self.title = title
    }

    // The canonical display title for a tab (= the value shown in
    // the tab strip). Single source of truth = `EditorTab.displayTitle`
    // (= the v0.71 P1 batch 4 dual-axis fix removed the duplicate
    // wrappers in WorkspaceView + PreviewPane; this comment was
    // updated to reflect the now-eliminated drift risk).
    //
    // Precedence:
    //   1. tab.title (= the entity / book-doc / reference name
    //      captured at openCardInEditor time = "Red Cliffs" /
    //      "Du Fu" / "What is Wenshu" etc.). This is the
    //      canonical user-facing label for the document and
    //      SURVIVES Path 2's `<uuid>.md` auto-bind in
    //      `EditorPersistence.save` (= once `tab.documentPath`
    //      is set to `<book>/chapters/<uuid>.md`, the basename
    //      is the UUID; = the title must take precedence so the
    //      user still sees the entity name in the tab strip).
    //   2. documentPath basename (= the file's stem; = falls
    //      back to a UUID only when no entity title was captured;
    //      = this is the previous order; = reverted here to fix
    //      the "title flashes to UUID after first auto-save" bug).
    //   3. 'preview.tab.placeholder' (= the legacy
    //      placeholder; = only reached when
    //      neither documentPath nor title is
    //      set; = the deferred path-resolution
    //      will narrow this fallback to the
    //      empty / placeholder tabs).
    // The return value uses the
    // `preview.tab.placeholder` i18n key
    // via `NSLocalizedString` (=
    // files at runtime; = the .xcstrings
    // String Catalog is the human/LLM
    // source of truth but is not shipped
    // to the bundle; = see PreviewPane's
    // emptyState comment for the full
    // rationale). Translations: "Preview"
    // (en) / preview (zh-Hans).
    static func displayTitle(_ tab: EditorTab) -> String {
        if let title = tab.title, !title.isEmpty { return title }
        if let path = tab.documentPath, !path.isEmpty {
            let url = URL(fileURLWithPath: path)
            let basename = url.deletingPathExtension().lastPathComponent
            if !basename.isEmpty { return basename }
        }
        return NSLocalizedString("preview.tab.placeholder", comment: "")
    }
}

// top-level enum (= EditorTab is a top-level class; = can't
// reference nested Mode). Mirrors the previous nested enum (= .preview
// / .edit) but lifted to module scope. Was: EditorView.Mode.
// Carries iconName + tooltip (= the format-bar / keyboard-shortcut
// helpers previously read these from the nested Mode; = kept here
// so EditorTab / EditorView can both reference them).
enum EditorMode: String, CaseIterable, Identifiable {
    case preview
    case edit
    var id: String { rawValue }
    var iconName: String {
        switch self {
        case .preview: return "eye"
        case .edit:    return "pencil"
        }
    }
    var tooltip: String {
        switch self {
        case .preview: return "Preview Mode"
        case .edit:    return "Edit Mode"
        }
    }
}
