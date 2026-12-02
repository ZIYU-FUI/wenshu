//
//  SidebarOutlineRequirementsTests.swift · Wenshu
//
//  The sidebar tree's own requirements, = measured on the drawing.
//
//  ⇒ ⇒ ⇒ WHAT THIS SUITE HOLDS: = the tree the reader sees must (1)
//  keep the rows it opened, = (2) follow the conversation's book, =
//  and (3) open the path to that book when the conversation names it.
//  = ⇒ ⇒ ⇒ Each is measured on the outline the tree drew (= the
//  rows it holds, = their levels, = and which of them are open), = and
//  not on the app's own set (= the set is the app's business, = the
//  drawing is the reader's).
//
//  Coverage:
//    1. The rows the reader opened stay open (= the persisted set
//       drives the drawing).
//    2. The tree opens the path to the row a conversation names (= the
//       ancestors open, = so the row is on screen).
//    3. The tree selects the row the conversation names (= the tree and
//       the chat zone name one book).
//    4. The open rows survive a relaunch (= the app's own store holds
//       them, = and the tree draws them open).
//    5. The tree does not move the app's selection (= the outline's own
//       selection is the outline's business, = and the app's selection
//       is the conversation's book).
//

import AppKit
import Foundation
import SwiftUI
import Testing
@testable import WenshuApp

