// Sources/WenshuApp/Features/Editor/Store/EditorTabStrip.swift … (= 27 rationale lines
// collapsed; = A112 docblock collapse per §1.8) SwiftUI diffing).
import SwiftUI

/// Safari-style multi-tab strip for the editor zone.
@MainActor
struct EditorTabStrip: View {
    /// / The tabs to render, in display order (= `openTabs` array order in
    /// … (= 1 rationale lines collapsed; = A112 docblock collapse per §1.8)
    let tabs: [EditorTab]

    /// / Currently active tab id (= drives the accent-tinted + bottom-
    /// border … (= 1 rationale lines collapsed; = A112 docblock collapse
    /// per §1.8) / hide the entire strip in that case).
    let selectedTabId: UUID?

    /// Fired when the user picks a different tab. Caller writes this back
    /// to `AppState.activeTabId`.
    let onSelect: (UUID) -> Void

    /// / Fired when the user clicks the close X. Caller routes through … (=
    /// 1 rationale lines collapsed; = A112 docblock collapse per §1.8) /
    /// confirmation alert in one place).
    let onClose: (UUID) -> Void

    /// / live column width (= the editor column's current width; = updated
    /// by … (= 7 rationale lines collapsed; = A112 docblock collapse per
    /// §1.8) / behavior).
    @State private var columnWidth: CGFloat = 0

    /// Horizontal scroll offset of the strip, in points (= the left edge of
    /// the first visible segment).
    @State private var scrollPosition = ScrollPosition(idType: CGFloat.self, x: 0)

    /// Stable value standing for "no tab is active". It never matches a tab
    /// id, and it does not change between reads.
    ///
    /// When the bound value names no segment (= this sentinel, or a closed
    /// document's id), the segmented control shows NO selection:
    /// `LabelSegmentedControl.selectedSegmentIndex(for:in:)` returns -1 (=
    /// AppKit's own "no segment is selected") and the control writes it, so
    /// the drawn selection can never name a DIFFERENT value than the bound
    /// one.
    static let noSelectionSentinel = UUID(uuidString: "00000000-0000-0000-0000-000000000000")!

    var body: some View {
        // RATIONALE: per product convention SwiftUI macOS 27 + the Safari … (= 20
        // rationale lines collapsed; = A112 docblock collapse per §1.8)
        // shift; = the caller's responsibility, not this view's.
        //
        // ⇒ ⇒ ⇒ AND THE TITLES ARE COMPUTED ONCE PER BODY PASS: = the
        // cells' labels, = the width model, = and the scroll all read this
        // one list, = and the list is the CALLER'S order (= the strip keeps
        // no second copy of it).
        stripContent(titles: tabs.map { EditorTab.displayTitle($0) })
    }

