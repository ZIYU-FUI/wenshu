//
//  ChatPartViewToolUseFadeInTests.swift · Wenshu · T41-TOOL-USE-FADEIN (2026-09-18)
//
//  Verifies that the tool-use + tool-result cases in ChatPartRow
//  ALSO use the wenshuThinkingAppear transition (= T40 only
//  applied it to reasoning; = T41 extends it to the rest of the
//  streamed parts).
//
//  HOW A CASE IS LOCATED: = = by its LABEL (= `.toolUse`), not by the
//  spelling of its binding. Swift accepts `case .toolUse(let tu):` and
//  `case let .toolUse(tu):` for the same case, and the tree moved from
//  the first to the second (= commit 97ac0dfde5), so a test that pinned
//  the first spelling force-unwrapped a nil range, the test PROCESS died
//  on the trap (= signal 5), and the run printed no issue line at all (=
//  the failure was unreadable and every other suite's result died with
//  it). All five source reads here go through SwiftSwitchCaseReader, and a
//  missing anchor is reported BY NAME instead of trapping.
//

import Foundation
import Testing
@testable import WenshuApp

@Suite("ChatPartView tool-use fade-in (T41)")
struct ChatPartViewToolUseFadeInTests {
    /// The production file the switch cases are read from.
    private static let switchPath =
        "Sources/WenshuApp/Features/Chat/View/ChatPartView.swift"
    /// The transition the four streaming cases apply.
    private static let transition = ".transition(.wenshuThinkingAppear())"

    /// T41 contract: ChatPartRow's .toolUse case applies
    /// .transition(.wenshuThinkingAppear()).
    @Test func toolUse_case_applies_transition() throws {
        let src = try SourceLocator.read(Self.switchPath)
        let toolUseBlock = try #require(
            SwiftSwitchCaseReader.caseText(in: src, label: ".toolUse"),
            "ChatPartView.swift carries no `case .toolUse` to read"
        )
        #expect(toolUseBlock.contains(Self.transition))
    }

    /// T41 contract: ChatPartRow's .toolResult case ALSO applies
    /// the transition (= both halves of the tool lifecycle fade in).
    @Test func toolResult_case_applies_transition() throws {
        let src = try SourceLocator.read(Self.switchPath)
        let toolResultBlock = try #require(
            SwiftSwitchCaseReader.caseText(in: src, label: ".toolResult"),
            "ChatPartView.swift carries no `case .toolResult` to read"
        )
        #expect(toolResultBlock.contains(Self.transition))
    }

    /// T41 contract: the .reasoning case still applies the
    /// transition (= T40 not regressed).
    @Test func reasoning_case_still_applies_transition() throws {
        let src = try SourceLocator.read(Self.switchPath)
        let reasoningBlock = try #require(
            SwiftSwitchCaseReader.caseText(in: src, label: ".reasoning"),
            "ChatPartView.swift carries no `case .reasoning` to read"
        )
        #expect(reasoningBlock.contains(Self.transition))
    }

    /// T41 contract: the count of .transition(.wenshuThinkingAppear())
    /// calls in ChatPartRow is 4 (= reasoning + toolUse + toolResult
    /// + text = T49 added text).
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

    /// T41 contract: .plan case does NOT apply the transition
    /// (= only streaming-event parts animate; = plan is static).
    @Test func plan_case_doesnt_apply_transition() throws {
        let src = try SourceLocator.read(Self.switchPath)
        let planBlock = try #require(
            SwiftSwitchCaseReader.caseText(in: src, label: ".plan"),
            "ChatPartView.swift carries no `case .plan` to read"
        )
        #expect(!planBlock.contains(Self.transition),
                "the .plan case must not apply the streaming transition")
    }
}
