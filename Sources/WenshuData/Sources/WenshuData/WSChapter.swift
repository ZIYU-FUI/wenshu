//
//  Persistence/WSChapter.swift
//
//   : WSChapter.
//  A chapter's body is a FILE, at
//  <.ws>/shelves/<shelf-id>/books/<book-id>/chapters/<chapter-uuid>.md, and the
//  book's chapter index is a FILE at
//  <.ws>/shelves/<shelf-id>/books/<book-id>/chapters.json.
//  This class is the SwiftData declaration of that chapter, and no production code
//  writes it: no production code passes a modelContainer to the store that owns the
//  file tier, so this class holds no rows. docs/model-contract.md carries the
//  liveness table and the fact table.

import Foundation
import SwiftData

@Model
public final class WSChapter {
    @Attribute(.unique) public var id: String
    /// FK to WSBook.id
    public var bookID: String
    public var title: String
    /// Position within book (= sort order)
    public var position: Int
    /// Word count (= updated by editor on save)
    public var wordCount: Int
    /// Draft status: "draft" / "in_review" / "published"
    public var status: String
    /// Short summary (= editable; = shown in the sidebar list).
    public var summary: String
    /// The chapter body markdown (= was a separate .md file in the
    /// previous FileSystemChapterStore; = now stored inline in the
    /// SwiftData row so chapter content is fully captured by the
    /// SwiftData schema).
    public var body: String
    public var createdAt: Date
    public var updatedAt: Date

    /// Inverse relationship target (= declared on WSBook)
    public var book: WSBook?

    public init(
        id: String,
        bookID: String,
        title: String,
        position: Int,
        status: String = "draft",
        summary: String = "",
        body: String = ""
    ) {
        self.id = id
        self.bookID = bookID
        self.title = title
        self.position = position
        self.wordCount = 0
        self.status = status
        self.summary = summary
        self.body = body
        self.createdAt = Date()
        self.updatedAt = Date()
    }
}
