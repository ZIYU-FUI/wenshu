//
//  SwiftSwitchCaseReaderTests.swift · WenshuAppTests
//
//  The cases of the reader that nine of the ten source reads go through.
//
//  WHY IT EXISTS: = = nine of the ten source reads in the two fade-in suites
//  it converted go through it (= the tenth reads a whole file). A scanner whose
//  shapes are unpinned answers a later reader nothing: = = which brace
//  ends a body, = = what a `default:` is, = = which switch a label is read
//  out of. Each shape below is a case with a name, so the behaviour is a
//  decision the next change has to overturn on purpose.
//
//  TWO OF THESE CASES PIN A LIMIT, NOT A PROMISE: the same-indent brace
//  and the swallowed `default:` are shapes the reader does not claim, and
//  the cases hold what it answers today (= the reader's own header names
//  the rule) so the silence has a name in the tree.
//
//  TEETH: = = each case turns red when the rule it names is stubbed out of
//  the reader. A case no mutant turns red pins nothing, = = which is the
//  failure this suite exists to remove.
//
//  NO TRAP IS A LEGAL ANSWER HERE. A missing anchor comes back as nil and
//  is reported by name; the run that died on a force-unwrap printed no
//  issue line at all, and every other suite's result died with it.
//

import Foundation
import Testing

@Suite("SwiftSwitchCaseReader (the case-body scanner's own shapes)")
struct SwiftSwitchCaseReaderTests {
    /// The modifier the streaming cases apply, counted in the real file.
    private static let transition = ".transition(.wenshuThinkingAppear())"
    /// The production switch that nine of the ten source reads are read out of.
    private static let switchPath =
        "Sources/WenshuApp/Features/Chat/View/ChatPartView.swift"

    /// Everything after the case line. The two spellings of a case differ on
    /// the case line ALONE, so the tail is what has to agree.
    private static func tail(_ block: String) -> String {
        block.split(separator: "\n", omittingEmptySubsequences: false)
            .dropFirst()
            .joined(separator: "\n")
    }

    /// Count of the transition inside one block's text.
    private static func applications(_ block: String) -> Int {
        block.components(separatedBy: transition).count - 1
    }

    /// The tree carries no case with this label, so the reader answers nil.
    @Test func absent_label_reads_nil() {
        let src = """
        switch part {
        case .text(let s):
            textRow(for: s)
        case .plan(let p):
            planView(p)
        }
        """
        #expect(SwiftSwitchCaseReader.caseSpan(in: src, label: ".missing") == nil)
        #expect(SwiftSwitchCaseReader.caseText(in: src, label: ".missing") == nil)
    }

