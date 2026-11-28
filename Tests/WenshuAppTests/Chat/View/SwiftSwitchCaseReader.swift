//
//  SwiftSwitchCaseReader.swift · WenshuAppTests
//
//  The reader for a switch case's BODY, when the tree's own text is the
//  subject under test.
//
//  WHY IT EXISTS: = = a source-text test that pins ONE spelling of a
//  case label dies when the production file is reformatted into the other
//  spelling. Swift accepts `case .text(let s):` and `case let .text(s):`
//  for the same case, and the tree moved from the first to the second
//  (= commit 97ac0dfde5). A test that pinned the first spelling then
//  force-unwrapped a nil `range(of:)` result, the test PROCESS died on
//  the trap (= signal 5), and the whole run printed no issue lines at
//  all (= so the failure was not even readable, and every other suite's
//  result was lost with it).
//
//  ⇒ ⇒ AND THE SECOND HALF IS THE POINT: = = a missing anchor must
//  FAIL WITH A NAMED REASON, not kill the process. So this reader
//  returns an OPTIONAL and the caller reports the reason (= "no case
//  labelled .text"), which is a readable failure, instead of unwrapping
//  nil.
//
//  ⇒ ⇒ AND IT READS THE LABEL, NOT THE BINDING: = = the case's NAME is
//  the thing a reader cares about (= `.text`), and the binding's shape
//  (= `let s` vs `s`) is a formatting choice the production file is free
//  to make. So the reader accepts EITHER spelling, and a reformatting
//  moves neither the anchor nor the test.
//
//  ⇒ ⇒ AND THE BODY IS THE CASE'S OWN SPAN: = = a case's body runs to
//  the next `case` at the same indentation, or to the switch's closing
//  brace, whichever comes first, so the body a test measures is the
//  case's body and not the rest of the file.
//
//  ⇒ ⇒ AND TWO SHAPES ARE OUT OF CONTRACT: = = this is a text scanner,
//  not a parser, so a `}` written at the case's OWN indentation ends the
//  body even when more code follows it, and a `default:` is neither a
//  `case` nor a closer, so it is read INTO the body before it. = = A
//  formatted tree carries neither: = = an indentation rule puts a case
//  body deeper than its `case`, and `default:` belongs last, so the
//  exhaustive switches the anchors read carry none. = = Both limits are
//  pinned by name in `SwiftSwitchCaseReaderTests.swift`, = = so a tree
//  that starts carrying either shape fails a named case instead of
//  passing an assertion that never read the body.
//

import Foundation

/// Reads a Swift switch case's body out of a source file's text.
enum SwiftSwitchCaseReader {
    /// The text of the `case` whose LABEL is `label` (the `.text` of
    /// `case .text(let s):` / `case let .text(s):`).
    ///
    /// - Parameters:
    ///   - source: the production file's text.
    ///   - label: the case's label, with its leading dot (= `.text`).
    ///   - after: an optional earlier offset: the search starts after
    ///     this index, so a caller can ask for "the `.toolUse` case
    ///     AFTER this one" without matching the first occurrence.
    /// - Returns: the case's span, or nil when the tree carries no such
    ///   case (= the caller reports that as a named failure, never as a
    ///   trap).
    ///
    /// WHY THE LABEL AND NOT THE BINDING: Swift accepts
    /// `case .text(let s):` and `case let .text(s):` for the same case,
    /// and a tree that rewrites one into the other must not break a test
    /// that reads the case. The two spellings differ in WHERE the `let`
    /// sits, so the reader matches the label's own text and lets the
    /// rest of the line be whatever the tree wrote.
    static func caseSpan(in source: String,
                         label: String,
                         after start: String.Index? = nil) -> Range<String.Index>?
    {
        let wanted = label.hasPrefix(".") ? String(label.dropFirst()) : label
        let utf8 = Array(source.utf8)

        /// The offset of the line that contains `offset`.
        func lineStart(at offset: Int) -> Int {
            var i = offset
            while i > 0, utf8[i - 1] != 0x0A {
                i -= 1
            }
            return i
        }
        func lineEnd(at offset: Int) -> Int {
            var i = offset
            while i < utf8.count, utf8[i] != 0x0A {
                i += 1
            }
            return i
        }
        func text(_ range: Range<Int>) -> String {
            String(decoding: utf8[range], as: UTF8.self)
        }
        func indentation(_ line: String) -> String {
            String(line.prefix { $0 == " " || $0 == "\t" })
        }
        func trimmed(_ line: String) -> String {
            String(line.drop { $0 == " " || $0 == "\t" })
        }

        var cursor = start.map { source.utf8.distance(from: source.utf8.startIndex, to: $0) } ?? 0
        var caseStart: Int?
        var caseIndent = ""

        while cursor < utf8.count {
            let end = lineEnd(at: cursor)
            let line = text(cursor ..< end)
            let bare = trimmed(line)
            if bare.hasPrefix("case ") {
                // The label's own name: the first `.name` after `case`.
                if let dot = bare.firstIndex(of: ".") {
                    let after = bare[bare.index(after: dot)...]
                    let name = after.prefix { $0.isLetter || $0.isNumber || $0 == "_" }
                    if name == wanted {
                        caseStart = cursor
                        caseIndent = indentation(line)
                        break
                    }
                }
            }
            cursor = end + 1
        }
        guard let start = caseStart else { return nil }

        // The body runs to the next `case` at the SAME indentation, or to
        // the switch's closing brace (= a `}` at that indentation), so the
        // LAST case's body ends with its switch and not with the file.
        var bodyEnd = utf8.count
        var scan = lineEnd(at: start) + 1
        while scan < utf8.count {
            let end = lineEnd(at: scan)
            let line = text(scan ..< end)
            let bare = trimmed(line)
            let isNextCase = bare.hasPrefix("case ")
            let isCloser = bare == "}" || bare == "})"
            if isNextCase || isCloser, indentation(line) == caseIndent {
                bodyEnd = scan
                break
            }
            scan = end + 1
        }

        let view = source.utf8
        let lower = view.index(view.startIndex, offsetBy: start)
        let upper = view.index(view.startIndex, offsetBy: bodyEnd)
        return lower ..< upper
    }

    /// The text of the `case` whose LABEL is `label`, or nil.
    static func caseText(in source: String,
                         label: String,
                         after start: String.Index? = nil) -> String?
    {
        guard let span = caseSpan(in: source, label: label, after: start) else { return nil }
        return String(source[span])
    }
}
