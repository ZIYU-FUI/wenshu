//
//  EditorStatusBarInkRig.swift
//  Wenshu — the status band's ink instrument
//
//  Rendered rows, measured in columns of ink rather than in proposed widths: =
//  what a band shows is ink, = and an ink claim can only be priced against ink.
//  One instrument, = shared by the suites that read the status row, = so a figure
//  published by one of them cannot describe a renderer the other does not use.
//
//  ⇒ WHY WINDOWS ARE NEVER CLOSED: the harness runs no NSApplication, and a
//  window torn down against one has taken the process with it before the
//  assertion it served could be read (= measured in this suite, 2026-12-04).
//

import AppKit
import SwiftUI
@testable import WenshuApp

enum InkRig {
    @MainActor
    static func paint(_ hosting: NSHostingView<AnyView>, width: CGFloat) throws -> (Data, Int, Int, Int) {
        _ = window(for: hosting, width: width)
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
        return (
            Data(bytes: data, count: rep.bytesPerRow * rep.pixelsHigh),
            rep.pixelsWide,
            rep.pixelsHigh,
            rep.bytesPerRow
        )
    }

    /// The windows this suite opened, held for the life of the process.
    ///
    /// ⇒ WHY THEY ARE NEVER CLOSED: the harness runs no NSApplication, and a
    /// window torn down against one has taken the process with it before the
    /// assertion it served could be read.
    @MainActor private static var openWindows: [NSWindow] = []

    /// A window holding the view, laid out twice (= the layout under a live
    /// window is what lets a dynamic system colour resolve at all).
    @MainActor
    static func window(for hosting: NSHostingView<AnyView>, width: CGFloat) -> NSWindow {
        hosting.frame = NSRect(x: 0, y: 0, width: width, height: 60)
        let window = NSWindow(
            contentRect: hosting.frame,
            styleMask: [.titled],
            backing: .buffered,
            defer: false
        )
        window.backgroundColor = .magenta
        window.contentView = hosting
        window.orderFront(nil)
        openWindows.append(window)
        hosting.layoutSubtreeIfNeeded()
        RunLoop.current.run(until: Date().addingTimeInterval(0.3))
        hosting.layoutSubtreeIfNeeded()
        return window
    }

    /// The rightmost painted point of the notice's words, priced with the
    /// catalog's own values (= what a reader sees, which the shipped row cannot
    /// show in a test process).
    @MainActor
    static func paintedEdge(lead: String, subject: String, width: CGFloat) throws -> CGFloat {
        let row = HStack(spacing: DesignTokens.spacingCaption) {
            Text(lead)
                .font(.callout)
                .fixedSize()
            Text(subject)
                .font(.callout)
                .lineLimit(1)
                .truncationMode(.middle)
        }
        let hosting = NSHostingView(rootView: AnyView(row.frame(width: width, alignment: .leading)))
        let (pixels, wide, high, bpr) = try Self.paint(hosting, width: width)
        let background = Self.background(pixels, wide: wide, high: high, bpr: bpr)
        let edge = Self.lastInk(pixels, wide: wide, high: high, bpr: bpr, background: background)
        return CGFloat(edge) / (CGFloat(wide) / width)
    }

    /// The most common pixel of a render (= its own background, whatever it is).
    static func background(_ data: Data, wide: Int, high: Int, bpr: Int) -> [UInt8] {
        var counts: [UInt32: Int] = [:]
        var y = 0
        while y < high {
            var x = 0
            while x < wide {
                let i = y * bpr + x * 4
                if i + 3 < data.count {
                    let key = UInt32(data[data.startIndex + i]) | (UInt32(data[data.startIndex + i + 1]) << 8)
                        | (UInt32(data[data.startIndex + i + 2]) << 16) | (UInt32(data[data.startIndex + i + 3]) << 24)
                    counts[key, default: 0] += 1
                }
                x += 3
            }
            y += 3
        }
        let top = counts.max { $0.value < $1.value }?.key ?? 0
        return [UInt8(top & 0xFF), UInt8((top >> 8) & 0xFF), UInt8((top >> 16) & 0xFF), UInt8((top >> 24) & 0xFF)]
    }

    /// The last column holding a pixel the background does not already hold.
    @MainActor
    static func inkColumns(
        lead: String,
        subject: String,
        width: CGFloat
    ) throws -> (data: Data, wide: Int, high: Int, bpr: Int, edge: Int) {
        let row = HStack(spacing: DesignTokens.spacingCaption) {
            Text(lead)
                .font(.callout)
                .fixedSize()
            Text(subject)
                .font(.callout)
                .lineLimit(1)
                .truncationMode(.middle)
        }
        let hosting = NSHostingView(rootView: AnyView(row.frame(width: width, alignment: .leading)))
        let (data, wide, high, bpr) = try Self.paint(hosting, width: width)
        let background = Self.background(data, wide: wide, high: high, bpr: bpr)
        let edge = Self.lastInk(data, wide: wide, high: high, bpr: bpr, background: background)
        return (data, wide, high, bpr, edge)
    }

    /// The pixels between two columns, top to bottom (= what a glyph run paints).
    static func region(
        _ data: Data,
        from: Int,
        to: Int,
        high: Int,
        bpr: Int
    ) -> Data {
        var out = Data()
        var y = 0
        while y < high {
            for x in from ... to {
                let i = y * bpr + x * 4
                if i + 3 < data.count {
                    out.append(contentsOf: [
                        data[data.startIndex + i],
                        data[data.startIndex + i + 1],
                        data[data.startIndex + i + 2],
                        data[data.startIndex + i + 3],
                    ])
                }
            }
            y += 1
        }
        return out
    }

    /// The last column holding a pixel the background does not already hold.
    static func lastInk(_ data: Data, wide: Int, high: Int, bpr: Int, background: [UInt8]) -> Int {
        for x in stride(from: wide - 1, through: 0, by: -1) {
            for y in 0 ..< high {
                let i = y * bpr + x * 4
                if i + 3 >= data.count {
                    continue
                }
                let diff = abs(Int(data[data.startIndex + i]) - Int(background[0]))
                    + abs(Int(data[data.startIndex + i + 1]) - Int(background[1]))
                    + abs(Int(data[data.startIndex + i + 2]) - Int(background[2]))
                if diff > 40 {
                    return x
                }
            }
        }
        return -1
    }
}