    /// `case .text(let s):` and `case let .text(s):` are one case in Swift,
    /// so one reader must resolve both and land on the same body.
    @Test func both_spellings_read_the_same_body() throws {
        let dotted = """
        switch part {
        case .text(let s):
            textRow(for: s)
            .transition(.madeUp())
        case .plan(let p):
            planView(p)
        }
        """
        let letFirst = """
        switch part {
        case let .text(s):
            textRow(for: s)
            .transition(.madeUp())
        case .plan(let p):
            planView(p)
        }
        """
        let a = try #require(
            SwiftSwitchCaseReader.caseText(in: dotted, label: ".text"),
            "the `case .text(let s):` spelling resolved to nothing"
        )
        let b = try #require(
            SwiftSwitchCaseReader.caseText(in: letFirst, label: ".text"),
            "the `case let .text(s):` spelling resolved to nothing"
        )
        #expect(a.split(separator: "\n").first.map(String.init) == "case .text(let s):",
                "the label-first case line is not the one the reader returned")
        #expect(b.split(separator: "\n").first.map(String.init) == "case let .text(s):",
                "the `case let` case line is not the one the reader returned")
        #expect(Self.tail(a) == Self.tail(b),
                "the two spellings landed on different bodies")
        #expect(Self.tail(a).contains("textRow(for: s)"),
                "the body a spelling resolves to is not the case's own text")
    }

    /// A switch inside a case body is deeper than the case, so neither its
    /// cases nor its brace end the body: the outer body runs past both.
    @Test func nested_switch_does_not_cut_the_body() throws {
        let src = """
        switch outer {
        case .text(let s):
            switch s.kind {
            case .deep:
                one()
            }
            afterInner()
        case .plan(let p):
            planView(p)
        }
        """
        let block = try #require(
            SwiftSwitchCaseReader.caseText(in: src, label: ".text"),
            "the nested-switch source carried no `.text` case"
        )
        #expect(block.contains("case .deep:"),
                "the inner case was read as the end of the outer body")
        #expect(block.contains("afterInner()"),
                "the outer body stopped at the nested switch, not at its own case")
        #expect(!block.contains("planView"),
                "the outer body ran past the next case of its own switch")
    }

    /// A `}` at the case's OWN indentation is the reader's switch closer, so
    /// everything written after it sits outside the body. This is a LIMIT,
    /// not a promise: = = Swift indents a case body deeper than its `case`,
    /// so a formatted tree carries no brace at the case's own indentation
    /// (= every file the anchors read is formatted). Pinned so a change to
    /// it is a decision, and so a passing negative assertion here is not
    /// mistaken for a body that was actually read whole.
    @Test func same_indent_brace_ends_the_body() throws {
        let src = """
        switch outer {
        case .text(let s):
            if s.isEmpty {
                return
        }
            afterBrace()
        case .plan(let p):
            planView(p)
        }
        """
        let block = try #require(
            SwiftSwitchCaseReader.caseText(in: src, label: ".text"),
            "the same-indent-brace source carried no `.text` case"
        )
        #expect(block.contains("return"), "the body lost what came before the brace")
        #expect(!block.contains("afterBrace()"),
                "a brace at the case's own indentation stopped ending the body")
        #expect(!block.contains("planView"), "the body ran into the next case")
    }

    /// `default:` is neither a `case` nor a closer, so it is swallowed into
    /// the body of the case before it. This is a LIMIT, not a promise: = =
    /// Swift puts `default:` last and the tree's own switch is exhaustive,
    /// carrying none, so no anchor today reads through one. Pinned so a
    /// `default:` transition is never silently counted as a case's own.
    @Test func default_clause_is_swallowed_not_split() throws {
        let src = """
        switch outer {
        case .text(let s):
            one()
        default:
            two()
        case .plan(let p):
            three()
        }
        """
        let textBlock = try #require(
            SwiftSwitchCaseReader.caseText(in: src, label: ".text"),
            "the mid-list-default source carried no `.text` case"
        )
        #expect(textBlock.contains("two()"),
                "a `default:` clause became a boundary the reader stops at")
        #expect(!textBlock.contains("three()"),
                "the body ran past the next case of its own switch")
        let planBlock = try #require(
            SwiftSwitchCaseReader.caseText(in: src, label: ".plan"),
            "the case after a `default:` stopped resolving"
        )
        #expect(planBlock.contains("three()"), "the case after a `default:` lost its own body")
        #expect(!planBlock.contains("two()"), "the case after a `default:` swallowed the default")
    }

    /// The label search starts at the top of the tree and is not scoped to a
    /// switch, so an earlier switch carrying the same label wins. `after:` is
    /// the caller's way past it, and it is a SEARCH FLOOR: the case whose
    /// line it names is still the match, only a start past that line moves.
    @Test func first_switch_wins_and_after_is_a_floor() throws {
        let src = """
        switch first {
        case .text(let a):
            fromFirst()
        }
        switch second {
        case .text(let b):
            fromSecond()
        }
        """
        let plain = try #require(
            SwiftSwitchCaseReader.caseSpan(in: src, label: ".text"),
            "no anchor resolved in a tree carrying two"
        )
        #expect(String(src[plain]).contains("fromFirst()"),
                "the unscoped search did not take the first switch")
        let past = try #require(
            SwiftSwitchCaseReader.caseText(in: src, label: ".text", after: plain.upperBound),
            "`after:` at a case's own end resolved to nothing"
        )
        #expect(past.contains("fromSecond()"),
                "`after:` did not move the anchor to the next switch")
        let selfStart = try #require(
            SwiftSwitchCaseReader.caseText(in: src, label: ".text", after: plain.lowerBound),
            "`after:` at a case's own start resolved to nothing"
        )
        #expect(selfStart.contains("fromFirst()"),
                "`after:` excluded the very line it names, so it is not a floor")
    }

    /// The tree's own numbers: one transition in each of the four streaming
    /// cases, none in the plan case, and a fifth mention in the prose above
    /// the switch (= the animation driver's note) that a body-per-case
    /// reading keeps out of the count.
    @Test func real_switch_reads_four_applications_and_a_prose_fifth() throws {
        let src = try SourceLocator.read(Self.switchPath)
        var counts: [Int] = []
        for label in [".text", ".reasoning", ".toolUse", ".toolResult", ".plan"] {
            let block = try #require(
                SwiftSwitchCaseReader.caseText(in: src, label: label),
                "ChatPartView.swift carries no `case \(label)` to read"
            )
            counts.append(Self.applications(block))
        }
        #expect(counts == [1, 1, 1, 1, 0],
                "the per-case transition counts moved off 1/1/1/1/0: \(counts)")
        #expect(counts.reduce(0, +) == 4,
                "the four streaming cases no longer carry four applications between them")
        #expect(Self.applications(src) == 5,
                "the whole file no longer carries five mentions, one of them prose")
    }
}
