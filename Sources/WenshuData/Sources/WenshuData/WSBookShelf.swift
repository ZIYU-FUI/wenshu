//
//  Persistence/WSBookShelf.swift
//
//   : WSBookShelf.
//  A shelf is a DIRECTORY, at <.ws>/shelves/<shelf-uuid>/, and
//  its books are the directories under it. This class is the
//  SwiftData declaration of that shelf, and no production code
//  writes it (= no production code passes a modelContainer to the
//  store that owns the file tier), = so it holds no rows.
//
//  1↔N to WSBook (= shelf contains books). Same SwiftData pattern as
//  WSSession.children: parent @Relationship, child plain Optional.

import Foundation
import SwiftData

@Model
public final class WSBookShelf {
    @Attribute(.unique) public var id: String
    public var name: String
    /// Sort position within library (= for ordering in sidebar)
    public var position: Int
    public var createdAt: Date
    public var updatedAt: Date

    /// 1↔N WSBook via inverse = WSBook.shelf
    @Relationship(deleteRule: .nullify, inverse: \WSBook.shelf)
    public var books: [WSBook] = []

    public init(id: String, name: String, position: Int = 0) {
        self.id = id
        self.name = name
        self.position = position
        self.createdAt = Date()
        self.updatedAt = Date()
    }
}
