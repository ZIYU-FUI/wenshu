//
//  Tests/Shared/State/EditorUnsavedWriteTests.swift · Wenshu
//
//  An edit whose bytes did not reach the disk stays where it was: = on its
//  tab, = in the tab's draft, = with the tab still open and the reason the
//  file system gave riding on it.  Closing a document neither eats the edit
//  nor says nothing about it.
//
//  The three claims this suite exists to hold:
//
//    1. A save that landed is the ONLY outcome that marks a tab clean, = so a
//       refused or failed write leaves the tab dirty (= the edit is still
//       pending, = the next attempt can try again).
//    2. A tab that could not be written is NOT closed: = its watcher, = its
//       pending timer, = and its slot in the strip all survive, = and the tab
//       comes forward, = because the report is about that document.
//    3. The report belongs to the tab that holds the edit (= the view shows the
//       ACTIVE tab's report), = so the document that failed is the one the
//       reader is told about, = and a document that never failed says nothing.
//
//  ⇒ THIS TEST IS IN A FILE OF ITS OWN on purpose: the base-vs-tip comparison
//  (`Tools/wenshu-devtool/swift_test_compare.py`) matches a failure by its file
//  AND its line, = so adding a suite here shifts no other file's numbers.
//

import Foundation
import Testing
@testable import WenshuApp

@MainActor
@Suite("An unsaved write stays on its tab and carries its reason")
struct EditorUnsavedWriteTests {
    /// A tab built the way the editor builds one (= the class owns its own
    /// state, = so the fields this suite reads are the app's, = not copies).
    private func makeTab(
        documentPath: String?,
        draft: String = "edited",
        originalBody: String = "original",
        bookID: UUID? = nil
    ) -> EditorTab {
        var tab = EditorTab(
            id: UUID(),
            documentPath: documentPath,
            draft: draft,
            originalBody: originalBody,
            mode: .edit,
            title: nil
        )
        if let bookID {
            tab.sourceScope = .bookScope(bookId: bookID, folderName: nil)
        }
        return tab
    }

    private func makeState(tabs: [EditorTab]) -> AppState {
        let state = AppState()
        state.openTabs = tabs
        return state
    }

    /// A path the write cannot land on (= a file standing where the parent
    /// directory should be), = so the failure is the file system's own answer,
    /// = not a fixture that hopes for one.
    private func blockedPath() throws -> String {
        let dir = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("wenshu-unsaved-write-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let blocker = dir.appendingPathComponent("not-a-directory")
        try "x".write(to: blocker, atomically: true, encoding: .utf8)
        return blocker.appendingPathComponent("chapter.md").path
    }

    // MARK: - The outcome reaches the reader as a fact, not as a sentence

    @Test("a write that landed owes no report")
    func writtenOwesNothing() {
        #expect(EditorSaveFailure(of: .written(path: "/tmp/a.md")) == nil,
                "the success path must not leave a report on the tab")
    }

