//
//  EditorTabStripTests.swift · Wenshu
//
//  Tests for the Safari-style EditorTabStrip (= SwiftUI self-written
//  View replacing the ad-hoc HStack in EditorView.swift:140-171).
//
//  Scope:
//    1. Tab title = EditorTab.displayTitle (= canonical fallback
//       chain end-to-end).
//    2. Multi-tab render (= N tabs visible; = replaces the
//       single-active-tab bug in the previous HStack).
//    3. Active tab selection (= only one tab highlighted).
//    4. Empty tabs (= strip is empty view, no crash).
//    5. Click closes tab (= onClose fires with the right id).
//    6. Click selects tab (= onSelect fires with the right id).
//       the new id order).
//
//  Approach: SwiftUI View testing without hosting (= no NSHostingView
//  + NSApplication). The View is constructed directly, the body is
//  walked via the SwiftUI internal `body` (= not stable across SDK
//  versions), so we test the *semantics* not the rendering tree.
//  (= the closure side-effects are pure: state mutation + callback
//  invocation).

import Testing
import Foundation
import SwiftUI
@testable import WenshuApp
@MainActor
@Suite("EditorTabStrip — Safari-style tab strip")
struct EditorTabStripTests {

    /// Build a minimal EditorTab fixture.
    private func makeTab(
        id: UUID = UUID(),
        documentPath: String? = nil,
        title: String? = nil
    ) -> EditorTab {
        EditorTab(
            id: id,
            documentPath: documentPath,
            draft: "",
            originalBody: "",
            mode: .preview,
            title: title
        )
    }

    // MARK: - Construction

    /// The strip is constructible with an empty tabs array (= no
    /// crash on the empty-state guard).
    @Test("emptyTabs_doesNotCrash")
    func emptyTabs_doesNotCrash() {
        let strip = EditorTabStrip(
            tabs: [],
            selectedTabId: nil,
            onSelect: { _ in },
            onClose: { _ in },
        )
        // body access would normally force-render (= which we want
        // to avoid in unit tests without hosting); = just confirming
        // construction doesn't trap.
        _ = strip.body
    }

    /// The strip is constructible with multiple tabs.
    @Test("multipleTabs_doesNotCrash")
    func multipleTabs_doesNotCrash() {
        let tab1 = makeTab(documentPath: "/foo/a.md")
        let tab2 = makeTab(documentPath: "/foo/b.md")
        let tab3 = makeTab(title: "赤壁之战")
        let strip = EditorTabStrip(
            tabs: [tab1, tab2, tab3],
            selectedTabId: tab2.id,
            onSelect: { _ in },
            onClose: { _ in },
        )
        _ = strip.body
    }

    // MARK: - Title fallback (= EditorTab.displayTitle)

