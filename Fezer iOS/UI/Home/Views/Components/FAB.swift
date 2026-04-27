import SwiftUI

struct FAB: View {
	var systemImage: String = "plus"
	var accessibilityLabel: String = "Add tab"
	/// When false, uses a neutral surface (e.g. keyboard-dismiss affordance).
	var usesProminentStyle: Bool = true
	var action: () -> Void

	var body: some View {
		Button(action: action) {
			Image(systemName: systemImage)
				.font(.system(size: 18, weight: .semibold))
				.foregroundStyle(usesProminentStyle ? Color.white : Color.primary)
				.frame(width: 56, height: 56)
				.background(usesProminentStyle ? Color.blue : Color(.systemGray4))
				.clipShape(Circle())
				.shadow(color: .black.opacity(0.12), radius: 6, x: 0, y: 4)
		}
		.buttonStyle(.plain)
		.accessibilityLabel(accessibilityLabel)
	}
}

