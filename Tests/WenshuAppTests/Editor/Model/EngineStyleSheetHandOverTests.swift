//
//  EngineStyleSheetHandOverTests.swift · Wenshu
//
//  The sheet's hand-over to the ENGINE, held where it cannot be measured
//  through a window.
//
//  WHY THESE ARE SOURCE CHECKS
//
//  The sheet's values reach the engine through two joins that live inside
//  the editor's own view (= the engine view is keyed by the sheet's
//  fingerprint, = = and the editor hands the engine the configuration the
//  bridge built), = and neither join is reachable from a test's own call:
//  a test can read the MODEL's field, = but the JOIN is in the view.
//  So the join is checked where it is: = in the source that carries it,
//  = anchored on the EXACT expression, = so the mutation that changes the
//  expression turns this red.
//
//  Each check names the mutation it holds.
//

import Foundation
@testable import WenshuApp
import XCTest

final class EngineStyleSheetHandOverTests: XCTestCase {
    /// THE ENGINE VIEW IS KEYED BY THE SHEET'S FINGERPRINT.
    ///
    /// MUTATION: = `.id("wenshu-constant")` = computes the
    /// fingerprint and throws it away: = the engine never remounts, = so
    /// the reader's sheet change never reaches the editor, = and the
    /// bridge's own fingerprint test stays green (= it measures the
    /// fingerprint, = not the keying).
    func testTheEngineViewIsKeyedByTheFingerPrint() throws {
        let code = try Self.code(of: "Sources/WenshuApp/Features/Editor/Model/WenshuMarkdownEditor.swift")
        XCTAssertTrue(
            code.contains(".id(EngineStyleSheetBridge.fingerprint(for: styleSheet))"),
            "the engine view must be keyed by the sheet's fingerprint (= a changed sheet remounts the engine)"
        )
    }

    /// THE EDITOR HANDS THE SHEET'S TWO NEW VOICES OVER.
    ///
    /// = The roles exist in the engine (= `configuration.footnotes` and
    /// `configuration.captions`), = and the sheet's sizes reach them
    /// only if the editor WRITES them into the configuration it gives
    /// the engine. = So the hand-over itself is a join, = and a join in
    /// a view's own body is a source check (= the house's own idiom for
    /// this seam, = = the engine keying above).
    ///
    /// MUTATION: = the hand-over leaves the two knobs at the engine's
    /// default (= the sheet's sizes never reach the screen) = = and the
    /// bridge's own mapping tests stay green (= they measure the
    /// mapping, = not the hand-over).
    ///
    /// The hand-over is the BRIDGE's own (= the mapping is domain
    /// knowledge, = = and the editor's view holds no mapping of its
    /// own), = = and the editor hands the engine the configuration the
    /// bridge built.
    func testTheEditorHandsTheContentRolesOver() throws {
        let bridge = try Self.code(of: "Sources/WenshuApp/Features/Editor/Model/EngineStyleSheetBridge.swift")
        XCTAssertTrue(
            bridge.contains("configuration.footnotes = footnoteStyle(for: sheet)"),
            "the sheet's note voice must reach the configuration (= a footnote that wears no voice of its own)"
        )
        XCTAssertTrue(
            bridge.contains("configuration.captions = captionStyle(for: sheet)"),
            "the sheet's caption sizes must reach the configuration (= a caption that wears no size of its own)"
        )
        let code = try Self.code(of: "Sources/WenshuApp/Features/Editor/Model/WenshuMarkdownEditor.swift")
        XCTAssertTrue(
            code.contains("configuration: surface.configuration"),
            "the editor must hand the engine the configuration that carries the sheet's voices"
        )
    }

    /// The production source, with its comments and its string literals
    /// blanked (= the house's shared mask, = = so an anchor can never be
    /// satisfied by a comment).
    private static func code(of relativePath: String) throws -> String {
        try SourceCodeMask.code(of: SourceLocator.read(relativePath))
    }
}
