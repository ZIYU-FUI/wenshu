//
//  SidebarTreeExpansionTests.swift · wenshu
//
//  The sidebar tree's expansion: which rows are open, which rows a
//  selection opens, and what survives a relaunch.
//
//  Coverage:
//    1. The reveal opens the path's rows (= the named row's
//       ancestors AND the named container itself).
//    2. A reveal of a deep row opens the shelf above it AND the book
//       the conversation names.
//    3. The top row opens itself, = and so does the reference
//       library's root row (= a row with no ancestor has itself as
//       its whole path).
//    4. A row the tree does not carry, = or carries but cannot see, =
//       opens nothing.
//    5. The reveal of a row in one part does not open rows in
//       another part.
//    6. The reveal only ADDS (= the rows the user opened elsewhere
//       stay open, = and it closes nothing: = a row the user closed
//       comes back when a selection needs its path).
//    7. The open rows round-trip through the user's defaults.
//    8. A row's expansion key names the same row after the tree is
//       rebuilt (= the key is the business identity, = not the row's
//       per-process id).
//    9. The reveal request counts (= so the same selection can be
//       asked for twice) and is not persisted (= it is a request, = not
//       a state).
//    10. A row's drawing identity follows the row's own open/closed
//       state (= the row the reveal opened is built again, = so it
//       carries the ONE arrow it actually has, = and a leaf carries no
//       suffix at all).
//    11. The disclosure control CARRIES that state as its own identity
//       (= the wiring, = read from the production view, = so deleting
//       the call that binds them goes red here).
//

import Foundation
import Testing
@testable import WenshuApp

@MainActor
struct SidebarTreeExpansionTests {
    // MARK: - The tree

