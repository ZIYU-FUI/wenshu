//
//  EditorStatusBarConflictNoticeTests.swift · WenshuAppTests
//
//  A copy that was moved aside must be findable from the window the
//  edits were lost in.
//
//  WHY THIS SUITE EXISTS
//  When an external write lands on an open document, the reload keeps the
//  disk version and copies the reader's unsaved edits into a file named
//  after a timestamp nobody can guess. That path was computed, handed to
//  the formatter, and never shown: the catalog value carried no place for
//  it, so the sentence read "your edits were saved to." and named nothing
//  — and no view read the stored notice at all, so even the broken
//  sentence never reached the screen. A notice nobody reads is not a
//  notice, and a copy nobody can find is a lost draft.
//
//  WHAT IT COVERS
//  One claim per place. The CATALOG holds the argument the sentence is
//  formatted with (= the shape that shipped broken, and the only place
//  the bug could live). The BAND's own sentence-builder is read as the
//  statement the body calls, so the key and the argument are checked
//  where they are used. The row's SHORTENING SLOT is checked on the
//  string it is actually handed, because a notice whose informative half is
//  what gets cut tells the reader nothing. The band's RENDERED PIXELS must
//  change when a
//  copy is reported, because a field the body ignores stores a notice
//  that never arrives. And the way to the copy is the system's own
//  reveal, offered only in the case that has a copy to reveal.
//
//  WHY THE SENTENCE IS NOT ASSERTED THROUGH NSLocalizedString:
//  the band resolves its keys against the app bundle, and a test runner
//  is not that bundle, so a runtime lookup here returns the key and
//  proves nothing either way. The value is therefore read from the
//  catalog the bundle is built from, and the composition from the code
//  that formats it.
//
import AppKit
import Foundation
import SwiftUI
import Testing
@testable import WenshuApp

@Suite("the editor band names the copy an external write left behind")
struct EditorStatusBarConflictNoticeTests {
    /// A copy path long enough to force the row to shorten it (= the real
    /// shape: a library, a document, and a suffix holding a timestamp).
    private static let copyPath =
        "/Users/writer/Documents/Wenshu.library/books/on-writing/chapters/chapter-3.md.local-wenshu-conflict-1700000000.md"

    /// The two keys the notice is built from.
    private static let noticeKeys = [
        "workspace.editor.external_change_saved",
        "workspace.editor.external_change_save_failed",
    ]

    /// The keys the row's NEVER-TRUNCATED half is built from. They take no
    /// argument on purpose: the argument belongs to the subject and to the
    /// sentence, and a lead that grew one would be a second sentence sitting
    /// in the half of the row that has to survive at every width.
    private static let leadKeys = [
        "editor.statusBar.externalChange.copy",
        "editor.statusBar.externalChange.copyFailed",
    ]

    /// The copy's own file name (= what an external write leaves on the disk).
    private static let copyName = "chapter-3.md.local-wenshu-conflict-1700000000.md"

    /// The document that copy came from (= what the band shows: = the tail is a
    /// timestamp, = and the row is one line of 184pt).
    private static let documentName = "chapter-3.md"

    // MARK: - The catalog holds the argument it is formatted with

