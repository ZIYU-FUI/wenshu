//
//  SidebarTreeView.swift · Wenshu
//
//  The sidebar tree: the part's hierarchy, drawn with the app's own
//  expansion state.
//
//  Why: the framework's own outline keeps its expansion inside itself
//  (= a `List(data, children:)` exposes neither the open rows nor a way
//  to open one, = so a row named by a conversation cannot be revealed,
//  and the open rows are lost on every relaunch). The app keeps the
//  open rows itself: = the rows are drawn with Apple's own disclosure
//  control (= the platform's triangle and row chrome), = and the set of
//  open rows is the app's state (= a conversation that names a row opens
//  the path to it, = and the open rows survive a relaunch).
//

import SwiftUI

/// The sidebar tree (= one part's hierarchy).
struct SidebarTreeView: View {
    /// The part's tree (= the rows).
    let tree: SidebarTree

    /// The selected row (= the tree's selection binding).
    let selection: Binding<SidebarNode?>

    /// The per-row actions (= the context menu's bag).
    let callbacks: SidebarRowCallbacks?

    @Environment(WorkspaceUIState.self) private var workspaceUI

    /// The tree, hosted.
    init(
        tree: SidebarTree,
        selection: Binding<SidebarNode?>,
        callbacks: SidebarRowCallbacks?
    ) {
        self.tree = tree
        self.selection = selection
        self.callbacks = callbacks
    }

    var body: some View {
        // ⇒ ⇒ ⇒ THE ROWS CARRY NO IDENTITY OF THEIR OWN: = the list
        // matches every row by the row's own id, = which is the id the
        // tree already carries, = and the row's label and its
        // disclosure mark are drawn from that row's own data.
        //
        // ⇒ ⇒ ⇒ A ROW THAT CARRIES ITS OWN IDENTITY LOSES ITS LABEL:
        // = the identity is a second name for the row, = and the row
        // whose name changed is a NEW row to the list, = so the list
        // tears the old one down and builds the new one — = and the
        // new one is built WITHOUT the label and the mark the old one
        // had (= the row drew as a blank plate with a closed arrow
        // while its own children were on screen).
        //
        // ⇒ ⇒ ⇒ The tree's own equality carries the subtree: = so a
        // tree that changed below the top IS a new tree, = and the
        // view reads it again (= the book that appeared under the
        // shelf is drawn with it).
        List(selection: selection) {
            ForEach(tree.drawing) { drawing in
                SidebarTreeRow(drawing: drawing, callbacks: callbacks)
            }
        }
        .listStyle(.sidebar)
        // ⇒ ⇒ ⇒ THE TREE'S ROWS DO NOT ANIMATE: = a row that appears or
        // goes away moves with a spring, = and the spring reads as a
        // bounce the reader did not ask for (= the rows jumped when the
        // tree was read again). = ⇒ ⇒ ⇒ The rows are placed, = and the
        // tree's own state (= the open rows, = the selection) is what
        // the reader sees move.
        .transaction { $0.animation = nil }
        // ⇒ ⇒ ⇒ THE TABLE IS DRAWN BY THE PART IT SHOWS: = the three
        // parts are three UNRELATED hierarchies, = so a row of the part
        // being left must not become the row the part being entered
        // draws. = ⇒ ⇒ ⇒ The table recycles its cells, = so a cell
        // that carried a row of one hierarchy keeps that row's pixels
        // under the next hierarchy's row (= the rows of one part are
        // drawn ON TOP of the rows of another part, = and the tree's
        // own rows are unreadable). = ⇒ ⇒ ⇒ The identity is the PART
        // (= not the tree's shape), = so a change BELOW the top still
        // diffs in place (= the row under the user survives it), = and a
        // change of hierarchy rebuilds the table (= no cell of the
        // other part is left to be recycled).
        .id(workspaceUI.currentSidebarPart)
        // The path to the selected row opens when the row is asked for
        // (= the conversation names it) and when the rows arrive (= the
        // tree is loaded after the launch's restored selection).
        .onChange(of: workspaceUI.revealRequestCount) { _, _ in revealSelectedPath() }
        .onChange(of: workspaceUI.sidebarSelection) { _, _ in revealSelectedPath() }
        .onChange(of: tree) { _, _ in revealSelectedPath() }
        .task { revealSelectedPath() }
    }

    /// Open the path to the selected row.
    ///
    /// The path = every row on the way down to the selected row (= the
    /// ancestors, = and the selected row itself when it is a container
    /// with children). = ⇒ ⇒ ⇒ A selection that names the library
    /// root opens the root, = so the root's rows show; = and a
    /// selection that names a leaf opens the rows above it.
    ///
    /// The reveal only ADDS (= the rows the user opened survive, = and
    /// it closes nothing: = a row the user closed comes back when a
    /// selection needs its path again).
    private func revealSelectedPath() {
        let keys = AppleSidebarView.revealExpansionKeys(
            for: workspaceUI.sidebarSelection,
            in: tree.nodes
        )
        workspaceUI.openRows(keys)
    }
}

/// One row of the tree.
///
/// A row with children is a disclosure group (= the platform's triangle
/// opens it); a row without children is a plain row. The row's own tag
/// carries the tree's selection bridge, so a click on the title selects
/// the row and a click on the triangle opens it (= the two controls do
/// not fight each other).
///
/// ⇒ ⇒ ⇒ THE CONTROL FOLLOWS THE APP'S OWN STATE: = the platform's
/// disclosure control reads the binding the app holds (= the row's own
/// key is in the app's set of open rows), = and the platform redraws
/// the mark when that binding changes. = ⇒ ⇒ ⇒ The control is NOT
/// rebuilt to make the mark follow (= a rebuilt control in a recycled
/// cell leaves the row it replaced painted under the row it drew), = so
/// the control carries no identity of its own.
struct SidebarTreeRow: View {
    /// The row (= its own data and the rows under it).
    let drawing: SidebarDrawing

    /// The per-row actions (= the context menu's bag).
    let callbacks: SidebarRowCallbacks?

    @Environment(WorkspaceUIState.self) private var workspaceUI

    var body: some View {
        let node = drawing.row
        if !drawing.children.isEmpty, let key = node.expansionKey {
            DisclosureGroup(isExpanded: expansionBinding(for: key)) {
                ForEach(drawing.children) { child in
                    SidebarTreeRow(drawing: child, callbacks: callbacks)
                }
            } label: {
                SidebarRowView.rowContent(for: node)
                    .modifier(SidebarRowView.PerRowContextMenu(node: node, callbacks: callbacks))
            }
            .tag(node)
        } else {
            SidebarRowView(node: node, callbacks: callbacks)
        }
    }

    /// Whether the row is open.
    ///
    /// The set is read while the body is evaluated (= so the observable
    /// registers the dependency there, = and the row redraws when the
    /// set changes), = and the binding reads the set AGAIN (= a row the
    /// framework kept across a render pass must see the CURRENT
    /// state, = not the snapshot this call captured).
    private func expansionBinding(for key: SidebarItem) -> Binding<Bool> {
        _ = workspaceUI.expandedSidebarRows
        return Binding(
            get: { workspaceUI.expandedSidebarRows.contains(key) },
            set: { isExpanded in
                var updated = workspaceUI.expandedSidebarRows
                if isExpanded {
                    updated.insert(key)
                } else {
                    updated.remove(key)
                }
                workspaceUI.expandedSidebarRows = updated
            }
        )
    }
}
