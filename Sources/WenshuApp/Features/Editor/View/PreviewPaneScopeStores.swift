//
//  PreviewPaneScopeStores.swift
//  wenshu
//
//  The SHELF scope's and the REFERENCE scope's ONE list of documents,
//  held by a store the pane loads ONCE per scope change.
//
//  WHY THESE TWO STORES EXIST
//
//  The editor zone's preview draws four scopes (= the library, = = a book,
//  = = a shelf, = = the reference library). The library scope and the
//  book scope already read a store (= = `LibraryDocumentStore` and
//  `BookDocumentStore`), = = so their grid and their chrome count read
//  the SAME list (= = the one-door rule).
//
//  The shelf scope and the reference scope did not. They read the disk
//  INSIDE their SwiftUI body (= = the ViewBuilder), = = so their reads
//  ran on EVERY observation tick (= = every AppState mutation, = = every
//  sidebar selection change, = = every parent re-render) = = and not once
//  per scope change.
//
//  ⇒ ⇒ ⇒ MEASURED (the probe `preview_scope_disk_reads.swift`, = = on the
//  boss's own library): = = the shelf scope read 20 files (= = every book's
//  every folder) = = 58 KB per body pass, = = the chrome count read them a
//  SECOND time beside it, = = and the reference scope read every layer's own index and the bodies each layer holds.
//
//  ⇒ ⇒ ⇒ AND WHERE EACH READ RUNS IS SAID EXACTLY: = = the shelf's
//  document walk touches no actor state (= = a URL, = = a file name, = =
//  a date), = = so it runs on a background task = = and the main thread
//  is free for the frame that drew the zone. = = ⇒ The reference
//  library's indexes and bodies are read through the APP'S OWN REFERENCE
//  DOOR (= = `bookStore.loadAllReferences()`), = = and that door is
//  main-actor isolated (= = the library's store is), = = so that read runs
//  ON the main actor = = once per library change (= = and never once per
//  body pass).
//
//  WHY ONE FILE (= = and not two)
//
//  The two stores are the same concern (= = "the scope's documents, held
//  once"), = = in the same shape, = = and the zone's file rule is one
//  concern per file (= = AGENTS.md 6.5). = = The shelf store holds
//  documents; = = the reference store holds the same documents the
//  library scope's list holds (= = the entities). = = So one file, = =
//  two types.
//
//

import Foundation

// MARK: - The shelf scope's documents

/// The SHELF scope's documents (= = the union of every book's every
/// folder under the shelf), held ONCE (= = not once per body pass).
///
/// = = The same `@Observable` store shape the other two use, = = so the
/// = = pane's body reads `documents`, = = and the load writes them, = =
/// = and the view updates when the load lands.
@MainActor
@Observable
final class ShelfDocumentStore {
    /// The documents (= = empty until the first load lands).
    private(set) var documents: [BookDoc] = []

    /// Whether the documents have been loaded at least once.
    private(set) var isLoaded = false

    /// The shelf the documents belong to (= = nil until the first load
    /// lands).
    ///
    /// = = ⇒ The chrome's card count asks this: = = the count reads the
    /// = = store's list, = = and the list belongs to ONE shelf, = = so the
    /// = = count must know it is counting the right shelf.
    private(set) var shelfId: UUID?

    /// The key of the load that is current (= = the shelf + the
    /// library-change tick).
    @ObservationIgnored private var loadedKey: String?

    /// Which load is the newest one (= = the sibling store's shape).
    ///
    /// ⇒ ⇒ ⇒ A STALE READ IS DROPPED: = = the shelf's books arrive in
    /// their own state (= = `cachedShelfBooks`), = = so two loads can
    /// overlap (= = the one that starts first can land second), = = and
    /// the older one must not answer for the newer shelf.
    @ObservationIgnored var currentLoadGeneration: Int = 0

    /// Load the shelf's documents.
    ///
    /// The read is the HEAD read (= = `BookDocumentHead`), = = because
    /// the card needs the chip tag and the summary (= = the H1 and the
    /// first 200 characters) = = and not the whole body. = = ⇒ The body
    /// is read when a reader OPENS the document (= = `CardOpenOps`), = =
    /// = = and not on every body pass.
    func loadNow(
        key: String,
        shelvesRoot: URL?,
        shelfId: UUID,
        books: [Book]
    ) async {
        guard loadedKey != key || !isLoaded else { return }
        loadedKey = key
        currentLoadGeneration &+= 1
        let generation = currentLoadGeneration
        await Task.yield()
        // ⇒ ⇒ ⇒ THE WALK RUNS OFF THE MAIN ACTOR (= = the sibling
        // store's shape): = = the walk touches no actor state (= = a URL,
        // = = a file name, = = a date), = = so it runs on a background
        // task = = and the main thread is free for the frame that drew
        // the zone.
        let loaded = await Task.detached(priority: .userInitiated) {
            ShelfDocumentLoader.load(
                shelvesRoot: shelvesRoot,
                shelfId: shelfId,
                books: books
            )
        }.value
        // ⇒ ⇒ ⇒ AND A STALE READ DOES NOT ANSWER FOR THE NEWER SHELF.
        guard currentLoadGeneration == generation else { return }
        documents = loaded
        self.shelfId = shelfId
        isLoaded = true
    }
}

