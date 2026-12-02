//
//  SidebarOutlineBridge.swift · Wenshu
//
//  The bridge between the app's state and Apple's outline view.
//
//  ⇒ ⇒ ⇒ THE BRIDGE IS ONE DIRECTION EACH WAY: = the app's state goes
//  IN (= the tree's rows, = the app's open rows, = the app's
//  selection), = and the outline's own events come OUT (= the row the
//  reader clicked, = the rows the reader opened). = ⇒ ⇒ ⇒ The bridge
//  does not hold state of its own (= the app's state is the truth), =
//  so a state change and a user action cannot disagree about which
//  row is open.
//
//  ⇒ ⇒ ⇒ A USER'S CLICK IS THE APP'S SELECTION: = the outline's
//  selected row is the app's selected row, = and the app's selected
//  row is the outline's selected row. = ⇒ ⇒ ⇒ The tree and the chat
//  zone therefore name the same book (= the chat zone's book and the
//  tree's book are one thing).
//

import AppKit
import SwiftUI

/// One row of the outline (= the outline's own item).
///
/// ⇒ ⇒ ⇒ THE ITEM IS AN OBJECT: = the outline matches an item by
/// identity (= `isEqual:`), = and a Swift value boxed into `Any` is
/// compared by its box, = so the outline could never find the row the
/// app named (= the selection and the reveal would find nothing). = ⇒
/// ⇒ ⇒ The item is a class that carries the row's own id, = and the
/// outline's own comparison finds it.
final class SidebarOutlineItem: NSObject {
    /// The row's own data.
    let node: SidebarNode

    /// The items under it.
    let children: [SidebarOutlineItem]

    init(node: SidebarNode, children: [SidebarOutlineItem]) {
        self.node = node
        self.children = children
        super.init()
    }

    /// The item for a row (= and the items under it).
    static func make(from node: SidebarNode) -> SidebarOutlineItem {
        SidebarOutlineItem(node: node, children: (node.children ?? []).map(make))
    }

    /// Two items are the same row when they carry the same row.
    override func isEqual(_ object: Any?) -> Bool {
        guard let other = object as? SidebarOutlineItem else { return false }
        return other.node.id == node.id
    }

    override var hash: Int {
        node.id.hashValue
    }
}

/// The outline view (= Apple's control, = with the reader's click
/// known).
///
/// ⇒ ⇒ ⇒ THE READER'S CLICK IS A CLICK: = a selection change is the
/// reader's only when the reader clicked (= the outline also selects
/// on its own, = when the rows are reloaded, = and that selection is
/// the outline's business, = not the reader's). = ⇒ ⇒ ⇒ The click is
/// the flag, = so only a click writes the app's selection back.
final class SidebarOutlineView: NSOutlineView {
    /// The reader is clicking (= a selection change now is the
    /// reader's).
    private(set) var isReaderInteracting = false

    /// Mark that the reader is clicking (= and that the selection
    /// change that follows is the reader's).
    func beginReaderInteraction() {
        isReaderInteracting = true
    }

    /// Forget the reader's click (= after its selection change was
    /// read).
    func endReaderInteraction() {
        isReaderInteracting = false
    }

    override func mouseDown(with event: NSEvent) {
        beginReaderInteraction()
        super.mouseDown(with: event)
    }
}

/// The sidebar's tree, drawn by Apple's outline view.
struct SidebarOutlineBridge: NSViewRepresentable {
    /// The tree's rows.
    let tree: SidebarTree

    /// The selected row (= the app's own selection).
    @Binding var selection: SidebarNode?

    /// The app's open rows (= the persisted ones).
    @Binding var openRows: Set<SidebarItem>

    /// The per-row actions (= the context menu's bag).
    let callbacks: SidebarRowCallbacks?