    @Test("a refusal and a failed write are different reports")
    func refusalIsNotAFailedWrite() {
        #expect(EditorSaveFailure(of: .readOnly) == .refusedByReadOnlyScope,
                "a read-only scope is a document's ownership answer")
        #expect(
            EditorSaveFailure(of: .failed(reason: "the volume is full")) == .writeFailed(reason: "the volume is full"),
            "the file system's own words must survive into the report"
        )
    }

    // MARK: - A Save that landed retires the report it answered

    // ⇒ WHY THIS IS A TEST AND NOT A COMMENT: = the shipped Save command marked
    // the document clean and left its report standing, = so a reader whose Cmd+S
    // succeeded went on being told it had failed, = in the file system's own
    // words, = about a file that now held the edit. = The rule lives in
    // `EditorPersistence.commitLandedSave` precisely so a tab can be handed to it.

    @Test("a Save that wrote the document retires its report and its pending tick")
    func aLandedSaveRetiresItsOwnReport() throws {
        let dir = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("wenshu-landed-save-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let file = dir.appendingPathComponent("chapter.md")
        try "on disk".write(to: file, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: dir) }

        let tab = makeTab(documentPath: file.path)
        // The report an earlier attempt left behind (= the failure this Save answers).
        tab.saveFailure = .writeFailed(reason: "the volume was full")
        // A tick that has to die with the clean mark (= the Task the timer started).
        EditorPersistence.handleDirtyTransition(true, tab: tab, bookStore: nil)
        #expect(
            tab.autoSaveTask != nil,
            "the tab has a write pending (= the precondition this claim is about, = so the test cannot pass by doing nothing)"
        )

        let outcome = EditorPersistence.save(tab: tab, bookStore: nil)
        #expect(outcome == .written(path: file.path), "the write landed (= otherwise there is nothing to retire)")
        EditorPersistence.commitLandedSave(tab: tab, bookStore: nil)

        #expect(tab.draft == tab.originalBody, "the document carries the edit")
        #expect(
            tab.saveFailure == nil,
            "a report about bytes that are now on the disk must not survive the write that landed them (= the dialog would be quoting a failure the reader has already corrected)"
        )
        #expect(
            tab.autoSaveTask == nil,
            "the pending tick was cancelled (= nothing writes the same bytes again behind the reader)"
        )
        #expect(
            try String(contentsOfFile: file.path, encoding: .utf8) == "edited",
            "the file holds the edit and not the text it carried before (= the claim the report's absence rests on)"
        )
    }

    // MARK: - Closing a document whose write was refused

    @Test("closing a tab in a read-only book keeps the tab, the edit, and the answer")
    func closingAReadOnlyTabKeepsTheEdit() {
        let target = "/tmp/wenshu-readonly-\(UUID().uuidString).md"
        let tab = makeTab(documentPath: target, bookID: BookSessionLifecycle.helpBookID)
        let state = makeState(tabs: [tab])
        // Sentinel that only the teardown touches (= EditorFileWatcher.stop
        // nils the source and resets the fd to -1).
        tab.fileWatcher = nil
        tab.watchedFD = 7

        state.closeTab(id: tab.id, bookStore: nil)

        #expect(state.openTabs.map(\.id) == [tab.id],
                "a tab whose edit did not reach the disk is not closed")
        #expect(state.activeTabId == tab.id,
                "the tab that holds the unsaved edit comes forward (= its report is about it)")
        #expect(tab.draft != tab.originalBody,
                "the tab is still dirty (= the edit is pending, = the next attempt can land)")
        #expect(tab.saveFailure == .refusedByReadOnlyScope,
                "the tab carries the reason: = its book refuses writes")
        #expect(tab.watchedFD == 7,
                "nothing was torn down on the way out (= watcher still armed)")
        // The file was never written, = so the refusal is not a half-write.
        #expect(!FileManager.default.fileExists(atPath: target),
                "a refused write is not a half-write (= nothing appeared at the path)")
        try? FileManager.default.removeItem(atPath: target)
    }

    @Test("closing a tab whose write failed carries the file system's reason")
    func closingAFailedWriteCarriesTheReason() throws {
        let blocked = try blockedPath()
        let tab = makeTab(documentPath: blocked)
        let state = makeState(tabs: [tab])

        state.closeTab(id: tab.id, bookStore: nil)

        #expect(state.openTabs.map(\.id) == [tab.id],
                "a close that could not write leaves the tab open")
        guard case let .writeFailed(reason)? = tab.saveFailure else {
            Issue.record("the tab must carry the write failure, got \(String(describing: tab.saveFailure))")
            return
        }
        #expect(!reason.isEmpty,
                "the reason is the file system's own words (= not a bare nothing-happened)")
        #expect(tab.draft == "edited",
                "the draft still holds what the reader typed")
    }

    // MARK: - The path that does work still works

    @Test("closing a tab whose write landed removes it and leaves no report")
    func aLandedFlushStillCloses() {
        let url = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("wenshu-unsaved-write-\(UUID().uuidString).md")
        let tab = makeTab(documentPath: url.path)
        let state = makeState(tabs: [tab])

        state.closeTab(id: tab.id, bookStore: nil)

        #expect(state.openTabs.isEmpty,
                "a document whose bytes landed closes (= the flush is not a wall)")
        #expect(tab.saveFailure == nil, "a clean close carries no report")
        #expect(tab.draft == tab.originalBody, "the tab left clean")
        let written = (try? String(contentsOf: url, encoding: .utf8)) ?? ""
        #expect(written == "edited", "the draft hit the disk before the tab went (= no lost edit)")
        try? FileManager.default.removeItem(at: url)
    }

    @Test("a write that lands later answers the refusal it followed")
    func aLandedRetryResolvesTheReport() async throws {
        let blocked = try blockedPath()
        let tab = makeTab(documentPath: blocked)
        let state = makeState(tabs: [tab])
        state.closeTab(id: tab.id, bookStore: nil)
        guard case .writeFailed = tab.saveFailure else {
            Issue.record("the blocked path must leave a write failure")
            return
        }
        // Unblock the document the way a reader would (= the parent becomes a
        // directory again), = then let the auto-save tick run into it.
        let parent = URL(fileURLWithPath: blocked).deletingLastPathComponent()
        try FileManager.default.removeItem(at: parent)
        try FileManager.default.createDirectory(at: parent, withIntermediateDirectories: true)
        EditorPersistence.handleDirtyTransition(true, tab: tab, bookStore: nil)
        // ⇒ NO GUESSED SLEEP HERE. The tick is a Task that resumes on the main
        // actor, and the main actor is shared with every suite in the run (= the
        // tree already says so in `EditorPersistenceTests`: a short wait "made
        // this test fail only in a full run"). A fixed sleep therefore passes
        // alone and fails in a wide run, which is a flake, not a defect.
        // Awaiting the Task the state machine just planted returns exactly when
        // that tick has run its save, whatever the queue looks like.
        let tick = tab.autoSaveTask
        #expect(tick != nil, "handleDirtyTransition(true) must plant the auto-save Task")
        await tick?.value
        #expect(tab.draft == tab.originalBody, "the tick landed (= the cycle closed)")
        #expect(tab.saveFailure == nil,
                "a write that arrives resolves the report (= the dialog cannot outlive the failure it names)")
        try? FileManager.default.removeItem(at: parent)
    }

    // MARK: - The report belongs to the tab, = not to whatever is on screen

    @Test("the report rides the tab that could not be written")
    func theReportBelongsToItsOwnTab() throws {
        let active = makeTab(documentPath: nil, draft: "a", originalBody: "a")
        let background = try makeTab(documentPath: blockedPath())
        let state = makeState(tabs: [active, background])
        state.activeTabId = active.id

        state.closeTab(id: background.id, bookStore: nil)

        #expect(background.saveFailure != nil, "the tab whose write failed carries its own report")
        #expect(active.saveFailure == nil,
                "the document that was on screen is not the one that failed (= the alert must not claim otherwise)")
        #expect(state.activeTabId == background.id,
                "the tab that could not close comes forward (= the alert reads the active tab's report)")
        #expect(state.openTabs.count == 2, "neither tab left the strip")
    }
}