    @Test("both external-change notices carry a place for their argument")
    func theCatalogCarriesTheArgument() {
        for language in ["en", "zh-Hans"] {
            let strings = StringCatalogReader.strings(language: language)
            for key in Self.noticeKeys {
                let value = strings[key]
                #expect(
                    value != nil,
                    "\(key) is missing from the \(language) catalog (= the notice renders its key)"
                )
                #expect(
                    value?.contains("%@") == true,
                    "\(key) in \(language) has no place for its argument (= the path or the reason is dropped when the sentence is built, and the reader is told a copy exists without being told where)"
                )
            }
        }
    }

    @Test("both leads exist in both locales, and neither carries an argument")
    func theLeadsHoldTheSlotThatNeverGivesWay() {
        for language in ["en", "zh-Hans"] {
            let strings = StringCatalogReader.strings(language: language)
            for key in Self.leadKeys {
                let value = strings[key]
                #expect(
                    value != nil,
                    "\(key) is missing from the \(language) catalog (= the half of the notice nothing cuts renders its key instead)"
                )
                #expect(
                    value?.contains("%@") == false,
                    "\(key) in \(language) carries a place for an argument (= the lead is the part the row cannot afford to lose, so the file name it would have to share its slot with belongs in the subject)"
                )
            }
        }
    }

    @Test("formatting the saved notice with the copy's path puts the path in the words")
    func theSavedNoticeNamesTheCopy() throws {
        let value = try #require(
            StringCatalogReader.strings(language: "en")["workspace.editor.external_change_saved"],
            "the saved notice must exist in the en catalog"
        )
        #expect(
            String(format: value, Self.copyPath).contains(Self.copyPath),
            "the whole path must survive formatting (= the reveal and the sentence name one and the same file)"
        )
    }

    @Test("the reveal's key does not outlive the reveal", arguments: ["en", "zh-Hans"])
    func theRevealKeyIsNotLeftBehind(language: String) {
        // ⇒ WHY AN ABSENCE IS ASSERTED: the standalone glyph is gone, = so the
        // catalog entry that named it is a string no code reads, = and a dead
        // value in the catalog is a value the next reader prices as live.
        let value = StringCatalogReader.strings(language: language)["editor.statusBar.externalChange.reveal"]
        #expect(
            value == nil,
            "editor.statusBar.externalChange.reveal still carries a \(language) value (= the notice's words are the way to the copy now, and their tooltip is the whole sentence)"
        )
    }

    // MARK: - The band's sentence is built where the body renders it

    @Test("the band hands the copy's path to the notice it renders")
    func theBandSentenceCarriesThePath() throws {
        let body = try Self.conflictLabelBody()
        #expect(
            body.contains("\"workspace.editor.external_change_saved\""),
            "the copied case must build its sentence from the catalog key (= no literal the locale cannot override)"
        )
        #expect(
            body.contains("\"workspace.editor.external_change_save_failed\""),
            "the failed case must build its sentence from the catalog key"
        )
        // ⇒ The two checks below read the WHITESPACE-NORMALIZED statement
        // (see `conflictLabelBody`), = so they hold whatever the wrapping is.
        #expect(
            body.contains(#""workspace.editor.external_change_saved", comment: ""), path )"#),
            "the copied case must pass the copy's path as the format argument (= this is the argument the shipped code dropped)"
        )
        #expect(
            body.contains(#""workspace.editor.external_change_save_failed", comment: ""), reason )"#),
            "the failed case must pass the file system's own words as the format argument"
        )
    }

    /// ⇒ WHY THIS TEST REPLACED "the body renders that sentence": the band
    /// shipped one Text holding the whole sentence, and the sentence opens with
    /// 44 characters that name nothing. Measured 2026-12-04 against the compiled
    /// catalog and a real path (152 characters, 969pt) at 420 / 320 / 260 / 220pt:
    /// a middle truncation splits its budget evenly, so the preamble kept half of
    /// it and the document's name was what got cut at EVERY one of those widths.
    /// The row now shows a lead that nothing cuts and a subject that starts with
    /// the file's own name, and the sentence became the tooltip.
    @Test("the row shows a lead nothing cuts, and a subject that leads with the name")
    func theVisibleSlotCarriesTheName() throws {
        let code = try Self.bandCode()
        #expect(
            code.contains("Text(conflictLead(change))"),
            "the band must render the lead (= the half that says which story the row tells)"
        )
        #expect(
            code.contains("Text(conflictSubject(change))"),
            "the band must render the subject (= the copy's name, or the reason there is none)"
        )
        #expect(
            code.contains(".fixedSize()"),
            "the lead must be exempt from truncation (= a shortened lead stops naming the outcome, and it is the half that has to survive at 220pt)"
        )
        #expect(
            code.contains(".help(conflictLabel(change))"),
            "the whole sentence must be what the tooltip carries (= the path is still readable in full, just not in the slot that gives way)"
        )
        #expect(
            !code.contains("Text(conflictLabel(change))"),
            "the sentence must not sit back in the truncating slot (= that is the shape that lost the document's name at every real width)"
        )
    }

    @MainActor
    @Test("the slot that gives way is handed the file's own name, not its directories")
    func theSubjectLeadsWithTheDocument() throws {
        let view = EditorStatusBarView(
            wordCount: 4027,
            isDirty: false,
            isAutosaving: false,
            externalChange: nil
        )
        let subject = view.conflictSubject(.copied(path: Self.copyPath))
        #expect(
            subject == Self.documentName,
            "the subject is the document's own name, = not the copy's file name (= the copy is 58 characters, and the row's middle truncation stops being the name 46.5pt in from en, = so the raw name leaves a reader with the word `chapter`; got \(subject))"
        )
        #expect(
            !subject.contains(EditorPersistence.conflictBackupMarker),
            "the band must not spend its one line on a timestamp (= the timestamp is what pushed the name out of view, = and it is the last thing a writer can act on)"
        )
        // ⇒ WHY THIS IS READ OFF THE SOURCE AND NOT RUN: a test process renders
        // localization keys, not the compiled catalog (= measured here: the call
        // returns `workspace.editor.external_change_saved`), = so the sentence the
        // reader sees cannot be asked in this harness, = and the claim is made about
        // the code that hands it the path.
        let band = try Self.bandCode()
        let opened = try #require(
            band.range(of: "func conflictLabel(_ change: EditorExternalChange) -> String {"),
            "the tooltip's sentence must be a function of its own (= the row shows half of it, and the pointer shows the whole)"
        )
        #expect(
            String(band[opened.upperBound...]).contains(",\n                path\n            )"),
            "the sentence is formatted with the copy's own path, = not with the short name the row shows (= what this row drops has to stand somewhere a reader can still read it, or the band reports a copy nobody can find)"
        )
        #expect(
            !subject.contains("/Users/writer"),
            "the directories must not occupy the head of the slot (= they name nothing the reader is missing, and they are what pushed the name out of view)"
        )
        let failed = view.conflictSubject(.copyFailed(reason: "The folder is locked."))
        #expect(
            failed == "The folder is locked.",
            "where no copy exists the slot carries the file system's own words (= nothing is offered to open, so nothing is named)"
        )
    }

    // MARK: - The way to the copy

    @Test("the notice is the way to the copy, and only where a copy exists")
    func theRevealIsTheSystemsOwn() throws {
        let code = try Self.bandCode()
        #expect(
            code.contains("NSWorkspace.shared.activateFileViewerSelecting("),
            "the band must hand the reveal to the system's own file viewer (= the reader lands on the copy, next to the document it came from, with its full path on screen)"
        )
        #expect(
            code.contains("case let .copied(path):"),
            "the way to the copy sits inside the case that produced one (= a failed copy must not offer a way to a file that was never written)"
        )
        #expect(
            code.contains("label: {\n                    words\n                }") || code.contains("label: { words }"),
            "the notice's own words are the control's label (= a second icon after the name is a second thing the row has to find room for, and at the pane's floor that room came out of the name)"
        )
        #expect(
            !code.contains("SFIcon(\"folder\""),
            "the row carries no separate reveal glyph any more (= the affordance moved into the sentence, so the icon that stayed behind was the one that had to be cut)"
        )
        #expect(
            !code.contains("NSWorkspace.shared.open("),
            "the notice opens the copy's FOLDER, not the copy itself (= opening a Markdown draft hands it to an editor and buries the fact that it is a copy)"
        )
    }

    // MARK: - The wire from the document to the band

    @Test("the editor gives the band the tab's external change")
    func theEditorWiresTheValue() throws {
        let path = SourceLocator.path("Sources/WenshuApp/Features/Editor/View/EditorView.swift")
        let code = try String(contentsOfFile: path, encoding: .utf8)
            .components(separatedBy: "\n")
            .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
            .joined(separator: "\n")
        #expect(
            code.contains("externalChange: externalChange"),
            "the band is handed the stored notice (= a field that no call site reads is the defect this suite exists for)"
        )
        #expect(
            code.contains("externalChange = change"),
            "the reload's own result reaches the tab (= the notice is written where the overwrite happened)"
        )
    }

    // MARK: - The notice's lifetime: a write answers it, nothing else does

    // ⇒ WHY THIS IS A CLAIM AT ALL: = the shipped band stored the notice and
    // cleared it nowhere, = so a row that had named a copy went on naming it after
    // the document itself had taken in the very bytes that copy held. = The
    // pointer kept pointing at a duplicate, = forever.

    // ⇒ ONE ROW, = ONE STRING THE READER CAN ACT ON. The count and the notice
    // both live on the left of this row, = and at the widths the row really
    // takes the two cannot both be read: = keeping the count is what made the
    // notice's slot collapse to nothing at a 260 and 220 point band.

    // ⇒ WHERE THIS CLAIM LIVES NOW: the row's own text was read here for a
    // while, = and a mutation that painted the count inside the notice's branch
    // kept every token in place (= the reviewer's arm of 2026-12-04). The
    // measured version is `EditorStatusBarNoticePaintTests.theNoticeErasesTheCount`,
    // = which asks the rendered row whether its bytes answer the word count.

    @Test("the reload raises the notice and leaves it standing")
    func theReloadIsNotTheAnswer() throws {
        let body = try Self.reloadBody()
        #expect(
            body.contains("externalChange = change"),
            "the reload is what tells the reader a copy exists (= a notice stored and never shown reaches nobody)"
        )
        #expect(
            !body.contains("externalChange = nil"),
            "the event that raises a notice must not be the event that clears it (= at the reload the edit is still unsaved, = so the copy is the only place it exists, = and the row is the reader's only pointer to it)"
        )
    }

    // ⇒ THE COPY THAT COULD NOT BE WRITTEN INTERRUPTS. A status row is something a
    // reader glances at later; = an edit that is off the disk with nothing to point
    // at is not a thing to glance at, = so it rides the report the editor already
    // has for an edit that never reached the disk, = and the copy that DID land
    // keeps staying quiet.

    @Test("the copy that could not be written files the report, and only it")
    func theUnwriteableCopyInterrupts() throws {
        let body = try Self.reloadBody()
        let outcome = try #require(
            body.range(of: "if case let .copyFailed(reason) = change"),
            "the outcome with no file behind it has to be told apart here (= it is the only one where opening anything is impossible)"
        )
        let filed = try #require(
            body.range(of: "tab.saveFailure = .writeFailed(reason: reason)"),
            "the report the alert already reads must be the one this files (= one report type, = one dialog, = not a second alert shape for the same loss)"
        )
        #expect(
            filed.lowerBound >= outcome.upperBound,
            "the report is filed from inside the outcome that has no copy (= a copy that exists is a notice the reader can read when they next look at the row, = not something that stops them)"
        )
        #expect(
            body.range(of: "tab.saveFailure", range: body.startIndex ..< outcome.lowerBound) == nil,
            "nothing outside that case may file a report (= this body runs on every external write, = so a report filed beside the case would interrupt for a copy that succeeded)"
        )
    }

    @MainActor
    @Test("the reload keeps the pointer, and a write that lands retires it")
    func aLandedWriteRetiresTheNotice() async throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("wenshu-notice-lifetime-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let file = directory.appendingPathComponent("chapter-3.md")
        try "on disk".write(to: file, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: directory) }

        let copyPath = file.path + ".local-wenshu-conflict-1700000000.md"
        let tab = EditorTab(
            id: UUID(),
            documentPath: file.path,
            draft: "edited",
            originalBody: "on disk",
            mode: .edit,
            title: nil
        )
        tab.externalChange = .copied(path: copyPath)

        // ⇒ The reload is the event that RAISES a notice, = so it is asked first:
        // the edit is still unsaved at that moment, = so the pointer the reader
        // needs has to survive it.
        let reload = EditorPersistence.reloadFromDisk(tab: tab)
        #expect(reload != nil, "the document is on disk, = so the reload has something to read")
        #expect(
            tab.externalChange == .copied(path: copyPath),
            "the reload leaves the copy the reader was told about standing (= nothing has written the edit yet)"
        )

        // ⇒ The tick is awaited, = not guessed at: = the tree's main actor is
        // shared with every suite in the run, = so a sleep long enough for the
        // debounce passes alone and fails in a wide run.
        EditorPersistence.handleDirtyTransition(true, tab: tab, bookStore: nil)
        let tick = try #require(
            tab.autoSaveTask,
            "the dirty transition planted the write (= without a Task there is nothing to await, = and the claim below would pass by doing nothing)"
        )
        await tick.value

        #expect(tab.draft == tab.originalBody, "the tick wrote the edit into the document")
        #expect(
            tab.externalChange == nil,
            "the copy held the bytes that are now in the document itself, = so the row is naming a duplicate (= the notice outlived the only thing it was for)"
        )
    }

    @MainActor
    @Test("an explicit Save that landed retires the notice along with its report")
    func theLandedSaveRetiresBothReports() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("wenshu-notice-save-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let file = directory.appendingPathComponent("chapter-3.md")
        try "on disk".write(to: file, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: directory) }

        let tab = EditorTab(
            id: UUID(),
            documentPath: file.path,
            draft: "edited",
            originalBody: "on disk",
            mode: .edit,
            title: nil
        )
        let copyPath = file.path + ".local-wenshu-conflict-1700000000.md"
        tab.externalChange = .copied(path: copyPath)
        tab.saveFailure = .writeFailed(reason: "the volume was full")

        let outcome = EditorPersistence.save(tab: tab, bookStore: nil)
        #expect(outcome == .written(path: file.path), "the write landed (= the precondition for retiring anything)")
        EditorPersistence.commitLandedSave(tab: tab, bookStore: nil)

        #expect(
            tab.externalChange == nil,
            "the document now holds the bytes the copy was made of, = so the band must stop naming it (= a Save that lands is the answer to the notice)"
        )
        #expect(
            tab.saveFailure == nil,
            "and the same write retires the report the alert reads (= one statement answering both, = so neither can outlive the fix)"
        )
    }

    // MARK: - The pixels

    /// ⇒ WHAT THE READER ACTUALLY SEES: = a reported copy must paint, = and
    /// the two outcomes must paint differently, = because one of them has a
    /// file to go to and the other does not.
    @MainActor
    @Test("the band's RENDERED pixels carry the external change it is given")
    func theBandPixelsCarryTheNotice() throws {
        let quiet = try Self.pixels(change: nil)
        let copied = try Self.pixels(change: .copied(path: Self.copyPath))
        let failed = try Self.pixels(change: .copyFailed(reason: "The folder is locked."))

        #expect(
            quiet != copied,
            "a copy reported to the band painted nothing (= the notice never reaches the screen)"
        )
        #expect(
            quiet != failed,
            "a copy that could not be written painted nothing (= the reader is never told the edits are gone)"
        )
        #expect(
            copied != failed,
            "the two outcomes painted the same pixels (= one names a file the reader can open and the other says there is none, so they cannot share a shape)"
        )
        // ⇒ The width the blocker was measured at: the row is handed 220pt and
        // the sentence no longer lives there, so the notice must still paint.
        let narrowQuiet = try Self.pixels(change: nil, width: 220)
        let narrowCopied = try Self.pixels(change: .copied(path: Self.copyPath), width: 220)
        #expect(
            narrowQuiet != narrowCopied,
            "at 220pt a reported copy changed nothing on screen (= the lead is sized to survive its slot, or the notice disappears exactly when the window is smallest)"
        )
    }

    // MARK: - Helpers

    /// A view file with its comment lines stripped (= the rule `bandCode`
    /// already holds for the band: = a claim about the code that runs, not
    /// about the prose around it).
    private static func code(_ path: String) throws -> String {
        let file = SourceLocator.path(path)
        return try String(contentsOfFile: file, encoding: .utf8)
            .components(separatedBy: "\n")
            .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
            .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("///") }
            .joined(separator: "\n")
    }

    /// The body that answers an external write (= the one place a notice is
    /// raised, = and so the one place a copy that failed has to be reported from).
    private static func reloadBody() throws -> String {
        let file = try Self.code("Sources/WenshuApp/Features/Editor/View/EditorView.swift")
        let start = try #require(
            file.range(of: "private func reloadFromDiskAndApply()"),
            "the view must answer an external write in one named statement"
        )
        let end = try #require(
            file.range(of: "\n    }", range: start.upperBound ..< file.endIndex),
            "that statement must close"
        ).upperBound
        return String(file[start.upperBound ..< end])
    }

    /// The band's source, comment lines stripped (= a claim about the code
    /// the body runs, not about the prose around it).
    private static func bandCode() throws -> String {
        let path = SourceLocator.path("Sources/WenshuApp/Features/Editor/View/EditorStatusBarView.swift")
        return try String(contentsOfFile: path, encoding: .utf8)
            .components(separatedBy: "\n")
            .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
            .joined(separator: "\n")
    }

    /// The body of the band's own sentence-builder, read out of the file the
    /// band compiles from, = with every run of whitespace collapsed to one
    /// space.
    ///
    /// ⇒ WHY A SLICE AND NOT THE WHOLE FILE: = = both keys appear in the file
    /// even when the statement the body calls drops their argument, = = so the
    /// claim has to be pinned to the function that makes the words.
    ///
    /// ⇒ WHY THE WHITESPACE GOES: = = the argument sits on its own line inside
    /// the call, = = so a check written against one particular wrapping would
    /// go red on a reformat and stay green on the real defect (= = an argument
    /// that never reaches the format call). = = Normalized, = = the question
    /// left is the only one that matters: = = the key is looked up, = = and the
    /// value it needs is the argument that follows it.
    private static func conflictLabelBody() throws -> String {
        let code = try Self.bandCode()
        let start = try #require(
            code.range(of: "func conflictLabel("),
            "the band must build its notice in one named statement"
        )
        let end = try #require(
            code.range(of: "\n    }", range: start.upperBound ..< code.endIndex),
            "the notice's sentence-builder must close"
        ).lowerBound
        return String(code[start.lowerBound ..< end])
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
    }

    private static func bar(_ change: EditorExternalChange?, wordCount: Int = 4027, isDirty: Bool = false) -> EditorStatusBarView {
        EditorStatusBarView(
            wordCount: wordCount,
            isDirty: isDirty,
            isAutosaving: false,
            externalChange: change
        )
    }

    /// The band's painted pixels, as the bytes it drew.
    ///
    /// ⇒ WHY A REAL WINDOW: = the notice's ink is a dynamic system colour, =
    /// and a windowless hosting view has no appearance context, = so the
    /// colour resolves to nothing and the chunk paints no pixels. = The
    /// backdrop is painted first, = so a pixel that differs from it is a
    /// pixel the view drew.
    @MainActor
    private static func pixels(change: EditorExternalChange?, width: CGFloat = 400, wordCount: Int = 4027, isDirty: Bool = false) throws -> Data {
        let view = Self.bar(change, wordCount: wordCount, isDirty: isDirty).frame(width: width, alignment: .leading)

        let hosting = NSHostingView(rootView: AnyView(view))
        hosting.frame = NSRect(x: 0, y: 0, width: width, height: 60)
        let window = NSWindow(
            contentRect: hosting.frame,
            styleMask: [.titled],
            backing: .buffered,
            defer: false
        )
        window.backgroundColor = .magenta
        window.contentView = hosting
        window.orderFront(nil)
        hosting.layoutSubtreeIfNeeded()
        RunLoop.current.run(until: Date().addingTimeInterval(0.4))
        hosting.layoutSubtreeIfNeeded()

        guard let rep = hosting.bitmapImageRepForCachingDisplay(in: hosting.bounds) else {
            throw CocoaError(.fileReadUnknown)
        }
        rep.size = hosting.bounds.size
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        NSColor.magenta.setFill()
        hosting.bounds.fill()
        NSGraphicsContext.restoreGraphicsState()
        hosting.cacheDisplay(in: hosting.bounds, to: rep)

        guard let data = rep.bitmapData else { throw CocoaError(.fileReadUnknown) }
        return Data(bytes: data, count: rep.bytesPerRow * rep.pixelsHigh)
    }
}
