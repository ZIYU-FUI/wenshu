// ChromeBottomFooterSurfaceTests.swift · Wenshu
//
// The shared footer's SURFACE CONTRACT (= which layer paints what).
//
// THIS FILE IS THE SOURCE HALF OF THE FOOTER'S CONTRACT: = = every fact
// here is read from the component's own CODE (= = the comments stripped,
// = = because a comment beside the surface quotes the recipe and would
// satisfy a naive whole-file search), = = and the RUNTIME facts (= = what
// the bar paints) live in the sibling (`ChromeBottomFooterRenderedTests.swift`).
//
// ONE RULE, TWO GROUNDS: = = a bar shows the ground it sits on, = = and
// never paints a plate over it. = = The difference between the two cases
// is the bar's EDGE, = = and only the ground differs:
// - a WINDOW-EDGE bar (= the window's bottom edge) wears the WINDOW'S OWN
//   GROUND (= = the layer that already carries the desktop's tint).
// - an INTERIOR SEAM bar (= a zone's bottom edge, = with another zone
//   below it) wears the COLUMN'S OWN GROUND.
//
// ⇒ ⇒ ⇒ AND NEITHER DOOR PAINTS A SURFACE OF ITS OWN: = = a surface of
// its own is a PLATE, = = and a plate pasted onto a translucent column is
// what the eye reads as a FOREIGN SLAB.
//
// WHY THE GROUND AND NOT A MATERIAL (= = the 2026-12-07 RULING
// (see OOB.md #2026-12-07)): the bar wore the system's own OPAQUE control
// background, = = so every column's bar resolved to ONE value and the
// window's bottom edge read as ONE line. = = MEASURED (then): the
// window-edge bars resolved to 28 (dark) / 255 (light). = = ⇒ That reason
// died with the dark desktop it was measured on: = = with a blue
// wallpaper every other surface in the app transmits the wallpaper, = =
// and the bottom bars were the ONLY bands in the window that did not, = =
// so they read as the only black bands in a blue window.
//
// ⇒ ⇒ ⇒ ⇒ AND THE FIRST ANSWER TO THAT RULING WAS MEASURED WRONG: = = it
// gave the bar the app's chrome material (= = `Material.bar`, = = a
// behind-window material), = = and on the real screen that bar read
// `(33,33,38)` (= = neutral) while the ground just above it read
// `(42,44,61)` (= = blue), = = and the SAME material placed HIGHER in the
// SAME window read `(48,47,69)` (= = blue). = = ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ So at
// the window's BOTTOM EDGE a behind-window surface resolves against the
// desktop's darkest strip (= = the Dock's band), = = and the material was
// never the variable: = = every surface of its own hides the ground that
// already carries the wallpaper.
//
// ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ AND THE COST IS NAMED: = = each column's bar wears its
// OWN patch of the ground, = = so the window's bottom edge reads as the
// ground's own gradient, = = not as ONE line.
//
// ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ AND THE INTERIOR SEAM IS NOT AN EXCEPTION: = = its
// ground is the column's own, = = and a material there would composite
// its own tint over that column (= = which is how the seam came to read
// `(31,30,44)` against the editor paper's `(38,39,58)`), = = so the seam
// wears the ground too.
//
// WHICH FACTS ARE MEASURED AND WHICH ARE READ:
//  - The surface itself is a SOURCE fact (= which layer paints what),
//    so it is read from the component's own CODE (= the comments are
//    stripped, = because a comment beside the surface quotes the old
//    recipe and would satisfy a naive whole-file search).
//  - The bar's GEOMETRY and its THEME behaviour are RUNTIME facts, so
//    they are measured on the rendered pixels (= = in the sibling file).
//  - WHICH edge each call site sits on is a SOURCE fact too (= the
//    call site's own code names the surface it asks for).

import AppKit
import SwiftUI
import Testing
@testable import WenshuApp

@Suite("Chrome bottom footer surface")
struct ChromeBottomFooterSurfaceTests {
    // MARK: - The facts

    /// The shared footer's own code, without its prose.
    ///
    /// The comments beside the surface describe the recipe, so a
    /// whole-file search would read the recipe and not the code.
    private func footerCode() throws -> String {
        try code(of: "Sources/WenshuApp/Features/Chrome/View/ChromeBottomFooter.swift")
    }

    /// The window-edge branch's own code, without its prose.
    ///
    /// The footer's file carries BOTH surfaces, = = so a whole-file
    /// search cannot tell which branch paints what. = This reads the
    /// one branch that sits on the window's bottom edge.
    private func windowEdgeBranch() throws -> String {
        let code = try footerCode()
        guard let start = code.range(of: "case .windowEdge:") else {
            return code
        }
        let rest = code[start.upperBound...]
        guard let end = rest.range(of: "case .columnMaterial:") else {
            return String(rest)
        }
        return String(rest[..<end.lowerBound])
    }

