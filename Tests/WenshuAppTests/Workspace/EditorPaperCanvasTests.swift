// EditorPaperCanvasTests.swift · Wenshu
//
// The editor's document surface is ONE layer: = the editor body
// carries the frame it needs, = and the file that wrapped it is gone.
//
// ⇒ ⇒ AND THE GUARDS READ THE BODY: = = the code lines, = = with the
// comments stripped. = = A guard that reads a file's comments passes on
// the narration, = = and the narration described a paper sheet, = = a
// ScrollView, = = and a centring anchor that the body never had. = =
// ⇒ ⇒ ⇒ So every case here reads what the app runs.

import Foundation
import SwiftUI
import Testing
@testable import WenshuApp

@Suite("the editor's document surface is one layer")
struct EditorPaperCanvasTests {

    private static var editorViewPath: String {
        SourceLocator.path("Sources/WenshuApp/Features/Editor/View/EditorView.swift")
    }

    /// The editor body's code lines (= the comments stripped, = so a
    /// guard reads what the app runs).
    private func editorBodyCode() throws -> String {
        let source = try String(contentsOfFile: Self.editorViewPath, encoding: .utf8)
        return source
            .components(separatedBy: "\n")
            .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
            .joined(separator: "\n")
    }

    /// ⇒ THE WRAPPER IS GONE: = = a second layer around the engine's
    /// hosting view is the thing this guard holds off.
    @Test("the canvas wrapper file is gone")
    func theCanvasWrapperFileIsGone() {
        let path = SourceLocator.path("Sources/WenshuApp/Features/Editor/View/EditorPaperCanvas.swift")
        #expect(
            !FileManager.default.fileExists(atPath: path),
            "the editor's document surface must not keep a wrapper layer (= the editor body carries the frame itself)"
        )
    }

    /// ⇒ THE GROUP'S OWN BLOCK: = = the editor body carries the frame
    /// TWICE (= = once on the group that holds the engine's views, = =
    /// and once on the outer column that holds the zone), = = so a
    /// guard that reads the file's FIRST frame cannot tell the two
    /// apart. = = ⇒ ⇒ So the guard reads the group's own block: = =
    /// the lines between the group and the safe-area inset that
    /// follows it, = = and the frame that counts is the one inside it.
    private func groupBlock(_ code: String) -> (group: Int, engine: Int, safeArea: Int)? {
        let lines = code.components(separatedBy: "\n")
        guard let group = lines.firstIndex(where: { $0.contains("Group {") }),
              let engine = lines.firstIndex(where: { $0.contains("WenshuMarkdownEditor(") }),
              let safeArea = lines.firstIndex(where: { $0.contains(".safeAreaInset(") })
        else { return nil }
        return (group, engine, safeArea)
    }

    /// ⇒ THE LINES THAT CARRY THE FRAME: = = every one of them, = =
    /// because the body holds two.
    private func frameLines(_ code: String) -> [Int] {
        let lines = code.components(separatedBy: "\n")
        return lines.indices.filter {
            lines[$0].contains(".frame(maxWidth: .infinity, maxHeight: .infinity)")
        }
    }

    /// ⇒ THE BODY CARRIES THE FRAME: = = the engine's hosting view
    /// needs a bounded parent slot, = = and the frame is what gives it
    /// one. = = ⇒ ⇒ AND IT IS THE GROUP'S OWN FRAME: = = the outer
    /// column's frame does not reach the engine, = = so the guard
    /// counts the frame inside the group's block and the outer one
    /// does not satisfy it.
    @Test("the editor body applies the frame the engine's hosting view needs")
    func theEditorBodyAppliesTheFrame() throws {
        let code = try editorBodyCode()
        guard let block = groupBlock(code) else {
            Issue.record("the editor body must hold a group, the engine's view and the safe-area inset (= the guard reads the group's own block)")
            return
        }
        #expect(
            frameLines(code).contains { $0 > block.group && $0 < block.safeArea },
            "the group that holds the engine's views must carry the frame (= the outer column's frame does not reach the engine)"
        )
    }

    /// ⇒ THE FRAME REACHES THE ENGINE'S VIEWS: = = the engine's views
    /// sit inside the group that carries the frame, = = so the frame is
    /// the engine's view's own frame and not some outer chrome's.
    @Test("the frame is applied to the group that holds the engine's views")
    func theFrameReachesTheEnginesViews() throws {
        let code = try editorBodyCode()
        guard let block = groupBlock(code) else {
            Issue.record("the editor body must hold a group, the engine's view and the safe-area inset (= the guard reads the group's own block)")
            return
        }
        #expect(
            frameLines(code).contains { $0 > block.engine && $0 < block.safeArea },
            "the engine's view must sit inside the group, and the group's own frame must follow it (= the outer column's frame is not the engine's view's frame)"
        )
    }

    /// ⇒ NO SECOND SCROLL LAYER: = = the engine's own scroll view
    /// owns the document's scrolling, = = so an outer one would be a
    /// layer that measures nothing and costs a layout pass.
    @Test("the editor body adds no scroll layer around the engine's view")
    func theEditorBodyAddsNoScrollLayer() throws {
        let code = try editorBodyCode()
        #expect(
            !code.contains("ScrollView("),
            "the editor body must not wrap the engine's hosting view in another scroll view (= the engine's own scroll view owns the document's scrolling)"
        )
    }

    /// ⇒ THE GHOST TEXT IS BUILT ONLY WHILE THE DOCUMENT IS EMPTY: = =
    /// the engine hides the placeholder the moment the document holds a
    /// character, = = so a body that builds it anyway pays for an
    /// attributed string, = = a font, = = a colour, = = a paragraph
    /// style and = = a localized string on every body pass.
    @Test("the ghost text is built only while the document is empty")
    func theGhostTextIsBuiltOnlyWhileTheDocumentIsEmpty() throws {
        let code = try editorBodyCode()
        #expect(
            code.contains("draft.isEmpty ? editorEmptyDocumentPlaceholder : nil"),
            "the editor body must build the ghost text only while the document is empty (= the engine hides it otherwise)"
        )
    }

    /// ⇒ NO PAPER CHROME: = = the A4 sheet, = = its margin, = = its
    /// shadow, = = its forced light mode and = = its centring anchor
    /// are gone, = = and the body must not bring any of them back.
    @Test("the editor body carries no paper chrome")
    func theEditorBodyCarriesNoPaperChrome() throws {
        let code = try editorBodyCode()
        for (needle, what) in [
            ("paperWidth", "a fixed paper width"),
            (".frame(width: 595)", "a 595 PT paper frame"),
            (".padding(72)", "a 72 PT paper margin"),
            (".background(Color.white)", "a white paper background"),
            (".shadow(color: .black.opacity(0.35)", "a paper drop shadow"),
            (".environment(\\.colorScheme, .light)", "a forced light colour scheme"),
            (".defaultScrollAnchor(.center)", "a centring scroll anchor"),
        ] {
            #expect(
                !code.contains(needle),
                "the editor body must not reintroduce \(what) (= the editor column is the surface)"
            )
        }
    }
}