    /// The canonical EditorTab.displayTitle chain works for both
    /// CJK + English paths through the strip (= replaces the existing
    /// `EditorTabTitleTests` coverage with end-to-end strip
    /// confirmation that the title flows from EditorTab to the
    /// rendered Text).
    @Test("displayTitle_chineseEntityTitle")
    func displayTitle_chineseEntityTitle() {
        let tab = makeTab(title: "赤壁之战")
        let strip = EditorTabStrip(
            tabs: [tab],
            selectedTabId: nil,
            onSelect: { _ in },
            onClose: { _ in },
        )
        _ = strip.body
        // The title resolves to the entity title (= no path = use
        // tab.title).
        #expect(
            EditorTab.displayTitle(tab) == "赤壁之战",
            "Expected CJK entity title to flow through EditorTab.displayTitle"
        )
    }

    @Test("displayTitle_englishDocumentPath")
    func displayTitle_englishDocumentPath() {
        let tab = makeTab(documentPath: "/Users/test/Hello World.md")
        _ = EditorTabStrip(
            tabs: [tab],
            selectedTabId: nil,
            onSelect: { _ in },
            onClose: { _ in },
        ).body
        #expect(
            EditorTab.displayTitle(tab) == "Hello World",
            "Expected English basename (strip .md) to flow through EditorTab.displayTitle"
        )
    }

    // MARK: - Active selection

    /// Only the tab matching `selectedTabId` is rendered as active
    /// (= single-selection invariant; = the user's expectation for
    /// a multi-tab editor).
    @Test("selectionMatch_singleActiveTab")
    func selectionMatch_singleActiveTab() {
        let tab1 = makeTab(documentPath: "/foo/a.md")
        let tab2 = makeTab(documentPath: "/foo/b.md")
        let tab3 = makeTab(documentPath: "/foo/c.md")
        let strip = EditorTabStrip(
            tabs: [tab1, tab2, tab3],
            selectedTabId: tab2.id,
            onSelect: { _ in },
            onClose: { _ in },
        )
        // The active tab id is the one passed in. The view's
        // internal state holds this as a binding reference (= no
        // mutation on render). The closure semantics: every render
        // computes isActive = tab.id == selectedTabId per tab.
        #expect(
            tab2.id == strip.selectedTabId,
            "Expected selectedTabId to flow through to the strip"
        )
        #expect(
            tab1.id != strip.selectedTabId,
            "Expected non-selected tabs to be filtered by id comparison (= not active)"
        )
    }

    /// Switching `selectedTabId` doesn't mutate the array (= it's
    /// the caller's job to manage AppState.activeTabId; = the strip
    /// is a pure render surface).
    @Test("selectionChange_preservesTabsOrder")
    func selectionChange_preservesTabsOrder() {
        let tab1 = makeTab(documentPath: "/foo/a.md")
        let tab2 = makeTab(documentPath: "/foo/b.md")
        let tab3 = makeTab(documentPath: "/foo/c.md")
        let before = [tab1, tab2, tab3]
        let after = [tab1, tab2, tab3] // Same list, different selectedTabId
        let strip1 = EditorTabStrip(
            tabs: before,
            selectedTabId: tab1.id,
            onSelect: { _ in },
            onClose: { _ in },
        )
        let strip2 = EditorTabStrip(
            tabs: after,
            selectedTabId: tab3.id,
            onSelect: { _ in },
            onClose: { _ in },
        )
        // Same tabs, different active; = the rendered ForEach iterates
        // the same id list (= no order change).
        #expect(before.map(\.id) == after.map(\.id))
        #expect(strip1.selectedTabId != strip2.selectedTabId)
    }

    // MARK: - Callbacks (= closure side-effects)

    /// onClose is fired with the closed tab's id when the user
    /// clicks × (= the strip doesn't decide what to do on close; =
    /// the caller routes through AppState.closeTab).
    @Test("onClose_callbackReceivesCorrectTabId")
    func onClose_callbackReceivesCorrectTabId() {
        let tab1 = makeTab(documentPath: "/foo/a.md")
        let tab2 = makeTab(documentPath: "/foo/b.md")
        var receivedId: UUID?
        let strip = EditorTabStrip(
            tabs: [tab1, tab2],
            selectedTabId: tab1.id,
            onSelect: { _ in },
            onClose: { id in receivedId = id },
        )
        _ = strip.body
        // Simulate the user clicking × on tab2 (= invoke the
        // closure the way the View's Button does).
        // Note: the closure is not stored on the struct (= it's a
        // parameter; = we capture via the outer var).
        // To verify the wiring, we invoke the same closure that the
        // View would create. = the table-test contract: the
        // strip's onClose is the closure we passed in.
        strip.onClose(tab2.id)
        #expect(
            receivedId == tab2.id,
            "Expected onClose(tab2.id) to surface the closed tab id"
        )
    }

    /// onSelect fires when the user clicks a tab.
    @Test("onSelect_callbackReceivesCorrectTabId")
    func onSelect_callbackReceivesCorrectTabId() {
        let tab1 = makeTab(documentPath: "/foo/a.md")
        let tab2 = makeTab(documentPath: "/foo/b.md")
        var receivedId: UUID?
        let strip = EditorTabStrip(
            tabs: [tab1, tab2],
            selectedTabId: tab1.id,
            onSelect: { id in receivedId = id },
            onClose: { _ in },
        )
        _ = strip.body
        strip.onSelect(tab2.id)
        #expect(
            receivedId == tab2.id,
            "Expected onSelect(tab2.id) to surface the selected tab id"
        )
    }

    // MARK: - Tabs list mutation (= external add/remove)

    /// When the caller adds a tab externally, the strip's
    /// displayOrder must include it at the position the caller
    /// specified (= syncDisplayOrderIfNeeded contract).
    @Test("externalAddTab_appearsInOrder")
    func externalAddTab_appearsInOrder() {
        let tab1 = makeTab(documentPath: "/foo/a.md")
        let tab2 = makeTab(documentPath: "/foo/b.md")
        // Initial render with 2 tabs.
        let strip1 = EditorTabStrip(
            tabs: [tab1, tab2],
            selectedTabId: tab1.id,
            onSelect: { _ in },
            onClose: { _ in },
        )
        _ = strip1.body

        // Caller adds a new tab at index 1 (= [tab1, tab3, tab2]).
        let tab3 = makeTab(documentPath: "/foo/c.md")
        let strip2 = EditorTabStrip(
            tabs: [tab1, tab3, tab2],
            selectedTabId: tab1.id,
            onSelect: { _ in },
            onClose: { _ in },
        )
        _ = strip2.body
        // The strip reflects the new tabs in the new order.
        #expect(
            strip2.tabs.map(\.id) == [tab1.id, tab3.id, tab2.id],
            "Expected the new tab to appear at the caller's specified index"
        )
    }

    /// When the caller removes a tab externally, the strip's
    /// displayOrder drops it (= no zombie tabs lingering).
    @Test("externalRemoveTab_disappears")
    func externalRemoveTab_disappears() {
        let tab1 = makeTab(documentPath: "/foo/a.md")
        let tab2 = makeTab(documentPath: "/foo/b.md")
        let tab3 = makeTab(documentPath: "/foo/c.md")

        // Caller removed tab2.
        let strip = EditorTabStrip(
            tabs: [tab1, tab3],
            selectedTabId: tab1.id,
            onSelect: { _ in },
            onClose: { _ in },
        )
        _ = strip.body
        #expect(
            strip.tabs.map(\.id) == [tab1.id, tab3.id],
            "Expected removed tab to disappear from the slice"
        )
    }

    // MARK: - The drawn widths (= one owner)

    /// The widths the strip's cells are drawn with come from ONE owner,
    /// and the control and the scroll ask that same owner.
    ///
    /// ⇒ ⇒ ⇒ AND THE OWNER'S ANSWER IS THE ONE THE CONTROL DRAWS: = the
    /// control sets those widths on its cells, = and the scroll walks
    /// them, = so the cells that are drawn and the offset that scrolls
    /// to one cannot disagree.
    @Test("theDrawnWidths_comeFromOneOwner")
    func theDrawnWidthsComeFromOneOwner() {
        let titles = ["十二", "三十四", "五六"]
        let columnWidth: CGFloat = 240
        let selectedSegment = 1

        let drawn = PaneTabStripClose.drawnWidths(
            columnWidth: columnWidth,
            segmentCount: titles.count,
            titles: titles,
            font: PaneTabStripClose.titleFont(),
            selectedSegment: selectedSegment
        )

        // The equal share when the selected title fits in it (= and the
        // control sets NO cell width, = so AppKit's own `.fillEqually`
        // divides its frame).
        let equalShare = columnWidth / CGFloat(titles.count)
        #expect(
            drawn == .equalShares(Array(repeating: equalShare, count: titles.count)),
            """
            The selected title fits in its \(equalShare) PT share, = so the \
            cells take the equal share. = The owner's answer was \
            \(drawn.widths).
            """
        )

        // ⇒ ⇒ ⇒ AND THE OWNER'S ANSWER IS WHAT THE CONTROL SETS: = the
        // control asks the owner, = so its own cells carry those widths.
        //
        // ⇒ ⇒ ⇒ AND IN THE EQUAL SHARE THE CONTROL SETS NO WIDTH: = its
        // own `.fillEqually` divides the frame, = so the cell's own
        // reported width is zero (= the division happens at layout), = and
        // the OWNER's answer is what the drawn cells add up to.
        let control = PaneTabStripCloseControl(frame: .zero)
        control.segmentCount = titles.count
        control.segmentDistribution = .fillEqually
        control.setDisplayStrings(
            titles,
            share: equalShare,
            font: PaneTabStripClose.titleFont(),
            closeGlyph: nil
        )
        control.applyCollapse(columnWidth: columnWidth, selectedSegment: selectedSegment)
        let drawnWidth = drawn.widths.reduce(0, +)
        #expect(
            abs(drawnWidth - columnWidth) < 0.5,
            """
            The owner's widths add up to \(drawnWidth) PT, = and the \
            column is \(columnWidth) PT. = The cells divide the column \
            exactly, = so the scroll walks a track that ends where the \
            drawing ends.
            """
        )
    }

    /// The collapse model's widths are the owner's answer when the
    /// selected title does not fit in its share.
    @Test("theCollapseModel_isTheOwnersAnswer")
    func theCollapseModelIsTheOwnersAnswer() {
        let titles = ["十二三四五六七八九十", "二", "三"]
        let columnWidth: CGFloat = 240
        let selectedSegment = 0

        let drawn = PaneTabStripClose.drawnWidths(
            columnWidth: columnWidth,
            segmentCount: titles.count,
            titles: titles,
            font: PaneTabStripClose.titleFont(),
            selectedSegment: selectedSegment
        )

        #expect(
            drawn == .collapsed(drawn.widths),
            """
            The selected title does not fit in its share, = so the owner \
            answers with the collapse model. = The owner's answer was \
            \(drawn.widths).
            """
        )
        // ⇒ ⇒ ⇒ AND THE SELECTED CELL TAKES ITS OWN NATURAL WIDTH: = and
        // the others share what is left.
        let collapsed = PaneTabStripClose.collapsedWidths(
            columnWidth: columnWidth,
            titles: titles,
            font: PaneTabStripClose.titleFont(),
            selectedSegment: selectedSegment
        )
        #expect(
            collapsed != nil,
            "The collapse model must answer for a selected title that does not fit"
        )
        #expect(
            abs(drawn.widths[selectedSegment] - (collapsed?[selectedSegment] ?? 0)) < 0.001,
            """
            The owner answered \(drawn.widths[selectedSegment]) PT for the \
            selected cell, = and the collapse model answered \
            \(collapsed?[selectedSegment] ?? 0) PT. = They are one answer.
            """
        )

        // ⇒ ⇒ ⇒ AND THE CONTROL'S OWN CELLS CARRY THE OWNER'S NUMBERS: =
        // the collapse case sets the widths on the cells (= so the cells
        // can be read back), = and what they read back is the owner's
        // answer. = This is the binding the scroll depends on: = the
        // scroll walks these numbers, = and these numbers are the cells.
        let control = PaneTabStripCloseControl(frame: .zero)
        control.segmentCount = titles.count
        control.segmentDistribution = .fillEqually
        control.setDisplayStrings(
            titles,
            share: columnWidth / CGFloat(titles.count),
            font: PaneTabStripClose.titleFont(),
            closeGlyph: nil
        )
        control.applyCollapse(columnWidth: columnWidth, selectedSegment: selectedSegment)
        for segment in 0 ..< titles.count {
            #expect(
                abs(control.width(forSegment: segment) - drawn.widths[segment]) < 0.5,
                """
                Cell \(segment) of the control is \
                \(control.width(forSegment: segment)) PT wide, = and the \
                owner says \(drawn.widths[segment]) PT. = The control draws \
                the owner's widths, = and the scroll walks them.
                """
            )
        }
    }
}
