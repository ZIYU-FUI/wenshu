// SidebarNode.swift · Wenshu
//
// Tree data model for the macOS 27 product sidebar
// (= List(data, children: \.children) + .listStyle(.sidebar)).
//
// The wenshu domain models are flat (= no `var children: [Self]?`),
// so Apple's List(_, children: \.children) initializer (= which
// requires each row's children to be a `[Self]?` on the row's
// own type) cannot be wired up directly.
//
// Solution: project the flat shelves + books into a SidebarNode tree
// at view-layer (= inside the sidebar view's state object). Domain
// models stay flat (= no surprise for downstream callers); = the
// sidebar gets the product surface.
//
// b differs from the reverted v1.68a (= same idea, =
// the user accepted the architecture but rejected the rest of the
// a patch because it leaked changes into LibraryStores /
// BookStore.init / 12 test fixtures — none of those are touched
// here).

import Foundation

/// One row in the macOS 27 sidebar (= shelf root, book, folder leaf,
/// tag leaf, section divider, or the synthetic Reference-Library root).
/// The children property is what Apple's `List(_, children:)` initializer
/// needs to render disclosure indicators automatically (= non-nil = parent,
/// nil = leaf).
///
/// ', 
/// . ': the user-facing `title` MUST carry
/// the Chinese display label (= the user reads the sidebar in
/// ), NOT the routing key. The routing key (= the string that
/// survives the round-trip from sidebar click → SidebarItem →
/// PreviewScope) is stored in the dedicated
/// `routingKey` field (= only set for the tag rows).
/// `AppleSidebarView.forwardSelection` reads
/// `routingKey ?? node.title` so the routing contract is
/// preserved without putting the routing key in the
/// user-visible title slot.
struct SidebarNode: Identifiable, Hashable, Sendable {
    let id: UUID
    var kind: Kind
    var title: String
    var subtitle: String?
    var systemImage: String
    var children: [SidebarNode]?

    init(
        id: UUID,
        kind: Kind,
        title: String,
        subtitle: String?,
        systemImage: String,
        children: [SidebarNode]?,
        routingKey: String? = nil
    ) {
        self.id = id
        self.kind = kind
        self.title = title
        self.subtitle = subtitle
        self.systemImage = systemImage
        self.children = children
        self.routingKey = routingKey
    }

    /// : routing key for sidebar
    /// selection = the string that survives the round-trip
    /// from sidebar click → SidebarItem → PreviewScope
    /// case-insensitive lookup. Set on the `.tag`
    /// rows to the tag string. Nil for every other Kind
    /// (= the existing shelf / book / library root rows
    /// route via the row id or the title respectively; =
    /// no separate routing key needed).
    var routingKey: String?

    /// The row's stable key for the tree's expansion state.
    ///
    /// The expansion state is remembered across a relaunch, = so the
    /// key names the row by its business identity (= the shelf's id, =
    /// the book's id, = the category's routing key), = NOT by the row's
    /// `id`: = the folder rows' ids are hashed per process (= they
    /// change on every launch), = so an id-keyed expansion state would
    /// lose the folder rows on every relaunch.
    ///
    /// Nil for a leaf (= a row without children is never open).
    var expansionKey: SidebarItem? {
        guard let children, !children.isEmpty else { return nil }
        switch kind {
        case .shelf:
            return .shelf(id)
        case .book:
            // A book row and a folder row share the `.book` kind, = but
            // only a book row has children (= the folder rows are
            // leaves), = so the kind tells the two apart here.
            return .book(id)
        case .reference:
            // The reference library's root row (= the synthetic root
            // the tag rows hang under).
            return .referenceLibraryRoot
        case .tag, .divider:
            return nil
        }
    }

