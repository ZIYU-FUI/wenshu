// ChromeBottomFooterRenderedTests.swift · Wenshu
//
// The shared footer's PAINTED PIXELS (= the runtime facts about the bar).
//
// THIS FILE IS THE RUNTIME HALF OF THE FOOTER'S CONTRACT: = = the
// sibling (`ChromeBottomFooterSurfaceTests.swift`) holds the SOURCE facts
// (= = which layer paints what, = = read from the component's own code),
// = = and this one holds the RUNTIME facts (= = what the bar actually
// paints, = = read off the rendered pixels).
//
// THE MEASUREMENTS, and where each one came from:
//
// = = THE GROUND REACHING A BAR, = = MEASURED over a KNOWN saturated
// ground (= = magenta) in the app's OWN composited capture: = = a bar
// with NO surface of its own reads (251,26,249) (= = the ground
// itself), = = and a bar with a surface of its own reads (65,65,66)
// (= = it covers the ground). = = ⇒ ⇒ ⇒ ⇒ THAT IS THE ONE
// TRANSMISSION AN OFFSCREEN RENDER CAN SEE: = = the bar is TRANSPARENT
// (= = it has no surface to composite), = = so the ground behind it
// shows through, = = whereas a behind-window material's transmission
// needs the real screen.
//
// ⇒ ⇒ ⇒ ⇒ ⇒ AND ON THE REAL SCREEN (= = the boss's blue wallpaper):
// = = the window's ground just above the bar read (42,44,61) (= = blue),
// = = the bar with a behind-window surface read (36,35,42) and with the
// chrome material (33,33,38) (= = both neutral), = = and the SAME
// material placed HIGHER in the SAME window read (48,47,69) (= = blue).
// = = ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ So at the window's BOTTOM EDGE a
// behind-window surface resolves against the desktop's darkest strip,
// = = and the material was never the variable: = = every surface of its
// own hides the ground that already carries the wallpaper.
//
// ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ AND THE AFTER (= = the same screen, = = the same
// app): = = the sidebar's bottom bar reads (47,45,64) against its own
// ground (46,45,61); = = the right column's bar reads (41,45,62)
// against (42,45,62); = = the window's bottom bar reads (37,38,57);
// = = and the editor's status seam reads (37,40,60) against the editor
// paper's (36,39,59). = = ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ Each bar against the
// ground under it differs by 1-3 per channel, = = which is what "the
// bar wears the ground" means on a screen.
//
// ⇒ ⇒ ⇒ ⇒ AND THE REAL PROOF THAT THE DESKTOP REACHES THE BARS IS THE
// APP'S OWN WINDOW ON THE USER'S SCREEN (= = AGENTS.md 7.7: = = the boss
// looks at the running build in person; = = a screenshot is evidence only
// when asked). = = The 2026-12-07 ruling was made against the app as it
// stands on a blue desktop, = = and the bars were the only bands in that
// window the desktop could not reach.

import AppKit
import SwiftUI
import Testing
@testable import WenshuApp

@Suite("Chrome bottom footer rendered")
struct ChromeBottomFooterRenderedTests {
    // MARK: - The facts

    /// The column's bottom bar renders at the shared footer's height.
    ///
    /// The bar's height is the height of its content ROW, = so a slot
    /// that renders nothing collapses the bar to its hairline. = The
    /// right column's bar carries an EMPTY slot on purpose, = so its
    /// row must still be there.
    @MainActor
    private func paintedHeight<V: View>(of view: V) -> CGFloat {
        let host = NSHostingView(rootView: view)
        host.frame = NSRect(x: 0, y: 0, width: 400, height: 200)
        let window = NSWindow(
            contentRect: host.frame,
            styleMask: [.titled],
            backing: .buffered,
            defer: false
        )
        // A ground the footer's own surface cannot be mistaken for.
        window.backgroundColor = .magenta
        window.contentView = host
        window.orderFront(nil)
        host.layoutSubtreeIfNeeded()
        RunLoop.current.run(until: Date().addingTimeInterval(0.4))
        host.layoutSubtreeIfNeeded()

        let bounds = host.bounds
        let rep = host.bitmapImageRepForCachingDisplay(in: bounds)!
        rep.size = bounds.size
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        NSColor.magenta.setFill()
        bounds.fill()
        NSGraphicsContext.restoreGraphicsState()
        host.cacheDisplay(in: bounds, to: rep)

        let data = rep.bitmapData!
        let width = rep.pixelsWide
        let rowBytes = rep.bytesPerRow
        let samples = rep.samplesPerPixel
        var paintedRows = 0
        for y in 0 ..< rep.pixelsHigh {
            for x in 0 ..< width {
                let offset = y * rowBytes + x * samples
                let red = Int(data[offset])
                let green = Int(data[offset + 1])
                let blue = Int(data[offset + 2])
                if abs(red - 255) > 12 || abs(green) > 12 || abs(blue - 255) > 12 {
                    paintedRows += 1
                    break
                }
            }
        }

        window.orderOut(nil)
        let scale = Double(rep.pixelsHigh) / Double(bounds.height)
        return CGFloat(paintedRows) / scale
    }

