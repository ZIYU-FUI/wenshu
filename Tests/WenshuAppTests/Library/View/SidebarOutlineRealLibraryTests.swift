//
//  SidebarOutlineRealLibraryTests.swift · Wenshu
//
//  The tree over the operator's own library shape, = with the
//  operator's own open rows.
//
//  ⇒ ⇒ ⇒ WHY THIS SUITE HOLDS THE REAL SHAPE: = the complaint was a
//  row beside the row that owns it (= a book drawn at the top level, =
//  beside the shelf that owns it). = ⇒ ⇒ ⇒ The shape that produces it
//  is the operator's own (= a shelf, = a book under it, = the book's
//  folders), = and the open rows that produce it are the operator's
//  own (= the book is open, = and the shelf above it is not). = ⇒ ⇒ ⇒
//  So the case holds THAT shape and THAT set, = because any other
//  shape would be a different defect.
//
//  Coverage:
//    1. The book the open rows name is drawn UNDER the shelf that owns
//       it (= and not at the top level, = which is the complaint).
//    2. No row is drawn twice (= the tree draws one row per row).
//    3. The rows the open rows name ARE drawn (= an open book shows its
//       folders, = under the book and not beside it).
//

import AppKit
import Foundation
import SwiftUI
import Testing
@testable import WenshuApp

@MainActor
struct SidebarOutlineRealLibraryTests {
    // MARK: - The operator's own shape

    /// The shelf (= the operator's own shelf, = the one that holds the
    /// book the complaint names).
    private static let shelfID = UUID(uuidString: "BBE02D42-FF9C-41B3-9659-471ED841500E")!

    /// The book (= the operator's own book, = the row the complaint
    /// names).
    private static let bookID = UUID(uuidString: "68F9A258-ECEC-4CFE-8FB0-49409E5EB750")!

    /// The default shelf (= the operator's other shelf).
    private static let defaultShelfID = UUID(uuidString: "00000000-0000-0000-0000-000000000000")!

    /// The default shelf's book.
    private static let defaultBookID = UUID(uuidString: "11111111-1111-1111-1111-111111111111")!

