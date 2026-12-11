#if DEBUG
import AppKit

/// Debug helper: `SLATE_SNAPSHOT=/path/out.png swift run` renders the main
/// window to a PNG and quits. Used to check layout without screen recording.
enum Snapshot {
    static func scheduleIfRequested() {
        guard let path = ProcessInfo.processInfo.environment["SLATE_SNAPSHOT"] else { return }
        if let h = ProcessInfo.processInfo.environment["SLATE_SNAPSHOT_HEIGHT"].flatMap(Double.init) {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
                NSApp.windows.first(where: { $0.isVisible })?.setContentSize(NSSize(width: 1000, height: h))
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
            guard let window = NSApp.windows.first(where: { $0.isVisible }),
                  let frameView = window.contentView?.superview else { exit(1) }
            let bounds = frameView.bounds
            guard let rep = frameView.bitmapImageRepForCachingDisplay(in: bounds) else { exit(1) }
            frameView.cacheDisplay(in: bounds, to: rep)
            try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
            exit(0)
        }
    }
}
#endif
