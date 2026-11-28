//
//  CanvasScrollProbe.swift
//  MarkdownEngine
//
//  A PROBE, NOT A CHANGE. It lives only on the probe arm's branch. Its job is
//  to say WHICH writer the editor canvas runs on a scroll tick, HOW MANY times
//  it runs, and HOW LONG each run takes.
//
//  It counts and times the canvas's own per-tick work, and flushes one line per
//  half second to a FILE rather than to os_log, because the rig kills the app at
//  the end of an arm and the log buffer dies with the process.
//
//  Shape of one flushed line (all counts and microsecond sums are deltas since
//  the previous flush, so a reader divides them by the frames in the same
//  half-second bucket):
//
//    0.50 pid=123 n=40 wheel=40/180us tick=40/1700us ... chars=81234 y=1200 docH=3210
//
//  `n` is the number of clips-view bounds changes in the bucket (one per scroll
//  event that moved the viewport), which is what the per-tick sums divide by.
//

import Foundation

final class CanvasScrollProbe: @unchecked Sendable {
    static let shared = CanvasScrollProbe()

    /// Where the series is written. The arm script truncates it before a run.
    static let path = "/Volumes/ANAN/wenshu-jank-traces/canvas/canvas.log"

    /// The writers the scroll path can run. Print order is the enum order.
    enum Span: Int, CaseIterable {
        case wheel            // ClampedScrollView.scrollWheel
        case tick             // the boundsDidChange observer's whole body
        case vpFrame          // the frameDidChange observer's whole body
        case svLayout         // ClampedScrollView.layout
        case restack          // NativeTextViewContainer.restack
        case settle           // NativeTextView.ensureVisibleLayout
        case clamp            // ClampedScrollView.clampToInsets
        case overscroll       // NativeTextView.recalcOverscroll
        case reapply          // NativeTextView.reapplyOverscrollPolicy
        case measure          // NativeTextView.measuredBaseContentHeight
        case tlmFull          // ensureLayout(documentRange) inside the measure
        case tlmSeg           // ensureLayout(end segment) inside the measure
        case frameSize        // NativeTextView.applyManagedFrameSize
        case tvFrameSize      // NativeTextView.setFrameSize override
        case reveal           // NativeTextView.scrollRangeToVisible
        case codeBlocks       // coordinator.updateCodeBlockSelection
        case codeString       // its `textView.string as NSString` hop
        case codeViewRect     // its per-token viewRect + language work
        case caretRect        // coordinator.refreshActiveLinkCaretRect
        case headerSet        // NativeTextViewContainer.headerHeight didSet

        var key: String {
            switch self {
            case .wheel: return "wheel"
            case .tick: return "tick"
            case .vpFrame: return "vpFrame"
            case .svLayout: return "svLayout"
            case .restack: return "restack"
            case .settle: return "settle"
            case .clamp: return "clamp"
            case .overscroll: return "over"
            case .reapply: return "reapply"
            case .measure: return "measure"
            case .tlmFull: return "tlmFull"
            case .tlmSeg: return "tlmSeg"
            case .frameSize: return "frameSize"
            case .tvFrameSize: return "tvFrameSize"
            case .reveal: return "reveal"
            case .codeBlocks: return "codeBlocks"
            case .codeString: return "codeString"
            case .codeViewRect: return "codeViewRect"
            case .caretRect: return "caretRect"
            case .headerSet: return "headerSet"
            }
        }
    }

    /// The facts a count alone cannot carry: which branch a writer took.
    enum Extra: Int, CaseIterable {
        case settleHead       // the settle walked the prefix from the document head
        case settleCovered    // the settle returned because the frontier covered it
        case settleFrag       // fragments the settle walked (summed)
        case clampMove        // clampToInsets actually moved the clip view back
        case clampArm         // clampToInsets armed a full-layout re-measure
        case overFull         // recalcOverscroll forced a full-layout measure
        case overHeight       // the measured base height changed
        case overScroll       // the resolved overscroll changed
        case frameMove        // applyManagedFrameSize resized the text view
        case tvWidth          // setFrameSize saw a width change (re-wrap)
        case restackMove      // restack moved the text view's origin
        case restackResize    // restack resized the container
        case codePublish      // the code-block selection was published (a change)
        case codeEnsure       // the one-shot full-document layout fired
        case tickSeen         // clips-view bounds changes in the bucket

