// Sources/WenshuApp/Features/Editor/View/EditorView.swift Editor placeholder shown when no
// … (= 9 rationale lines collapsed; = A112 docblock collapse per §1.8 high information density)
// behavior change).
import MarkdownEngine
import SwiftUI

struct EditorView: View {
    /// Mode enum lifted to module scope (= EditorMode, in AppState.swift; = so
    /// … (= 6 rationale lines collapsed; = A112 docblock collapse per §1.8 high information density)
    /// / matches Safari behavior).
    private var mode: EditorMode {
        appState.activeTab?.mode ?? .preview
    }

    /// The app's own state (= the open tabs, = = and the store's answer
    /// to "which tab is on screen").
    ///
    /// The zone's edit helpers live in their own file (= an extension of
    /// this view), = = and they read the store's answer there, = = so the
    /// environment is not private.
    @Environment(AppState.self) var appState
    /// WenshuEditorServicesFactory.make needs referenceLibraryRoot + active book
    /// … (= 1 rationale lines collapsed; = A112 docblock collapse per §1.8 high information density)
    /// the WindowGroup root in App.swift + LibraryRootView, per fix pattern).
    @Environment(BookStore.self) var bookStore
    /// chapter-focus-lock 2026-09-28: editor flips to read-only when the user
    /// … (= 4 rationale lines collapsed; = A112 docblock collapse per §1.8 high information density)
    /// to WorkspaceUIState in 2026-10-03 overabstraction cleanup).
    @Environment(WorkspaceUIState.self) private var workspaceUI

    /// / lookup the active tab's id (= the engine's `documentId` for undo +
    /// … (= 1 rationale lines collapsed; = A112 docblock collapse per §1.8 high information density)
    /// / no tab is open (= editor in initial state with no document).
    private var activeTabIdString: String {
        appState.activeTab?.id.uuidString ?? "wenshu-editor-no-tab"
    }

