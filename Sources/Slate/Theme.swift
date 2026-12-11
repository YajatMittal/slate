import SwiftUI

enum Theme {
    /// Warm amber, matching the ring in the app icon.
    static let accent = Color(red: 0.91, green: 0.64, blue: 0.24)
    /// Soft fill for panels like the stats and the "now" bar.
    static let panel = Color.primary.opacity(0.045)
    static let hairline = Color.primary.opacity(0.14)
}