/// The shelf scope's read (= = the production shape: = = every book's
/// every folder, = = and each file's HEAD).
enum ShelfDocumentLoader {
    /// The shelf's documents.
    ///
    /// The books come from the caller (= = the pane's own list of the
    /// shelf's books), = = and each book's directory is derived from the
    /// book model (= = `<shelvesRoot>/<shelf-uuid>/books/<book-uuid>`),
    /// = = so the shelves tree is walked ONCE for the whole shelf
    /// instead of once per book.
    static func load(
        shelvesRoot: URL?,
        shelfId: UUID,
        books: [Book]
    ) -> [BookDoc] {
        guard let shelvesRoot else { return [] }
        let booksInShelf = books.filter { $0.shelfId == shelfId }
        guard !booksInShelf.isEmpty else { return [] }
        let fm = FileManager.default
        var docs: [BookDoc] = []
        for book in booksInShelf {
            // The book directory comes from the SAME door the book
            // scope's store uses (= `BookDocumentStore.bookDirectory`),
            // = = so the shelf scope draws exactly the documents the
            // = = book scope draws for the same book.
            guard let bookDir = BookDocumentLoader.bookDirectory(
                shelvesRoot: shelvesRoot,
                bookId: book.id
            ) else { continue }
            for folder in BookFolder.allCases {
                let dir = bookDir.appendingPathComponent(folder.directoryName)
                guard let entries = try? fm.contentsOfDirectory(
                    at: dir,
                    includingPropertiesForKeys: [
                        URLResourceKey.contentModificationDateKey,
                        URLResourceKey.creationDateKey,
                    ],
                    options: [.skipsHiddenFiles]
                ) else { continue }
                for url in entries where url.pathExtension == "md" {
                    guard let doc = BookDocumentHead.document(
                        bookId: book.id,
                        folderName: folder.directoryName,
                        url: url
                    ) else { continue }
                    docs.append(doc)
                }
            }
        }
        return docs
    }
}

// MARK: - The reference scope's documents

/// The REFERENCE scope's documents (= = the library's entities), held
/// ONCE (= = not once per body pass).
///
/// = = ⇒ The count reads this same list: = = the chrome's card count is
/// = = the grid's count (= = the same documents, = = in the same order),
/// = = so one filter answers both (= = the one-door rule).
@MainActor
@Observable
final class ReferenceDocumentStore {
    /// The entities (= = empty until the first load lands).
    private(set) var documents: [Reference] = []

    /// Whether the entities have been loaded at least once.
    private(set) var isLoaded = false

    /// The key of the load that is current (= = the library-change tick).
    @ObservationIgnored private var loadedKey: String?

    /// Which load is the newest one (= = the sibling store's shape).
    ///
    /// ⇒ ⇒ ⇒ A STALE READ IS DROPPED: = = the library can change while a
    /// read runs, = = so the older read must not answer for the newer
    /// library.
    @ObservationIgnored var currentLoadGeneration: Int = 0

    /// Load the library's entities.
    ///
    /// The read is EVERY LAYER'S OWN INDEX (= = `entities/entities.json` +
    /// `raw/raw.json`), = = because the indexes carry every entity's own
    /// fields (= = the title, = = the summary, = = the tags, = = the category,
    /// = = the layer), = = and the membership (= = the bodies each layer holds)
    /// = = is what the reader's own door walks.
    func loadNow(
        key: String,
        bookStore: BookStore?
    ) async {
        guard loadedKey != key || !isLoaded else { return }
        loadedKey = key
        currentLoadGeneration &+= 1
        let generation = currentLoadGeneration
        await Task.yield()
        // ⇒ ⇒ ⇒ THE INDEX IS READ THROUGH THE APP'S OWN REFERENCE DOOR
        // (= = `bookStore.loadAllReferences()`, = = the reader the
        // library itself uses): = = that door is main-actor isolated (= =
        // the library's store is), = = so this read runs ON the main
        // actor = = once per library change (= = and never once per body
        // pass, = = which is what the body pass's cost depends on).
        let loaded = PreviewPaneOps.loadAllEntities(bookStore: bookStore).entities
        // ⇒ ⇒ ⇒ AND A STALE READ DOES NOT ANSWER FOR THE NEWER LIBRARY.
        guard currentLoadGeneration == generation else { return }
        documents = loaded
        isLoaded = true
    }
}