        var key: String {
            switch self {
            case .settleHead: return "settleHead"
            case .settleCovered: return "settleCovered"
            case .settleFrag: return "settleFrag"
            case .clampMove: return "clampMove"
            case .clampArm: return "clampArm"
            case .overFull: return "overFull"
            case .overHeight: return "overHeight"
            case .overScroll: return "overScroll"
            case .frameMove: return "frameMove"
            case .tvWidth: return "tvWidth"
            case .restackMove: return "restackMove"
            case .restackResize: return "restackResize"
            case .codePublish: return "codePublish"
            case .codeEnsure: return "codeEnsure"
            case .tickSeen: return "n"
            }
        }
    }

    private let lock = NSLock()
    private var counts = [Int](repeating: 0, count: Span.allCases.count)
    private var micros = [UInt64](repeating: 0, count: Span.allCases.count)
    private var extras = [Int](repeating: 0, count: Extra.allCases.count)
    private var opens = [[UInt64]](repeating: [], count: Span.allCases.count)
    private var lastY: CGFloat = 0
    private var lastDocH: CGFloat = 0
    private var lastChars = 0
    private let started = Date()
    private var timer: DispatchSourceTimer?
    private var startedOnce = false

    private init() {}

    /// Open the flush. Called from `makeNSView`, so the series starts when the
    /// canvas exists. Safe to call more than once: the timer is built once.
    func start() {
        lock.lock()
        guard !startedOnce else { lock.unlock(); return }
        startedOnce = true
        lock.unlock()
        let timer = DispatchSource.makeTimerSource(queue: .global())
        timer.schedule(deadline: .now() + 0.5, repeating: 0.5)
        timer.setEventHandler { [weak self] in self?.flush() }
        timer.resume()
        self.timer = timer
    }

    /// Run `body` and add its wall time to `span`.
    func time<T>(_ span: Span, _ body: () -> T) -> T {
        let t0 = DispatchTime.now().uptimeNanoseconds
        let result = body()
        add(span, dt: DispatchTime.now().uptimeNanoseconds &- t0)
        return result
    }

    /// Open a span at the top of a function body, closed by `end` in a `defer`.
    /// A stack per span, because these writers re-enter each other (a clamp can
    /// reach a frame size that reaches another clamp), and a single slot would
    /// charge the outer span's start to the inner one.
    func begin(_ span: Span) {
        lock.lock()
        opens[span.rawValue].append(DispatchTime.now().uptimeNanoseconds)
        lock.unlock()
    }

    func end(_ span: Span) {
        lock.lock()
        let t0 = opens[span.rawValue].popLast()
        if let t0 {
            counts[span.rawValue] += 1
            micros[span.rawValue] += (DispatchTime.now().uptimeNanoseconds &- t0) / 1000
        }
        lock.unlock()
    }

    /// Count one call without timing it (for a writer already inside a timed span).
    func count(_ span: Span) {
        add(span, dt: 0)
    }

    func bump(_ extra: Extra) {
        bump(extra, by: 1)
    }

    func bump(_ extra: Extra, by value: Int) {
        lock.lock()
        extras[extra.rawValue] += value
        lock.unlock()
    }

    /// The geometry the bucket ended at, read on the main thread by the tick.
    func noteGeometry(y: CGFloat, docH: CGFloat, chars: Int) {
        lock.lock()
        lastY = y
        lastDocH = docH
        lastChars = chars
        extras[Extra.tickSeen.rawValue] += 1
        lock.unlock()
    }

    private func add(_ span: Span, dt: UInt64) {
        lock.lock()
        counts[span.rawValue] += 1
        micros[span.rawValue] += dt / 1000
        lock.unlock()
    }

    private func flush() {
        lock.lock()
        var parts: [String] = []
        parts.append(String(format: "%.2f pid=%d wall=%.3f", Date().timeIntervalSince(started),
                            ProcessInfo.processInfo.processIdentifier,
                            Date().timeIntervalSince1970))
        for span in Span.allCases where counts[span.rawValue] > 0 {
            parts.append("\(span.key)=\(counts[span.rawValue])/\(micros[span.rawValue])us")
        }
        for extra in Extra.allCases where extras[extra.rawValue] > 0 {
            parts.append("\(extra.key)=\(extras[extra.rawValue])")
        }
        parts.append(String(format: "chars=%d y=%.0f docH=%.0f", lastChars, lastY, lastDocH))
        let line = parts.joined(separator: " ") + "\n"
        for i in counts.indices { counts[i] = 0 }
        for i in micros.indices { micros[i] = 0 }
        for i in extras.indices { extras[i] = 0 }
        lock.unlock()

        let url = URL(fileURLWithPath: Self.path)
        let data = Data(line.utf8)
        if let handle = FileHandle(forWritingAtPath: url.path) {
            handle.seekToEndOfFile()
            handle.write(data)
            try? handle.close()
        } else {
            try? data.write(to: url)
        }
    }
}
