//
//  WSBody.swift
//
//  Standalone @Model for entity body markdown.
//
//  Reasoning: entity body markdown can be arbitrarily large
//  (= tens of thousands of characters for a major character
//  biography). Keeping it in the WSEntity main row would bloat
//  the index query (= every list / find query would drag the
//  body bytes).
//
//  Pattern (= per Aggregate Root in design-check #8):
//  - WSEntity is the root; = WSBody is its child object.
//  - Body cannot be mutated directly (= no public mutation API);
//    every body change goes through `WSEntityRepository
//    .replaceBody(entityID:bodyMarkdown:)` (= which writes both
//    the WSBody row + the WSEntity.touch() in one transaction).
//
//  Storage split:
//  - WSEntity row: structured metadata (= name / kind / tags /
//    kindSpecific / ...).
//  - WSBody row: raw markdown string (= the body).
//  - On-disk: an entity's body is a FILE, at
//    <.ws>/shelves/<shelf>/books/<UUID>/entities/<UUID>.md, and
//    the file is where the bytes live. The WSBody @Model is the
//    SwiftData declaration of that body, and no production code
//    writes it (= no production code passes a modelContainer to
//    the store that owns the file tier), = so it holds no rows.
//
//  docs/model-contract.md carries the liveness table (= which of
//  the four layers each @Model class reaches) and the fact table
//  (= who owns an entity's body, and what arbitrates a write).
//
//  For first ship: WSEntity holds `bodyID` as a FK to
//  WSBody. The WSBody row is created alongside the WSEntity
//  row in one repository method. Body markdown IS persisted in
//  WSBody (= SQLite TEXT column; = plenty of space).
//

import Foundation
import SwiftData

@Model
public final class WSBody {
    @Attribute(.unique) public var id: String
    /// The body markdown (= full text, no truncation).
    public var markdown: String
    /// Last-modified timestamp (= updated when the body is
    /// replaced via the repository).
    public var updatedAt: Date

    public init(id: String, markdown: String, updatedAt: Date = Date()) {
        self.id = id
        self.markdown = markdown
        self.updatedAt = updatedAt
    }

    public func replaceBody(_ newMarkdown: String) {
        self.markdown = newMarkdown
        self.updatedAt = Date()
    }
}