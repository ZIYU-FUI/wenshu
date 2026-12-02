//
//  OutlineBridgeProbe.swift · Wenshu
//
//  A PROBE (= not product code): = it hosts Apple's own outline view
//  (= `NSOutlineView`, = the control the HIG names for a macOS
//  hierarchical list) over a small tree, = and answers the four
//  questions the sidebar's rewrite has to answer:
//
//    1. Does the outline draw a child UNDER its parent (= and NOT as a
//       row of its own)?
//    2. Can the app open a path to a row (= `expandItem`)? = the
//       reveal.
//    3. Can the app store the open rows and read them back (= the
//       persisted expansion)?
//    4. Does a click on a row carry that row's identity (= the
//       selection)?
//
//  Method: the view is hosted in an `NSWindow` at (-20000, -20000) (=
//  offscreen, = so the operator's screen is never taken), = and the
//  reading is the outline's own rows (= `numberOfRows`, = `levelOfRow`,
//  = `isItemExpanded`).
//
//  Usage:
//    swift Tools/wenshu-devtool/probes/outline_bridge_probe.swift
//

import AppKit
import Foundation

// MARK: - The tree (= the probe's own)

/// One row of the probe's tree.
private final class ProbeItem: NSObject {
    let title: String
    let children: [ProbeItem]
    weak var parent: ProbeItem?

    init(title: String, children: [ProbeItem] = []) {
        self.title = title
        self.children = children
        super.init()
        for child in children {
            child.parent = self
        }
    }

    /// The path from the root to this row (= the reveal's path).
    var path: [ProbeItem] {
        var path: [ProbeItem] = [self]
        var current = self
        while let parent = current.parent {
            path.insert(parent, at: 0)
            current = parent
        }
        return path
    }
}

/// The data source (= the outline's own contract).
private final class ProbeDataSource: NSObject, NSOutlineViewDataSource {
    let roots: [ProbeItem]

    init(roots: [ProbeItem]) {
        self.roots = roots
    }

    func outlineView(_: NSOutlineView, numberOfChildrenOfItem item: Any?) -> Int {
        (item as? ProbeItem)?.children.count ?? roots.count
    }

    func outlineView(_: NSOutlineView, child index: Int, ofItem item: Any?) -> Any {
        if let item = item as? ProbeItem {
            return item.children[index]
        }
        return roots[index]
    }

    func outlineView(_: NSOutlineView, isItemExpandable item: Any) -> Bool {
        !((item as? ProbeItem)?.children.isEmpty ?? true)
    }

    func outlineView(_: NSOutlineView, objectValueFor _: NSTableColumn?, byItem item: Any?) -> Any? {
        (item as? ProbeItem)?.title
    }

    // The persistence pair (= the header's own requirement for
    // autosaveExpandedItems: = the app says what an item IS, = and
    // AppKit stores the open rows under the outline's autosave name).
    func outlineView(_: NSOutlineView, persistentObjectForItem item: Any?) -> Any? {
        (item as? ProbeItem)?.title
    }

    func outlineView(_: NSOutlineView, itemForPersistentObject object: Any) -> Any? {
        guard let title = object as? String else { return nil }
        return allItems.first { $0.title == title }
    }

    var allItems: [ProbeItem] {
        var flat: [ProbeItem] = []
        func walk(_ items: [ProbeItem]) {
            for item in items {
                flat.append(item)
                walk(item.children)
            }
        }
        walk(roots)
        return flat
    }
}

// MARK: - The run