@MainActor
struct SidebarOutlineRequirementsTests {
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
        let box: TreeBox
        let window: NSWindow
        let host: NSHostingView<AnyView>
    }

    /// The app's own state (= with its own defaults suite, = so the
    /// suite never touches the operator's saved state).
    private func makeWorkspaceUI() throws -> WorkspaceUIState {
        let suite = "sidebar-outline-requirements-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defaults.removePersistentDomain(forName: suite)
        return WorkspaceUIState(store: UserDefaultsStore(defaults: defaults))
    }

    /// The tree, hosted offscreen.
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

    /// The rows the outline holds (= the row's own title, = and the
    /// level it sits at).
    private func drawnRows(in outline: NSOutlineView) -> [(title: String, level: Int)] {
        (0 ..< outline.numberOfRows).map { row in
            let item = outline.item(atRow: row) as? SidebarOutlineItem
            return (item?.node.title ?? "?", outline.level(forRow: row))
        }
    }

    // MARK: - The cases

    @Test("The rows the reader opened stay open (= the persisted set drives the drawing)")
    func theRowsTheReaderOpenedStayOpen() throws {
        let shelf = UUID()
        let book = UUID()
        let folder = UUID()
        let workspaceUI = try makeWorkspaceUI()
        // ⇒ ⇒ ⇒ THE READER OPENED THE SHELF: = so the shelf is open, =
        // and the book under it is on screen (= and the book is closed,
        // so the folder under it is not).
        workspaceUI.expandedSidebarRows = [.shelf(shelf)]
        let host = makeHost(tree: Self.tree(shelf: shelf, book: book, folder: folder), workspaceUI: workspaceUI)
        defer { host.window.orderOut(nil) }
        settle(host)

        let outline = try #require(outline(in: host))
        let rows = drawnRows(in: outline)
        #expect(outline.isItemExpanded(outline.item(atRow: 0)), "the open shelf MUST be an open row")
        #expect(rows.contains { $0.title == "Book" }, "the book under the open shelf MUST be on screen")
        #expect(!rows.contains { $0.title == "Worldview" }, "the folder under a closed book MUST NOT be on screen")
    }

    @Test("The tree opens the path to the row a conversation names (= the ancestors open)")
    func theTreeOpensThePathToTheRowAConversationNames() throws {
        let shelf = UUID()
        let book = UUID()
        let folder = UUID()
        let workspaceUI = try makeWorkspaceUI()
        workspaceUI.expandedSidebarRows = []
        let host = makeHost(tree: Self.tree(shelf: shelf, book: book, folder: folder), workspaceUI: workspaceUI)
        defer { host.window.orderOut(nil) }
        settle(host)

        // ⇒ ⇒ ⇒ THE CONVERSATION NAMES THE BOOK: = the app's selection
        // names it, = and the app asks the tree to open the path.
        workspaceUI.sidebarSelection = .book(book)
        workspaceUI.requestReveal()
        settle(host)

        let outline = try #require(outline(in: host))
        let rows = drawnRows(in: outline)
        #expect(rows.contains { $0.title == "Book" }, "the named book MUST be on screen (= its path did not open)")
        #expect(
            rows.contains { $0.title == "Shelf" },
            "the shelf above the named book MUST be on screen (= the path did not open)"
        )
        #expect(
            workspaceUI.expandedSidebarRows.contains(.shelf(shelf)),
            "the shelf above the named book MUST be in the app's open rows (= the path is the app's own)"
        )
        #expect(
            workspaceUI.expandedSidebarRows.contains(.book(book)),
            "the named book MUST be in the app's open rows (= the path is the app's own)"
        )
    }

    @Test("The tree selects the row the conversation names (= the tree and the chat zone name one book)")
    func theTreeSelectsTheRowTheConversationNames() throws {
        let shelf = UUID()
        let book = UUID()
        let folder = UUID()
        let workspaceUI = try makeWorkspaceUI()
        workspaceUI.expandedSidebarRows = [.shelf(shelf), .book(book)]
        let host = makeHost(tree: Self.tree(shelf: shelf, book: book, folder: folder), workspaceUI: workspaceUI)
        defer { host.window.orderOut(nil) }
        settle(host)

        // ⇒ ⇒ ⇒ THE CONVERSATION NAMES THE BOOK: = the app's selection
        // names it, = and the tree's row for it is selected.
        let bookNode = try #require(
            Self.tree(shelf: shelf, book: book, folder: folder).first?.children?.first
        )
        host.box.selection = bookNode
        settle(host)

        let outline = try #require(outline(in: host))
        let selected = outline.item(atRow: outline.selectedRow) as? SidebarOutlineItem
        #expect(
            selected?.node.id == book,
            "the tree MUST select the row the conversation names (= it selected \(selected?.node.title ?? "none"))"
        )
    }

    @Test("The tree does not move the app's selection (= the outline's own selection is not the reader's)")
    func theTreeDoesNotMoveTheAppsSelection() throws {
        let shelf = UUID()
        let book = UUID()
        let folder = UUID()
        let workspaceUI = try makeWorkspaceUI()
        workspaceUI.expandedSidebarRows = [.shelf(shelf), .book(book)]
        let host = makeHost(tree: Self.tree(shelf: shelf, book: book, folder: folder), workspaceUI: workspaceUI)
        defer { host.window.orderOut(nil) }
        settle(host)

        // ⇒ ⇒ ⇒ THE APP'S SELECTION IS A BOOK: = and the tree holds
        // three rows, = so a selection that followed the outline's INDEX
        // would land on another row.
        let bookNode = try #require(
            Self.tree(shelf: shelf, book: book, folder: folder).first?.children?.first
        )
        host.box.selection = bookNode
        settle(host)

        let outline = try #require(outline(in: host))
        let selected = outline.item(atRow: outline.selectedRow) as? SidebarOutlineItem
        #expect(
            selected?.node.id == book,
            "the tree MUST select the row the app names (= it selected \(selected?.node.title ?? "none"))"
        )

        // ⇒ ⇒ ⇒ THE TREE'S OWN RELOAD DOES NOT MOVE THE APP'S
        // SELECTION: = the outline selects on its own when the rows
        // are reloaded, = and that selection keeps the INDEX, = not the
        // row. = ⇒ ⇒ ⇒ The app's selection must not follow it (= the
        // conversation's book is the app's selection, = and the app's
        // selection is not the outline's).
        host.box.tree = SidebarTree(nodes: Self.tree(shelf: shelf, book: book, folder: folder))
        settle(host)

        #expect(
            host.box.selection?.id == book,
            """
            the app's selection MUST NOT move when the tree reloads \
            (= it moved to \(host.box.selection?.title ?? "none")); \
            the outline's own selection is the outline's business.
            """
        )
    }

    @Test("The open rows survive a relaunch (= the app's own store holds them)")
    func theOpenRowsSurviveARelaunch() throws {
        let shelf = UUID()
        let book = UUID()
        let folder = UUID()
        let suite = "sidebar-outline-persist-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defaults.removePersistentDomain(forName: suite)

        // The first run (= the reader opens the shelf).
        let first = WorkspaceUIState(store: UserDefaultsStore(defaults: defaults))
        first.expandedSidebarRows = [.shelf(shelf)]
        let host = makeHost(tree: Self.tree(shelf: shelf, book: book, folder: folder), workspaceUI: first)
        settle(host)
        host.window.orderOut(nil)

        // The second run (= the app starts again, = and reads its own
        // store).
        let second = WorkspaceUIState(store: UserDefaultsStore(defaults: defaults))
        #expect(
            second.expandedSidebarRows.contains(.shelf(shelf)),
            "the open row MUST survive the relaunch (= the app's own store holds it)"
        )
        let secondHost = makeHost(tree: Self.tree(shelf: shelf, book: book, folder: folder), workspaceUI: second)
        defer { secondHost.window.orderOut(nil) }
        settle(secondHost)
        let outline = try #require(outline(in: secondHost))
        #expect(
            outline.isItemExpanded(outline.item(atRow: 0)),
            "the open row MUST be drawn open after the relaunch (= the app's own store drives the drawing)"
        )
    }
}
