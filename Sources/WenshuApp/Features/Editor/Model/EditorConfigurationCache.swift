// Sources/WenshuApp/Features/Editor/Model/EditorConfigurationCache.swift
//
// The engine's configuration, built once per book.
//
// The editor's surfaces hand the engine its configuration on every body
// pass (= the surface carries it, = = and the engine reads it), and the
// configuration's VALUES change when the book changes (= the book's own
// directory, = = the library's roots, = = the book's style sheet) = = and
// on nothing else. So the configuration is built when those inputs
// change, = = and the body pass reads the one that is already there.
//
// The sheet's own values ride on the configuration (= the heading ladder,
// = = the paragraph spacing, = = the quote, = = the note and the
// captions), = = so a sheet that changes rebuilds the configuration, = =
// and the engine's view is keyed by the same sheet (= so the engine reads
// the sheet's values when it remounts).

import Foundation
import MarkdownEngine

/// The one owner of the engine's configuration for the book on screen.
@MainActor
final class EditorConfigurationCache {
    /// The cache the editor's surfaces read.
    static let shared = EditorConfigurationCache()

    /// What the configuration's values depend on.
    private struct Key: Equatable {
        let bookId: UUID?
        let bookDirectory: URL?
        let sheet: String
    }

    private var key: Key?
    private var cached: MarkdownEditorConfiguration?

    /// The engine's configuration for the book the editor is on.
    ///
    /// The configuration carries the book's own services (= the wiki-link
    /// resolver that knows the book's documents, = = the image provider,
    /// = = the highlighter and the math bridge), = = and the sheet's own
    /// values on top of them.
    func configuration(bookStore: BookStore) -> MarkdownEditorConfiguration {
        let sheet = styleSheet(bookStore: bookStore)
        let key = Key(
            bookId: bookStore.selectedBookId,
            bookDirectory: bookStore.currentBookDirectory,
            sheet: EngineStyleSheetBridge.fingerprint(for: sheet)
        )
        if let cached, key == self.key {
            return cached
        }
        let built = EngineStyleSheetBridge.configuration(
            for: sheet,
            applyingTo: WenshuEditorServicesFactory.make(
                bookStore: bookStore,
                bus: .wenshu,
                bookDirectory: bookStore.currentBookDirectory
            )
        )
        self.key = key
        cached = built
        return built
    }

    /// The book's own sheet (= the one the editor renders with).
    ///
    /// The sheet is the BOOK's (= keyed by the book's id), = = and a book
    /// with no sheet reads the print baseline (= the model's own
    /// `effectiveStyleSheet`), = = so the editor never invents a sheet of
    /// its own.
    func styleSheet(bookStore: BookStore) -> BookStyleSheet {
        guard let bookID = bookStore.selectedBookId,
              let book = bookStore.books.first(where: { $0.id == bookID })
        else { return .default }
        return book.effectiveStyleSheet
    }
}
