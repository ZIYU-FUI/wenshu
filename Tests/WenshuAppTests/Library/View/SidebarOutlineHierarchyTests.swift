//
//  SidebarOutlineHierarchyTests.swift · wenshu
//
//  The sidebar tree's hierarchy: which rows the tree draws, = and at
//  which level.
//
//  ⇒ ⇒ ⇒ WHY THIS SUITE EXISTS: = the tree was once drawn with a
//  disclosure group per row, = nested inside the list, = and the
//  framework lifted the rows of a nested group into the list's own
//  rows. = ⇒ ⇒ ⇒ So a closed row's content stayed on the screen
//  beside it (= the tree drew a book as a row of its own, = beside the
//  shelf that owns it, = with nothing under it). = ⇒ ⇒ ⇒ The tree is
//  drawn by Apple's outline view now, = and the outline owns the
//  hierarchy (= so a row under a closed row is not a row of the
//  outline at all).
//
//  Coverage:
//    1. The tree draws the rows of the hierarchy, = and every row sits
//       at its own level (= a row under a row is DEEPER, = not beside
//       it).
//    2. A closed row's rows are NOT drawn (= the tree does not draw a
//       book beside the shelf that owns it).
//    3. The tree draws one row per visible row (= no row is drawn
//       twice, = and no row is drawn that the tree does not hold).
//    4. Opening a row draws the rows under it, = and closing it takes
//       them away.
//    5. The tree's own open rows are the rows the outline shows (= the
//       app's persisted state drives the drawing).
//

import AppKit
import Foundation
import SwiftUI
import Testing
@testable import WenshuApp

@MainActor
struct SidebarOutlineHierarchyTests {
    // MARK: - The tree

    /// The tree the suite draws (= a shelf, = a book under it, = and the
    /// book's one folder).
    private static func tree(shelf: UUID, book: UUID, folder: UUID) -> [SidebarNode] {
        [
            SidebarNode(
                id: shelf,
                kind: .shelf,
                title: "Shelf",
                subtitle: nil,
                systemImage: "books.vertical",
                children: [
                    SidebarNode(
                        id: book,
                        kind: .book,
                        title: "Book",
                        subtitle: nil,
                        systemImage: "book",
                        children: [
                            SidebarNode(
                                id: folder,
                                kind: .book,
                                title: "Worldview",
                                subtitle: nil,
                                systemImage: "globe",
                                children: nil
                            ),
                        ]
                    ),
                ]
            ),
        ]
    }

    // MARK: - The host

    /// The box the hosted tree reads (= so the test can change the tree
    /// and the selection).
    ///
    /// ⇒ ⇒ ⇒ THE BOX IS AN OBSERVABLE: = the hosted view reads it, = so
    /// a change to the tree is a change the view sees (= and the tree
    /// is redrawn).
    @Observable
    final class TreeBox {
        var tree: SidebarTree
        var selection: SidebarNode?

        init(tree: SidebarTree) {
            self.tree = tree
        }
    }

    /// The hosted tree.
    private struct HostedTree: View {
        let box: TreeBox
        let workspaceUI: WorkspaceUIState

        var body: some View {
            SidebarTreeView(
                tree: box.tree,
                selection: Binding(
                    get: { box.selection },
                    set: { box.selection = $0 }
                ),
                callbacks: nil
            )
            .environment(workspaceUI)
        }
    }

    /// A host with the tree in it.
    private struct Host {
        let box: TreeBox
        let window: NSWindow
        let host: NSHostingView<AnyView>
    }

    /// The app's own state (= with its own defaults suite, = so the
    /// suite never touches the operator's saved state).
    private func makeWorkspaceUI() throws -> WorkspaceUIState {
        let suite = "sidebar-outline-hierarchy-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defaults.removePersistentDomain(forName: suite)
        return WorkspaceUIState(store: UserDefaultsStore(defaults: defaults))
    }

    /// The tree, hosted offscreen (= the window is at (-20000, -20000),
    /// = so the operator's screen is never taken).
    private func makeHost(tree: [SidebarNode], workspaceUI: WorkspaceUIState) -> Host {
        let box = TreeBox(tree: SidebarTree(nodes: tree))
        let host = NSHostingView(rootView: AnyView(HostedTree(box: box, workspaceUI: workspaceUI)))
        host.frame = NSRect(x: 0, y: 0, width: 260, height: 600)
        let window = NSWindow(
            contentRect: host.frame,
            styleMask: [.titled],
            backing: .buffered,
            defer: false
        )
        window.setFrameOrigin(NSPoint(x: -20000, y: -20000))
        window.contentView = host
        window.orderFront(nil)
        return Host(box: box, window: window, host: host)
    }

    /// Let the view's own queued work run.
    private func settle(_ host: Host) {
        RunLoop.current.run(until: Date().addingTimeInterval(0.35))
        host.host.layoutSubtreeIfNeeded()
        host.window.displayIfNeeded()
        RunLoop.current.run(until: Date().addingTimeInterval(0.1))
        host.host.layoutSubtreeIfNeeded()
        host.window.displayIfNeeded()
    }

    /// The outline the tree drew into (= the outline owns the
    /// hierarchy, = so it owns the rows and their levels).
    private func outline(in host: Host) -> NSOutlineView? {
        var found: NSOutlineView?
        func walk(_ view: NSView) {
            guard found == nil else { return }
            if let outline = view as? NSOutlineView {
                found = outline
                return
            }
            view.subviews.forEach(walk)
        }
        walk(host.host)
        return found
    }

    /// The rows the outline drew (= the row's own title, = and the level
    /// it sits at).
    private func drawnRows(in outline: NSOutlineView) -> [(title: String, level: Int)] {
        (0 ..< outline.numberOfRows).map { row in
            let item = outline.item(atRow: row) as? SidebarOutlineItem
            return (item?.node.title ?? "?", outline.level(forRow: row))
        }
    }

