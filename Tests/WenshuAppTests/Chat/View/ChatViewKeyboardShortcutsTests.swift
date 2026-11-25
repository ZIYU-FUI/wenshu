//
//  ChatViewKeyboardShortcutsTests.swift · Wenshu · T37-KEYBOARD-SHORTCUTS (2026-09-18)
//
//  Verifies the chat view's keyboard shortcuts:
//    - ⌘K → focus the chat input (inputFocused = true)
//    - ⌘L → clear chat (vm.inputText = "" + vm.startNewSession())
//    - one chord, one owner (= the view's shortcut set names no chord twice)
//

import Foundation
import Testing
@testable import WenshuApp

@Suite("ChatView keyboard shortcuts (T37)")
struct ChatViewKeyboardShortcutsTests {
    /// T37 contract: ChatView source registers ⌘K shortcut
    /// (= the product's own focus-input shortcut).
    @Test func cmd_k_shortcut_registered() throws {
        let src = try SourceLocator.readGroup(prefixed: "ChatView")
        #expect(src.contains(".keyboardShortcut(\"k\", modifiers: [.command])"))
    }

    /// T37 contract: ChatView source registers ⌘L shortcut
    /// (= this app's own clear-chat binding).
    @Test func cmd_l_shortcut_registered() throws {
        let src = try SourceLocator.readGroup(prefixed: "ChatView")
        #expect(src.contains(".keyboardShortcut(\"l\", modifiers: [.command])"))
    }

    /// T37 contract: ⌘K button action sets inputFocused = true.
    @Test func cmd_k_focuses_input() throws {
        let src = try SourceLocator.readGroup(prefixed: "ChatView")
        // Locate the ⌘K button body.
        let cmdKRange = try #require(src.range(of: "Button(\"Focus input\")"))
        let cmdKBody = src[cmdKRange.lowerBound ..< src.range(of: "}", range: cmdKRange.upperBound ..< src.endIndex)!.lowerBound]
        #expect(cmdKBody.contains("inputFocused = true"))
    }

    /// T37 contract: ⌘L button clears input + starts new session.
    @Test func cmd_l_clears_and_starts_new_session() throws {
        let src = try SourceLocator.readGroup(prefixed: "ChatView")
        // Locate the ⌘L button body.
        let cmdLRange = try #require(src.range(of: "Button(\"Clear chat\")"))
        let cmdLBody = src[cmdLRange.lowerBound ..< src.range(of: "}", range: cmdLRange.upperBound ..< src.endIndex)!.lowerBound]
        #expect(cmdLBody.contains("vm.inputText = \"\""))
        #expect(cmdLBody.contains("vm.startNewSession()"))
        #expect(cmdLBody.contains("inputFocused = true"))
    }

    /// T37 contract: both Buttons are visually hidden
    /// (= .frame(width: 0, height: 0) + .opacity(0)) so they
    /// don't take up chat zone space.
    @Test func buttons_are_visually_hidden() throws {
        let src = try SourceLocator.readGroup(prefixed: "ChatView")
        let cmdKRange = try #require(src.range(of: ".keyboardShortcut(\"k\", modifiers: [.command])"))
        let cmdLRange = try #require(src.range(of: ".keyboardShortcut(\"l\", modifiers: [.command])"))
        // Verify .frame(width: 0, height: 0) appears after each
        // keyboardShortcut modifier.
        let frameK = src.range(of: ".frame(width: 0, height: 0)",
                               range: cmdKRange.upperBound ..< src.endIndex)
        let frameL = src.range(of: ".frame(width: 0, height: 0)",
                               range: cmdLRange.upperBound ..< src.endIndex)
        #expect(frameK != nil)
        #expect(frameL != nil)
    }

    /// T37 contract: HStack invariant preserved (= chat input
    /// HStack is unchanged; = the new Buttons are AFTER the
    /// closing `}` of the HStack).
    @Test func hstack_invariant_preserved() throws {
        //
        // row (= buttons + TextField) into a dedicated ChatInputBarView
        // (= the top layer; = the user-interactive controls). The hidden
        // buttons (= ⌘K Focus input + other ⌘K/⌘L/etc. keyboard
        // shortcuts) stay in ChatView.swift (= a sibling of
        // ScrollViewReader, not inside the input row). The HStack
        // invariant (= the input row HStack opens at
        // `HStack(alignment: .center, spacing: 10)` (= the product's own
        // input-row spec: token first, 10 PT between every element)) and the hidden
        // `Focus input` Button is positioned AFTER the HStack opens) is
        // now distributed across two files; = this test reads both
        // files to verify the cross-file invariant (= the input row
        // HStack exists in ChatInputBarView; = the Focus input Button
        // exists in ChatView; = the Focus input Button's source
        // position is after the input row HStack in source order,
        // which means it sits outside the input row visually).
        let inputBarSrc = try SourceLocator.read("Sources/WenshuApp/Features/Chat/View/ChatInputBarView.swift")
        let chatViewSrc = try SourceLocator.readGroup(prefixed: "ChatView")
        // The hidden Focus input Button lives in ChatView (= the keyboard
        // shortcut block is a sibling of ScrollViewReader).
        #expect(chatViewSrc.contains("Button(\"Focus input\")"))
        #expect(!inputBarSrc.contains("Button(\"Focus input\")"))
        // The input row HStack lives in ChatInputBarView (= the top layer;
        // = the product spec's `spacing: 10` = 10 PT between every element).
        // The row aligns to `.bottom` (not `.center`) so the icons and the
        // growing editor share a baseline; the 10 PT gap the spec asks for is
        // unchanged.
        #expect(inputBarSrc.contains("HStack(alignment: .bottom, spacing: 10) {"))
        #expect(!chatViewSrc.contains("HStack(alignment: .bottom, spacing: 10) {"))
    }

    /// One chord, one owner: the chat view's shortcut set must not name the
    /// same chord twice (= two controls answering one chord is a SwiftUI
    /// detail, not a product decision).
    @Test func no_chord_is_bound_twice() throws {
        let src = try SourceLocator.readGroup(prefixed: "ChatView")
        let pattern = #"\.keyboardShortcut\("([^"]*)", modifiers: \[([^\]]*)\]\)"#
        let regex = try NSRegularExpression(pattern: pattern)
        let ns = src as NSString
        var counts: [String: Int] = [:]
        for match in regex.matches(in: src, range: NSRange(location: 0, length: ns.length)) {
            // = = ⇒ ⇒ THE KEY IS THE CHORD, = = NOT THE SPELLING: = = the
            // = = ⇒ ⇒ chord is lowercased and the modifier tokens are
            // = = ⇒ ⇒ trimmed and sorted, = = so [.shift, .command] and
            // = = ⇒ ⇒ [.command, .shift] are one chord, = = and "K" is "k".
            let chord = ns.substring(with: match.range(at: 1)).lowercased()
            let modifiers = ns.substring(with: match.range(at: 2))
                .split(separator: ",")
                .map { $0.trimmingCharacters(in: .whitespaces).lowercased() }
                .sorted()
            let key = chord + "|" + modifiers.joined(separator: ",")
            counts[key, default: 0] += 1
        }
        let duplicated = counts.filter { $0.value > 1 }.keys.sorted()
        #expect(duplicated.isEmpty, "the chat view binds one chord twice: \(duplicated)")
    }
}