    /// The operator's tree (= the two shelves, = the books under them,
    /// = and the named book's folders).
    private static func operatorTree() -> [SidebarNode] {
        [
            SidebarNode(
                id: defaultShelfID,
                kind: .shelf,
                title: "Start Here",
                subtitle: nil,
                systemImage: "books.vertical",
                children: [
                    SidebarNode(
                        id: defaultBookID,
                        kind: .book,
                        title: "Help",
                        subtitle: nil,
                        systemImage: "book",
                        children: nil
                    ),
                ]
            ),
            SidebarNode(
                id: shelfID,
                kind: .shelf,
                title: "Long Novels",
                subtitle: nil,
                systemImage: "books.vertical",
                children: [
                    SidebarNode(
                        id: bookID,
                        kind: .book,
                        title: "Novel",
                        subtitle: nil,
                        systemImage: "book",
                        children: [
                            SidebarNode(
                                id: UUID(),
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

    /// The operator's own open rows (= the book is open, = and the shelf
    /// above it is not = the state the complaint was seen in).
    private static func operatorOpenRows() -> Set<SidebarItem> {
        [.book(bookID), .book(defaultBookID)]
    }

    // MARK: - The host

    @Observable
    final class TreeBox {
        var tree: SidebarTree
        var selection: SidebarNode?

        init(tree: SidebarTree) {
            self.tree = tree
        }
    }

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

    private struct Host {
        let window: NSWindow
        let host: NSHostingView<AnyView>
    }

    private func makeWorkspaceUI() throws -> WorkspaceUIState {
        let suite = "sidebar-outline-real-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defaults.removePersistentDomain(forName: suite)
        return WorkspaceUIState(store: UserDefaultsStore(defaults: defaults))
    }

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
        return Host(window: window, host: host)
    }

    private func settle(_ host: Host) {
        RunLoop.current.run(until: Date().addingTimeInterval(0.35))
        host.host.layoutSubtreeIfNeeded()
        host.window.displayIfNeeded()
        RunLoop.current.run(until: Date().addingTimeInterval(0.1))
        host.host.layoutSubtreeIfNeeded()
        host.window.displayIfNeeded()
    }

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

    /// The rows the outline holds (= the row's own id, = its title, = and
    /// the level it sits at).
    private func drawnRows(in outline: NSOutlineView) -> [(id: UUID, title: String, level: Int)] {
        (0 ..< outline.numberOfRows).map { row in
            let item = outline.item(atRow: row) as? SidebarOutlineItem
            return (item?.node.id ?? UUID(), item?.node.title ?? "?", outline.level(forRow: row))
        }
    }

    // MARK: - The cases

    @Test("The book the open rows name is drawn UNDER the shelf that owns it")
    func theBookTheOpenRowsNameIsDrawnUnderTheShelfThatOwnsIt() throws {
        let workspaceUI = try makeWorkspaceUI()
        workspaceUI.expandedSidebarRows = Self.operatorOpenRows()
        let host = makeHost(tree: Self.operatorTree(), workspaceUI: workspaceUI)
        defer { host.window.orderOut(nil) }
        settle(host)

        let outline = try #require(outline(in: host))
        let rows = drawnRows(in: outline)

        let shelfRow = try #require(rows.firstIndex { $0.id == Self.shelfID })
        let bookRow = try #require(rows.firstIndex { $0.id == Self.bookID })

        // ⇒ ⇒ ⇒ THE BOOK IS UNDER ITS SHELF: = the complaint was a book
        // drawn at the top level, = beside the shelf that owns it, =
        // with nothing under it. = ⇒ ⇒ ⇒ The book's level is deeper
        // than its shelf's (= the outline drew the hierarchy), = and the
        // book is not a top-level row.
        #expect(
            rows[bookRow].level > rows[shelfRow].level,
            """
            the book MUST sit deeper than its shelf \
            (= the shelf is at level \(rows[shelfRow].level) and the book at \(rows[bookRow].level)); \
            the complaint was the book drawn BESIDE its shelf.
            """
        )
        #expect(
            rows[bookRow].level > 0,
            "the book MUST NOT be a top-level row (= it is under a shelf)"
        )
    }

    @Test("No row is drawn twice")
    func noRowIsDrawnTwice() throws {
        let workspaceUI = try makeWorkspaceUI()
        workspaceUI.expandedSidebarRows = Self.operatorOpenRows()
        let host = makeHost(tree: Self.operatorTree(), workspaceUI: workspaceUI)
        defer { host.window.orderOut(nil) }
        settle(host)

        let outline = try #require(outline(in: host))
        let rows = drawnRows(in: outline)
        let ids = rows.map(\.id)
        #expect(
            ids.count == Set(ids).count,
            "the tree MUST NOT draw a row twice (= it drew \(ids.count) rows for \(Set(ids).count) of them)"
        )
    }

    @Test("The rows the open rows name ARE drawn (= an open book shows its folders)")
    func theRowsTheOpenRowsNameAreDrawn() throws {
        let workspaceUI = try makeWorkspaceUI()
        workspaceUI.expandedSidebarRows = Self.operatorOpenRows()
        let host = makeHost(tree: Self.operatorTree(), workspaceUI: workspaceUI)
        defer { host.window.orderOut(nil) }
        settle(host)

        let outline = try #require(outline(in: host))
        let rows = drawnRows(in: outline)
        // ⇒ ⇒ ⇒ THE OPEN BOOK SHOWS ITS FOLDERS: = the book is in the
        // open rows, = so the book is open, = and the folder under it is
        // on screen (= under the book, = not beside it). = ⇒ ⇒ ⇒ The
        // folder is DEEPER than the book (= the hierarchy holds).
        let bookRow = try #require(rows.firstIndex { $0.id == Self.bookID })
        let folderRow = try #require(rows.firstIndex { $0.title == "Worldview" })
        #expect(
            rows[folderRow].level > rows[bookRow].level,
            "the folder MUST sit deeper than the book (= it is under it, = not beside it)"
        )
    }
}
