//
//  BookChapterToolRegistry.swift
//
//  ToolRegistry bootstrap extracted from BookChapterTool.swift
//  in A111 (= §6.6 600-LOC cap god-class split; = the ToolRegistry
//  schema block was 130 LOC of inline schema definitions).
//
//  Why a separate file (= and not in BookChapterTool.swift): the
//  ToolRegistry registration is 1 single concern (= the schema + the
//  module-load bootstrap that registers the tool with the global
//  ToolRegistry.shared); = splitting it out lets the next reader find
//  "where does book_chapter get registered with the LLM" by name; =
//  and it shrinks BookChapterTool.swift from 1045 LOC (= 1.74x the cap)
//  to ~915 LOC.
//
//  Per the §6.2 4-slot spec: this is the @Tool actor's bootstrap =
//  belongs in Service/ (= already is; = sibling of
//  BookChapterFileSystem.swift in the same Service/ dir).
//

import Foundation
import WenshuAgent
import os

extension BookChapterTool {
    /// Module-load registration with `ToolRegistry.shared`.
    static let _registryBootstrap: Void = {
        Task {
            await ToolRegistry.shared.registerTool(
                name: "book_chapter",
                toolset: "library",
                schema: ToolRegistrySchema(
                    name: "book_chapter",
                    description: "Per-book chapter CRUD (= wraps FileSystemChapterStore). LLM-friendly verbs: create / read / update / delete / list / find. v2.7 round-61: the `create` action ALWAYS writes to the book's `drafts/` folder (= the boss's \"Agent 写正文一律先写草稿\" rule; = the user promotes drafts/ → chapters/ manually). The `update` action is BLOCKED when the target chapter lives in `chapters/` (= confirmed; = the user must explicitly approve). To write a new chapter, use `create` (= it goes to `drafts/`). To re-edit a draft, use `update` with the draft's id. To edit a confirmed chapter, ASK the user first; = the tool will return an error with a message for the user.",
                    inputSchema: [
                        "action": ToolRegistrySchemaProperty(
                            type: "string",
                            description: "The chapter operation to perform.",
                            enumValues: ["create", "read", "update", "delete", "list", "find"]
                        ),
                        "book_id": ToolRegistrySchemaProperty(
                            type: "string",
                            description: "Owning book id (UUID). Required for create / list / find."
                        ),
                        "id": ToolRegistrySchemaProperty(
                            type: "string",
                            description: "Chapter id (UUID). Required for read / update / delete."
                        ),
                        "title": ToolRegistrySchemaProperty(
                            type: "string",
                            description: "Chapter title. Required for create / find; for update replaces the chapter title."
                        ),
                        "summary": ToolRegistrySchemaProperty(
                            type: "string",
                            description: "Optional 1-line summary."
                        ),
                        "markdown": ToolRegistrySchemaProperty(
                            type: "string",
                            description: "Full .md body. Alias: 'body'."
                        )
                    ],
                    required: ["action"]
            ),
            handler: LazyTool { BookChapterTool.shared },
            description: "Per-book chapter CRUD.",
            emoji: "📖"
        )
        }
    }()

    nonisolated static let shared: BookChapterTool = {
        let tmpRoot = URL(fileURLWithPath: "/tmp/wenshu-toolregistry-chapter-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: tmpRoot, withIntermediateDirectories: true)
        return BookChapterTool(
            actor: BookChapterActor(
                bookDirectoryProvider: { tmpRoot },
                currentChatBookIDProvider: { nil }
            )
        )
    }()

    // The chapter body's file-system helpers live in
    // `BookChapterFileSystem.swift` (= the actor's own extension), = =
    // so there is ONE writer of a chapter body in this tree, = and
    // that writer asks the chapter family's second-writer rule.
    }
