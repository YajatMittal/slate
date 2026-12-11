import SwiftUI

enum Theme {
    /// Warm amber, matching the ring in the app icon.
    static let accent = Color(red: 0.91, green: 0.64, blue: 0.24)
    /// Soft fill for panels like the stats and the "now" bar.
    static let panel = Color.primary.opacity(0.045)
    static let hairline = Color.primary.opacity(0.14)
}

/// Rounded pill buttons for the timer bar. `prominent` fills with the accent.
struct PillButtonStyle: ButtonStyle {
    var prominent = false

    func makeBody(configuration: Configuration) -> some View {
        PillButton(configuration: configuration, prominent: prominent)
    }

    private struct PillButton: View {
        let configuration: ButtonStyleConfiguration
        let prominent: Bool
        @State private var hovering = false
        @Environment(\.isEnabled) private var isEnabled

        var body: some View {
            configuration.label
                .font(.system(size: 13, weight: .medium))
                .labelStyle(PillLabelStyle())
                .lineLimit(1)
                .padding(.horizontal, 13)
                .padding(.vertical, 6)
                .foregroundStyle(prominent ? Color.black.opacity(0.82) : Color.primary)
                .background(Capsule().fill(fill))
                .overlay(Capsule().strokeBorder(Color.primary.opacity(prominent ? 0 : 0.08)))
                .opacity(isEnabled ? 1 : 0.45)
                .scaleEffect(configuration.isPressed ? 0.97 : 1)
                .animation(.easeOut(duration: 0.12), value: hovering)
                .animation(.easeOut(duration: 0.08), value: configuration.isPressed)
                .contentShape(Capsule())
                .onHover { hovering = $0 }
        }

        private var fill: Color {
            if prominent {
                return Theme.accent.opacity(configuration.isPressed ? 0.8 : hovering ? 1 : 0.92)
            }
            return Color.primary.opacity(configuration.isPressed ? 0.16 : hovering ? 0.11 : 0.07)
        }
    }
}

private struct PillLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 6) {
            configuration.icon.font(.system(size: 11, weight: .semibold))
            configuration.title
        }
    }
}
