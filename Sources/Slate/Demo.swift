#if DEBUG
import AppKit

/// Debug only: `SLATE_DEMO=<folder>` plays a scripted run through the app,
/// clicking and typing with synthetic events, and saves a keyframe image plus
/// cursor info for each step. scripts/make-demo.swift turns that into a video.
@MainActor
enum Demo {
    static func runIfRequested() {
        guard let out = ProcessInfo.processInfo.environment["SLATE_DEMO"] else { return }
        Task { await DemoRun(out: URL(fileURLWithPath: out)).play() }
    }
}

@MainActor
final class DemoRun {
    let out: URL
    var window: NSWindow!
    var frames: [[String: Any]] = []
    var cursor = CGPoint(x: 720, y: 760)
    var zoom: (x: Double, y: Double, scale: Double) = (500, 430, 1)

    init(out: URL) { self.out = out }

    func play() async {
        try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
        await wait(1.5)
        guard let w = NSApp.windows.first(where: { $0.isVisible }) else { exit(1) }
        window = w
        window.setContentSize(NSSize(width: 1000, height: 860))
        await wait(0.8)

        capture(hold: 1.2)

        // Positions are in window points from the top left, for a 1000 x 860
        // window with the demo sample data.

        // Add a goal
        zoom = (400, 470, 1.55)
        await click(CGPoint(x: 400, y: 477))
        await type("Record the Slate demo")
        await submit(hold: 0.6)

        // Tick both open goals
        await click(CGPoint(x: 315, y: 444), hold: 0.5)
        await click(CGPoint(x: 315, y: 478), hold: 0.5)
        zoom = (500, 210, 1.45)
        moveOnly(to: CGPoint(x: 830, y: 190), hold: 1.2)

        // Write a note
        zoom = (420, 760, 1.6)
        await click(CGPoint(x: 400, y: 768))
        focusNotes()
        await type("Good focus today. Demo next!")
        capture(hold: 0.8)

        // Start a task
        zoom = (520, 311, 1.6)
        await click(CGPoint(x: 420, y: 311))
        await type("Edit the demo video")
        await click(CGPoint(x: 893, y: 311), hold: 0.1)
        // Pretend the task started a while ago so the timer looks lived in.
        shiftRunning { day in
            if let i = day.entries.indices.last { day.entries[i].start = .now.addingTimeInterval(-52 * 60) }
        }
        await wait(0.3); capture(hold: 0.3)
        for _ in 0..<3 { await wait(1.0); capture(hold: 0.35) }

        // Break, then back to work
        await click(CGPoint(x: 775, y: 311), hold: 0.1)
        shiftRunning { day in
            let n = day.entries.count
            guard n >= 2 else { return }
            let t = Date.now.addingTimeInterval(-6 * 60)
            day.entries[n - 2].end = t
            day.entries[n - 1].start = t
        }
        await wait(0.3); capture(hold: 0.3)
        for _ in 0..<2 { await wait(1.0); capture(hold: 0.35) }
        await click(CGPoint(x: 712, y: 311), hold: 0.8)

        // The log fills in
        zoom = (500, 700, 1.3)
        moveOnly(to: CGPoint(x: 640, y: 700), hold: 1.4)

        // Peek at yesterday, then back to today
        zoom = (500, 430, 1)
        await selectDay(DayKey.key(for: .now.addingTimeInterval(-86400)), at: CGPoint(x: 122, y: 265), hold: 1.6)
        await selectDay(DayKey.today, at: CGPoint(x: 125, y: 154), hold: 2.0)

        let data = try! JSONSerialization.data(withJSONObject: frames, options: .prettyPrinted)
        try! data.write(to: out.appendingPathComponent("timeline.json"))
        exit(0)
    }

    // MARK: Actions

    func click(_ p: CGPoint, hold: Double = 0.3) async {
        cursor = p
        let loc = NSPoint(x: p.x, y: window.frame.height - p.y)
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            if let e = NSEvent.mouseEvent(with: type, location: loc, modifierFlags: [],
                                          timestamp: ProcessInfo.processInfo.systemUptime,
                                          windowNumber: window.windowNumber, context: nil,
                                          eventNumber: 0, clickCount: 1, pressure: 1) {
                window.sendEvent(e)
            }
        }
        await wait(0.35)
        capture(hold: hold, click: true)
    }

    /// Sidebar rows don't take synthetic clicks, so select the day directly.
    func selectDay(_ id: String, at p: CGPoint, hold: Double) async {
        cursor = p
        Store.current?.selectedDayID = id
        await wait(0.4)
        capture(hold: hold, click: true)
    }

    /// The notes editor ignores synthetic clicks, so give it focus directly.
    func focusNotes() {
        func find(_ v: NSView) -> NSTextView? {
            if let t = v as? NSTextView, !t.isFieldEditor, t.isEditable { return t }
            for sub in v.subviews { if let t = find(sub) { return t } }
            return nil
        }
        if let root = window.contentView, let notes = find(root) { window.makeFirstResponder(notes) }
    }

    func shiftRunning(_ change: (inout Day) -> Void) {
        Store.current?.update(DayKey.today, change)
    }

    func type(_ text: String) async {
        var typed = 0
        for ch in text {
            (window.firstResponder as? NSTextView)?.insertText(String(ch), replacementRange: NSRange(location: NSNotFound, length: 0))
            typed += 1
            if typed % 2 == 0 || typed == text.count {
                await wait(0.03)
                capture(hold: 0.07, typing: true)
            }
        }
    }

    func submit(hold: Double) async {
        (window.firstResponder as? NSTextView)?.doCommand(by: #selector(NSResponder.insertNewline(_:)))
        await wait(0.35)
        capture(hold: hold)
    }

    func moveOnly(to p: CGPoint, hold: Double) {
        cursor = p
        capture(hold: hold)
    }

    // MARK: Capture

    func capture(hold: Double, click: Bool = false, typing: Bool = false) {
        guard let view = window.contentView?.superview,
              let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
        view.cacheDisplay(in: view.bounds, to: rep)
        let name = String(format: "f%03d.png", frames.count)
        try? rep.representation(using: .png, properties: [:])?.write(to: out.appendingPathComponent(name))
        frames.append(["file": name, "x": cursor.x, "y": cursor.y, "click": click, "typing": typing,
                       "hold": hold, "zx": zoom.x, "zy": zoom.y, "zs": zoom.scale,
                       "w": view.bounds.width, "h": view.bounds.height])
    }

    func wait(_ s: Double) async { try? await Task.sleep(for: .seconds(s)) }

}
#endif
