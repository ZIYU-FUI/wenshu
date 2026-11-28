//
//  ChatPartViewTextFadeInTests.swift · Wenshu · T49-TEXT-FADEIN (2026-09-18)
//
//  Verifies that the .text case in ChatPartRow's switch ALSO
//  applies the wenshuThinkingAppear transition (= T49 extends
//  the fade-in pattern from T40 reasoning + T41 tool to text
//  parts as well).
//
//  HOW A CASE IS LOCATED: = = by its LABEL (= `.text`), not by the
//  spelling of its binding. Swift accepts `case .text(let s):` and
//  `case let .text(s):` for the same case, and the tree moved from the
//  first to the second (= commit 97ac0dfde5), so a test that pinned the
//  first spelling force-unwrapped a nil range, the test PROCESS died on
//  the trap (= signal 5), and the run printed no issue line at all (= the
//  failure was unreadable and every other suite's result died with it).
//  Four of the five source reads here go through SwiftSwitchCaseReader; the
//  fifth (t42_stream_cursor_preserved, :85) reads a whole file, not a case.
//

import Foundation
import Testing
@testable import WenshuApp

@Suite("ChatPartView text fade-in (T49)")
struct ChatPartViewTextFadeInTests {
    /// The production file the switch cases are read from.
    private static let switchPath =
        "Sources/WenshuApp/Features/Chat/View/ChatPartView.swift"
    /// The transition the four streaming cases apply.
    private static let transition = ".transition(.wenshuThinkingAppear())"

    /// T49 contract: .text case applies .transition(.wenshuThinkingAppear()).
    @Test func text_case_applies_transition() throws {
        let src = try SourceLocator.read(Self.switchPath)
        let textBlock = try #require(
            SwiftSwitchCaseReader.caseText(in: src, label: ".text"),
            "ChatPartView.swift carries no `case .text` to read"
        )
        #expect(textBlock.contains(Self.transition))
    }

    /// T49 contract: T40 reasoning case still applies transition.
    @Test func reasoning_case_still_applies_transition() throws {
        let src = try SourceLocator.read(Self.switchPath)
        let reasoningBlock = try #require(
            SwiftSwitchCaseReader.caseText(in: src, label: ".reasoning"),
            "ChatPartView.swift carries no `case .reasoning` to read"
        )
        #expect(reasoningBlock.contains(Self.transition))
    }

    /// T49 contract: T41 tool cases still apply transitions.
    @Test func tool_cases_still_apply_transitions() throws {
        let src = try SourceLocator.read(Self.switchPath)
        let toolUseBlock = try #require(
            SwiftSwitchCaseReader.caseText(in: src, label: ".toolUse"),
            "ChatPartView.swift carries no `case .toolUse` to read"
        )
        #expect(toolUseBlock.contains(Self.transition))
    }

    /// T49 contract: total transition count in ChatPartRow
    /// switch is now 4 (= reasoning + toolUse + toolResult + text).
    ///
    /// The count is taken over the FOUR CASES themselves (= each one's own
    /// body), not over the switch's text: the switch's surroundings carry
    /// prose that names the same transition (= the animation driver's note),
    /// and a count over the switch's whole text reads that prose as a
    /// fifth application.
    @Test func transition_applied_to_four_cases() throws {
        let src = try SourceLocator.read(Self.switchPath)
        var count = 0
        for label in [".text", ".reasoning", ".toolUse", ".toolResult"] {
            let block = try #require(
                SwiftSwitchCaseReader.caseText(in: src, label: label),
                "ChatPartView.swift carries no `case \(label)` to read"
            )
            count += block.components(separatedBy: Self.transition).count - 1
        }
        #expect(count == 4,
                "expected 4 transitions (= text + reasoning + toolUse + toolResult); got \(count)")
    }

    /// T49 contract: T42 streaming cursor on text part preserved.
    @Test func t42_stream_cursor_preserved() throws {
        // The streaming cursor TimelineView lives in ChatTextPartView
        // (not in ChatPartView's switch case).
        let src = try SourceLocator.read("Sources/WenshuApp/Features/Chat/View/ChatTextPartView.swift")
        #expect(src.contains("TimelineView(.periodic(from: .now, by: 0.5))"))
    }
}