    private static func shelfTree() -> [SidebarNode] {
        let shelfID = UUID()
        let bookID = UUID()
        let folderID = UUID()
        return [
            SidebarNode(
                id: shelfID,
                kind: .shelf,
                title: "Shelf",
                subtitle: nil,
                systemImage: "books.vertical",
                children: [
                    SidebarNode(
                        id: bookID,
                        kind: .book,
                        title: "Book",
                        subtitle: nil,
                        systemImage: "book",
                        children: [
                            SidebarNode(
                                id: folderID,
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

    /// The one book under the tree's shelf (= the row the reveal
    /// cases name).
    private static func bookID(of tree: [SidebarNode]) throws -> UUID {
        let shelf = try #require(tree.first)
        let children = try #require(shelf.children)
        let book = try #require(children.first)
        return book.id
    }

    // MARK: - The reveal

    /// The reference library's tree (= the other part's hierarchy).
    ///
    /// Its rows are the library root and the tag rows under it, = so the
    /// two parts' rows are told apart by their OWN kind (= a shelf
    /// against a tag).
    private static func libraryTree() -> [SidebarNode] {
        return [
            SidebarNode(
                id: SidebarService.referenceLibraryRootId,
                kind: .reference,
                title: "Reference Library",
                subtitle: nil,
                systemImage: "books.vertical",
                children: [
                    SidebarNode(
                        id: UUID(),
                        kind: .tag,
                        title: "poet",
                        subtitle: nil,
                        systemImage: "tag",
                        children: nil,
                        routingKey: "poet"
                    ),
                ]
            ),
        ]
    }

    @Test("The reveal opens the path's rows (= the named container too)")
    func theRevealOpensThePathsRows() throws {
        let tree = Self.shelfTree()
        let bookID = try Self.bookID(of: tree)

        let keys = AppleSidebarView.revealExpansionKeys(for: .book(bookID), in: tree)

        // ⇒ ⇒ ⇒ THE NAMED ROW IS PART OF THE PATH: = the book has
        // children (= its folders), = so the reveal opens the book as
        // well as the shelf above it.
        #expect(keys == [.shelf(tree[0].id), .book(bookID)])
    }

    @Test("The reveal of the top row opens the top row")
    func theRevealOfTheTopRowOpensTheTopRow() {
        let tree = Self.shelfTree()
        let shelfID = tree[0].id

        let keys = AppleSidebarView.revealExpansionKeys(for: .shelf(shelfID), in: tree)

        // ⇒ ⇒ ⇒ THE TOP ROW IS A CONTAINER (= it holds the books), =
        // so naming it opens it: = a selection with no row above it
        // must still show what it named.
        #expect(keys == [.shelf(shelfID)])
    }

    @Test("The reveal of the library root opens the root")
    func theRevealOfTheLibraryRootOpensTheRoot() {
        let library = Self.libraryTree()

        let keys = AppleSidebarView.revealExpansionKeys(
            for: .referenceLibraryRoot,
            in: library
        )

        // ⇒ ⇒ ⇒ THE LIBRARY SCOPE'S REVEAL: = the root's path is the
        // root alone, = so the rule that opened only the rows ABOVE
        // the selection opened nothing at all (= the root's tag rows
        // stayed hidden). = ⇒ ⇒ ⇒ The named container is on the path.
        #expect(keys == [.referenceLibraryRoot])
    }

    @Test("The reveal of a folder row opens the shelf and the book")
    func theRevealOfAFolderRowOpensTheShelfAndTheBook() throws {
        let tree = Self.shelfTree()
        let bookID = try Self.bookID(of: tree)

        let keys = AppleSidebarView.revealExpansionKeys(
            for: .folder(bookId: bookID, folderName: "Worldview"),
            in: tree
        )

        #expect(keys == [.shelf(tree[0].id), .book(bookID)])
    }

    @Test("The reveal of a row the tree does not draw opens nothing")
    func theRevealOfAnAbsentRowOpensNothing() {
        let tree = Self.shelfTree()

        #expect(AppleSidebarView.revealExpansionKeys(for: .book(UUID()), in: tree).isEmpty)
        #expect(AppleSidebarView.revealExpansionKeys(for: nil, in: tree).isEmpty)
    }

    @Test("The reveal of a hidden row opens nothing")
    func theRevealOfTheHiddenRowOpensNothing() {
        let tree = Self.shelfTree()

        let keys = AppleSidebarView.revealExpansionKeys(for: .allLibrary, in: tree)

        #expect(keys.isEmpty)
    }

    @Test("The reveal of a row in one part does not open rows in another part")
    func theRevealOfOnePartDoesNotOpenAnotherPartsRows() throws {
        let shelves = Self.shelfTree()
        let library = Self.libraryTree()
        let bookID = try #require(shelves[0].children?[0].id)

        // The shelves part's reveal names a shelf (= the shelf above
        // the book), = and the library part's reveal names the library
        // root (= the root above the tag). = ⇒ ⇒ ⇒ The two parts'
        // keys are told apart by their own kind, = so a row in one part
        // can never be opened by the other part's reveal.
        let shelfKeys = AppleSidebarView.revealExpansionKeys(for: .book(bookID), in: shelves)
        let libraryKeys = AppleSidebarView.revealExpansionKeys(
            for: .tag("poet"),
            in: library
        )

        #expect(shelfKeys == [.shelf(shelves[0].id), .book(bookID)])
        #expect(libraryKeys == [.referenceLibraryRoot])
        #expect(
            shelfKeys.isDisjoint(with: libraryKeys),
            "the two parts' open rows must not name each other (= the parts are separate trees)"
        )
    }

    // MARK: - The reveal's union

    @Test("The reveal only adds (= the rows the user opened elsewhere stay open)")
    func theRevealOnlyAdds() throws {
        let suite = "sidebar-tree-reveal-union-test"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defaults.removePersistentDomain(forName: suite)
        defer { defaults.removePersistentDomain(forName: suite) }
        let state = WorkspaceUIState(store: UserDefaultsStore(defaults: defaults))
        let tree = Self.shelfTree()
        let bookID = try Self.bookID(of: tree)

        // The row the user opened by hand (= a shelf of their own, = not
        // on the selected row's path).
        let openedByHand = SidebarItem.shelf(UUID())
        state.expandedSidebarRows = [openedByHand]

        let keys = AppleSidebarView.revealExpansionKeys(for: .book(bookID), in: tree)
        state.openRows(keys)

        // ⇒ ⇒ ⇒ THE UNION: = the path's rows open, = and the row the
        // user opened stays open. = ⇒ ⇒ ⇒ A reveal is NEVER a reset.
        #expect(
            state.expandedSidebarRows == [openedByHand, .shelf(tree[0].id), .book(bookID)],
            """
            the open rows are \(state.expandedSidebarRows) (= they must hold the row the \
            user opened AND the path's row: = a reveal only adds).
            """
        )

        // ⇒ ⇒ ⇒ AND A SECOND REVEAL OF THE SAME PATH CHANGES NOTHING
        // (= the set is already a superset, = so nothing is written).
        let before = state.expandedSidebarRows
        state.openRows(keys)
        #expect(state.expandedSidebarRows == before)
    }

    @Test("The reveal opens the path's rows (= even one the user closed) and closes nothing")
    func theRevealOpensThePathsRowsAndClosesNothing() throws {
        let suite = "sidebar-tree-reveal-closed-test"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defaults.removePersistentDomain(forName: suite)
        defer { defaults.removePersistentDomain(forName: suite) }
        let state = WorkspaceUIState(store: UserDefaultsStore(defaults: defaults))
        let tree = Self.shelfTree()
        let bookID = try Self.bookID(of: tree)

        // The user closed the shelf (= it is NOT in the set), = and the
        // selection still names the book under it.
        let closedByHand = SidebarItem.shelf(tree[0].id)
        #expect(!state.expandedSidebarRows.contains(closedByHand))

        // The reveal's keys are what the path needs (= the shelf), = so
        // the reveal OPENS it. = ⇒ ⇒ ⇒ A row the user closed comes
        // back when a selection needs the path again, = because the
        // path IS the requirement: = the row the conversation names
        // has to be visible. = ⇒ ⇒ ⇒ The rule that matters here is the
        // one the boss's own needs rest on: = a reveal is a union, = so
        // it can only add (= it never closes a row).
        let keys = AppleSidebarView.revealExpansionKeys(for: .book(bookID), in: tree)
        state.openRows(keys)
        #expect(state.expandedSidebarRows.contains(closedByHand))

        // ⇒ ⇒ ⇒ AND THE OTHER DIRECTION: = the rows that are open and
        // are NOT on the path are untouched by the reveal (= they stay
        // open).
        let unrelated = SidebarItem.shelf(UUID())
        state.expandedSidebarRows = [unrelated]
        state.openRows(keys)
        #expect(state.expandedSidebarRows.contains(unrelated))
    }

    // MARK: - The keys

    @Test("A row's expansion key survives the tree being rebuilt")
    func theExpansionKeySurvivesTheTreeBeingRebuilt() {
        let shelfID = UUID()
        let bookID = UUID()
        let makeBook = { id in
            SidebarNode(
                id: id,
                kind: .book,
                title: "Book",
                subtitle: nil,
                systemImage: "book",
                children: nil
            )
        }
        let first = SidebarNode(
            id: shelfID,
            kind: .shelf,
            title: "Shelf",
            subtitle: nil,
            systemImage: "books.vertical",
            children: [makeBook(bookID)]
        )
        let second = SidebarNode(
            id: shelfID,
            kind: .shelf,
            title: "Shelf",
            subtitle: nil,
            systemImage: "books.vertical",
            children: [makeBook(bookID)]
        )

        #expect(first.expansionKey == second.expansionKey)
        #expect(first.expansionKey == .shelf(shelfID))
    }

    @Test("A leaf row has no expansion key")
    func aLeafRowHasNoExpansionKey() {
        let leaf = SidebarNode(
            id: UUID(),
            kind: .tag,
            title: "poet",
            subtitle: nil,
            systemImage: "tag",
            children: nil
        )

        #expect(leaf.expansionKey == nil)
    }

    @Test("The reference library root's key is the library root")
    func theReferenceLibraryRootsKeyIsTheLibraryRoot() {
        let root = SidebarNode(
            id: SidebarService.referenceLibraryRootId,
            kind: .reference,
            title: "Reference Library",
            subtitle: nil,
            systemImage: "books.vertical",
            children: [
                SidebarNode(
                    id: UUID(),
                    kind: .tag,
                    title: "poet",
                    subtitle: nil,
                    systemImage: "tag",
                    children: nil
                ),
            ]
        )

        #expect(root.expansionKey == .referenceLibraryRoot)
    }

    // MARK: - The persistence

    @Test("The open rows round-trip through the user's defaults")
    func theOpenRowsRoundTripThroughTheDefaults() throws {
        let suite = "sidebar-tree-expansion-test"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defaults.removePersistentDomain(forName: suite)
        let shelfID = UUID()
        let bookID = UUID()

        let state = WorkspaceUIState(store: UserDefaultsStore(defaults: defaults))
        state.expandedSidebarRows = [.shelf(shelfID), .book(bookID)]

        let restored = WorkspaceUIState(store: UserDefaultsStore(defaults: defaults))
        let expected: Set<SidebarItem> = [.shelf(shelfID), .book(bookID)]
        #expect(restored.expandedSidebarRows == expected)
        defaults.removePersistentDomain(forName: suite)
    }

    @Test("The open rows start empty when nothing was persisted")
    func theOpenRowsStartEmptyWhenNothingWasPersisted() throws {
        let suite = "sidebar-tree-expansion-empty-test"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defaults.removePersistentDomain(forName: suite)

        let state = WorkspaceUIState(store: UserDefaultsStore(defaults: defaults))

        #expect(state.expandedSidebarRows.isEmpty)
        defaults.removePersistentDomain(forName: suite)
    }

    // MARK: - The reveal request

    @Test("A reveal request counts, = so the same selection can be asked for twice")
    func aRevealRequestCounts() throws {
        let suite = "sidebar-tree-reveal-request-test"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defaults.removePersistentDomain(forName: suite)

        let state = WorkspaceUIState(store: UserDefaultsStore(defaults: defaults))
        #expect(state.revealRequestCount == 0)

        // The SAME selection value, asked for twice: = the request
        // still counts twice (= a tree that watches the value would
        // hear nothing on the second ask).
        let bookID = UUID()
        state.sidebarSelection = .book(bookID)
        state.requestReveal()
        state.requestReveal()

        #expect(state.revealRequestCount == 2)
        #expect(state.sidebarSelection == .book(bookID))
        defaults.removePersistentDomain(forName: suite)
    }

    @Test("The reveal request is not persisted (= it is a request, = not a state)")
    func theRevealRequestIsNotPersisted() throws {
        let suite = "sidebar-tree-reveal-request-persistence-test"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defaults.removePersistentDomain(forName: suite)

        let state = WorkspaceUIState(store: UserDefaultsStore(defaults: defaults))
        state.requestReveal()

        let restored = WorkspaceUIState(store: UserDefaultsStore(defaults: defaults))
        #expect(restored.revealRequestCount == 0)
        defaults.removePersistentDomain(forName: suite)
    }

    @Test("A row's drawing identity follows the row's own open/closed state")
    func theRowIdentityFollowsTheExpansionState() throws {
        let suite = "sidebar-tree-row-identity-expansion-test"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defaults.removePersistentDomain(forName: suite)
        defer { defaults.removePersistentDomain(forName: suite) }
        let state = WorkspaceUIState(store: UserDefaultsStore(defaults: defaults))
        let tree = Self.shelfTree()
        let bookID = try Self.bookID(of: tree)
        let shelf = try #require(tree.first)
        let book = try #require(shelf.children?.first)
        let folder = try #require(book.children?.first)

        // A row with nothing to open carries no suffix (= its identity
        // never moves with another row's state).
        #expect(state.rowExpansionSuffix(for: folder) == "")

        // Closed before the reveal, open after it (= the reveal is what
        // opened it: = nobody clicked the row).
        #expect(state.rowExpansionSuffix(for: book) == "c")
        state.openRows(AppleSidebarView.revealExpansionKeys(for: .book(bookID), in: tree))
        #expect(state.rowExpansionSuffix(for: book) == "o")

        // ⇒ ⇒ ⇒ THE WHOLE PATH MOVES, = AND ONLY THE PATH: = the shelf
        // above opened with its child (= so its row is built with the
        // arrow it has), = and the leaf under it keeps no suffix at all
        // (= the rows the user did not touch are not rebuilt).
        #expect(state.rowExpansionSuffix(for: shelf) == "o")
        #expect(state.rowExpansionSuffix(for: folder) == "")
    }

    // MARK: - The control's wiring

    /// The identity the disclosure control is built with is the state the
    /// app holds (= the WIRING, = not the rule).
    ///
    /// The case above holds the rule: it asks the state what a row's
    /// suffix is. This case holds the wiring that carries the rule into
    /// the drawing: the `DisclosureGroup` inside the row builder is the
    /// view that takes the suffix as its OWN identity, so a row the app
    /// opened is built again in the state the app holds (= one mark)
    /// instead of keeping the mark it was first drawn with (= two marks
    /// in one slot). Delete the call and the rule above still passes,
    /// because nothing else asks which view the state is bound to.
    ///
    /// ⇒ ⇒ ⇒ READ FROM THE PRODUCTION VIEW through the house's
    /// `SourceLocator`, = never from a copy the test builds beside it: a
    /// copy is a second rule, and the test then measures the copy.
    ///
    /// ⇒ ⇒ ⇒ AND NOT FROM THE DRAWING, = MEASURED: the revealed row was
    /// read on a real `NSHostingView` over a real `NSTableView`, and with
    /// the call and without it the reading is the same = = the row's ink
    /// profile is byte-identical in both arms, and all five AppKit views
    /// under the row are the same five objects after the reveal. The
    /// stale mark is a residue of the live incremental display pass,
    /// while `cacheDisplay(in:to:)` draws the row afresh, so a drawing
    /// assertion here passes in both states and guards nothing.
    @Test("The disclosure control's identity is wired to the row's own state")
    func theDisclosureControlCarriesTheRowExpansionWiring() throws {
        let source = try SourceLocator.readGroup(prefixed: "SidebarTreeView")

        // ⇒ ⇒ ⇒ THE CODE AND NOT ITS PROSE: = the comments and the string
        // bodies are blanked, = so a brace in either cannot move a boundary.
        let code = SourceCodeMask.code(of: source)

        // The row builder = the view that builds the control (= not the
        // tree that holds the row, = which carries the part).
        let builder = try #require(
            code.range(of: "struct SidebarTreeRow"),
            "the tree's row builder MUST be the view that builds the disclosure control (= this case is about the control)"
        )

        // The label's own closure = the content beside the control's
        // triangle, = and the control's own chain = the modifiers the
        // control itself carries (= not the label's content, = and not
        // the rows under the control).
        let label = try #require(
            code.range(of: "} label: {", range: builder.lowerBound ..< code.endIndex),
            "the row's container MUST be drawn as a `DisclosureGroup` with its own label (= the platform's control is the row's mark)"
        )
        let labelOpen = code.index(before: label.upperBound)
        let labelClose = try #require(
            Self.closingDelimiter(in: code, from: code.index(after: labelOpen), opening: "{", closing: "}"),
            "the row's label MUST close (= the control's own chain is what follows it)"
        )
        let chainEnd = try #require(
            Self.closingDelimiter(in: code, from: code.index(after: labelClose), opening: "{", closing: "}"),
            "the row builder's branch MUST close (= the control's own chain ends where the branch does)"
        )

        // ⇒ ⇒ ⇒ EVERY IDENTITY, WITH THE ARGUMENT IT NAMES: = read to
        // the parenthesis that closes it, = so an argument that holds a
        // call of its own is read whole, = and no operand order hides
        // the state.
        let identities = Self.identityArguments(in: code)
        let onControl = identities.filter { $0.site > labelClose && $0.site < chainEnd }
        let onLabel = identities.filter { $0.site > labelOpen && $0.site < labelClose }
        let elsewhere = identities.filter { $0.site < labelOpen || $0.site > chainEnd }

        #expect(
            onControl.count == 1,
            "the disclosure control MUST carry exactly one identity (= it carries \(onControl.count), and the state the app holds is the only one it may carry)"
        )
        #expect(
            onControl.first?.argument.contains("rowExpansionSuffix(for: node)") == true,
            """
            the disclosure control MUST carry the row's own open/closed state as its \
            identity (= the `.id(workspaceUI.rowExpansionSuffix(for: node))` call on the \
            `DisclosureGroup` in `SidebarTreeRow.body`): without that call a row the app \
            opened keeps the mark it was built with, and the revealed row draws two marks \
            in one slot.
            """
        )
        #expect(
            !onLabel.contains { $0.argument.contains("rowExpansionSuffix") },
            """
            the control's LABEL MUST NOT carry the row's open/closed state (= the state \
            belongs to the control's own identity, = and a label that names it draws the \
            state beside the control's own).
            """
        )
        #expect(
            !elsewhere.contains { $0.argument.contains("rowExpansionSuffix") },
            """
            no identity OUTSIDE the control's own chain may absorb the row's open/closed \
            state (= the row's identity is its subtree's shape, = and a reveal that \
            rebuilt the row would destroy the row under the user).
            """
        )
    }

    /// The index of the delimiter that closes the scope the code at `from`
    /// sits in, = counting the delimiters in between.
    private static func closingDelimiter(
        in code: String,
        from: String.Index,
        opening: Swift.Character,
        closing: Swift.Character
    ) -> String.Index? {
        var depth = 0
        var index = from
        while index < code.endIndex {
            let character = code[index]
            if character == opening {
                depth += 1
            } else if character == closing {
                if depth == 0 {
                    return index
                }
                depth -= 1
            }
            index = code.index(after: index)
        }
        return nil
    }

    /// Every `.id(` call in the code, = each with the argument it names.
    private static func identityArguments(in code: String) -> [(argument: String, site: String.Index)] {
        var sites: [(argument: String, site: String.Index)] = []
        var start = code.startIndex
        while let found = code.range(of: ".id(", range: start ..< code.endIndex) {
            let open = found.upperBound
            guard let close = Self.closingDelimiter(in: code, from: open, opening: "(", closing: ")") else { break }
            sites.append((String(code[open ..< close]), found.lowerBound))
            start = code.index(after: close)
        }
        return sites
    }
}
