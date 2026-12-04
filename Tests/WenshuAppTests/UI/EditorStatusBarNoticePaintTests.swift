//
//  EditorStatusBarNoticePaintTests.swift · WenshuAppTests
//
//  What the band RENDERS while a copy is reported.
//
//  WHY THIS SUITE EXISTS, AND WHY IT MEASURES
//  The claim "a standing notice takes the count's place" was first written
//  as a read of the body's text, and a mutation that painted the count
//  inside the notice's own branch kept every token that read in place: the
//  row still showed a number under the notice and the test stayed green.
//  So these cases ask the rendered row instead.
//
//  HOW A RENDERED ROW ANSWERS "IS THIS STRING ON IT"
//  The band resolves its strings against the app bundle, and a test runner
//  is not that bundle (= measured 2026-12-04: the row renders the key
//  "editor.statusBar.externalChange.copy", 212pt, where the catalog's own
//  en value is 78.9pt). No absolute pixel model survives that, and none is
//  needed: the word count and the save state are the only parts of the row
//  that answer to `wordCount` and `isDirty`, so a row is asked twice with
//  two values and the answer is whether the bytes it drew moved. Pixels that
//  never move are pixels that never painted.
//
//  The width claims are priced twice for the same reason. On the shipped
//  row, before and after are compared with the SAME inflated strings, so the
//  inflation cancels. What a reader is actually shown is priced by a rig that
//  carries the catalog's own values in the shape the band's body is pinned to
//  by `EditorStatusBarConflictNoticeTests.theVisibleSlotCarriesTheName`.
//
import AppKit
import SwiftUI
import Testing
@testable import WenshuApp

@Suite("the band paints the notice, and gives the rest of the row back")
struct EditorStatusBarNoticePaintTests {
    /// A copy path long enough to force the row to shorten it.
    private static let copyPath =
        "/Users/writer/Documents/Wenshu.library/books/on-writing/chapters/chapter-3.md.local-wenshu-conflict-1700000000.md"

    /// The copy's own file name (= what the notice's slot is handed).
    private static let copyName = "chapter-3.md.local-wenshu-conflict-1700000000.md"

    /// The part of that name a reader recognises (= the document, = the string
    /// the outline shows, = and the suffix is what a middle truncation gives up).
    private static let stem = "chapter-3.md"

    /// What the row is handed for that copy (= read through the band's own
    /// function, = so every ink figure in this file describes the string the
    /// product shows and not a literal this file could quietly outgrow).
    @MainActor private static let rowSubject = EditorStatusBarView.documentName(ofCopy: copyName)

    /// A width no notice string needs (= three times the pane's floor, = so a render
    /// at it shows a string nothing is cutting, = which is what the row's own pixels
    /// are compared against).
    private static let roomyRow: CGFloat = 600

    /// ⇒ WHY EXACTLY HALF A POINT: = this instrument reads an ink edge as a whole
    /// column, = and a 184pt row renders 368 columns (= = measured in the rig's own
    /// window, = 2 px per pt), = so an edge is known to half a point. = Two assertions
    /// share that step: = the row must show the name (= within a column of it), = and
    /// the row must not show a mark beside it (= nothing near the mark's own width).
    private static let rigColumn: CGFloat = 0.5

    /// The width the editor pane can be dragged to, = the floor the notice has
    /// to live inside (`LayoutTreeStore.swift:371`, editorPane `minWidth: 200`).
    private static let paneFloor: CGFloat = 200

    /// What the pane's floor leaves the row: `ChromeBottomFooter` pads it 8pt on
    /// each side (`ChromeBottomFooter.swift:152-153`, `DesignTokens.spacingStandard`
    /// at `DesignTokens.swift:106`), = so the reader gets 184pt of content where a
    /// bare HStack would draw 200. Every width claim below is priced on this.
    @MainActor private static let rowContent: CGFloat = paneFloor - 2 * DesignTokens.spacingStandard

    /// The band's source, = comments stripped (= a guard that reads source text is
    /// satisfied by commented-out code, = so the comments go before the scan).
    private static func code(_ path: String) throws -> String {
        let file = SourceLocator.path(path)
        return try String(contentsOfFile: file, encoding: .utf8)
            .components(separatedBy: "\n")
            .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
            .joined(separator: "\n")
    }

    // MARK: - The row, rendered