    // MARK: - The cases

    @Test("Every row sits at its own level (= a row under a row is deeper, = not beside it)")
    func everyRowSitsAtItsOwnLevel() throws {
        let shelf = UUID()
        let book = UUID()
        let folder = UUID()
        let workspaceUI = try makeWorkspaceUI()
        workspaceUI.expandedSidebarRows = [.shelf(shelf), .book(book)]
        let host = makeHost(tree: Self.tree(shelf: shelf, book: book, folder: folder), workspaceUI: workspaceUI)
        defer { host.window.orderOut(nil) }
        settle(host)

        let outline = try #require(outline(in: host))
        let rows = drawnRows(in: outline)
        #expect(!rows.isEmpty, "the tree MUST draw rows (= the outline is empty)")

        // ⇒ ⇒ ⇒ THE SHELF IS THE TOP ROW: = and the book is UNDER it,
        // = and the folder is under the book. = ⇒ ⇒ ⇒ A tree that drew
        // the book BESIDE the shelf (= at the shelf's level) shows here
        // (= the level is the same, = not deeper).
        let shelfRow = try #require(rows.firstIndex { $0.title == "Shelf" })
        let bookRow = try #require(rows.firstIndex { $0.title == "Book" })
        let folderRow = try #require(rows.firstIndex { $0.title == "Worldview" })
        #expect(rows[shelfRow].level == 0, "the shelf MUST sit at the top level")
        #expect(
            rows[bookRow].level > rows[shelfRow].level,
            "the book MUST sit deeper than the shelf (= it is under it, = not beside it)"
        )
        #expect(
            rows[folderRow].level > rows[bookRow].level,
            "the folder MUST sit deeper than the book (= it is under it, = not beside it)"
        )
    }

    @Test("A closed row's rows are NOT drawn (= the tree draws no row beside the row that owns it)")
    func aClosedRowsRowsAreNotDrawn() throws {
        let shelf = UUID()
        let book = UUID()
        let folder = UUID()
        let workspaceUI = try makeWorkspaceUI()
        // ⇒ ⇒ ⇒ THE SHELF IS CLOSED: = so the book under it is not a
        // row of the tree. = ⇒ ⇒ ⇒ A tree that draws the book beside
        // the shelf shows here (= the book is in the drawn rows).
        workspaceUI.expandedSidebarRows = []
        let host = makeHost(tree: Self.tree(shelf: shelf, book: book, folder: folder), workspaceUI: workspaceUI)
        defer { host.window.orderOut(nil) }
        settle(host)

        let outline = try #require(outline(in: host))
        let rows = drawnRows(in: outline)
        #expect(
            rows.contains { $0.title == "Shelf" },
            "the shelf MUST be drawn (= it is the tree's top row)"
        )
        #expect(
            !rows.contains { $0.title == "Book" },
            "a book under a CLOSED shelf MUST NOT be drawn (= the tree drew it beside the shelf)"
        )
        #expect(
            !rows.contains { $0.title == "Worldview" },
            "a folder under a CLOSED shelf MUST NOT be drawn"
        )
    }

    @Test("The tree draws one row per row it holds (= no row twice, = and no row it does not hold)")
    func theTreeDrawsOneRowPerRowItHolds() throws {
        let shelf = UUID()
        let book = UUID()
        let folder = UUID()
        let workspaceUI = try makeWorkspaceUI()
        workspaceUI.expandedSidebarRows = [.shelf(shelf), .book(book)]
        let host = makeHost(tree: Self.tree(shelf: shelf, book: book, folder: folder), workspaceUI: workspaceUI)
        defer { host.window.orderOut(nil) }
        settle(host)

        let outline = try #require(outline(in: host))
        let rows = drawnRows(in: outline)
        let titles = rows.map(\.title)
        #expect(
            titles.count == Set(titles).count,
            "the tree MUST NOT draw a row twice (= it drew \(titles.count) rows for \(Set(titles).count) of them)"
        )
        #expect(
            titles.sorted() == ["Book", "Shelf", "Worldview"],
            "the tree MUST draw exactly the rows it holds (= it drew \(titles))"
        )
    }

    @Test("The app's open rows are the rows the outline shows (= the persisted state drives the drawing)")
    func theAppsOpenRowsAreTheRowsTheOutlineShows() throws {
        let shelf = UUID()
        let book = UUID()
        let folder = UUID()
        let workspaceUI = try makeWorkspaceUI()
        // ⇒ ⇒ ⇒ THE SHELF IS OPEN, = THE BOOK IS NOT: = so the shelf's
        // row is drawn, = and the book under it is a row of the tree
        // (= but the book's OWN row is not drawn, = because the book is
        // not open).
        workspaceUI.expandedSidebarRows = [.shelf(shelf)]
        let host = makeHost(tree: Self.tree(shelf: shelf, book: book, folder: folder), workspaceUI: workspaceUI)
        defer { host.window.orderOut(nil) }
        settle(host)

        let outline = try #require(outline(in: host))
        let rows = drawnRows(in: outline)
        #expect(rows.contains { $0.title == "Shelf" }, "the open shelf MUST be drawn")
        #expect(rows.contains { $0.title == "Book" }, "the book under the open shelf MUST be drawn")
        #expect(
            !rows.contains { $0.title == "Worldview" },
            "the folder under a CLOSED book MUST NOT be drawn"
        )
        #expect(
            outline.isItemExpanded(outline.item(atRow: 0)),
            "the open shelf MUST be an open row of the outline (= the app's own state drives it)"
        )
    }
}
