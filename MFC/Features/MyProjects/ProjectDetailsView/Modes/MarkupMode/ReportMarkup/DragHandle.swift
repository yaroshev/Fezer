import SwiftUI

/// Orientation-aware drag handle. When the surrounding toolbar is vertical, we show
/// horizontal bars (a “hamburger” handle). When the toolbar is horizontal, we keep
/// the original vertical‐bar style.
struct DragHandle: View {
    /// Whether the parent toolbar layout is vertical (tools stacked vertically)
    let isToolbarVertical: Bool

    var body: some View {
        Group {
            if isToolbarVertical {
                // Horizontal == "hamburger" style
                VStack(spacing: 2) {
                    ForEach(0..<3) { _ in
                        Capsule()
                            .fill(Color.secondary.opacity(0.6))
                            .frame(width: 16, height: 2)
                    }
                }
            } else {
                // Original vertical "grip" style
                HStack(spacing: 2) {
                    ForEach(0..<3) { _ in
                        Capsule()
                            .fill(Color.secondary.opacity(0.6))
                            .frame(width: 2, height: 16)
                    }
                }
            }
        }
        .padding(8)
        .accessibilityLabel("Drag Toolbar")
    }
}

#Preview {
    DragHandle(isToolbarVertical: false)
        .background(Color(.systemBackground))
} 