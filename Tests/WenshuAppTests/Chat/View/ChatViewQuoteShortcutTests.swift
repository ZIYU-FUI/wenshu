//
//  ChatViewQuoteShortcutTests.swift · Wenshu · T102-QUOTE-SHORTCUT (2026-09-18)
//
//  Verifies the ⌘⇧Q keyboard shortcut registered in
//  ChatView (= wraps the current chat input text in
//  a Markdown blockquote, prefixing each line with "> ").
//

import Foundation
import Testing
@testable import WenshuApp

@Suite("ChatView quote shortcut (T102)")
struct ChatViewQuoteShortcutTests {
    /// T102 contract: ⌘⇧Q shortcut registered.
    @Test func cmd_shift_q_shortcut_registered() throws {
        let src = try SourceLocator.readGroup(prefixed: "ChatView")
        #expect(src.contains(".keyboardShortcut(\"q\", modifiers: [.command, .shift])"))
    }

    /// T102 contract: Button body wraps vm.inputText with "> " prefix.
    @Test func body_wraps_input_text_in_quote() throws {
        let src = try SourceLocator.readGroup(prefixed: "ChatView")
        let btnPos = try #require(src.range(of: "Button(\"Wrap selection in blockquote\")"))
        let startOffset = src.distance(from: src.startIndex, to: btnPos.upperBound)
        let endOffset = min(startOffset + 1500,
                            src.distance(from: src.startIndex, to: src.endIndex))
        let startIdx = src.index(src.startIndex, offsetBy: startOffset)
        let endIdx = src.index(src.startIndex, offsetBy: endOffset)
        let block = String(src[startIdx ..< endIdx])
        #expect(block.contains("let current = vm.inputText"))
        #expect(block.contains("let lines = current.split(separator:"))
        #expect(block.contains("let quoted = lines.map"))
        #expect(block.contains("vm.inputText = quoted"))
        #expect(block.contains("wenshuLogger.info(\"[wenshu.quote]"))
    }

    /// T102 contract: button is visually hidden.
    @Test func quote_button_is_visually_hidden() throws {
        let src = try SourceLocator.readGroup(prefixed: "ChatView")
        let cmdShiftQIdx = try #require(src.range(of: ".keyboardShortcut(\"q\", modifiers: [.command, .shift])"))
        let after = src[cmdShiftQIdx.upperBound...]
        #expect(after.contains(".frame(width: 0, height: 0)"))
        #expect(after.contains(".opacity(0)"))
        #expect(after.contains(".accessibilityHidden(true)"))
    }

    /// The quote's contract: the ⌘⇧F code-block shortcut preserved (= on the
    /// code-block control's OWN block, = = so the clear-chat control's chord
    /// cannot satisfy it).
    @Test func t101_codeblock_preserved() throws {
        let src = try SourceLocator.readGroup(prefixed: "ChatView")
        #expect(src.contains("Button(\"Wrap selection in code block\")"))
        let block = codeBlockControlBlock(src)
        #expect(block.contains(".keyboardShortcut(\"f\", modifiers: [.command, .shift])"))
    }

    /// T102 contract: T95 ⌘⇧X strikethrough shortcut preserved.
    @Test func t95_strike_preserved() throws {
        let src = try SourceLocator.readGroup(prefixed: "ChatView")
        #expect(src.contains(".keyboardShortcut(\"x\", modifiers: [.command, .shift])"))
    }

    /// T102 contract: T93 ⌘B Bold shortcut preserved.
    @Test func t93_bold_preserved() throws {
        let src = try SourceLocator.readGroup(prefixed: "ChatView")
        #expect(src.contains(".keyboardShortcut(\"b\", modifiers: [.command])"))
    }

    /// T102 contract: T82 ⌘? shortcut preserved.
    @Test func t82_cmd_question_preserved() throws {
        let src = try SourceLocator.readGroup(prefixed: "ChatView")
        #expect(src.contains(".keyboardShortcut(\"?\", modifiers: [.command])"))
    }

    /// T102 contract: prior shortcuts preserved.
    @Test func prior_shortcuts_preserved() throws {
        let src = try SourceLocator.readGroup(prefixed: "ChatView")
        #expect(src.contains(".keyboardShortcut(\"n\", modifiers: [.command])"))
        #expect(src.contains(".keyboardShortcut(\"r\", modifiers: [.command])"))
        #expect(src.contains(".keyboardShortcut(\"d\", modifiers: [.command, .shift])"))
    }

    /// T102 contract: HStack invariant preserved.
    @Test func hstack_invariant_preserved() throws {
        //
        // row out of ChatView.swift into ChatInputBarView.swift (= the top
        // layer; = the user-interactive controls). The hidden Button("Wrap selection in blockquote") Button
        // (= a hidden keyboard-shortcut Button outside the visible input
        // row HStack) stays in ChatView.swift (= the keyboard-shortcut
        // block lives as a sibling of ScrollViewReader, not inside the
        // input row). The invariant (= Button("Wrap selection in blockquote") Button is OUTSIDE the
        // input row HStack) is now distributed across two files; = this
        // test verifies both halves exist (= .frame(minHeight: 36) is
        // only in ChatInputBarView; = Button("Wrap selection in blockquote") is only in ChatView).
        let inputBarSrc = try SourceLocator.read("Sources/WenshuApp/Features/Chat/View/ChatInputBarView.swift")
        let chatViewSrc = try SourceLocator.readGroup(prefixed: "ChatView")
        // The input row HStack's minimum height pin (= .frame(minHeight: 36); = boss v1.96/v1.97 spec: input height = 36PT = match button diameter)
        // lives ONLY in the top-layer ChatInputBarView.
        #expect(inputBarSrc.contains("DesignTokens.controlHeightLarge"))
        #expect(!chatViewSrc.contains("DesignTokens.controlHeightLarge"))
        // The Button("Wrap selection in blockquote") keyboard shortcut Button lives ONLY in
        // ChatView (= the keyboard shortcut block is a sibling of
        // ScrollViewReader; = not inside the input row).
        #expect(chatViewSrc.contains("Button(\"Wrap selection in blockquote\")"))
        #expect(!inputBarSrc.contains("Button(\"Wrap selection in blockquote\")"))
    }

    /// The code-block control's OWN binding: the text from its button label
    /// through the end of the LINE that holds its `.keyboardShortcut(…)`
    /// (= = so the clear-chat control's chord cannot satisfy it, = = and the
    /// next control's binding is not inside the slice).
    private func codeBlockControlBlock(_ src: String) -> String {
        guard let label = src.range(of: "Button(\"Wrap selection in code block\")") else { return "" }
        let after = src[label.upperBound...]
        guard let chord = after.range(of: ".keyboardShortcut(") else { return "" }
        let rest = after[chord.lowerBound...]
        guard let lineEnd = rest.firstIndex(of: "\n") else { return String(rest) }
        return String(rest[rest.startIndex ..< lineEnd])
    }
}
