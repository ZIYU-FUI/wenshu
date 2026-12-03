// Tests/WenshuAppTests/Editor/View/EditorConfigurationCacheTests.swift
//
// The editor's configuration is built once per book.
//
// The editor's body pass hands the engine its configuration on every pass
// (= the surface carries it), and the configuration's values change when
// the book changes (= the book's own directory, = = the library's roots,
// = = the book's style sheet) = = and on nothing else. So the cache holds
// the configuration the book has, and the body pass reads it.
//
// The numbers this file prints are the zone's own production calls: the
// cache's read (= what the body pass does now) against the factory's build
// (= what the body pass did before), and the tabs' scans (= four per pass)
// against the one scan the store now answers.

import AppKit
import Foundation
import MarkdownEngine
import MarkdownEngineCodeBlocks
import Testing
@testable import WenshuApp

@Suite("The editor's configuration is built once per book", .serialized)
struct EditorConfigurationCacheTests {
    /// The folders a book holds (= the sidebar's own list).
    private static let bookFolders = [
        "world", "characters", "outlines", "chapters", "drafts", "ideas",
    ]

    /// A store with a library, a shelf and a book that holds documents.
    @MainActor
    private func makeBookStore(documentsPerFolder: Int = 20) throws -> BookStore {
        // The engine's highlighter reads the app's appearance, = = and the
        // test process has no app instance until it asks for one (= the
        // house's own pattern for a configuration in a test).
        _ = NSApplication.shared
        let root = URL(fileURLWithPath: "/tmp/wenshu-editor-config-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let shelvesRoot = root.appendingPathComponent("shelves", isDirectory: true)
        let referenceLibraryRoot = root.appendingPathComponent("reference-library", isDirectory: true)
        try FileManager.default.createDirectory(at: shelvesRoot, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: referenceLibraryRoot, withIntermediateDirectories: true)
        let referenceStore = FileSystemReferenceStore(referenceLibraryRoot: referenceLibraryRoot)
        let stores = LibraryStores(
            shelvesRoot: shelvesRoot,
            referenceLibraryRoot: referenceLibraryRoot,
            referenceStore: referenceStore
        )
        let bookStore = BookStore(stores: stores)

        // The book's own documents (= the folder scan the configuration's
        // wiki-link resolver pays for on every build).
        let bookDirectory = root.appendingPathComponent("book", isDirectory: true)
        for folder in Self.bookFolders {
            let folderURL = bookDirectory.appendingPathComponent(folder, isDirectory: true)
            try FileManager.default.createDirectory(at: folderURL, withIntermediateDirectories: true)
            for index in 0 ..< documentsPerFolder {
                let file = folderURL.appendingPathComponent("document-\(index).md")
                try "# document \(index)".write(to: file, atomically: true, encoding: .utf8)
            }
        }
        bookStore.currentBookDirectory = bookDirectory
        return bookStore
    }

    /// A store that holds the books the editor reads.
    ///
    /// The books are handed in whole, so a test can put two books that
    /// share one sheet and one directory beside each other, and the
    /// configuration's key sees them apart by their id alone.
    @MainActor
    private func makeBookStore(books: [Book]) throws -> BookStore {
        let bookStore = try makeBookStore()
        bookStore.books = books
        return bookStore
    }

    /// A book that carries one sheet.
    private func makeBook(sheet: BookStyleSheet) -> Book {
        Book(
            id: UUID(),
            title: "the book",
            shelfId: UUID(),
            styleSheet: sheet
        )
    }

    @Test("the same book hands back the same configuration (= the body pass does not rebuild it)")
    @MainActor
    func theSameBookHandsBackTheSameConfiguration() throws {
        let bookStore = try makeBookStore()
        let cache = EditorConfigurationCache()

        let first = cache.configuration(bookStore: bookStore)
        let second = cache.configuration(bookStore: bookStore)

        #expect(
            (first.services.syntaxHighlighter as? HighlighterSwiftBridge)
                === (second.services.syntaxHighlighter as? HighlighterSwiftBridge)
        )
    }