    /// / SMC `placeholder:` slot (= ghost text shown while the document is empty;
    /// … (= 1 rationale lines collapsed; = A112 docblock collapse per §1.8 high information density)
    /// / invocation (= cheap = a single NSAttributedString allocation).
    private var editorEmptyDocumentPlaceholder: NSAttributedString? {
        let paragraph = NSMutableParagraphStyle()
        // No indent (= the engine's own textContainerInset handles margin).
        paragraph.firstLineHeadIndent = 0
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.preferredFont(forTextStyle: .caption1),
            .foregroundColor: NSColor.tertiaryLabelColor,
            .paragraphStyle: paragraph,
        ]
        return NSAttributedString(
            string: String(localized: "editor.placeholder.start_writing"),
            attributes: attributes
        )
    }

    // MARK: - The tab strip row

    // The editor zone's FIRST row: the document tab strip + the trailing
    // close control.
    //
    // The close control used to sit in the trailing slot of the format
    // toolbar, the row under this one. That row is gone (= the format
    // commands moved to the inspector column's format page), and the
    // trailing slot of a TAB BAR is the product slot for action
    // buttons (= separate from the selection tabs), so the control moves
    // here rather than dying with the row.
    //
    // It is ONE button beside the strip, not a button per tab (= the
    // per-tab shape is the known macOS 27 crash shape; = the narrow
    // window crash triage owns that rule), and the strip closes a tab
    // from that tab's own X and from the right-click menu.

    /// / On editor zone mount: upgrade any preview-mode tabs to edit mode, seed
    /// … (= 2 rationale lines collapsed; = A112 docblock collapse per §1.8 high information density)
    /// / external FS events auto-reload the draft.
    private func onEditorAppear() {
        // : do NOT seed a placeholder tab when
        // … (= 6 rationale lines collapsed; = A112 docblock collapse per §1.8 high information density)
        // surface).
        for idx in appState.openTabs.indices {
            if appState.openTabs[idx].mode == .preview {
                appState.openTabs[idx].mode = .edit
            }
        }
        // start the file-system watcher for the current documentPath (nil =
        // … (= 7 rationale lines collapsed; = A112 docblock collapse per §1.8 high information density)
        // state-write paths in lockstep at the call site (= easy to audit).
        if let tab = appState.activeTab {
            EditorFileWatcher.start(
                path: tab.documentPath,
                tab: tab,
                onChange: { [self] in reloadFromDiskAndApply() }
            )
        }
    }

    /// / On editor zone unmount: stop the file-system watcher (= prevents zombie
    /// … (= 2 rationale lines collapsed; = A112 docblock collapse per §1.8 high information density)
    /// / `onEditorAppear`; = `.stop` here = symmetric pair).
    private func onEditorDisappear() {
        if let tab = appState.activeTab {
            EditorFileWatcher.stop(tab: tab)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            // Tab strip = Safari-style multi-tab bar (product tabbed-document
            // … (= 11 rationale lines collapsed; = A112 docblock collapse per §1.8 high information density)
            // empty- state hint at full size below).
            HStack(spacing: 0) {
                EditorTabStrip(
                    tabs: appState.openTabs,
                    selectedTabId: appState.activeTabId,
                    onSelect: { newId in
                        appState.activeTabId = newId
                    },
                    onClose: { closedId in
                        appState.closeTab(id: closedId, bookStore: bookStore)
                    }
                )
                // An error message rides on an alert (= the HIG's own
                // division: an alert, = not a notification). It is shown by
                // the only path that can set it, = and dismissing it does not
                // close the tab or drop the edit: the tab stays dirty with its
                // draft, = so the next save attempt tries again.
                .alert(String(localized: "editor.save.failed.title"), isPresented: Binding(
                    get: { appState.activeTab?.saveFailure != nil },
                    set: {
                        if !$0 {
                            appState.activeTab?.saveFailure = nil
                        }
                    }
                )) {
                    Button(String(localized: "editor.save.failed.button"), role: .cancel) {}
                } message: {
                    Text(saveFailureText)
                }
            }

            // Body: placeholder content. swaps this for swift-markdown rendered
            // … (= 15 rationale lines collapsed; = A112 docblock collapse per §1.8 high information density)
            // hack.
            ZStack {
                // preview mode uses swift-markdown (= AGENTS.md §11.1 pinned
                // … (= 18 rationale lines collapsed; = A112 docblock collapse per §1.8 high information density)
                // replaces the previous samplePreviewBody placeholder).
                if appState.activeTab == nil {
                    // Empty-state path: when no document is open, the page is a
                    // … (= 13 rationale lines collapsed; = A112 docblock collapse per §1.8 high information density)
                    // the empty state').
                    VStack(spacing: 0) {
                        Spacer(minLength: 0)
                        EmptyStateView(
                            icon: "text.document",
                            title: String(localized: "editor.empty.title"),
                            body: String(localized: "editor.empty.description")
                        )
                        Spacer(minLength: 0)
                    }
                } else {
                    // give the middle column a sheet of paper like Pages, with
                    // … (= 4 rationale lines collapsed; = A112 docblock collapse per §1.8 high information density)
                    // with what Pages would show.
                    Group {
                        // chapter-dialog 2026-09-28 T3: small inline banner
                        // … (= 7 rationale lines collapsed; = A112 docblock collapse per §1.8 high information density)
                        // editor reloads with the LLM's changes).
                        if appState.focusedChapterPath != nil
                            && appState.focusedChapterPath == currentTabDocumentPath
                            && !workspaceUI.chatVisible
                        {
                            ChapterFocusLockBadge()
                        }
                        if mode == .preview {
                            //  — 'editor, yes,
                            // … (= 13 rationale lines collapsed; = A112 docblock collapse per §1.8 high information density)
                            // action).
                            // The reading view shows the cards of the
                            // documents this one points at (= the index's
                            // link list became a board; = boss 2026-10-26),
                            // so the engine renders the body without those
                            // link lines.
                            VStack(spacing: 0) {
                                WenshuMarkdownEditor(
                                    text: Binding(
                                        get: { self.previewBody },
                                        // The reading view never writes
                                        // (= the draft belongs to the edit
                                        // view).
                                        set: { _ in }
                                    ),
                                    surface: editorSurface
                                )
                                .id(editorIdentity)
                                LinkedDocumentBoardSection(
                                    documentBody: self.draft,
                                    onOpen: { document in
                                        self.handlePreviewWikiLink(displayName: document.title)
                                    }
                                )
                            }
                        } else {
                            // edit mode uses Apple SwiftUI TextEditor (= the
                            // … (= 8 rationale lines collapsed; = A112 docblock collapse per §1.8 high information density)
                            // contract).
                            EditorEditContent(
                                draft: Binding(
                                    get: { self.draft },
                                    set: { self.draft = $0 }
                                ),
                                originalBody: originalBody,
                                // route dirty-state transitions dirty-state
                                // … (= 4 rationale lines collapsed; = A112 docblock collapse per §1.8 high information density)
                                // `EditorPersistence.handleDirtyTransition(...)`.
                                onDirtyChange: { newDirty in
                                    if let tab = appState.activeTab {
                                        EditorPersistence.handleDirtyTransition(newDirty, tab: tab, bookStore: bookStore)
                                    }
                                },
                                // the editor surface (= the engine configuration, the
                                // … (= 8 rationale lines collapsed; = A112 docblock collapse per §1.8 high information density)
                                // BookStore yet on early zone activation).
                                surface: editableEditorSurface
                            )
                            .id(editorIdentity)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            // RATIONALE: the `EditorStatusBarView` sits at the bottom of the
            // … (= 50 rationale lines collapsed; = A112 docblock collapse per §1.8 high information density)
            // needed).
            .safeAreaInset(edge: .bottom, spacing: 0) {
                EditorStatusBarView(
                    wordCount: appState.activeTab?.wordCount ?? 0,
                    isDirty: isDirty,
                    isAutosaving: isAutosaving,
                    externalChange: externalChange
                )
            }
            // drop the outer VStack's `.frame(maxWidth: .infinity, maxHeight:
            // … (= 25 rationale lines collapsed; = A112 docblock collapse per §1.8 high information density)
            // fill').
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            // Liquid Glass adaptation: zone top/bottom bars + backgrounds +
            // … (= 6 rationale lines collapsed; = A112 docblock collapse per §1.8 high information density)
            // background (= inherits from the column = no nested layering).
        }
        // the mount upgrades any preview tab to edit mode and starts the file
        // watcher for the active tab; the count the chrome reads is the number
        // that tab carries, measured where that tab's text changes.
        .onAppear { onEditorAppear() }
        // 'chattop bar 3 tab, editortop bar ': REVERTED (= (see OOB.md
        // … (= 9 rationale lines collapsed; = A112 docblock collapse per §1.8 high information density)
        // cancel lifecycle).
        .onDisappear { onEditorDisappear() }
    }

    /// chapter-focus-lock 2026-09-28: convenience accessor for the single-focus
    /// … (= 2 rationale lines collapsed; = A112 docblock collapse per §1.8 high information density)
    /// also gate on shellState.chatVisible (= the LLM-can-edit gate).
    private var currentTabDocumentPath: String? {
        appState.activeTab?.documentPath
    }

    var draft: String {
        // : when no tab is open, return empty string (=
        // … (= 2 rationale lines collapsed; = A112 docblock collapse per §1.8 high information density)
        // the store's answer is nil when no tab is open.
        get { appState.activeTab?.draft ?? "" }
        nonmutating set {
            appState.activeTab?.draft = newValue
        }
    }

    /// The body the reading view renders (= the draft without the
    /// link sections; = those become the card board).
    private var previewBody: String {
        DocumentLinkIndex.bodyWithoutLinkSections(draft)
    }

    var originalBody: String {
        get { appState.activeTab?.originalBody ?? "" }
        nonmutating set {
            appState.activeTab?.originalBody = newValue
        }
    }

    private var documentPath: String? {
        get { appState.activeTab?.documentPath }
        nonmutating set {
            appState.activeTab?.documentPath = newValue
        }
    }

    /// / Computed dirty flag (= the Save button's .tint highlight). Plain
    /// … (= 1 rationale lines collapsed; = A112 docblock collapse per §1.8 high information density)
    /// / originalBody).
    private var isDirty: Bool {
        guard let tab = appState.activeTab else { return false }
        return tab.draft != tab.originalBody
    }

    /// The editor surface for preview mode.
    ///
    /// Built once: the engine configuration, the document id, the
    /// wiki-link callback and the chrome slots are the same for preview
    /// and edit. Only the editability differs, and that is the
    /// `isEditable` flag on the surface.
    ///
    /// The configuration is the one the cache holds (= the book's own
    /// services and the book's own sheet), = = so the surface does not
    /// build it per pass.
    ///
    /// The preview surface carries NO caret-rect callback (= the engine's
    /// default applies, = the status bar's line number is not driven by
    /// the read-only surface).
    private var editorSurface: EditorSurface {
        EditorSurface(
            draftId: activeTabIdString,
            configuration: EditorConfigurationCache.shared.configuration(bookStore: bookStore),
            onLinkClick: { linkId in
                handleEditorWikiLink(linkId: linkId)
            },
            // The ghost text is the engine's first-line slot, = and
            // the engine hides it the moment the document holds a
            // character (= so the host only builds it while the
            // document is empty; = and a document that empties again
            // gets it back, = because the body re-runs with it).
            placeholder: draft.isEmpty ? editorEmptyDocumentPlaceholder : nil,
            isEditable: false
        )
    }

    /// The editor's identity (= the book it edits).
    ///
    /// The engine's `updateNSView` does NOT write back the
    /// configuration's headings, = paragraph or theme (= the book's own
    /// style sheet among them), = so the editor's engine view is
    /// REMOUNTED when the book changes: = a new identity = a new engine
    /// view = the engine reads its configuration again. = Switching books
    /// already switches documents, = so the remount costs the reader
    /// nothing they can see.
    ///
    /// THE IDENTITY IS THE STORE'S SELECTED BOOK: = it used to be
    /// `currentBookDirectory`, = and that field has NO writer in
    /// production (= `BookStore.reload(bookId:)` has no caller, = so
    /// the field stays nil), = so the identity was the CONSTANT
    /// "wenshu-editor-no-book" = and the editor was never remounted at
    /// all. = The store's selected book IS written (= the sidebar's
    /// selection writes it), = and it is the same book the style sheet's
    /// page reads, = so the remount fires exactly when the book
    /// changes.
    private var editorIdentity: String {
        bookStore.selectedBookId?.uuidString ?? "wenshu-editor-no-book"
    }

    /// The editor surface for edit mode (= the same surface, editable).
    private var editableEditorSurface: EditorSurface {
        var surface = editorSurface
        surface.isEditable = !(appState.focusedChapterPath != nil
            && !workspaceUI.chatVisible
            && appState.focusedChapterPath == currentTabDocumentPath) && !EditorReadOnlyGuard.isReadOnly(appState.activeTab)
        return surface
    }

    /// / T-03: autosave-in-progress accessor (= true while a save task is in
    /// … (= 1 rationale lines collapsed; = A112 docblock collapse per §1.8 high information density)
    /// / = "saving").
    private var isAutosaving: Bool {
        appState.activeTab?.autoSaveTask != nil
    }

    /// Per-tab auto-save Task. Reads from / writes to the active tab.
    private var autoSaveTask: Task<Void, Never>? {
        get { appState.activeTab?.autoSaveTask }
        nonmutating set {
            appState.activeTab?.autoSaveTask = newValue
        }
    }

    /// Per-tab external-change state (= `tab.externalChange`): what an
    /// external write did to the edits that were still unsaved, = and
    /// the value the status band builds its notice from.
    private var externalChange: EditorExternalChange? {
        get { appState.activeTab?.externalChange }
        nonmutating set {
            appState.activeTab?.externalChange = newValue
        }
    }

    /// The unsaved-write report, = in words. The tab holds the fact and this
    /// builds the sentence (= the same shape the status band uses for an
    /// external overwrite), = so the file system's reason for a refused write
    /// cannot be dropped between the write and the reader.
    private var saveFailureText: String {
        guard let failure = appState.activeTab?.saveFailure else { return "" }
        switch failure {
        case .refusedByReadOnlyScope:
            return String(localized: "editor.save.failed.readOnly")
        case let .writeFailed(reason):
            return String.localizedStringWithFormat(
                NSLocalizedString("editor.save.failed.write", comment: ""), reason
            )
        }
    }

    /// (saveDraft extracted to EditorViewEditHelpers.swift in A86; = see that file)
    /// … (= 4 rationale lines collapsed; = A112 docblock collapse per §1.8 high information density)
    /// EditorFileWatcher's `onChange` closure (= external FS event → UI reload).
    private func reloadFromDiskAndApply() {
        guard let tab = appState.activeTab else { return }
        guard let result = EditorPersistence.reloadFromDisk(tab: tab) else {
            // File missing (= transient FS race or editor in placeholder mode).
            // = silent no-op (= the v0.34 B-23 behavior; = no error UI).
            return
        }
        draft = result.newContent
        originalBody = result.newContent
        if let change = result.externalChange {
            externalChange = change
            // ⇒ THE OUTCOME THE ROW CANNOT CARRY ON ITS OWN: = no copy exists, = so
            // nothing can be named and nothing can be opened, = and the edit is off
            // the disk either way. The band reports what a reader can go to; = this
            // reports what they cannot, = on the one report an edit that never
            // reached the disk already uses.
            if case let .copyFailed(reason) = change {
                tab.saveFailure = .writeFailed(reason: reason)
            }
        }
        // Mark the document clean (= cancels any pending auto-save Task).
        EditorPersistence.handleDirtyTransition(false, tab: tab, bookStore: bookStore)
    }

    /// editor-mvvm T2b: `writeDraftToDisk()` migrated to
    /// … (= 8 rationale lines collapsed; = A112 docblock collapse per §1.8 high information density)
    /// / target as a new tab and switches to it.
    func handlePreviewWikiLink(displayName: String) {
        guard !displayName.isEmpty else { return }
        guard let result = WikiLinkNavigation.handle(
            displayName: displayName,
            referenceStore: bookStore.loadReferenceStore(),
            bookStore: bookStore
        ) else {
            return
        }
        // A document inside the open book opens the real file (= the
        // editor edits it in place; = a detached preview tab would
        // drop the edits).
        if case let .bookDocument(bookId, relativePath) = result.source,
           let bookDirectory = bookStore.currentBookDirectory
        {
            let path = bookDirectory.appendingPathComponent(relativePath).path
            // ⇒ ⇒ ⇒ AND THE CARD OWNER OPENS IT: = = the zone keeps
            // = ONE rule for "is this document already open" (= = the
            // = owner's rule, = = which is the file when the triad
            // = names one, = = and the body's first characters when it
            // = does not), = = and the tab carries the scope it was
            // = opened from (= = the read-only guard and the
            // = active-book answer read it).
            _ = CardOpenOps.openTab(
                triad: CardOpenOps.CardTriad(
                    path: path,
                    content: result.body,
                    title: result.title
                ),
                previewScope: .bookScope(bookId: bookId, folderName: nil),
                appState: appState,
                mode: .edit
            )
            return
        }
        // ⇒ ⇒ ⇒ AND THE REFERENCE TARGET OPENS THROUGH THE OWNER TOO:
        // = = the same owner and the same scope the owner's own cards
        // = = carry, = = and the owner's rule applies (= = the file
        // = = when the triad names one, = = the body's first characters
        // = = when it does not). = = The target's canonical file
        // = = travels with it (= = the reference's id names the file),
        // = = so the tab that opens it saves back to that file and not
        // = = to a path the owner would have to guess.
        let referencePath: String? = {
            if case let .referenceLibrary(id) = result.source {
                return FileSystemReferenceStore
                    .referenceFileURL(
                        id: id,
                        referenceLibraryRoot: bookStore.stores.referenceLibraryRoot
                    )
                    .path
            }
            return nil
        }()
        _ = CardOpenOps.openTab(
            triad: CardOpenOps.CardTriad(
                path: referencePath,
                content: result.body,
                title: result.title
            ),
            previewScope: .referenceScope(nil),
            appState: appState,
            mode: .preview
        )
    }
}
