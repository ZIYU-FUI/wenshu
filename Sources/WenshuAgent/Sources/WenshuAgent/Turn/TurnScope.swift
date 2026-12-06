//
//  TurnScope.swift · WenshuAgent · the scope of the turn in flight
//
//  WHY this exists: the conductor knows which chat session a turn runs
//  for, but the tools it hands to the model do not. The `Tool` protocol
//  carries only the tool's input string (= `execute(input:)`), so the
//  session cannot travel as an argument without changing every tool in
//  the package.
//
//  HOW it travels: a task local. The conductor binds the session around
//  the turn, and a tool reads it when it runs (= the tool executor
//  dispatches inside the bound task, so the value is still there). One
//  mechanism, no signature change, and the session is scoped to the turn
//  that produced it.
//
//  WHY the book travels beside it: the two session-id shapes carry
//  different information. A per-book chat's id is
//  `book:<uuid>:default` (= the book is inside it), but a brand new
//  chat's id is `s_<uuid>` (= the book is NOT). A new chat's session id
//  therefore cannot decide the book, so the book rides as its own value
//  and the tool can stamp both halves onto what it creates.
//
//  WHY it carries a string: the runtime package does not own the app's
//  domain ids. The app maps this value onto its own typed id at the
//  tool boundary.
//
//  WHY the writer's role travels here: the write path needs to know
//  WHO is writing, = and the tool protocol carries only the tool's
//  input string. The session and the book already travel this way, = =
//  so the role rides the same carrier instead of a second one. A
//  sub-agent that inherits nothing cannot name its writer, = = and two
//  different agents writing the same fact are indistinguishable to
//  the guard that arbitrates it.
//

import Foundation

/// The scope of the turn currently running.
public enum TurnScope {

    /// The chat session the running turn belongs to. Nil = no turn in flight.
    @TaskLocal public static var currentSessionID: String?

    /// The book the running turn belongs to. Nil = the turn names no book.
    @TaskLocal public static var currentBookID: String?

    /// The role of the writer whose turn is running. Nil = the turn
    /// names no writer (= a turn bound before this role existed, = =
    /// a path that does not know who writes).
    ///
    /// = = The slug is the app's, = = because the runtime package does
    /// = = not own the roles (= = the app's `SubAgentIdentity.Name`
    /// = = names them).
    @TaskLocal public static var currentWriterRole: String?

    /// The main agent's role slug (= the writer that is not a
    /// sub-agent).
    ///
    /// = = The main agent's own turn binds this, = = and a
    /// = = sub-agent's turn binds its own slug (= = the app's six
    /// = = roles). = = The slug is a string because the runtime
    /// = = package does not own the app's role vocabulary.
    public static let mainWriterRole = "main"

    /// Run `operation` with the given session and book bound around it.
    ///
    /// The binding covers the whole turn (= the tools the model calls
    /// run inside it), so a tool that asks for the scope sees the turn
    /// that called it.
    ///
    /// A turn with no book (= the A2A path) binds a nil book, so the
    /// book half stays empty rather than inventing one.
    public static func withScope<R: Sendable>(
        sessionID: String,
        bookID: String? = nil,
        writerRole: String? = nil,
        operation: @Sendable () async throws -> R
    ) async rethrows -> R {
        try await $currentSessionID.withValue(sessionID) {
            try await $currentBookID.withValue(bookID) {
                try await $currentWriterRole.withValue(writerRole) {
                    try await operation()
                }
            }
        }
    }
}