    @MainActor
    private static func band(
        _ change: EditorExternalChange?,
        wordCount: Int = 4027,
        isDirty: Bool = false
    ) -> EditorStatusBarView {
        EditorStatusBarView(
            wordCount: wordCount,
            isDirty: isDirty,
            isAutosaving: false,
            externalChange: change
        )
    }

    /// The band's painted pixels in a real window, at a proposed width.
    ///
    /// ⇒ WHY A REAL WINDOW: the notice's ink is a dynamic system colour, and a
    /// windowless hosting view has no appearance context, so the colour
    /// resolves to nothing and the chunk paints no pixels.
    @MainActor
    private static func pixels(
        _ change: EditorExternalChange?,
        width: CGFloat,
        wordCount: Int = 4027,
        isDirty: Bool = false
    ) throws -> Data {
        let hosting = NSHostingView(
            rootView: AnyView(band(change, wordCount: wordCount, isDirty: isDirty)
                .frame(width: width, alignment: .leading))
        )
        let (data, _, _, _) = try InkRig.paint(hosting, width: width)
        return data
    }

    /// The width the row really took inside a proposed frame (= what overflows).
    @MainActor
    private static func laidOutWidth(_ change: EditorExternalChange?, proposal: CGFloat) throws -> CGFloat {
        let hosting = NSHostingView(rootView: AnyView(band(change).frame(width: proposal, alignment: .leading)))
        _ = InkRig.window(for: hosting, width: proposal)
        var widest: CGFloat = 0
        func walk(_ view: NSView) {
            widest = max(widest, view.frame.maxX)
            for child in view.subviews {
                walk(child)
            }
        }
        walk(hosting)
        return widest
    }

    // MARK: - The rig's shape, pinned to the band's source

