//
//  EditorStatusBarWordCountTests.swift · Wenshu
//
//  The status bar renders the count it is given.
//
//  ⇒ THE COUNT HAS ONE OWNER: = = the editor's own counter produces
//  the number (= `WordCounter.charactersNoSpaces`), = = and the bar
//  renders the number it is handed. = = ⇒ ⇒ AND THE BAR MEASURES
//  NOTHING: = = the bar holds no document, = = so the number it shows
//  and the number the counter produced cannot drift apart, = = and no
//  document is scanned on a body pass.
//
//  Coverage (= 6 tests):
//    1.  the bar renders the count the editor's counter produced
//    2.  the bar renders a count no scan of any document could produce
//    3.  the bar's own source holds no measure
//    4.  the bar's RENDERED pixels carry the count it is given
//    5.  the count has one owner in the tree (= where the number lives)
//    6.  the tab carries the count of its own text (= what it holds)
//
//  ⇒ ⇒ ⇒ ⇒ ⇒ AND WHY #3 AND #4 BOTH EXIST: = = the label property and
//  the pixels are two different observables, = = and a body that
//  renders something other than the label (= = a literal, = = or a
//  second measure) is green on the label case and red here. = = ⇒ And
//  the pair is not vacuous: = the first says "the count does not reach
//  the pixels", = = and the second says "the count does reach them".

import AppKit
import Foundation
import SwiftUI
import Testing
@testable import WenshuApp

@Suite("the status bar renders the count it is given")
struct EditorStatusBarWordCountTests {

