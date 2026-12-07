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
// = = THE INTERIOR SEAM'S TRANSMISSION, = = MEASURED over a KNOWN
// saturated ground (= = magenta) in a REAL on-screen window, = = in ONE
// probe window whose rows each carry their own marker strip (= = so a
// row's number cannot be read off its neighbour): = = that material
// resolves to (79,33,79) (= = the magenta coming through it), = = where
// an opaque control background over the same ground resolves to
// (28,28,28) (= = no magenta at all). = = So the band really does
// TRANSMIT the column behind it, and it takes that column from INSIDE
// the window (= = so the desktop never reaches it).
//
// = = AND THE WINDOW-EDGE BARS' OWN VALUES, = = MEASURED in the REAL
// APP, = = on screen, = = in both appearances, = = and each capture's
// foreground PROVEN to be the app before its pixels were read: = = the
// window-edge bars resolved to 28 (dark) / 255 (light) when they wore
// the system's own OPAQUE control background, = = and the interior
// seam's material resolves to 48 (dark) / 222 (light), = = so the band
// sits BETWEEN this column's own ground (= = 78 dark / 190 light) and
// the bars' value, = = its step against that ground is 30 (dark) / 32
// (light) = = where the opaque plate's was 50 (dark) / 67 (light).
//
// ⇒ ⇒ ⇒ AND THE WINDOW-EDGE BARS' OWN VALUE NOW IS THE SYSTEM'S OWN
// CHROME MATERIAL (= = `Material.bar`), = = whose pixels the app's own
// screenshot hook CANNOT show: = = an offscreen render paints a
// MATERIAL as an OPAQUE FALLBACK (= = the window has no real desktop
// behind it), = = so the rendered pixels read the SAME for that
// material and for an opaque fill. = ⇒ ⇒ ⇒ ⇒ THAT IS WHY THE
// WINDOW-EDGE SURFACE IS ASSERTED FROM ITS OWN SOURCE (= = in the
// sibling file), = = and why the transmission that a render CAN see
// (= = the interior seam's) is measured HERE.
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

    /// The colour the bar's surface paints, read from the rendered
    /// pixels of a bar with no glyph in it.
    ///
    /// The ground behind the bar is painted first, = so a pixel that
    /// differs from it is a pixel the bar drew on.
    @MainActor
    private func paintedSurface(
        of view: some View,
        appearance: NSAppearance.Name
    ) -> (r: Int, g: Int, b: Int)? {
        let host = NSHostingView(rootView: view)
        host.frame = NSRect(x: 0, y: 0, width: 200, height: 100)
        let window = NSWindow(
            contentRect: host.frame,
            styleMask: [.titled],
            backing: .buffered,
            defer: false
        )
        window.backgroundColor = .magenta
        window.appearance = NSAppearance(named: appearance)
        window.contentView = host
        window.orderFront(nil)
        host.layoutSubtreeIfNeeded()
        RunLoop.current.run(until: Date().addingTimeInterval(0.4))
        host.layoutSubtreeIfNeeded()

        guard let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) else {
            window.orderOut(nil)
            return nil
        }
        rep.size = host.bounds.size
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        NSColor.magenta.setFill()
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
        guard let modal = counts.max(by: { $0.value < $1.value })?.key else { return nil }
        return colors[modal]
    }

    /// The bar's surface, with no glyph in the row to read.
    @MainActor
    private func barSurface(
        appearance: NSAppearance.Name,
        surface: ChromeBottomFooterSurface = .windowEdge
    ) -> (r: Int, g: Int, b: Int)? {
        paintedSurface(
            of: ChromeBottomFooter(surface: surface) {
                Color.clear
            },
            appearance: appearance
        )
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
    /// Two different grounds, = two renders of the same bar. = The
    /// interior seam's material samples what is INSIDE the window, = =
    /// so its reading changes with the ground under it. = ⇒ ⇒ ⇒ AND
    /// THIS IS THE ONE TRANSMISSION AN OFFSCREEN RENDER CAN SEE: = = the
    /// material is an AppKit view that samples the window's own
    /// content, = = and a behind-window material's transmission (= = the
    /// window-edge surface's) = = is NOT visible here at all (= = an
    /// offscreen render paints it as an opaque fallback).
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