@MainActor
func runProbe() -> Int32 {
    let application = NSApplication.shared
    application.setActivationPolicy(.accessory)

    // The tree (= three levels, = the shape the sidebar's tree has).
    let world = ProbeItem(title: "Worldview")
    let characters = ProbeItem(title: "Characters")
    let book = ProbeItem(title: "Book", children: [world, characters])
    let shelf = ProbeItem(title: "Shelf", children: [book])

    let outline = NSOutlineView(frame: NSRect(x: 0, y: 0, width: 260, height: 400))
    let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("title"))
    column.title = "Title"
    outline.addTableColumn(column)
    outline.outlineTableColumn = column
    let dataSource = ProbeDataSource(roots: [shelf])
    outline.dataSource = dataSource
    outline.autosaveName = "wenshu.probe.outline"
    outline.autosaveExpandedItems = true

    let window = NSWindow(
        contentRect: NSRect(x: 0, y: 0, width: 260, height: 400),
        styleMask: [.titled],
        backing: .buffered,
        defer: false
    )
    window.setFrameOrigin(NSPoint(x: -20000, y: -20000))
    let scroll = NSScrollView(frame: window.contentView!.bounds)
    scroll.documentView = outline
    scroll.hasVerticalScroller = true
    window.contentView = scroll
    window.makeKeyAndOrderFront(nil)
    RunLoop.current.run(until: Date().addingTimeInterval(0.4))

    // 1. The rows the outline draws (= and their levels).
    print("PROBE rows_closed=\(outline.numberOfRows)")
    for row in 0 ..< outline.numberOfRows {
        print("PROBE   row=\(row) level=\(outline.level(forRow: row)) item=\((outline.item(atRow: row) as? ProbeItem)?.title ?? "?")")
    }

    // 2. The reveal (= the app opens the path to a row). = The path's
    // ancestors open FIRST (= a row that is not under an open row is
    // not a row of the outline yet, = so the path opens from the top).
    for ancestor in book.path.dropLast() {
        outline.expandItem(ancestor, expandChildren: false)
    }
    outline.expandItem(book, expandChildren: false)
    RunLoop.current.run(until: Date().addingTimeInterval(0.3))
    print("PROBE rows_after_expand_book=\(outline.numberOfRows)")
    for row in 0 ..< outline.numberOfRows {
        print("PROBE   row=\(row) level=\(outline.level(forRow: row)) item=\((outline.item(atRow: row) as? ProbeItem)?.title ?? "?") expanded=\(outline.isItemExpanded(outline.item(atRow: row)))")
    }

    // 3. The persisted expansion (= the app stores the open rows).
    print("PROBE autosave_name=\(outline.autosaveName ?? "nil") autosave_expanded=\(outline.autosaveExpandedItems)")
    print("PROBE is_book_expanded=\(outline.isItemExpanded(book)) is_shelf_expanded=\(outline.isItemExpanded(shelf))")
    let stored = UserDefaults.standard.dictionary(forKey: "NSOutlineView Autosave Expanded Items wenshu.probe.outline")
    print("PROBE stored_expansion=\(stored.map { String(describing: $0) } ?? "nil")")

    // 4. The selection (= a click carries the row's identity).
    let rowOfBook = (0 ..< outline.numberOfRows).first { (outline.item(atRow: $0) as? ProbeItem) === book }
    if let rowOfBook {
        outline.selectRowIndexes(IndexSet(integer: rowOfBook), byExtendingSelection: false)
        RunLoop.current.run(until: Date().addingTimeInterval(0.2))
        print("PROBE selected_row=\(outline.selectedRow) selected_title=\((outline.item(atRow: outline.selectedRow) as? ProbeItem)?.title ?? "?")")
    } else {
        print("PROBE selected_row=NOT_FOUND")
    }

    // 5. The persistence (= the app's own store, = the same shape the
    // sidebar's own store holds: = the open rows by their own key).
    let openTitles = (0 ..< outline.numberOfRows)
        .filter { outline.isItemExpanded(outline.item(atRow: $0)) }
        .compactMap { (outline.item(atRow: $0) as? ProbeItem)?.title }
    print("PROBE open_rows_by_key=\(openTitles.sorted())")

    window.orderOut(nil)
    return 0
}

MainActor.assumeIsolated {
    exit(runProbe())
}
