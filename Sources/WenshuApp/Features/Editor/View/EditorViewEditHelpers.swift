//
//  EditorViewEditHelpers.swift
//
//  2 editor view edit helpers extracted from EditorView.swift
//  (= §6.6 god-class split + discoverability: handleEditorWikiLink
//  + saveDraft moved out of the main file
//  into this dedicated cross-file `extension EditorView` module).
//
//  Why extracted (= §6.6 god-class split + discoverability): the main
//  `struct EditorView: View` carries the zone's own view, and the 2
//  edit helpers are a single concern (= "small text-edit operations
//  on the editor's text view"). Putting them in a dedicated file
//  named after the concern (= EditorViewEditHelpers.swift) lets the
//  next reader find the edit logic by name.
//
//  The 2 funcs are instance methods on `EditorView` (as a cross-file
//  extension). The `private func` was relaxed to `func` (= internal
//  scope; = required for the cross-file extension access).
//

import Foundation

extension EditorView {
    /// save action writes draft back over originalBody (= dirty detection
    /// clears). When documentPath is non-nil (= the [archived] wires real
    /// document load), also write to disk (= atomic UTF-8 = product file write
    /// pattern). Cmd+S hotkey (canonical surface) and Save toolbar button both
    /// call this directly. editor- mvvm T2b: disk IO + dirty state machine
    /// migrated to `EditorPersistence`. `saveDraft` is now a 3-line thin call
    /// site (= write to disk, = THEN mark clean).
    ///
    /// The clean mark follows the write: = an explicit Save whose bytes did not
    /// land says so instead of answering `Saved`, = and the tab stays dirty so the
    /// edit is still pending (= the same rule the auto-save tick already holds).
    /// A Save that DID land retires the report it answered (= the bytes are on
    /// the disk now, = so the tab owes the reader nothing) — see
    /// `EditorPersistence.commitLandedSave`.
    func saveDraft() {
        guard let tab = appState.activeTab else { return }
        let outcome = EditorPersistence.save(tab: tab, bookStore: bookStore)
        if let failure = EditorSaveFailure(of: outcome) {
            tab.saveFailure = failure
            return
        }
        // ⇒ THE BYTES LANDED, = so the tab's own bookkeeping is the store's
        // rule, = not a second write dressed up as one.
        EditorPersistence.commitLandedSave(tab: tab, bookStore: bookStore)
    }


    /// handle a wiki-link click from the live editor surface (= the engine
    /// fires onLinkClick with the resolved link id, NOT the display name).
    /// Resolve the id back to the display name via the active
    /// WikiLinkResolver's name(forID:) and route through the preview-mode
    /// navigation flow.
    func handleEditorWikiLink(linkId: String) {
        guard !linkId.isEmpty else { return }
        let resolver = BookAwareWikiLinkResolver(
            library: ReferenceLibraryWikiLinkResolver(
                referenceLibraryRoot: bookStore.stores.referenceLibraryRoot
            ),
            bookDirectory: bookStore.currentBookDirectory
        )
        let displayName = resolver.name(forID: linkId) ?? linkId
        handlePreviewWikiLink(displayName: displayName)
    }
}