    @Test("another book builds another configuration (= the resolver follows the book)")
    @MainActor
    func anotherBookBuildsAnotherConfiguration() throws {
        let bookStore = try makeBookStore()
        let cache = EditorConfigurationCache()

        let first = cache.configuration(bookStore: bookStore)
        bookStore.currentBookDirectory = URL(fileURLWithPath: "/tmp/wenshu-editor-config-other")
        let second = cache.configuration(bookStore: bookStore)

        #expect(
            (first.services.syntaxHighlighter as? HighlighterSwiftBridge)
                !== (second.services.syntaxHighlighter as? HighlighterSwiftBridge)
        )
    }

    @Test("the configuration carries the book's own sheet (= the bridge's values reach the engine)")
    @MainActor
    func theConfigurationCarriesTheBooksOwnSheet() throws {
        let sheet = BookStyleSheet(bodySize: .large)
        let book = makeBook(sheet: sheet)
        let bookStore = try makeBookStore(books: [book])
        bookStore.selectedBookId = book.id
        let cache = EditorConfigurationCache()

        let configuration = cache.configuration(bookStore: bookStore)

        // The sheet's own values, read back off the configuration the
        // cache hands over. The cache is the one place that applies the
        // bridge, so a configuration that comes back without the sheet's
        // voice is a configuration nobody applied the bridge to.
        #expect(
            configuration.footnotes.fontSize == CGFloat(sheet.noteSize),
            "the sheet's note size must reach the configuration the cache hands over"
        )
        #expect(
            configuration.headings.fontMultipliers
                == EngineStyleSheetBridge.headingMultipliers(for: sheet),
            "the sheet's heading ladder must reach the configuration the cache hands over"
        )
        #expect(
            configuration.headings.fontName == EngineStyleSheetBridge.headingFontName(for: sheet),
            "the sheet's heading face must reach the configuration the cache hands over"
        )
        #expect(
            configuration.captions.figureFontSize == CGFloat(sheet.figureCaptionSize),
            "the sheet's caption size must reach the configuration the cache hands over"
        )
    }

    @Test("the key carries the book's id, its directory and its sheet (= each one rebuilds)")
    @MainActor
    func theKeyCarriesTheIdTheDirectoryAndTheSheet() throws {
        let sheet = BookStyleSheet(bodySize: .medium)
        let first = makeBook(sheet: sheet)
        let second = makeBook(sheet: sheet)
        let bookStore = try makeBookStore(books: [first, second])
        bookStore.selectedBookId = first.id
        let cache = EditorConfigurationCache()

        // The book's id: two books that share one sheet and one
        // directory, so the id alone is what separates them.
        let beforeID = cache.configuration(bookStore: bookStore)
        bookStore.selectedBookId = second.id
        let afterID = cache.configuration(bookStore: bookStore)
        #expect(
            (beforeID.services.syntaxHighlighter as? HighlighterSwiftBridge)
                !== (afterID.services.syntaxHighlighter as? HighlighterSwiftBridge),
            "another book's id must build another configuration"
        )

        // The book's directory: the book's own folder moves.
        let beforeDirectory = cache.configuration(bookStore: bookStore)
        bookStore.currentBookDirectory = URL(
            fileURLWithPath: "/tmp/wenshu-editor-config-another-\(UUID().uuidString)"
        )
        let afterDirectory = cache.configuration(bookStore: bookStore)
        #expect(
            (beforeDirectory.services.syntaxHighlighter as? HighlighterSwiftBridge)
                !== (afterDirectory.services.syntaxHighlighter as? HighlighterSwiftBridge),
            "another book's directory must build another configuration"
        )

        // The book's sheet: the book's own values change, and the
        // configuration's own heading ladder changes with them.
        let beforeSheet = cache.configuration(bookStore: bookStore)
        var changed = second
        changed.styleSheet = BookStyleSheet(bodySize: .large)
        bookStore.books = [first, changed]
        let afterSheet = cache.configuration(bookStore: bookStore)
        #expect(
            beforeSheet.headings.fontMultipliers != afterSheet.headings.fontMultipliers,
            "a changed sheet must build another configuration"
        )
        #expect(
            afterSheet.headings.fontMultipliers
                == EngineStyleSheetBridge.headingMultipliers(for: changed.effectiveStyleSheet),
            "the changed sheet's own ladder must reach the configuration"
        )
    }

    @Test("the body pass's own cost: a cached read against a built configuration")
    @MainActor
    func theCostOfAReadAgainstABuild() throws {
        let bookStore = try makeBookStore()
        let cache = EditorConfigurationCache()
        let clock = ContinuousClock()
        let passes = 100

        // The warm-up build (= the one the cache already holds).
        _ = cache.configuration(bookStore: bookStore)

        var readStart = clock.now
        for _ in 0 ..< passes {
            _ = cache.configuration(bookStore: bookStore)
        }
        let readDuration = readStart.duration(to: clock.now)

        var buildStart = clock.now
        for _ in 0 ..< passes {
            _ = WenshuEditorServicesFactory.make(
                bookStore: bookStore,
                bus: .wenshu,
                bookDirectory: bookStore.currentBookDirectory
            )
        }
        let buildDuration = buildStart.duration(to: clock.now)

        print(
            "the body pass's configuration: the cached read "
                + "\(Self.microseconds(readDuration / passes)) us, "
                + "the built one \(Self.microseconds(buildDuration / passes)) us"
        )

        let appState = AppState()
        appState.openTabs = (0 ..< 12).map { index in
            EditorTab(
                id: UUID(),
                documentPath: nil,
                draft: "tab \(index)",
                originalBody: "tab \(index)"
            )
        }
        appState.activeTabId = appState.openTabs[7].id

        var scanStart = clock.now
        for _ in 0 ..< passes {
            _ = appState.openTabs.first(where: { $0.id == appState.activeTabId })
            _ = appState.openTabs.first(where: { $0.id == appState.activeTabId })
            _ = appState.openTabs.firstIndex(where: { $0.id == appState.activeTabId })
            _ = appState.openTabs.firstIndex(where: { $0.id == appState.activeTabId })
        }
        let scanDuration = scanStart.duration(to: clock.now)

        var oneStart = clock.now
        for _ in 0 ..< passes {
            _ = appState.activeTab
        }
        let oneDuration = oneStart.duration(to: clock.now)

        print(
            "the body pass's active tab: the four scans "
                + "\(Self.microseconds(scanDuration / passes)) us, "
                + "the one scan \(Self.microseconds(oneDuration / passes)) us"
        )
    }

    /// A duration in microseconds (= the unit the numbers are read in).
    private static func microseconds(_ duration: Duration) -> Double {
        let parts = duration.components
        return Double(parts.seconds) * 1_000_000
            + Double(parts.attoseconds) / 1_000_000_000_000_000
    }
}
