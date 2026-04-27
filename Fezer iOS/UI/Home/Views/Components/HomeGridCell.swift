import SwiftUI

struct HomeGridCell: View {
	let title: String
	let icon: String
	let color: Color

	var body: some View {
		VStack(spacing: 14) {
			Image(systemName: icon)
				.font(.system(size: 28, weight: .medium))
				.foregroundColor(.white)
				.frame(width: 56, height: 56)
				.background(
					RoundedRectangle(cornerRadius: 16, style: .continuous)
						.fill(color.gradient)
				)

			Text(title)
				.font(.system(size: 15, weight: .semibold))
				.foregroundColor(.primary)
		}
		.frame(maxWidth: .infinity)
		.frame(height: 130)
		.background(
			RoundedRectangle(cornerRadius: 22, style: .continuous)
				.fill(Color(.secondarySystemGroupedBackground))
		)
		.overlay(
			RoundedRectangle(cornerRadius: 22, style: .continuous)
				.strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
		)
		.shadow(color: .black.opacity(0.06), radius: 8, x: 0, y: 4)
	}
}