    /// The row's identity (= what the tree matches a row by).
    ///
    /// ⇒ ⇒ ⇒ A ROW IS ITS OWN DATA, = NOT ITS SUBTREE: = the tree's
    /// rows are matched by identity, = so a row whose children changed
    /// (= the tree was rebuilt) is still the same row, = and the tree
    /// does not destroy it and draw it again under the user.
    ///
    /// ⇒ ⇒ ⇒ The synthesized conformance hashed the children too, =
    /// so every row under a parent changed identity when that parent's
    /// subtree changed (= the selection's highlight was lost, = and the
    /// row was redrawn).
    ///
    /// ⇒ ⇒ ⇒ THE ROW'S OWN DATA IS PART OF ITS IDENTITY, = so a row
    /// whose title or count changed is a new row (= the tree draws the
    /// new text, = and a row whose text did not change is not).
    static func == (lhs: SidebarNode, rhs: SidebarNode) -> Bool {
        lhs.id == rhs.id
            && lhs.kind == rhs.kind
            && lhs.title == rhs.title
            && lhs.subtitle == rhs.subtitle
            && lhs.systemImage == rhs.systemImage
            && lhs.routingKey == rhs.routingKey
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
        hasher.combine(kind)
        hasher.combine(title)
        hasher.combine(subtitle)
        hasher.combine(systemImage)
        hasher.combine(routingKey)
    }

    enum Kind: Hashable, Sendable {
        case shelf
        case book
        case reference
        /// A tag row (= a cross-cutting
        /// facet; = one SidebarNode per unique tag string; =
        /// the reference library's whole browse surface).
        /// Children = nil (= leaf; = clicking a tag row routes
        /// `workspaceUI.sidebarSelection = .tag(<tagString>)` and
        /// PreviewPane filters its card grid by
        /// `tags.contains(<tag>)`).
        case tag
        /// A non-interactive row that renders a horizontal
        /// Divider (= the product section separator idiom; =
        /// same role as the section header divider at the
        /// top of the sidebar). Inserted between the shelves
        /// (= user shelves) and the reference library (= the
        /// synthetic `reference` root node) by SidebarService.
        case divider

        /// The kind's stable name (= the digest's own token, = so a
        /// row's kind is part of the digest that names its subtree).
        var drawToken: String {
            switch self {
            case .shelf: return "shelf"
            case .book: return "book"
            case .reference: return "reference"
            case .tag: return "tag"
            case .divider: return "divider"
            }
        }
    }
}

/// A row's drawing (= the row's own data and its subtree).
///
/// ⇒ ⇒ ⇒ THE DRAWING FOLLOWS THE SUBTREE: = a row whose descendant
/// changed must be drawn again, = so the book that appeared under the
/// shelf is drawn with it, = and a row whose own data changed is drawn
/// with its new text.
///
/// ⇒ ⇒ ⇒ THE ROW'S OWN DATA IS ITS OWN: = the row's identity (= what
/// the tree matches a row by, = and what the selection is held in) =
/// carries no children, = so the tree does not destroy the row under
/// the user when a descendant changes. = ⇒ ⇒ ⇒ This value is the
/// drawing and not the identity: = the view matches a DRAWN row by it,
/// = so the tree draws a row whose content moved.
struct SidebarDrawing: Identifiable, Hashable {
    /// The row's own data (= its identity).
    let row: SidebarNode

    /// The rows under it (= each with its own subtree).
    let children: [SidebarDrawing]

    /// The row's own id (= the row's identity).
    ///
    /// ⇒ ⇒ ⇒ THE ROW IS MATCHED BY ITS OWN ID: = so the row under the
    /// user stays the same row, = and a row whose title changed is still
    /// the row that carries the title.
    var id: SidebarNode.ID {
        row.id
    }

    init(_ row: SidebarNode) {
        self.row = row
        children = (row.children ?? []).map(SidebarDrawing.init)
    }
}

/// The tree the sidebar publishes (= the rows).
///
/// ⇒ ⇒ ⇒ THE TREE'S EQUALITY IS ITS DRAWING: = the rows are compared
/// by their OWN data, = so a tree whose rows differ only BELOW the top
/// compares EQUAL, = and the observation that carries the tree never
/// fires (= the rows under the user keep the text they had). = ⇒ ⇒ ⇒
/// The tree compares by the drawing of its rows, = so a tree that
/// changed IS a new tree (= the sidebar reads it again), = and a tree
/// that did not change is the same tree (= the sidebar does not destroy
/// the rows under the user).
struct SidebarTree: Equatable {
    /// The tree's rows.
    let nodes: [SidebarNode]

    /// The tree's drawing (= every row with its own subtree).
    let drawing: [SidebarDrawing]

    init(nodes: [SidebarNode]) {
        self.nodes = nodes
        drawing = nodes.map(SidebarDrawing.init)
    }

    static func == (lhs: SidebarTree, rhs: SidebarTree) -> Bool {
        lhs.drawing == rhs.drawing
    }
}
