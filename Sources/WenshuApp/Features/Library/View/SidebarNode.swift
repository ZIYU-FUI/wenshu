// SidebarNode.swift · Wenshu
//
// Tree data model for the macOS 27 product sidebar
// (= the rows Apple's outline view is handed).
//
// The wenshu domain models are flat (= no `var children: [Self]?`),
// so the outline's own child accessors (= `numberOfChildrenOfItem:`,
// `child:ofItem:`, which ask a row for its children one at a time)
// cannot be pointed at a domain model directly.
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
/// The children property is what the outline's child accessors read
/// to decide whether a row gets a disclosure triangle (= non-nil = a row
/// with children, nil = a leaf).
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

/// The tree the sidebar publishes (= the rows).
///
/// ⇒ ⇒ ⇒ THE TREE IS ITS ROWS: = the tree carries the rows it draws, =
/// and nothing else (= no second copy of the rows, = and no digest of
/// them). = ⇒ ⇒ ⇒ The outline asks the tree for the rows, = and the
/// outline compares them itself (= so a row whose text changed is a
/// new row to the outline, = and a row whose text did not change is
/// the same row).
struct SidebarTree: Equatable {
    /// The tree's rows.
    let nodes: [SidebarNode]

    /// ⇒ ⇒ ⇒ THE TREE'S EQUALITY IS ITS SHAPE: = a row's own identity
    /// does not carry its children (= so a row under the user survives
    /// a change below it), = so the tree's own equality is what says
    /// the rows BELOW changed. = ⇒ ⇒ ⇒ Without this, = a tree whose
    /// rows differ only below the top compares EQUAL, = and the drawing
    /// is not asked again (= the book that appeared under the shelf is
    /// never drawn, = and the book that went is still drawn).
    static func == (lhs: SidebarTree, rhs: SidebarTree) -> Bool {
        lhs.shape == rhs.shape
    }

    /// The tree's shape (= every row, = with the rows under it).
    var shape: [Shape] {
        nodes.map(SidebarTree.Shape.init)
    }

    /// One row's shape (= the row's own data, = and the shapes under
    /// it).
    struct Shape: Equatable {
        /// The row's own data (= its identity, = its title, = its icon).
        let row: SidebarNode

        /// The shapes under it.
        let children: [Shape]

        init(row: SidebarNode) {
            self.row = row
            children = (row.children ?? []).map(Shape.init)
        }
    }
}