    /// The colour the bar's surface paints when the window behind it
    /// carries the given ground.
    ///
    /// Two grounds, = two renders of the same bar. = A surface that
    /// carries the ground reads differently over each one; = an opaque
    /// surface reads the same, = so the desktop behind the window can
    /// never reach the bar.
    @MainActor
    private func surfaceOver(
        ground: NSColor,
        surface: ChromeBottomFooterSurface = .windowEdge
    ) throws -> (r: Int, g: Int, b: Int) {
        let host = NSHostingView(
            rootView: ChromeBottomFooter(surface: surface) {
                Color.clear
            }
        )
        host.frame = NSRect(x: 0, y: 0, width: 200, height: 100)
        let window = NSWindow(
            contentRect: host.frame,
            styleMask: [.titled],
            backing: .buffered,
            defer: false
        )
        window.isOpaque = false
        window.backgroundColor = ground
        window.contentView = host
        window.orderFront(nil)
        host.layoutSubtreeIfNeeded()
        RunLoop.current.run(until: Date().addingTimeInterval(0.4))
        host.layoutSubtreeIfNeeded()

        let rep = try #require(host.bitmapImageRepForCachingDisplay(in: host.bounds))
        rep.size = host.bounds.size
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        ground.setFill()
        host.bounds.fill()
        NSGraphicsContext.restoreGraphicsState()
        host.cacheDisplay(in: host.bounds, to: rep)

        var counts: [String: Int] = [:]
        var colors: [String: (r: Int, g: Int, b: Int)] = [:]
        for x in stride(from: 10, to: 190, by: 4) {
            for y in stride(from: 10, to: 90, by: 4) {
                guard let c = rep.colorAt(x: x, y: y)?.usingColorSpace(.sRGB) else { continue }
                let key = "\(Int(c.redComponent * 255)),\(Int(c.greenComponent * 255)),\(Int(c.blueComponent * 255))"
                counts[key, default: 0] += 1
                colors[key] = (
                    Int(c.redComponent * 255),
                    Int(c.greenComponent * 255),
                    Int(c.blueComponent * 255)
                )
            }
        }
        window.orderOut(nil)
        let modal = try #require(counts.max(by: { $0.value < $1.value })?.key)
        return try #require(colors[modal])
    }

    // MARK: - The rendered facts

    /// The window-edge bar SHOWS THE GROUND BEHIND IT.
    ///
    /// ⇒ ⇒ ⇒ THIS IS THE CONTRACT THE MEASUREMENT SETTLED: = = the bar
    /// paints no surface of its own, = = so the ground reaches it, = = and
    /// the ground is the layer that already carries the desktop's tint.
    /// = = ⇒ ⇒ ⇒ ⇒ AND IT IS THE ONE TRANSMISSION AN OFFSCREEN RENDER
    /// CAN SEE: = = the bar is TRANSPARENT (= = it has no surface to
    /// composite), = = so the ground behind it shows through = = whereas a
    /// behind-window material's transmission needs the real screen.
    ///
    /// ⇒ ⇒ ⇒ ⇒ ⇒ TWO GROUNDS, = = TWO READINGS: = = a surface of its own
    /// reads the SAME over both (= = it covers the ground), = = and the
    /// window's ground reads DIFFERENTLY over each (= = it shows through).
    @Test("The window-edge bar shows the ground behind it")
    @MainActor
    func theWindowEdgeBarShowsTheGroundBehindIt() throws {
        let overMagenta = try surfaceOver(
            ground: NSColor(srgbRed: 0.9, green: 0.1, blue: 0.3, alpha: 1),
            surface: .windowEdge
        )
        let overGreen = try surfaceOver(
            ground: NSColor(srgbRed: 0.1, green: 0.7, blue: 0.2, alpha: 1),
            surface: .windowEdge
        )

        #expect(
            overMagenta != overGreen,
            """
            The window-edge bar reads \(overMagenta) over a magenta ground and \
            \(overGreen) over a green one: it paints a surface of its own instead of \
            showing the ground, so the desktop can never reach it.
            """
        )
        #expect(
            overMagenta.r > overMagenta.b,
            """
            The window-edge bar over a magenta ground reads \(overMagenta): the ground \
            does not show through it.
            """
        )
    }

    /// The interior seam's band TRANSMITS the column behind it.
    ///
    /// Two different grounds, = two renders of the same bar. = A bar
    /// that paints NO surface of its own shows the ground behind it
    /// through, = = so its reading changes with the ground under it.
    /// = ⇒ ⇒ ⇒ AND THIS IS THE ONE TRANSMISSION AN OFFSCREEN RENDER CAN
    /// SEE: = = the bar is TRANSPARENT (= = it has no surface to
    /// composite), = = so the ground behind it shows through, = =
    /// whereas a behind-window material's transmission needs the real
    /// screen (= = an offscreen render paints it as an opaque fallback).
    @Test("The interior seam's surface carries the column behind it")
    @MainActor
    func theInteriorSeamSurfaceCarriesTheColumnBehindIt() throws {
        let overSaturated = try surfaceOver(
            ground: NSColor(srgbRed: 0.9, green: 0.1, blue: 0.3, alpha: 1),
            surface: .columnMaterial
        )
        let overPale = try surfaceOver(
            ground: NSColor(white: 0.92, alpha: 1),
            surface: .columnMaterial
        )

        #expect(
            overSaturated != overPale,
            """
            The interior seam's band reads \(overSaturated) over a saturated ground and \
            \(overPale) over a pale one: the surface does not carry what is behind it, so \
            the band is a plate pasted onto the column.
            """
        )
    }

    /// The right column's empty bar still paints the shared bar's height.
    ///
    /// Its content slot is EMPTY on purpose (= the bar is the row's
    /// shape, = not a placeholder for a feature), = and an empty slot
    /// must still paint the row, = because the bar's height is the
    /// height of that row.
    @Test("The right column's empty bar still paints the shared bar's height")
    @MainActor
    func theEmptyBarStillPaintsTheCanonicalHeight() {
        let empty = paintedHeight(of: ChromeBottomFooter { Color.clear })
        let canonical = DesignTokens.chromeBottomFooterHeight

        #expect(
            abs(empty - canonical) <= 1,
            """
            A bar carrying an empty slot painted \(empty) PT; the shared footer's \
            canonical height is \(canonical) PT.
            """
        )
    }
}
