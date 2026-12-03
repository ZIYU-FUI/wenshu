//
//  MarkdownTokenizer.swift
//  MarkdownEngine
//
//  Created by Luca Chen on 18.02.26.
//

// The token namespace. Tokens are produced by `parseTokensViaAST`
// (`BlockScopedTokenizer`): block structure + block-level tokens come from
// `BlockParser` + `BlockLevelTokenizer` (hand scanners, no regex), inline
// tokens from the AST (`InlineParser` → `InlineASTAdapter`). This file keeps
// only the code-block language helper.
import Foundation

// MARK: - Tokenizer
enum MarkdownTokenizer {

    // MARK: - Code Block Helpers

    /// The language a fenced block declares.
    ///
    /// ⇒ ⇒ ⇒ AND THE FENCE CARRIES IT: = = the opening fence line is the
    /// block's own header (= = "```swift"), = = so the language is the
    /// text between the backticks and the line break. = = ⇒ ⇒ The
    /// document is not read here at all, = = so a block's language costs
    /// the length of its fence = = and not the length of the document.
    ///
    /// ⇒ ⇒ ⇒ AND THE ANSWER IS THE ONE THE DOCUMENT GAVE: = = the fence
    /// IS the document's own text at the opening marker's range, = = and
    /// the language is read out of it exactly where it was read out of
    /// the document before (= = after the three backticks, = = and
    /// without the line break).
    static func extractLanguage(from token: MarkdownToken, fence: String) -> String? {
        guard token.kind == .codeBlock else { return nil }

        let nsFence = fence as NSString
        guard nsFence.length > 4 else { return nil }

        let langRange = NSRange(location: 3, length: nsFence.length - 4)
        let langString = nsFence.substring(with: langRange).trimmingCharacters(in: .whitespacesAndNewlines)
        return langString.isEmpty ? nil : langString
    }
}
