// Tests/WenshuAppTests/Editor/View/EditorBottomChromeTests.swift
//
// The editor zone's bottom chrome (= the status bar, = = the shared
// footer's height, = = and the zone's own mount of the bar).
//
// WHY THESE ARE SOURCE CHECKS
//
// The bottom chrome is a mount, = = and the zone's mount is inside the
// editor's own body, = = so the join is checked where it is: = = in the
// source that carries it, = = anchored on the EXACT expression, = = so the
// mutation that changes the expression turns this red.
//
// Each check names the mutation it holds.
//

import Foundation
import Testing
@testable import WenshuApp

@Suite("the editor zone's bottom chrome")
struct EditorBottomChromeTests {
    /// The production source's code (= the house's shared mask, = = so a
    /// comment that names a symbol neither satisfies nor breaks a gate).
    private static func code(of relativePath: String) throws -> String {
        SourceCodeMask.code(of: try SourceLocator.read(relativePath))
    }

    /// T-03 ships `EditorStatusBarView` (= the bottom chrome band of
    /// the editor zone; = word count + autosave state). The band's
    /// height is not this view's own (= the shared `ChromeBottomFooter`
    /// shell owns it, = so the editor bar and the chat footer stay one
    /// canonical bottom chrome).
    @Test("EditorStatusBarView exists as the editor zone's bottom chrome (= T-03)")
    func editorStatusBarViewExists() throws {
        let code = try Self.code(of: "Sources/WenshuApp/Features/Editor/View/EditorStatusBarView.swift")
        #expect(code.contains("struct EditorStatusBarView"),
                "EditorStatusBarView must exist (= the bottom chrome band of the editor zone)")
        #expect(code.contains("ChromeBottomFooter("),
                "EditorStatusBarView must render through the shared ChromeBottomFooter shell (= one bottom-chrome component)")
        #expect(!code.contains(".frame(height:"),
                "EditorStatusBarView must NOT hardcode its own height (= the shared shell owns the band height)")
        #expect(!code.contains("cursorRectProvider"),
                "EditorStatusBarView must NOT take a cursorRectProvider (= the cursor-location chunk was removed on 2026-10-13)")
    }

    /// The bottom-chrome band's height lives in the shared component
    /// and its design token (= one height for every column bottom).
    @Test("The shared ChromeBottomFooter owns the bottom-chrome height (= T-03)")
    func sharedBottomChromeOwnsItsHeight() throws {
        let footer = try Self.code(of: "Sources/WenshuApp/Features/Chrome/View/ChromeBottomFooter.swift")
        #expect(footer.contains("DesignTokens.chromeBottomFooterHeight"),
                "ChromeBottomFooter must derive its content-row height from the shared design token")
        let tokens = try Self.code(of: "Sources/WenshuApp/DesignTokens.swift")
        #expect(tokens.contains("static let chromeBottomFooterHeight"),
                "DesignTokens must declare the chromeBottomFooterHeight token (= the one bottom-chrome height)")
    }

    /// The status bar mounts at the bottom edge of the editor zone
    /// (= the zone's `.safeAreaInset(edge: .bottom)`; = pinned, = it
    /// does NOT scroll with the text). The band takes the count the
    /// editor zone owns, = and it takes no document, = so the bar
    /// cannot measure one on every body pass. The caret rect has no
    /// reader, = = so the pipe that carried it is gone, = = and this
    /// gate keeps it gone.
    @Test("EditorView mounts EditorStatusBarView at the zone's bottom edge (= T-03)")
    func editorViewMountsStatusBar() throws {
        let code = try Self.code(of: "Sources/WenshuApp/Features/Editor/View/EditorView.swift")
        #expect(code.contains("EditorStatusBarView("),
                "EditorView must construct EditorStatusBarView (= the bottom chrome band mount)")
        #expect(code.contains(".safeAreaInset(edge: .bottom, spacing: 0)"),
                "EditorView must mount the status bar on the zone's bottom edge (= pinned, = it does not scroll with the text)")
        #expect(code.contains("wordCount: appState.activeTab?.wordCount ?? 0"),
                "EditorView must hand the status bar the active tab's own count (= the tab holds the text, = = and the status bar renders the number it is handed)")
        #expect(!code.contains("cursorRect"),
                "EditorView must NOT carry the caret rect (= no reader consumes it)")
    }
}