    /// A file's own code, without its prose (= the same rule the
    /// footer's own code is read by).
    private func code(of path: String) throws -> String {
        let raw = try SourceLocator.read(path)
        return raw
            .split(separator: "\n")
            .map { line -> String in
                guard let comment = line.range(of: "//") else { return String(line) }
                return String(line[..<comment.lowerBound])
            }
            .joined(separator: "\n")
    }

    // MARK: - The surfaces

    /// The shared footer's window-edge bar paints NO surface of its own,
    /// so the window's own ground reaches it.
    ///
    /// ⇒ ⇒ ⇒ THIS IS THE MEASURED CONTRACT (= = the over-magenta probe,
    /// = = the app's own composited screenshot over a saturated magenta
    /// ground): = = a surface of its own covered the ground and read
    /// `(65,65,66)`, = = and no surface of its own read `(251,26,249)` (= =
    /// the ground itself). = = ⇒ ⇒ ⇒ AND THE REASON A SURFACE OF ITS OWN
    /// FAILS IS MEASURED TOO: = = on the real screen the ground just above
    /// the bar read `(42,44,61)` (= = blue), = = the bar with a
    /// behind-window surface read `(36,35,42)` and with the chrome
    /// material `(33,33,38)` (= = both neutral), = = and the SAME
    /// material placed higher in the SAME window read `(48,47,69)` (= =
    /// blue): = = so at the window's BOTTOM EDGE a behind-window surface
    /// resolves against the desktop's darkest strip, = = and the material
    /// was never the variable.
    ///
    /// WHY THIS IS A SOURCE FACT AND NOT A RENDERED ONE: a bar that
    /// paints no surface of its own is transparent, = = and the rendered
    /// fact of it is a separate test (= = the over-magenta one), = = so
    /// here the source names WHICH surface the branch wears.
    @Test("The window-edge surface is the window's own ground, not a surface of its own")
    func theWindowEdgeSurfaceIsTheWindowsOwnGround() throws {
        let windowEdge = try windowEdgeBranch()

        #expect(
            windowEdge.contains("ChromeBottomFooterMaterial.windowGround"),
            """
            The shared footer's window-edge branch does not wear the window's own \
            ground, so the bar paints a surface of its own (= = a plate) over the \
            layer that carries the desktop.
            """
        )
        #expect(
            !windowEdge.contains("controlBackgroundColor"),
            """
            The window-edge branch still paints the system's own opaque control \
            background (= = `NSColor.controlBackgroundColor`), so the band is the only \
            black band in a window whose every other surface carries the desktop.
            """
        )
    }

    /// The window-edge bar's surface is the GROUND, = = and the ground
    /// is what carries the desktop.
    ///
    /// ⇒ ⇒ ⇒ AND IT IS NOT A HAND-DRAWN FILL: = = a fill of its own is
    /// exactly the plate the measurement ruled out, = = so the branch
    /// paints nothing and the window's own ground shows through.
    @Test("The window-edge surface paints no surface of its own")
    func theWindowEdgeSurfacePaintsNoSurfaceOfItsOwn() throws {
        let code = try footerCode()
        guard let start = code.range(of: "static var windowGround: some View") else {
            Issue.record("The shared footer's window-ground surface is gone.")
            return
        }
        let branch = String(code[start.upperBound...].prefix(200))

        #expect(
            branch.contains("EmptyView()"),
            """
            The window-edge surface draws something of its own, so the bar paints a \
            plate over the window's ground (= = the layer that carries the desktop).
            """
        )
        #expect(
            !branch.contains(".fill("),
            """
            The window-edge surface fills with a shape style, so the bar paints a \
            plate over the window's ground.
            """
        )
    }

    /// The interior seam's surface paints no surface of its own.
    ///
    /// ⇒ ⇒ ⇒ AND THIS IS THE DOOR'S OWN BODY, = = not just the branch
    /// that names it: = = the surface fact beside it asserts that the
    /// branch ROUTES to `ChromeBottomFooterMaterial.contentArea`, = = and
    /// this one asserts what that door RETURNS, = = because a door that
    /// still returned a material would pass the routing fact untouched.
    /// ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ MEASURED (= = a mutation arm on this tree alone, = =
    /// in a detached scratch worktree, = = the sha PINNED as an argument):
    /// = = restoring `contentArea` to `ContentAreaMaterial.surface` (= =
    /// the base's value) left EVERY suite GREEN at `479eafc087` (= = 54
    /// tests in 7 suites, = = nothing held the door THEN) and RED at this
    /// tip (= = 55 tests in 7 suites, 3 issues), = = so this fact holds it.
    @Test("The interior seam's surface paints no surface of its own")
    func theInteriorSeamSurfacePaintsNoSurfaceOfItsOwn() throws {
        let code = try footerCode()
        guard let start = code.range(of: "static var contentArea: some View") else {
            Issue.record("The shared footer's interior-seam surface is gone.")
            return
        }
        let branch = String(code[start.upperBound...].prefix(200))

        #expect(
            branch.contains("EmptyView()"),
            """
            The interior seam's surface draws something of its own, so the seam paints a \
            plate over the column it belongs to (= = the seam read (31,30,44) against the \
            editor paper's (38,39,58)).
            """
        )
        #expect(
            !branch.contains(".fill("),
            """
            The interior seam's surface fills with a shape style, so the seam paints a \
            plate over the column it belongs to.
            """
        )
        #expect(
            !branch.contains("ContentAreaMaterial.surface"),
            """
            The interior seam's surface wears the content-area material again, so the seam \
            composites a tint over the column instead of wearing the column's ground.
            """
        )
    }

    /// An interior seam's bar wears its column's ground.
    ///
    /// The two cases are the component's own, = and the source names
    /// both of them, = = so a reader sees the choice without reading the
    /// whole file.
    @Test("The footer offers both surfaces, one per edge")
    func theFooterOffersBothSurfaces() throws {
        let code = try footerCode()

        #expect(
            code.contains("case windowEdge") && code.contains("case columnMaterial"),
            """
            The shared footer does not carry both surfaces, = = so a bar cannot choose \
            the one its edge asks for.
            """
        )
    }

    /// Every column's bottom bar renders through the shared component.
    ///
    /// The component owns the surface, = so a column that draws a
    /// surface of its own would break the one rule every column's bar
    /// follows (= = each bar wears the ground it sits on).
    @Test("Every column's bottom bar renders through the shared component")
    func everyColumnBarRendersThroughTheSharedComponent() throws {
        let callSites = [
            "Sources/WenshuApp/Features/Library/View/AppleSidebarBottomNewButton.swift",
            "Sources/WenshuApp/Features/Editor/View/AssetsPane.swift",
            "Sources/WenshuApp/Features/Chat/View/ChatInputBarView.swift",
            "Sources/WenshuApp/Features/Editor/View/InspectorView.swift",
        ]
        for path in callSites {
            let raw = try SourceLocator.read(path)
            #expect(
                raw.contains("ChromeBottomFooter"),
                """
                \(path) does not render its bottom bar through the shared \
                `ChromeBottomFooter`, so its surface is not the shared one.
                """
            )
            #expect(
                !raw.contains("surface: .columnMaterial"),
                """
                \(path) renders a bar at the WINDOW's bottom edge, = = so it wears the \
                window-edge surface (= = the window's own ground, = = so the desktop \
                reaches it), = = and not the interior seam's surface.
                """
            )
        }
    }

    /// The editor's status bar is an interior seam, = = so it wears
    /// the interior seam's OWN GROUND (= = the column's).
    ///
    /// The editor zone sits ABOVE the chat zone in the detail column,
    /// = = so the editor zone's bottom edge is a seam between two
    /// zones, = = and NOT the window's bottom edge. = = A bar there
    /// that wears the window's own ground would paint the WINDOW's
    /// ground into a band that belongs to a column interior, = = and
    /// that ground is not what the band sits on. = = ⇒ ⇒ ⇒ ⇒ So the seam
    /// asks for ITS OWN ground (= = the column's), = = and that door
    /// paints nothing, = = so the column's ground reaches it.
    @Test("The editor's status bar wears the interior seam's ground")
    func theEditorStatusBarWearsTheInteriorSeamsGround() throws {
        let raw = try SourceLocator.read(
            "Sources/WenshuApp/Features/Editor/View/EditorStatusBarView.swift"
        )
        #expect(
            raw.contains("surface: .columnMaterial"),
            """
            The editor's status bar does not ask for the interior seam's surface, = = so \
            it wears the window-edge's ground, = = and it paints the window's ground into \
            a band that belongs to the editor column, = = and that band paints no surface \
            of its own.
            """
        )
    }

    /// The interior seam's bar wears the COLUMN's OWN GROUND.
    ///
    /// ⇒ ⇒ ⇒ AND THIS IS THE MIRROR OF THE FACT ABOVE, = = and it is
    /// what makes the two doors ONE decision instead of two: = = the
    /// window-edge bar wears the WINDOW's own ground (= so the desktop
    /// reaches it, = = and the band belongs to the window), = = and the
    /// interior seam's bar wears the COLUMN's own ground (= so it belongs
    /// to its column). = = Neither door paints a surface of its own.
    ///
    /// WHY THIS IS A SOURCE FACT AND NOT A RENDERED ONE: = an
    /// offscreen render paints a MATERIAL as an OPAQUE FALLBACK (= the
    /// window has no real desktop behind it), = = so the rendered pixels
    /// read the SAME for a material and for an opaque fill. = ⇒ ⇒ ⇒ So
    /// the material is asserted from the branch's own CODE (= the
    /// comments stripped, = = because a comment beside the surface
    /// quotes the recipe and would satisfy a naive whole-file search),
    /// and the rendered measurements hold the geometry and the theme.
    @Test("The interior seam's surface routes to the seam's own door")
    func theInteriorSeamSurfaceRoutesToTheSeamsOwnDoor() throws {
        let code = try footerCode()
        guard let start = code.range(of: "case .columnMaterial:") else {
            Issue.record("The shared footer's interior-seam surface branch is gone.")
            return
        }
        let branch = String(code[start.upperBound...])

        #expect(
            branch.contains("ChromeBottomFooterMaterial.contentArea"),
            """
            The interior seam's surface paints no surface of its own, = = so the column's \
            own ground reaches it, = = and the band is not a plate pasted onto the column.
            """
        )
        #expect(
            !branch.contains("controlBackgroundColor"),
            """
            The interior seam's surface paints the opaque control background, = = so the \
            band is a solid plate pasted onto the column, = = not the column's own ground.
            """
        )
        #expect(
            !branch.contains("Color.clear\n"),
            """
            The interior seam's surface has no material under it, = = so the band wears \
            the column's own ground and reads as a row of the column.
            """
        )
    }

    /// The shared material has a home, = = and that home is the CARD.
    ///
    /// ⇒ ⇒ ⇒ THE MATERIAL IS NOT GONE: = = a CARD is a surface drawn
    /// over content, = = so the card wears the content-area material in
    /// the within-window blending (= = it samples the app's OWN content,
    /// = = not the desktop). = = ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ BUT A BAR IS NOT A CARD:
    /// = = the seam wears the ground it sits on, = = and the material
    /// stays where it belongs.
    @Test("The shared material belongs to the card, = = and the seam wears the ground")
    func theSharedMaterialBelongsToTheCardAndTheSeamWearsTheGround() throws {
        let card = try code(of: "Sources/WenshuApp/Shared/UI/InspectorCard.swift")
        #expect(
            card.contains("ContentAreaMaterial.surface"),
            """
            The card no longer wears the shared material, = = so the content-area recipe \
            has no home (= = and a card IS a surface over content, = = so it wants one).
            """
        )

        let material = try code(of: "Sources/WenshuApp/Shared/UI/ContentAreaMaterial.swift")
        guard let mat = material.range(of: "view.material = ") else {
            Issue.record("The shared material no longer names its AppKit material.")
            return
        }
        let materialLine = String(material[mat.lowerBound...].prefix(60))
        #expect(
            materialLine.contains(".underWindowBackground"),
            """
            The shared material is not the under-window material (= = the layer under the \
            window's own content), so the card stops showing the column through it.
            """
        )
        guard let blending = material.range(of: "view.blendingMode = ") else {
            Issue.record("The shared material no longer names its blending mode.")
            return
        }
        let blendingLine = String(material[blending.lowerBound...].prefix(60))
        #expect(
            blendingLine.contains(".withinWindow"),
            """
            The shared material blends BEHIND THE WINDOW (= = it samples the desktop), so \
            the card changes value whenever the desktop changes = = and in the light \
            appearance it paints a white slab across the editor's dark paper.
            """
        )
    }

    // MARK: - The right column's bar

    /// The right column ends on a bottom bar.
    ///
    /// It is the one column whose bottom edge had no bar at all, = so
    /// the window's bottom edge read as one broken line instead of one
    /// clean one.
    @Test("The right column ends on a bottom bar")
    func theRightColumnEndsOnABottomBar() throws {
        let raw = try SourceLocator.read(
            "Sources/WenshuApp/Features/Editor/View/InspectorView.swift"
        )
        #expect(
            raw.contains("ChromeBottomFooter"),
            """
            The right column does not render a bottom bar, so its ground runs straight \
            to the window's bottom edge while every other column ends on a bar.
            """
        )
        #expect(
            raw.contains(".safeAreaInset(edge: .bottom"),
            """
            The right column's bar is not a bottom inset, so it does not sit at the \
            window's bottom edge (= the line every other column's bar sits on).
            """
        )
    }
}
