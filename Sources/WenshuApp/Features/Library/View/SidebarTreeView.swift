//
//  SidebarTreeView.swift · Wenshu
//
//  The sidebar tree: the part's hierarchy, drawn by Apple's own outline
//  view.
//
//  ⇒ ⇒ ⇒ WHY THE OUTLINE VIEW: = the HIG names it as the macOS
//  control for hierarchical content (= "parent containers have
//  disclosure triangles that expand to reveal their children"), = and
//  it names `NSOutlineView` and `OutlineGroup` as the two controls
//  (= https://developer.apple.com/design/human-interface-guidelines/outline-views
//  = and = https://developer.apple.com/design/human-interface-guidelines/sidebars). =
//  ⇒ ⇒ ⇒ SwiftUI's `OutlineGroup` carries NO expansion state (= its
//  subgroup IS a `DisclosureGroup`, = and a disclosure group's
//  expansion is the framework's own), = so the app could not hold the
//  open rows, = could not persist them, = and could not open the path
//  to a row the conversation names. = ⇒ ⇒ ⇒ `NSOutlineView` carries
//  the hierarchy, = the triangles, = the indentation, = the selection,
//  = AND the expansion (= `expandItem`, = `isItemExpanded`), = so the
//  app's own open rows can be the truth.
//
//  ⇒ ⇒ ⇒ WHY THE OLD SHAPE WAS REPLACED: = the old shape drew the
//  tree with a disclosure group per row, = nested inside the list. =
//  ⇒ ⇒ ⇒ The framework lifts the rows of a nested group into the
//  list's own rows, = so a closed row's content stayed on the screen
//  beside it (= the tree drew a book as a row of its own, = beside the
//  shelf that owns it, = with nothing under it). = ⇒ ⇒ ⇒ The outline
//  draws the hierarchy itself, = so a row under a closed row is not a
//  row of the outline at all.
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
        // ⇒ ⇒ ⇒ THE OUTLINE IS THE TREE: = the outline's rows are the
        // tree's rows, = the outline's triangles are Apple's, = and the
        // app's own open rows (= the persisted ones) are what it shows.
        //
        // ⇒ ⇒ ⇒ THE SELECTION IS THE APP'S SELECTION: = the chat
        // zone's book and the tree's book are one thing, = so the row
        // the chat zone names is the row the outline selects.
        SidebarOutlineBridge(
            tree: tree,
            selection: selection,
            openRows: Binding(
                get: { workspaceUI.expandedSidebarRows },
                set: { newValue in workspaceUI.expandedSidebarRows = newValue }
            ),
            callbacks: callbacks,
            revealRequestCount: workspaceUI.revealRequestCount
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        // ⇒ ⇒ ⇒ THE OUTLINE IS DRAWN BY THE PART IT SHOWS: = the three
        // parts are three UNRELATED hierarchies, = so a row of the part
        // being left must not become the row the part being entered
        // draws. = ⇒ ⇒ ⇒ The outline recycles its cells, = so a cell
        // that carried a row of one hierarchy keeps that row's pixels
        // under the next hierarchy's row (= the rows of one part are
        // drawn ON TOP of the rows of another part, = and the tree's own
        // rows are unreadable). = ⇒ ⇒ ⇒ The identity is the PART (= not
        // the tree's shape), = so a change BELOW the top still draws in
        // place (= the row under the user survives it), = and a change
        // of hierarchy rebuilds the outline (= no cell of the other part
        // is left to be recycled).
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
    /// ⇒ ⇒ ⇒ The reveal only ADDS (= the rows the user opened survive, =
    /// and it closes nothing: = a row the user closed comes back when a
    /// selection needs its path again).
    private func revealSelectedPath() {
        let keys = AppleSidebarView.revealExpansionKeys(
            for: workspaceUI.sidebarSelection,
            in: tree.nodes
        )
        workspaceUI.openRows(keys)
    }
}