    /// The notice's chunk, sliced out of the band's source (= the region the rig
    /// replicates, = so the two cannot drift apart without a red).
    private static func conflictChunkSource() throws -> String {
        let file = try Self.code("Sources/WenshuApp/Features/Editor/View/EditorStatusBarView.swift")
        let open = try #require(
            file.range(of: "func conflictChunk(_ change: EditorExternalChange) -> some View {"),
            "the notice must have one chunk to slice"
        )
        let close = try #require(
            file.range(of: "\n    }", range: open.upperBound ..< file.endIndex),
            "and that chunk must close"
        )
        return String(file[open.lowerBound ..< close.upperBound])
    }

    /// The subject's own function, sliced out of the band's source (= the string
    /// the rig hands its row comes from here, = not from a literal in this file).
    private static func conflictSubjectSource() throws -> String {
        let file = try Self.code("Sources/WenshuApp/Features/Editor/View/EditorStatusBarView.swift")
        let open = try #require(
            file.range(of: "func conflictSubject(_ change: EditorExternalChange) -> String {"),
            "the notice must have one subject to slice"
        )
        let close = try #require(
            file.range(of: "\n    }", range: open.upperBound ..< file.endIndex),
            "and that subject must close"
        )
        return String(file[open.lowerBound ..< close.upperBound])
    }

    @Test("the shape the rig prices is the shape the band ships")
    func theRigsShapeIsTheBandsShape() throws {
        let chunk = try Self.conflictChunkSource()
        let lead = try #require(
            chunk.range(of: "Text(conflictLead(change))"),
            "the sliced chunk must render the lead"
        )
        let subject = try #require(
            chunk.range(of: "Text(conflictSubject(change))"),
            "and the subject after it"
        )
        let leadChain = chunk[lead.upperBound ..< subject.lowerBound]
        let subjectChain = chunk[subject.upperBound ..< chunk.endIndex]
        // ⇒ WHY THE STACK ITSELF IS NAMED: = the rig builds one row out of these
        // two strings, = and a row whose spacing or face differs spends its 184pt
        // differently, = so every ink figure in this file describes the row this
        // function ships and nothing else (= a token found anywhere in the file
        // is not such a claim, = which is why these read the sliced region).
        #expect(
            chunk.contains("HStack(spacing: DesignTokens.spacingCaption) {"),
            "the notice's row is the caption-spaced stack the rig builds (= a wider spacing is taken out of the name, = and the rig would not know)"
        )
        let opened = try #require(
            chunk.range(of: "HStack(spacing: DesignTokens.spacingCaption) {"),
            "the row must open before its first element can be named"
        )
        let beforeLead = chunk[opened.upperBound ..< lead.lowerBound]
        #expect(
            !beforeLead.contains("Text(") && !beforeLead.contains("SFIcon(") && !beforeLead.contains("Image("),
            "the lead is the first thing the row draws (= anything standing before it is drawn out of the name's room, = whatever spelling it takes)"
        )
        #expect(
            !chunk.contains("SFIcon("),
            "no mark rides the notice's row (= it costs 16.5pt of the head ink this row spends on the document's name, = and a mark says nothing the two words after it do not)"
        )
        #expect(
            leadChain.contains(".font(.callout)") && subjectChain.contains(".font(.callout)"),
            "both strings are set in the face the rig prices them in (= a face change moves every figure in this file silently, = because the rig keeps measuring the old one)"
        )
        #expect(
            leadChain.contains(".fixedSize()"),
            "the LEAD's chain must be exempt from truncation (= moved onto the subject, the same ink figure describes a row that shows no name)"
        )
        #expect(
            subjectChain.contains(".lineLimit(1)") && subjectChain.contains(".truncationMode(.middle)"),
            "the SUBJECT's chain must be the one that gives way, and from both ends (= without them the name is dropped whole, = and the suffix it gives up is the part that says which write this copy came from)"
        )
        #expect(
            chunk.contains(".help(conflictLabel(change))"),
            "the whole notice carries the tooltip (= the path is still readable in full, just not in the slot that gives way)"
        )
        // ⇒ WHY THE STRING ITSELF IS PINNED: every figure in this file is an
        // amount of ink belonging to ONE string, = so a row handed a different
        // string is a row none of these numbers describe.
        let subjectSource = try Self.conflictSubjectSource()
        #expect(
            subjectSource.contains("Self.documentName(ofCopy:"),
            "the subject is the document's own name, = which is what `theNameStandsWholeInFrontOfTheMark` measures (= handed the raw copy name instead, the same row paints `chapter` and nothing else, = so the bar below has to know which string it is standing for)"
        )
        #expect(
            subjectSource.contains("URL(fileURLWithPath: path).lastPathComponent"),
            "and it is read off the path, = not off a string the band was handed already (= the copy lives beside its document, = so the directories above it say nothing the reader is missing)"
        )
    }

    @Test("the count and the save state are painted nowhere inside the notice's branch")
    func theCountIsNotPaintedInsideTheNotice() throws {
        let file = try Self.code("Sources/WenshuApp/Features/Editor/View/EditorStatusBarView.swift")
        let start = try #require(
            file.range(of: "var body: some View {"),
            "the band must have one body to read"
        )
        let bodyEnd = try #require(
            file.range(of: "\n    }", range: start.upperBound ..< file.endIndex),
            "the body must close"
        )
        let body = file[start.upperBound ..< bodyEnd.upperBound]
        let raised = try #require(
            body.range(of: "if let externalChange"),
            "the row branches on whether a notice stands"
        )
        let displaced = try #require(
            body.range(of: "} else {", range: raised.upperBound ..< body.endIndex),
            "and the count and the save state are what the other half renders"
        )
        // The WHOLE branch, = not the run of text up to the notice's own call:
        // a chunk painted after that call stands beside the notice just the same,
        // = and a region that ends before it is empty by construction.
        let branch = body[raised.upperBound ..< displaced.lowerBound]
        #expect(
            branch.contains("conflictChunk(externalChange)"),
            "the branch that stands renders the notice"
        )
        #expect(
            !branch.contains("countChunk") && !branch.contains("autosaveChunk") && !branch.contains("Spacer()"),
            "nothing else is drawn in it (= the row that shows both is the row that shows neither, = and at the pane's floor the notice has 184pt to spend)"
        )
        #expect(
            body.range(of: "countChunk", range: displaced.upperBound ..< body.endIndex) != nil,
            "the quiet half still renders the count (= the notice gives the row back, = it does not empty it)"
        )
    }

    // MARK: - What a standing notice leaves behind

    @MainActor
    @Test("while a notice stands, the word count paints nowhere in the row")
    func theNoticeErasesTheCount() throws {
        for width in [Self.paneFloor, 260, 400] {
            let quietLow = try Self.pixels(nil, width: width, wordCount: 4027)
            let quietHigh = try Self.pixels(nil, width: width, wordCount: 9999)
            #expect(
                quietLow != quietHigh,
                "at \(Int(width))pt the count reached the screen in NEITHER state (= the control this claim needs: a row that never paints the number would make the claim below pass by painting nothing)"
            )
            let cases: [EditorExternalChange] = [
                .copied(path: Self.copyPath),
                .copyFailed(reason: "The folder is locked."),
            ]
            for change in cases {
                let low = try Self.pixels(change, width: width, wordCount: 4027)
                let high = try Self.pixels(change, width: width, wordCount: 9999)
                #expect(
                    low == high,
                    "at \(Int(width))pt the bytes the band drew answered the word count under a standing notice (= the number is on the row, so the notice has not taken its place, and the two strings that share one line are the two that cannot both be read)"
                )
            }
        }
    }

    @MainActor
    @Test("while a notice stands, the save state paints nowhere in the row")
    func theNoticeErasesTheSaveState() throws {
        for width in [Self.paneFloor, 260, 400] {
            let saved = try Self.pixels(nil, width: width)
            let unsaved = try Self.pixels(nil, width: width, isDirty: true)
            #expect(
                saved != unsaved,
                "at \(Int(width))pt the save state answered neither dirty nor clean (= the control: a chip that never paints cannot be claimed to give way)"
            )
            let noticeSaved = try Self.pixels(.copied(path: Self.copyPath), width: width)
            let noticeUnsaved = try Self.pixels(.copied(path: Self.copyPath), width: width, isDirty: true)
            #expect(
                noticeSaved == noticeUnsaved,
                "at \(Int(width))pt the band still showed its save state under a standing notice (= where a copy stands, the document holds the disk's version WITHOUT the edit, so that chip is the one statement in the window the notice contradicts)"
            )
        }
    }

    @MainActor
    @Test("the notice row stops refusing the width it is handed")
    func theRowFitsThePaneFloor() throws {
        // ⇒ WHY A BOUND AND NOT AN EQUALITY: the row renders its keys in a test
        // process, and the en key alone is 133pt wider than the en value, so an
        // equality against 200 would price the key instead of the row. The
        // bound prices what this claim is about: nothing on the row may refuse
        // to give way to a standing notice, = and a neighbour that keeps its
        // room carries this figure straight past it (= the same proposal, with
        // the count and the save state put back on the row, measures 452pt).
        let width = try Self.laidOutWidth(.copied(path: Self.copyPath), proposal: Self.paneFloor)
        #expect(
            width <= 250,
            "with a notice standing the row laid out \(Int(width))pt inside a \(Int(Self.paneFloor))pt pane (= every part of it that is not the notice still holds its own room)"
        )
        let failed = try Self.laidOutWidth(.copyFailed(reason: "The folder is locked."), proposal: Self.paneFloor)
        #expect(
            failed <= 290,
            "with no copy to name the row laid out \(Int(failed))pt inside a \(Int(Self.paneFloor))pt pane (= the reason is the long string there, and it is the part that gives way)"
        )
        let quiet = try Self.laidOutWidth(nil, proposal: Self.paneFloor)
        #expect(
            quiet <= Self.paneFloor,
            "the quiet row alone overflowed its pane (= \(Int(quiet))pt in a \(Int(Self.paneFloor))pt column)"
        )
    }

    // MARK: - What the reader is actually shown at the floor

    @MainActor
    @Test("the shipped row paints the path it is handed, at a width its own strings leave room for")
    func theNamePaintsOnTheShippedRow() throws {
        // ⇒ WHY NOT AT THE PANE'S FLOOR: this asks the production view whether
        // the path it was handed reaches the screen, = and the screen it reaches
        // is drawn with the catalog's keys, = because a test runner is not the
        // app bundle (= measured here: the lead renders 212pt, where the en value
        // is 78.9pt). At a 200pt proposal that key alone fills the row, so the
        // named path and no path at all draw the SAME bytes at the floor, = on a
        // row whose reader-facing name is 98.5pt wide. The floor is therefore
        // priced by `theNameSurvivesTheFloor` below, = which carries the catalog's
        // own strings, = and whose shape is pinned to this view's body by
        // `EditorStatusBarConflictNoticeTests.theVisibleSlotCarriesTheName`.
        for width: CGFloat in [400, 320] {
            let named = try Self.pixels(.copied(path: Self.copyPath), width: width)
            let anonymous = try Self.pixels(.copied(path: ""), width: width)
            #expect(
                named != anonymous,
                "at \(Int(width))pt the row drew the same pixels with a copy named as with none (= the name is what this notice exists to carry, and at the width the editor pane can be dragged to it painted nothing)"
            )
        }
    }

    @MainActor
    @Test("with the strings a reader is shown, the name keeps its ink at the pane's floor")
    func theNameSurvivesTheFloor() throws {
        for language in ["en", "zh-Hans"] {
            let strings = StringCatalogReader.strings(language: language)
            let lead = try #require(
                strings["editor.statusBar.externalChange.copy"],
                "the copy lead must exist in the \(language) catalog (= the notice renders its key at the reader)"
            )
            // Where the notice's words stop and the name begins.
            let head = try InkRig.paintedEdge(lead: lead, subject: "", width: Self.rowContent)
            let full = try InkRig.paintedEdge(lead: lead, subject: Self.rowSubject, width: Self.rowContent)
            let name = full - head
            // The document's own name, = and the same name carrying the mark a
            // middle truncation spends, = both measured with this instrument on
            // this row. A row that truncates pays the mark out of the name's own
            // room, = which is how the copy's raw name went: = 98.5pt of ink that
            // stopped being the file's name 46.5pt in from en (= the row fits all
            // the same, = so no width claim catches it). The row is handed the
            // document now, = so it shows the name and spends nothing beside it.
            let bareRow = try InkRig.paintedEdge(lead: "", subject: "", width: Self.rowContent)
            // ⇒ WHY A COLUMN OF TOLERANCE, AND WHY EXACTLY ONE: = this instrument reads
            // an ink edge as a whole column, = and a 184pt row renders 368 columns (= 2
            // px per pt, = measured in the rig's own window), = so an edge is known to
            // half a point, = and the name's row and the name alone start at different
            // columns. = Two assertions share that step: = the row must show the name
            // (= within a column short of it), = and the row must not show a mark beside
            // it (= nothing near the mark's own width).
            let stem = try InkRig.paintedEdge(lead: "", subject: Self.stem, width: Self.rowContent) - bareRow
            let ellipsis =
                try InkRig.paintedEdge(lead: "", subject: Self.stem + "…", width: Self.rowContent) - bareRow - stem
            #expect(
                name >= stem - Self.rigColumn,
                "\(language) shows \(String(format: "%.1f", name))pt of a name that measures \(String(format: "%.1f", stem))pt on the \(Int(Self.rowContent))pt row the footer leaves at the pane's floor (= the row cut the document's own name short, = and a band that cannot show the name tells the reader a copy was written without telling them which copy)"
            )
            #expect(
                name < stem + ellipsis - Self.rigColumn,
                "\(language) shows \(String(format: "%.1f", name))pt of a name that measures \(String(format: "%.1f", stem))pt, = where a truncation mark on this row costs \(String(format: "%.1f", ellipsis))pt (= the room between those two figures is ink the row spent on something that is not the document's name)"
            )
            #expect(
                full <= Self.rowContent,
                "\(language) painted to \(String(format: "%.1f", full))pt of a \(Int(Self.rowContent))pt row (= the row's last column carries ink, so what ends the name is the window's edge and not a truncation the row chose)"
            )
        }
    }

    @MainActor
    @Test("the row paints the name it is handed, not a shortened copy of it")
    func theNameStandsWholeInFrontOfTheMark() throws {
        for language in ["en", "zh-Hans"] {
            let strings = StringCatalogReader.strings(language: language)
            let lead = try #require(
                strings["editor.statusBar.externalChange.copy"],
                "the copy lead must exist in the \(language) catalog (= the notice renders its key at the reader)"
            )
            let subject = Self.rowSubject
            let head = try InkRig.inkColumns(lead: lead, subject: "", width: Self.rowContent)
            // ⇒ WHY THIS ROW IS THE RIG'S AND NOT THE BAR'S OWN RENDER: = the shipped
            // band was tried (= InkRig once rendered EditorStatusBarView itself here), =
            // and it returned ink across columns 45 to 367 of a 368-column window, = a
            // painted field the bar lays down for itself, = inside which no column claim
            // about a word survives. = So the row is rendered by this rig from the band's
            // own construction, = and what binds the rig to the band is the shape below
            // (= the same lead, = the same subject, = the same fonts, = spacing, =
            // truncation, = each of them an arm that turned red when the band drifted), =
            // and the product's own pixels are what the live capture is for.
            let row = try InkRig.inkColumns(lead: lead, subject: subject, width: Self.rowContent)
            let free = try InkRig.inkColumns(lead: lead, subject: subject, width: Self.roomyRow)
            let raw = try InkRig.inkColumns(lead: lead, subject: Self.copyName, width: Self.rowContent)
            // The columns the name covers (= one span for all three renders, = because
            // the lead is exempt from truncation, = so it starts them at one column).
            let from = head.edge + 1
            let to = free.edge
            // ⇒ WHY THE SPAN ITSELF IS CHECKED BEFORE IT IS COMPARED: = two empty reads
            // are equal, = so a probe that painted nothing would report the strongest
            // claim in this file as satisfied.
            #expect(
                to - from >= 40,
                "the name covers enough columns to be worth comparing (= measured: \(to - from + 1) columns between the lead's end and the free row's last ink)"
            )
            #expect(
                row.edge > from,
                "the row paints ink beyond where the name begins (= measured: the row's last ink column is \(row.edge), = the name begins at \(from)) — = where nothing is painted, the comparison below is two empty reads agreeing)"
            )
            let painted = InkRig.region(row.data, from: from, to: to, high: row.high, bpr: row.bpr)
            // That a row fits is not the claim; = the claim is that the row shows THIS
            // name, = so its pixels are compared with the name's own pixels where
            // nothing constrains them, = over the name's whole extent.
            #expect(
                painted == InkRig.region(free.data, from: from, to: to, high: free.high, bpr: free.bpr),
                "\(language) painted \(to - from + 1) columns of the notice's subject that are not the document's name (= at the pane's floor the row cut the name it was handed, = so the copy it reports is not a copy a reader can find)"
            )
            // ⇒ WHY THE CLAIM ABOVE IS A BAR AND NOT AN IDENTITY: the same comparison
            // over the same columns sees the row handed the copy's raw name as different
            // pixels, = which is the state this ticket replaced (= that row fits inside
            // 184pt all the same, = so no width claim in this file caught it).
            // ⇒ AND THIS IS ROUND 5'S BLOCKER 2, ANSWERED IN THE TREE AND NOT IN A
            // CAPTURE: = the question was how much of the name stands in front of the
            // mark on the row that was handed the copy's raw name. = The two renders
            // agree column by column from the first glyph of the name, = and stop
            // agreeing where the path's own head begins to be cut, = so that distance is
            // the whole of what a reader could have read as the document. = It has to come
            // to the name's own width, = and it does not.
            let step = 4 * row.high
            let cutRegion = InkRig.region(raw.data, from: from, to: to, high: raw.high, bpr: raw.bpr)
            var firstDiff = -1
            for i in 0 ..< min(painted.count, cutRegion.count) {
                if painted[painted.startIndex + i] != cutRegion[cutRegion.startIndex + i] {
                    firstDiff = i / step
                    break
                }
            }
            // 368 columns across 184pt: = two columns to the point, = measured in this
            // rig's own window.
            let agreed = CGFloat(max(firstDiff, 0)) / 2.0
            let whole = CGFloat(to - from + 1) / 2.0
            #expect(
                firstDiff >= 0,
                "\(language) finds no column where the row handed the copy's raw name stops painting the document's name (= the two renders are the same pixels, = so this instrument cannot see a truncation at all)"
            )
            #expect(
                agreed < whole - Self.rigColumn,
                "\(language) read \(String(format: "\"%.1f\"", agreed))pt of the document's name in front of the mark on a row handed the copy's raw name, = where the name itself measures \(String(format: "\"%.1f\"", whole))pt (= the rest of that row painted a path, = which is the sentence this band was saying before this round: a copy was written, of no name a reader could finish)"
            )
            #expect(
                painted != InkRig.region(raw.data, from: from, to: to, high: raw.high, bpr: raw.bpr),
                "\(language) cannot tell the row that shows the document's name from the row that showed the copy's raw name (= the comparison above proves nothing, and the claim it makes is empty)"
            )
        }
    }
}
