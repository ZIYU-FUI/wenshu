//
//  SidebarOutlineRowCell.swift · Wenshu
//
//  The outline's cell (= the app's own row, = hosted in Apple's
//  outline view).
//
//  ⇒ ⇒ ⇒ THE CELL IS THE APP'S ROW: = the app's row view is the
//  cell's content, = so the tree's rows keep the app's own icon, =
//  title, = subtitle, = and = the app's own context menu (= the menu
//  the reader right-clicks is the app's menu, = not a second one
//  written for the outline).
//
//  ⇒ ⇒ ⇒ THE CELL IS AN APPLE TABLE CELL VIEW: = the outline asks for
//  a cell view, = and the app returns one (= so the outline keeps its
//  own row background, = its own disclosure triangle, = and its own
//  selection).
//

import AppKit
import SwiftUI

/// The outline's cell (= the app's row in Apple's outline view).
final class SidebarOutlineRowCell: NSTableCellView {
    /// The hosted row (= the app's own row view).
    private var hosting: NSHostingView<AnyView>?

    /// The row this cell shows.
    private var currentNode: SidebarNode?

    /// The row's actions (= the context menu's bag).
    var callbacks: SidebarRowCallbacks?

    /// Fill the cell with a row.
    func configure(with node: SidebarNode, callbacks: SidebarRowCallbacks?) {
        guard currentNode != node || hosting == nil else {
            self.callbacks = callbacks
            return
        }
        currentNode = node
        self.callbacks = callbacks

        let content = AnyView(
            SidebarRowView.rowContent(for: node)
                .modifier(SidebarRowView.PerRowContextMenu(node: node, callbacks: callbacks))
        )
        let hosting = NSHostingView(rootView: content)
        hosting.translatesAutoresizingMaskIntoConstraints = false
        if let existing = self.hosting {
            existing.removeFromSuperview()
        }
        addSubview(hosting)
        NSLayoutConstraint.activate([
            hosting.leadingAnchor.constraint(equalTo: leadingAnchor),
            hosting.trailingAnchor.constraint(equalTo: trailingAnchor),
            hosting.topAnchor.constraint(equalTo: topAnchor),
            hosting.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
        self.hosting = hosting
    }
}