    /// The app's reveal request count (= the app counts its requests,
    /// = so the same request is not answered twice).
    let revealRequestCount: Int

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSScrollView()
        scroll.hasVerticalScroller = true
        scroll.drawsBackground = false
        context.coordinator.installOutline(in: scroll)
        return scroll
    }

    func updateNSView(_: NSScrollView, context: Context) {
        context.coordinator.callbacks = callbacks
        context.coordinator.selectionBinding = $selection
        context.coordinator.openRowsBinding = $openRows
        context.coordinator.apply(
            tree: tree,
            selection: selection,
            openRows: openRows,
            revealRequestCount: revealRequestCount
        )
    }

    /// The bridge's way back into the app (= the coordinator holds the
    /// app's bindings, = and writes them when the reader acts).
    @MainActor
    final class Coordinator: NSObject, NSOutlineViewDataSource, NSOutlineViewDelegate {
        /// The outline (= so the coordinator can act on it).
        private(set) var outline: NSOutlineView?

        /// The tree's items (= the outline's own items, = one per row).
        private var rootItems: [SidebarOutlineItem] = []

        /// The item every row, = so a row the app names is found (= the
        /// selection, = the reveal).
        private var items: [SidebarNode.ID: SidebarOutlineItem] = [:]

        /// Each item's parent (= the path to a row).
        private var parents: [SidebarNode.ID: SidebarOutlineItem] = [:]

        /// The tree's shape (= what the outline compares, = so a change
        /// below the top is a change to the drawing).
        private var drawnShape: [SidebarTree.Shape] = []

        /// The app's open rows.
        private var openRows: Set<SidebarItem> = []

        /// The per-row actions.
        var callbacks: SidebarRowCallbacks?

        /// The app's bindings (= written when the reader acts).
        var selectionBinding: Binding<SidebarNode?>?
        var openRowsBinding: Binding<Set<SidebarItem>>?

        /// The reveal count the coordinator last answered.
        private var lastRevealRequestCount = -1

        /// The app's own state is being applied (= the outline's events
        /// are not the reader's, = so they are not written back).
        private var isApplyingAppState = false

        // MARK: - The outline

        /// Build an outline and put it in the scroller.
        ///
        /// ⇒ ⇒ ⇒ THE OUTLINE IS APPLE'S: = the control draws the
        /// hierarchy, = the triangles, = the indentation, = and the
        /// selection (= and the app's row is hosted in its cells).
        func installOutline(in scroll: NSScrollView) {
            let outline = SidebarOutlineView()
            let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("sidebar.row"))
            column.title = "Item"
            outline.addTableColumn(column)
            outline.outlineTableColumn = column
            outline.dataSource = self
            outline.delegate = self
            outline.style = .sourceList
            outline.rowSizeStyle = .default
            outline.floatsGroupRows = false
            outline.allowsMultipleSelection = false
            scroll.documentView = outline
            self.outline = outline

            // ⇒ ⇒ ⇒ A SIDEBAR HAS NO COLUMN HEADING: = the outline
            // carries one column (= the rows), = and a heading over it
            // would name a column the reader never chose (= the sidebar
            // is not a table of columns). = ⇒ ⇒ ⇒ The header view goes
            // (= the framework's own way to remove it), = and it goes
            // AFTER the outline is in the scroller (= the scroller
            // installs a header of its own when it takes the outline,
            // = so a header removed before that is installed again).
            outline.headerView = nil
        }

        // MARK: - The app's state, in

        /// Give the outline the app's state.
        func apply(
            tree: SidebarTree,
            selection: SidebarNode?,
            openRows: Set<SidebarItem>,
            revealRequestCount: Int
        ) {
            guard let outline else { return }

            isApplyingAppState = true
            // ⇒ ⇒ ⇒ THE FLAG LIVES PAST THIS CALL: = a reload makes the
            // outline select on its own, = and that selection arrives
            // after the state was applied, = so the flag goes on the
            // next turn of the run loop (= the outline's own selection
            // is never the app's selection).
            DispatchQueue.main.async { [weak self] in
                self?.isApplyingAppState = false
            }

            // ⇒ ⇒ ⇒ THE DRAWING IS THE TREE'S SHAPE: = a change below
            // the top IS a change to the drawing (= the book that
            // appeared under the shelf is drawn, = and the book that
            // went is not drawn), = while a row's own identity still
            // does not carry its children (= the row under the user
            // survives).
            let treeChanged = drawnShape != tree.shape
            let rowsChanged = self.openRows != openRows
            rootItems = tree.nodes.map(SidebarOutlineItem.make)
            drawnShape = tree.shape
            self.openRows = openRows
            rebuildIndex()

            if treeChanged || rowsChanged {
                outline.reloadData()
                // ⇒ ⇒ ⇒ THE APP'S OPEN ROWS ARE THE OUTLINE'S OPEN
                // ROWS: = the app's set is the truth, = so a row the app
                // believes is open is an open row, = and a row the app
                // does not believe is open is a closed row.
                applyOpenRows(openRows)
            }

            // ⇒ ⇒ ⇒ THE APP'S SELECTION IS THE OUTLINE'S SELECTION: =
            // the chat zone's book and the tree's book are one thing, =
            // so the outline's selected row follows the app's selection.
            if let selection, let item = items[selection.id] {
                let row = outline.row(forItem: item)
                if row >= 0, outline.selectedRow != row {
                    outline.selectRowIndexes(IndexSet(integer: row), byExtendingSelection: false)
                }
            } else if outline.selectedRow >= 0 {
                outline.deselectAll(nil)
            }

            // ⇒ ⇒ ⇒ THE REVEAL IS THE APP'S REQUEST: = the app counts
            // its requests, = so the same request is not answered twice
            // (= a request that arrives with the tree (= the launch's
            // restored selection) opens the path once the tree is
            // there).
            if revealRequestCount != lastRevealRequestCount {
                lastRevealRequestCount = revealRequestCount
                if let selection, let item = items[selection.id] {
                    openPath(to: item)
                }
            }
        }

        /// Open the rows the app believes are open.
        private func applyOpenRows(_ openRows: Set<SidebarItem>) {
            for item in items.values {
                guard let key = item.node.expansionKey, openRows.contains(key) else { continue }
                openPath(to: item)
            }
        }

        /// Open the path to a row (= the row, = and every row above it).
        ///
        /// ⇒ ⇒ ⇒ THE ANCESTORS OPEN FIRST: = a row under a closed row
        /// is not a row of the outline (= the outline has no row for
        /// it), = so the path opens from the top.
        private func openPath(to item: SidebarOutlineItem) {
            guard let outline else { return }
            for ancestor in path(to: item) {
                outline.expandItem(ancestor, expandChildren: false)
            }
        }

        /// The path from the root to a row.
        private func path(to item: SidebarOutlineItem) -> [SidebarOutlineItem] {
            var path: [SidebarOutlineItem] = [item]
            var current = item
            while let parent = parents[current.node.id] {
                path.insert(parent, at: 0)
                current = parent
            }
            return path
        }

        /// Index the items (= every row, = and each row's parent).
        private func rebuildIndex() {
            var items: [SidebarNode.ID: SidebarOutlineItem] = [:]
            var parents: [SidebarNode.ID: SidebarOutlineItem] = [:]
            func walk(_ list: [SidebarOutlineItem], parent: SidebarOutlineItem?) {
                for item in list {
                    items[item.node.id] = item
                    if let parent {
                        parents[item.node.id] = parent
                    }
                    walk(item.children, parent: item)
                }
            }
            walk(rootItems, parent: nil)
            self.items = items
            self.parents = parents
        }

        // MARK: - NSOutlineViewDataSource

        func outlineView(_: NSOutlineView, numberOfChildrenOfItem item: Any?) -> Int {
            guard let item = item as? SidebarOutlineItem else { return rootItems.count }
            return item.children.count
        }

        func outlineView(_: NSOutlineView, child index: Int, ofItem item: Any?) -> Any {
            guard let item = item as? SidebarOutlineItem else { return rootItems[index] }
            return item.children[index]
        }

        func outlineView(_: NSOutlineView, isItemExpandable item: Any) -> Bool {
            guard let item = item as? SidebarOutlineItem else { return false }
            return !item.children.isEmpty
        }

        // MARK: - NSOutlineViewDelegate

        /// The row's cell (= the app's own row, = hosted).
        func outlineView(
            _ outlineView: NSOutlineView,
            viewFor _: NSTableColumn?,
            item: Any
        ) -> NSView? {
            guard let item = item as? SidebarOutlineItem else { return nil }
            let identifier = NSUserInterfaceItemIdentifier("sidebar.cell")
            let cell = (outlineView.makeView(withIdentifier: identifier, owner: self) as? SidebarOutlineRowCell)
                ?? {
                    let made = SidebarOutlineRowCell()
                    made.identifier = identifier
                    return made
                }()
            cell.configure(with: item.node, callbacks: callbacks)
            return cell
        }

        /// A row was picked (= the app's selection).
        ///
        /// ⇒ ⇒ ⇒ THE READER'S CLICK IS THE APP'S SELECTION: = the tree's
        /// row and the chat zone's book are one thing, = so a click on
        /// the tree's row is the app's selection (= and the app's
        /// selection moves the tree's row).
        func outlineViewSelectionDidChange(_: Notification) {
            guard !isApplyingAppState else { return }
            // ⇒ ⇒ ⇒ ONLY THE READER'S CLICK WRITES THE APP'S
            // SELECTION: = the outline also selects on its own, = when
            // the rows are reloaded, = and that selection keeps the
            // INDEX, = not the row (= the row under that index is
            // another row, = and the app's selection jumps to it). = ⇒
            // ⇒ ⇒ So a selection the reader did not make is the
            // outline's own, = and the app's selection is the app's.
            guard let outline = outline as? SidebarOutlineView, outline.isReaderInteracting else { return }
            outline.endReaderInteraction()
            guard outline.selectedRow >= 0 else { return }
            let item = outline.item(atRow: outline.selectedRow) as? SidebarOutlineItem
            guard let selectionBinding else { return }
            selectionBinding.wrappedValue = item?.node
        }

        /// A row was opened or closed (= the app's open rows).
        ///
        /// ⇒ ⇒ ⇒ THE OUTLINE'S OPEN ROWS ARE THE APP'S OPEN ROWS: = the
        /// reader opened a row, = so the app's set says so (= and the
        /// set is persisted, = so the row is open on the next launch
        /// too).
        func outlineViewItemDidExpand(_: Notification) {
            guard !isApplyingAppState else { return }
            publishOpenRows()
        }

        func outlineViewItemDidCollapse(_: Notification) {
            guard !isApplyingAppState else { return }
            publishOpenRows()
        }

        /// Write the outline's open rows into the app's set.
        private func publishOpenRows() {
            guard let outline, let openRowsBinding else { return }
            var keys: Set<SidebarItem> = []
            for row in 0 ..< outline.numberOfRows {
                let item = outline.item(atRow: row)
                guard outline.isItemExpanded(item) else { continue }
                guard let item = item as? SidebarOutlineItem, let key = item.node.expansionKey else { continue }
                keys.insert(key)
            }
            openRowsBinding.wrappedValue = keys
        }
    }
}