    /// / The actual tab strip (= ScrollView of tabs + empty-state +
    /// button). … (= 5 rationale lines collapsed; = A112 docblock collapse
    /// per §1.8) / tabs would).
    ///
    /// - Parameter titles: the tabs' titles (= the cells' own labels, = and
    ///   the width model's own input), = computed once by the caller of
    ///   this function.
    private func stripContent(titles: [String]) -> some View {
        // RATIONALE: the strip body is a VStack (= tab-pill … (= 7
        // rationale lines collapsed; = A112 docblock collapse per §1.8)
        // strip's bottom 1 PT).
        VStack(spacing: 0) {
            let control = LabelSegmentedControl(
                selection: Binding(
                    // A stable sentinel for "no tab is active" (= a tab was
                    // closed while another was selected). A fresh UUID per
                    // read could never match a label, and the random value
                    // also changed on every read, so the control's selected
                    // segment never settled.
                    get: { selectedTabId ?? Self.noSelectionSentinel },
                    set: { newId in onSelect(newId) }
                ),
                // ⇒ ⇒ ⇒ AND THE CELLS ARE THE CALLER'S ARRAY: = the
                // caller's order IS the drawn order, = so the strip keeps
                // no copy of it to keep in step.
                labels: tabs.map(\.id),
                displayStrings: titles,
                iconStyle: .paneTab,
                // ⇒ ⇒ ⇒ The Safari-style X: = the one that closes the tab
                // it sits in. = The strip owns the mapping (= the segment
                // index is an index into the DRAWN CELLS, = and the drawn
                // cells are the caller's array), = so the caller still
                // closes a TAB ID and never a segment index.
                onCloseSegment: { segmentIndex in
                    guard tabs.indices.contains(segmentIndex) else { return }
                    onClose(tabs[segmentIndex].id)
                },
                // ⇒ ⇒ ⇒ The right-click menu closes every editor tab, = so a writer
                // never has to switch to a tab first to close it, = and
                // the menu's close is the X's own close (= the same
                // callback, = the same tab).
                showsContextMenu: true,
                // The strip divides the column it was given: every tab
                // takes one equal share of the measured column width, so
                // the strip's total width tracks the column the writer
                // dragged instead of the number of open documents.
                //
                // The region is what the control's frame is PINNED to (=
                // `LabelSegmentedControl.sizeThatFits`), = and AppKit's
                // `.fillEqually` then divides that frame exactly, at any
                // tab count, with no per-cell minimum. A zero width means
                // the column has not been measured yet, so the strip takes
                // its own fitting width until the first measurement lands.
                regionWidth: columnWidth,
                // The segments carry the open documents' TITLES, so the
                // role must be `.valueSelection`. The `.tabs` role draws
                // the selected segment as a dark inset and leaves its label
                // unpainted, which put the active document's name behind a
                // blank dark capsule.
                role: .valueSelection,
                // The strip's drawn capsule takes its height from the
                // segmented control the left and right columns already use
                // (= `.small`), = so all four columns' top bands draw the
                // same capsule height.
                controlSize: .small
            )
            // A horizontal scroll container clips the strip to the column,
            // so a control that has not been measured yet (= it still
            // carries its own fitting width) can never paint over the panel
            // next door. The strip itself never overflows: the control's
            // frame is pinned to the column's width (= see the
            // `regionWidth` above), = and AppKit's `.fillEqually` then
            // divides that frame, = so the container has nothing to scroll.
            // It stays because it is the canonical macOS tab-bar shape and
            // because it is the strip's clip.
            ScrollView(.horizontal) {
                control
                    // The control keeps its own height (= the `.small`
                    // capsule's 20 PT), = the same way the sidebar's and
                    // the inspector's switchers keep theirs: AppKit draws
                    // the capsule to fill the control's height, = so a
                    // control stretched to the band row's height would draw
                    // a full-height pill with no air.
                    .fixedSize(horizontal: false, vertical: true)
            }
            // Apple's own tab bars scroll the overflow without an
            // indicator, and a floating scroll bar is the one part of this
            // strip that is not a document name. Only the drawing goes: the
            // container still scrolls and still clips.
            .scrollIndicators(.hidden, axes: .horizontal)
            .scrollPosition($scrollPosition)
            // Keep the selected tab on screen. Without this a tab that has
            // scrolled past the column's edge can still be selected but
            // never seen.
            .onChange(of: selectedTabId) { _, _ in
                revealSelectedTab(titles: titles)
            }
        }
        // RATIONALE: the tab pills … (= 25 rationale lines collapsed; =
        // A112 docblock collapse per §1.8) right).
        .frame(maxWidth: .infinity, alignment: .leading)
        // capture … (= 30 rationale lines collapsed; = A112 docblock
        // collapse per §1.8) `columnWidth`).
        .onGeometryChange(for: CGFloat.self) { proxy in
            proxy.size.width
        } action: { newWidth in
            columnWidth = newWidth
        }
        // RATIONALE: the strip's background is `Color.clear` (= a … (= 10
        // rationale lines collapsed; = A112 docblock collapse per §1.8)
        // anchor, not the Liquid Glass material).
        .background(Color.clear)
        // RATIONALE: the strip's frame height = `paneTabHotArea` … (= 10
        // rationale lines collapsed; = A112 docblock collapse per §1.8)
        // Apple-canonical inset).
        //
        // The band's height is the column's other bands' height (= the
        // sidebar's, the assets column's and the inspector's band row), =
        // so this strip's bottom edge is the same y as theirs, = and the
        // strip's drawn capsule (= the `.small` control above) takes its
        // height from the same segmented control those columns use.
        .frame(height: DesignTokens.paneTabHotArea)
        // The strip closes its band with the SHARED hairline (= the same
        // mark the sidebar's, the assets column's and the inspector
        // column's bands close theirs with), = so the strip reads as a
        // chrome band above the editor body and not as the top of one
        // undifferentiated plane.
        //
        // The hairline rides the band's HEIGHT frame, = so it lands on the
        // band's bottom edge (= the same edge the other columns' hairlines
        // land on), = and it is an OVERLAY (= not a row of its own), = so
        // it costs the band no height and the capsule's own line does not
        // move.
        .bandBottomHairline()
    }

    /// Scroll the strip so the selected tab is inside the column.
    ///
    /// The offset is derived from the widths the control DRAWS, = so the
    /// scroll lands ON the tab rather than near it. Scrolling by the
    /// smallest amount that brings the tab into view keeps the neighbouring
    /// tabs where the writer left them.
    ///
    /// - Parameter titles: the tabs' titles (= the width model's own
    ///   input), = the same list the cells were drawn with.
    private func revealSelectedTab(titles: [String]) {
        // ⇒ ⇒ ⇒ AND THE INDEX AND THE COUNT COME FROM THE SAME ARRAY THE
        // CELLS ARE DRAWN FROM: = the caller's, = so the scroll's basis
        // and the drawn cells cannot disagree.
        guard let selectedTabId,
              let index = tabs.firstIndex(where: { $0.id == selectedTabId }),
              columnWidth > 0
        else { return }

        // ⇒ ⇒ ⇒ AND THE SCROLL WALKS THE DRAWN WIDTHS: = the owner names
        // the widths a strip draws, = so the control's cells and this
        // scroll's arithmetic are the same numbers.
        let widths = PaneTabStripClose.drawnWidths(
            columnWidth: columnWidth,
            segmentCount: tabs.count,
            titles: titles,
            font: PaneTabStripClose.titleFont(),
            selectedSegment: index
        ).widths
        guard index < widths.count else { return }
        let tabLeft = widths[0 ..< index].reduce(0, +)
        let tabRight = tabLeft + widths[index]
        let visibleWidth = columnWidth
        guard tabRight > columnWidth || tabLeft < 0 else { return }

        let offset = tabRight > columnWidth ? tabRight - visibleWidth : tabLeft
        let maxOffset = max(0, widths.reduce(0, +) - visibleWidth)
        scrollPosition = ScrollPosition(
            idType: CGFloat.self,
            x: max(0, min(offset, maxOffset))
        )
    }

    // / Render a single tab (= title label + close X). RATIONALE: the close
    // X is … (= 13 rationale lines collapsed; = A112 docblock collapse per
    // §1.8) / used by Safari / Finder / Mail for list-row close buttons.
}