    /// ⇒ ONE OWNER, ONE NUMBER: = = the bar's label must carry the
    /// count the editor's counter produced.
    @Test("the bar renders the count the editor's counter produced")
    func theBarRendersTheCountTheCounterProduced() {
        let document = "林黛玉进贾府，= the quick brown fox.\n第二段。\n"
        let count = WordCounter.charactersNoSpaces(document)
        let bar = Self.bar(wordCount: count)
        #expect(
            bar.wordCountLabel == "\(count.formatted(.number)) 字",
            "the status bar's label must carry the count the editor's counter produced"
        )
    }

    /// ⇒ AND THE BAR HAS NO DOCUMENT TO MEASURE: = = a count no scan
    /// could produce still reaches the label, = = so the label's number
    /// comes from the count and not from a measure of the text.
    @Test("the bar renders a count no scan of any document could produce")
    func theBarRendersACountNoScanCouldProduce() {
        let count = 4027
        let bar = Self.bar(wordCount: count)
        #expect(
            bar.wordCountLabel == "4,027 字",
            "the status bar must render the count it is given (= it must not measure a document)"
        )
    }

    /// ⇒ AND THE BAR'S OWN SOURCE HOLDS NO MEASURE: = = the measure
    /// cannot come back through a second call in the bar's file.
    @Test("the bar's own source holds no measure")
    func theBarsSourceHoldsNoMeasure() throws {
        let path = SourceLocator.path("Sources/WenshuApp/Features/Editor/View/EditorStatusBarView.swift")
        let source = try String(contentsOfFile: path, encoding: .utf8)
        let code = source
            .components(separatedBy: "\n")
            .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
            .joined(separator: "\n")
        #expect(
            !code.contains("charactersNoSpaces"),
            "the status bar must not call the counter (= the count has one owner)"
        )
        #expect(
            !code.contains("textProvider"),
            "the status bar must not take the document (= the count is given to it)"
        )
        #expect(
            !code.contains("isDirtyProvider") && !code.contains("isAutosavingProvider"),
            "the status bar must not take the flags as closures (= the dirty flag costs a whole-document comparison, = so it is asked once)"
        )
        #expect(
            code.contains("Text(wordCountLabel)"),
            "the status bar's body must render the label property (= the statement the test reads is the one the body draws)"
        )
    }

    /// ⇒ ⇒ ⇒ AND THE COUNT HAS ONE OWNER: = = the number is produced
    /// by the editor's own counter, = = and a second owner of it (= =
    /// a sink the editor writes beside its own state) would leave every
    /// other gate green. = = ⇒ ⇒ So the tree is read: = = the app's own
    /// files, = = and the count's declaration and the count's write must
    /// both live in the one file that owns them.
    @Test("the count has one owner in the tree")
    func theCountHasOneOwnerInTheTree() throws {
        let files = try SourceLocator.swiftFilesUnderSources()
            .filter { $0.hasPrefix("Sources/WenshuApp/") }
        #expect(!files.isEmpty,
                "the tree reader must find the app's own production files (= it never passes on a tree it cannot read)")

        var declaring: [String] = []
        var writing: [String] = []
        for file in files {
            let source = try SourceLocator.read(file)
            let code = source
                .components(separatedBy: "\n")
                .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
                .joined(separator: "\n")
            if code.range(of: "\\bvar\\s+wordCount\\b", options: .regularExpression) != nil {
                declaring.append(file)
            }
            if code.range(of: "\\bwordCount\\s*=", options: .regularExpression) != nil {
                writing.append(file)
            }
        }
        #expect(
            declaring == ["Sources/WenshuApp/Shared/State/AppState.swift"],
            "the tab's own file is the only file that declares the count (= a second owner would leave every other gate green): \(declaring)"
        )
        #expect(
            writing == ["Sources/WenshuApp/Shared/State/AppState.swift"],
            "the tab's own file is the only file that writes the count (= a second owner would leave every other gate green): \(writing)"
        )
    }

    /// ⇒ ⇒ AND THE OWNER HOLDS ITS TAB'S OWN NUMBER: = the tree check above
    /// says WHERE the count lives, = and this says WHAT it holds: = the number
    /// on a tab is the count of THAT tab's text, = so a tab that is not on
    /// screen keeps its own number, = and the number a switch lands on is
    /// the count of the text the tab it landed on carries.
    @MainActor
    @Test("the tab carries the count of its own text")
    func theTabCarriesItsOwnCount() {
        let shown = "林怉玉进贾府， the quick brown fox.\n"
        let other = "山雨欲来风满楼"
        #expect(WordCounter.charactersNoSpaces(shown) == 24,
                "the fixture counts to the number this test holds")
        #expect(WordCounter.charactersNoSpaces(other) == 7,
                "the second fixture counts differently")
        let first = EditorTab(id: UUID(), documentPath: nil, draft: shown,
                              originalBody: shown)
        let second = EditorTab(id: UUID(), documentPath: nil, draft: other,
                               originalBody: other)
        #expect(first.wordCount == 24,
                "a tab is built carrying the count of the text it holds")
        #expect(second.wordCount == 7,
                "another tab carries its own number, not the first one's")
        // The measure runs where the text changes, = so writing a tab moves
        // that tab's own number (= and the count is not a slot the view
        // keeps beside the tabs).
        first.draft += other
        #expect(first.wordCount == 24 + 7,
                "writing the text moves the count the same tab carries")
        #expect(second.wordCount == 7,
                "writing one tab cannot move the number another tab holds")
    }

    /// ⇒ ⇒ ⇒ **⇒ AND THE PIXELS** (= = what the reader actually sees):
    /// = = the SAME count must paint the SAME pixels, = = and a
    /// DIFFERENT count must paint DIFFERENT pixels.
    @MainActor
    @Test("the status bar's RENDERED pixels carry the count it is given")
    func theStatusBarPixelsCarryTheCount() throws {
        let first = try Self.pixels(wordCount: 280)
        let second = try Self.pixels(wordCount: 280)
        let third = try Self.pixels(wordCount: 287)

        #expect(
            first == second,
            "the status bar painted something that changed between two renders of the same count"
        )
        #expect(
            first != third,
            "the status bar painted a constant (= a different count must paint different pixels)"
        )
    }

    // MARK: - Helpers

    private static func bar(wordCount: Int) -> EditorStatusBarView {
        EditorStatusBarView(
            wordCount: wordCount,
            isDirty: false,
            isAutosaving: false,
            externalChange: nil
        )
    }

    /// The status bar's painted pixels, as the bytes it drew.
    ///
    /// ⇒ WHY A REAL WINDOW: = = the bar's own ink is a DYNAMIC system
    /// colour, = = and a windowless hosting view has NO appearance
    /// context, = = so the dynamic colour resolves to NOTHING and the
    /// label paints NO pixels. = = ⇒ And the backdrop is painted
    /// first, = = so a pixel that differs from it is a pixel the view
    /// drew.
    @MainActor
    private static func pixels(wordCount: Int) throws -> Data {
        let view = Self.bar(wordCount: wordCount)
            .frame(width: 400, alignment: .leading)

        let hosting = NSHostingView(rootView: AnyView(view))
        hosting.frame = NSRect(x: 0, y: 0, width: 400, height: 60)
        let window = NSWindow(
            contentRect: hosting.frame,
            styleMask: [.titled],
            backing: .buffered,
            defer: false
        )
        // A ground the bar's own surface cannot be mistaken for.
        window.backgroundColor = .magenta
        window.contentView = hosting
        window.orderFront(nil)
        hosting.layoutSubtreeIfNeeded()
        RunLoop.current.run(until: Date().addingTimeInterval(0.4))
        hosting.layoutSubtreeIfNeeded()

        guard let rep = hosting.bitmapImageRepForCachingDisplay(in: hosting.bounds) else {
            throw CocoaError(.fileReadUnknown)
        }
        rep.size = hosting.bounds.size
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        NSColor.magenta.setFill()
        hosting.bounds.fill()
        NSGraphicsContext.restoreGraphicsState()
        hosting.cacheDisplay(in: hosting.bounds, to: rep)

        guard let data = rep.bitmapData else { throw CocoaError(.fileReadUnknown) }
        return Data(bytes: data, count: rep.bytesPerRow * rep.pixelsHigh)
    }
}
