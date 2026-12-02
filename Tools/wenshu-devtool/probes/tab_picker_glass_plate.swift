// WENSHU-MEASURING-HALF-BEGIN

// MARK: - The tree's own component (= the file this probe must match)

/// The repo root: = the runner hands it over (= the compiled binary's own
/// path is the scratch copy's), = and a direct run reads it from this
/// file's own path (= .../Tools/wenshu-devtool/probes/<file> => up four).
let repoRoot: String = {
    let arguments = CommandLine.arguments
    if let index = arguments.firstIndex(of: "--repo-root"), index + 1 < arguments.count {
        return arguments[index + 1]
    }
    return URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .path
}()

/// The app's own component, = in the tree.
let appComponentPath = repoRoot + "/Sources/WenshuApp/Shared/UI/WenshuTabPicker.swift"

/// The app's own component, = in the copy this probe carries (= the file
/// beside this one; = and the runner hands the path over, = because the
/// compiled binary's own path is the scratch copy's).
let componentCopyPath: String = {
    let arguments = CommandLine.arguments
    if let index = arguments.firstIndex(of: "--component-copy"), index + 1 < arguments.count {
        return arguments[index + 1]
    }
    return URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()
        .appendingPathComponent("tab_picker_glass_plate_component.swift")
        .path
}()

/// The copy this probe carries, = read from the file beside this one.
func carriedComponentSource() -> String? {
    guard let source = try? String(contentsOfFile: componentCopyPath, encoding: .utf8) else { return nil }
    return source.trimmingCharacters(in: .newlines)
}

/// The tree's component, = as the copy this probe carries reads it (= the
/// same namespacing, = so the comparison is between the two components).
func treeComponentSource() -> String? {
    guard let source = try? String(contentsOfFile: appComponentPath, encoding: .utf8) else { return nil }
    return source
        .replacingOccurrences(of: "WenshuTabPicker", with: "MeasuredTabPicker")
        .replacingOccurrences(of: "TabSegmentedControl", with: "MeasuredTabSegmentedControl")
        .replacingOccurrences(of: "TabControl", with: "MeasuredTabControl")
        .replacingOccurrences(of: "appKitControlSize", with: "measuredAppKitControlSize")
        .trimmingCharacters(in: .newlines)
}

/// The tree's component, = and whether it still matches the copy this
/// probe carries. = ⇒ The copy is the app's component as it stood when
/// this probe was written; = when the tree's component moves, = the copy
/// moves WITH it (= by the same edit that changed the tree), = and this
/// comparison is what says so.
func componentMatchesTheTree() -> Bool {
    treeComponentSource() == carriedComponentSource()
}

// MARK: - The measurement

/// The surface the strip sits on: = a saturated green, = so a
/// translucent plate reads DIFFERENTLY from an opaque one (= the plate
/// lifts it, = an opaque fill does not).
let surfaceColour = NSColor(srgbRed: 0.0, green: 0.55, blue: 0.25, alpha: 1)

/// The strip's own size (= the app's own: = a column-top band, = .small).
let controlWidth: CGFloat = 320
let controlHeight: CGFloat = 28
let controlSize: ControlSize = .small
let displayStrings = ["A", "B", "C"]

/// The window server's own capture of a window (= the app's own recipe:
/// a NULL rect, = so the whole window is captured; = and the window's own
/// id, = so the capture is that window and not the desktop).
typealias WindowImageFn = @convention(c) (CGRect, UInt32, UInt32, UInt32) -> Unmanaged<CGImage>?

func captureWindow(_ window: NSWindow) -> CGImage? {
    guard let symbol = dlsym(dlopen(nil, RTLD_NOW), "CGWindowListCreateImage") else { return nil }
    let function = unsafeBitCast(symbol, to: WindowImageFn.self)
    let number = UInt32(truncatingIfNeeded: window.windowNumber)
    // kCGWindowImageBoundsIgnoreFraming | kCGWindowImageBestResolution
    let options = UInt32((1 << 0) | (1 << 3))
    // kCGWindowListOptionIncludingWindow
    return function(.null, 1 << 3, number, options)?.takeRetainedValue()
}

struct Bitmap {
    var pixels: [UInt8]
    var width: Int
    var height: Int
}

/// The image's pixels, = as RGBA8 in a known layout (= so the rows can
/// be read by hand).
func bitmap(of image: CGImage) -> Bitmap? {
    let width = image.width, height = image.height
    var buffer = [UInt8](repeating: 0, count: width * height * 4)
    guard let context = CGContext(
        data: &buffer,
        width: width,
        height: height,
        bitsPerComponent: 8,
        bytesPerRow: width * 4,
        space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { return nil }
    context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
    return Bitmap(pixels: buffer, width: width, height: height)
}

/// The mean RGB of a rect (= the image's rows are TOP-DOWN, = and the
/// view's coordinates are BOTTOM-UP, = so the rows are flipped).
func meanRGB(
    _ bitmap: Bitmap,
    x0: Int, y0: Int, x1: Int, y1: Int
) -> (Double, Double, Double)? {
    var red = 0.0, green = 0.0, blue = 0.0, count = 0.0
    for y in max(y0, 0) ..< max(max(y0, 0), min(y1, bitmap.height)) {
        for x in max(x0, 0) ..< max(max(x0, 0), min(x1, bitmap.width)) {
            let offset = (y * bitmap.width + x) * 4
            red += Double(bitmap.pixels[offset])
            green += Double(bitmap.pixels[offset + 1])
            blue += Double(bitmap.pixels[offset + 2])
            count += 1
        }
    }
    guard count > 0 else { return nil }
    return (red / count, green / count, blue / count)
}

/// The pixels that differ from a fill by more than the threshold (= the
/// ink of a drawn title).
func inkPixels(
    _ bitmap: Bitmap,
    x0: Int, y0: Int, x1: Int, y1: Int,
    fill: (Double, Double, Double),
    threshold: Double = 60
) -> Int {
    var count = 0
    for y in max(y0, 0) ..< max(max(y0, 0), min(y1, bitmap.height)) {
        for x in max(x0, 0) ..< max(max(x0, 0), min(x1, bitmap.width)) {
            let offset = (y * bitmap.width + x) * 4
            let difference = sqrt(
                pow(Double(bitmap.pixels[offset]) - fill.0, 2)
                    + pow(Double(bitmap.pixels[offset + 1]) - fill.1, 2)
                    + pow(Double(bitmap.pixels[offset + 2]) - fill.2, 2)
            )
            if difference > threshold {
                count += 1
            }
        }
    }
    return count
}

/// The colour distance between two readings.
func distance(_ lhs: (Double, Double, Double), _ rhs: (Double, Double, Double)) -> Double {
    sqrt(pow(lhs.0 - rhs.0, 2) + pow(lhs.1 - rhs.1, 2) + pow(lhs.2 - rhs.2, 2))
}

/// One reading of the strip: = the picked cell's fill, = its corner, =
/// the cell beside it, = and the ink of the picked cell's title.
struct Reading {
    /// The picked cell's own fill (= the glass plate's fill, = or the
    /// block's fill).
    var plate: (Double, Double, Double)
    /// The picked cell's top-left corner (= a rounded capsule leaves it
    /// showing the surface; = a square block fills it).
    var corner: (Double, Double, Double)
    /// An unpicked cell of the same strip (= the surface's own reading).
    var neighbour: (Double, Double, Double)
    /// The ink pixels in the picked cell (= its drawn title).
    var titleInk: Int
    /// The surface beside the strip (= the calibration: = the capture is
    /// the strip's own window, = so this reads the calibrated green).
    var surface: (Double, Double, Double)
}

final class Store: ObservableObject {
    @Published var pick: Int = 0
}

/// Host the app's own switcher in a real window, = move the pick, = and
/// read the strip's pixels twice.
func measure() -> (launch: Reading, afterPick: Reading)? {
    // The app must EXIST before a window can be drawn: = a script that
    // hosts a view needs the application's event loop, = and without it
    // the window server has nothing to composite.
    let application = NSApplication.shared
    application.setActivationPolicy(.accessory)
    let store = Store()
    let host = NSHostingView(rootView: AnyView(
        MeasuredTabPicker(
            selection: Binding(get: { store.pick }, set: { store.pick = $0 }),
            labels: [0, 1, 2],
            displayStrings: displayStrings,
            controlSize: controlSize
        )
        .frame(maxWidth: .infinity)
    ))
    host.frame = CGRect(x: 0, y: 0, width: controlWidth, height: controlHeight)

    // ON SCREEN (= the window server composites it, = so the glass is
    // really drawn) = and a NON-ACTIVATING panel (= the operator's own
    // foreground app is not the probe's).
    let panel = NSPanel(
        contentRect: CGRect(x: 0, y: 0, width: controlWidth, height: controlHeight),
        styleMask: [.titled, .nonactivatingPanel],
        backing: .buffered,
        defer: false
    )
    panel.setFrameOrigin(NSPoint(x: 200, y: 200))
    let surface = NSView(frame: host.frame)
    surface.wantsLayer = true
    surface.layer?.backgroundColor = surfaceColour.cgColor
    panel.contentView = surface
    surface.addSubview(host)
    panel.makeKeyAndOrderFront(nil)
    for _ in 0 ..< 20 {
        RunLoop.current.run(until: Date().addingTimeInterval(0.03))
    }
    host.layoutSubtreeIfNeeded()
    panel.displayIfNeeded()
    RunLoop.current.run(until: Date().addingTimeInterval(0.8))
    panel.displayIfNeeded()

    defer { panel.orderOut(nil) }

    guard panel.windowNumber > 0 else {
        FileHandle.standardError.write(Data("the panel has no window number (= it never became a window)\n".utf8))
        return nil
    }
    guard let image = captureWindow(panel), let bitmap = bitmap(of: image) else {
        FileHandle.standardError.write(Data("the panel's window could not be captured (window number \(panel.windowNumber))\n".utf8))
        return nil
    }
    let scale = CGFloat(bitmap.width) / panel.frame.width
    // The panel's content IS the strip's own host (= 28 PT), = and the
    // content sits at the BOTTOM of the window (= the title bar is above
    // it). = ⇒ In the window's bottom-up coordinates, = the content's
    // origin is y = 0, = so a content-space rect IS a window-space rect,
    // = and the image's rows = (the window's height - the rect's top).
    // The content's rows are the image's LAST rows: = the panel's content
    // IS the strip's own host (= 28 PT), = and it sits at the bottom of
    // the window (= the title bar above it).
    let contentRows = Int((panel.contentView!.frame.height) * scale)
    let cellWidth = Int(controlWidth / 3 * scale)

    func read(picked: Int) -> Reading? {
        // The strip's rows in the IMAGE: = the image is the whole window
        // (= the title bar's rows above), = and the content (= the strip)
        // is the last band of rows.
        let stripTop = bitmap.height - contentRows
        let cellX0 = picked * cellWidth
        let neighbourX0 = (picked == 0 ? 1 : 0) * cellWidth
        let inset = 4 * Int(scale)
        let stripInset = 4 * Int(scale)
        let stripHeight = Int((controlHeight - 8) * scale)
        guard
            let plate = meanRGB(
                bitmap,
                x0: cellX0 + inset,
                y0: stripTop + stripInset,
                x1: cellX0 + cellWidth - inset,
                y1: stripTop + stripInset + stripHeight
            ),
            let neighbour = meanRGB(
                bitmap,
                x0: neighbourX0 + inset,
                y0: stripTop + stripInset,
                x1: neighbourX0 + cellWidth - inset,
                y1: stripTop + stripInset + stripHeight
            ),
            let corner = meanRGB(
                bitmap,
                x0: cellX0 + 2 * Int(scale),
                y0: stripTop + 2 * Int(scale),
                x1: cellX0 + 6 * Int(scale),
                y1: stripTop + 6 * Int(scale)
            ),
            let surfaceReading = meanRGB(
                bitmap,
                x0: Int((controlWidth - 20) * scale),
                y0: stripTop + 2 * Int(scale),
                x1: Int((controlWidth - 12) * scale),
                y1: stripTop + 6 * Int(scale)
            )
        else { return nil }
        let ink = inkPixels(
            bitmap,
            x0: cellX0 + 6 * Int(scale),
            y0: stripTop + 5 * Int(scale),
            x1: cellX0 + cellWidth - 6 * Int(scale),
            y1: stripTop + Int((controlHeight - 5) * scale),
            fill: plate
        )
        return Reading(
            plate: plate,
            corner: corner,
            neighbour: neighbour,
            titleInk: ink,
            surface: surfaceReading
        )
    }

    guard let launch = read(picked: store.pick) else { return nil }
    store.pick = 2
    for _ in 0 ..< 30 {
        RunLoop.current.run(until: Date().addingTimeInterval(0.03))
    }
    host.layoutSubtreeIfNeeded()
    panel.displayIfNeeded()
    RunLoop.current.run(until: Date().addingTimeInterval(0.8))
    panel.displayIfNeeded()
    guard let afterPick = read(picked: store.pick) else { return nil }
    return (launch, afterPick)
}

func printReading(_ name: String, _ reading: Reading) {
    let plateDelta = distance(reading.plate, reading.neighbour)
    let cornerDelta = distance(reading.corner, reading.neighbour)
    print(String(
        format: "%@: plate_rgb=(%.0f,%.0f,%.0f) neighbour_rgb=(%.0f,%.0f,%.0f) corner_rgb=(%.0f,%.0f,%.0f) surface_rgb=(%.0f,%.0f,%.0f) plate_delta=%.1f corner_delta=%.1f title_ink_px=%d",
        name,
        reading.plate.0, reading.plate.1, reading.plate.2,
        reading.neighbour.0, reading.neighbour.1, reading.neighbour.2,
        reading.corner.0, reading.corner.1, reading.corner.2,
        reading.surface.0, reading.surface.1, reading.surface.2,
        plateDelta, cornerDelta, reading.titleInk
    ))
}

/// The calibration: = the surface beside the strip must read as the
/// calibrated green (= so the capture is the strip's own window, = and not
/// the desktop behind it).
func isCalibrated(_ reading: Reading) -> Bool {
    distance(reading.surface, (0, 140, 64)) < 40
}

/// The tree the numbers describe.
func headCommit() -> String {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/git")
    process.arguments = ["-C", repoRoot, "rev-parse", "--short=12", "HEAD"]
    let pipe = Pipe()
    process.standardOutput = pipe
    process.standardError = FileHandle.nullDevice
    try? process.run()
    process.waitUntilExit()
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    return String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "unknown"
}

/// The classification this probe makes, = over fixtures (= no build and
/// no window): = a reading whose surface is the calibrated green is a
/// measurement, = and one whose surface is not (= the capture was the
/// desktop) is not; = and a rounded capsule's corner reads like the
/// surface, = while a flat block's corner reads like its own fill.
func selftest() -> Int32 {
    let capsule = Reading(
        plate: (43, 169, 94), corner: (41, 152, 86), neighbour: (41, 152, 86),
        titleInk: 144, surface: (35, 149, 81)
    )
    let block = Reading(
        plate: (61, 159, 99), corner: (61, 159, 99), neighbour: (41, 152, 86),
        titleInk: 144, surface: (35, 149, 81)
    )
    let notCalibrated = Reading(
        plate: (65, 64, 81), corner: (65, 64, 81), neighbour: (66, 66, 83),
        titleInk: 0, surface: (65, 64, 81)
    )
    var failures = 0
    func expect(_ condition: Bool, _ what: String) {
        if condition {
            print("  ok: \(what)")
        } else {
            print("  FAIL: \(what)")
            failures += 1
        }
    }
    expect(isCalibrated(capsule), "a reading whose surface is the calibrated green is a measurement")
    expect(!isCalibrated(notCalibrated), "a reading whose surface is not the green is not a measurement")
    expect(distance(capsule.plate, capsule.neighbour) > 10, "the plate's fill reads apart from the surface")
    expect(
        distance(capsule.corner, capsule.neighbour) < distance(capsule.plate, capsule.neighbour),
        "a capsule's corner reads like the surface (= the plate is rounded)"
    )
    expect(distance(block.corner, block.plate) < 2, "a flat block's corner reads like its own fill (= no rounded capsule)")
    expect(distance(block.plate, block.neighbour) > 10, "a flat block's fill still reads apart from the surface")
    print(failures == 0 ? "selftest: all cases passed" : "selftest: \(failures) failure(s)")
    return failures == 0 ? 0 : 1
}

/// The probe's own run: = print what it measured, = and say whether the
/// reading is sound.
func runTheProbe() -> Int32 {
    print("probe: tab_picker_glass_plate")
    print("component: \(appComponentPath)")
    print("tree: \(headCommit())")

    guard componentMatchesTheTree() else {
        FileHandle.standardError.write(Data(
            "the tree's component differs from the copy this probe carries (= its numbers would describe another component)\n".utf8
        ))
        return 4
    }

    guard let readings = measure() else {
        FileHandle.standardError.write(Data("the window could not be captured\n".utf8))
        return 3
    }

    printReading("at_launch", readings.launch)
    printReading("after_pick", readings.afterPick)

    guard isCalibrated(readings.launch), isCalibrated(readings.afterPick) else {
        FileHandle.standardError.write(Data(
            "the capture is not the strip's own window (= the surface beside it did not read as the calibrated green)\n".utf8
        ))
        return 2
    }

    print("capture_is_the_strip_window: true")
    return 0
}

// The probe's own entry: = = = IT COMPILES ITSELF AND RUNS THE BINARY:
// = `swift <file>` INTERPRETS the file, = and an interpreted process has
// = no window server connection, = so the capture finds nothing. = ⇒ The
// = probe compiles itself (= into the scratch directory, = not the repo)
// = and runs that binary, = which can hold a real window.

if CommandLine.arguments.contains("--selftest") {
    exit(selftest())
}

/// The compiled half's own entry: = the reading, = and then the process
/// LEAVES (= the application owns the run loop once a window exists, = so
/// the reading must end the process rather than wait for more events).
let probeCode = runTheProbe()
fflush(stdout)
exit(probeCode)
