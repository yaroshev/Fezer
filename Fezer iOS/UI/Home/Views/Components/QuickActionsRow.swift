import SwiftUI

struct QuickActionsRow: View {
	let user: User
	var onShowMap: () -> Void

	@EnvironmentObject private var tasksViewPresenter: TasksViewPresenter
	@EnvironmentObject private var inventoryViewPresenter: InventoryViewPresenter
	@EnvironmentObject private var scanCoordinator: ScanDeepLinkCoordinator

	var body: some View {
		HStack(spacing: 10) {
			Button { inventoryViewPresenter.present() } label: {
				HomeCompactCell(title: "Resources", icon: "shippingbox.fill", color: .orange)
			}
			Button { onShowMap() } label: {
				HomeCompactCell(title: "Locations", icon: "map.fill", color: .green)
			}
			Button { tasksViewPresenter.present() } label: {
				HomeCompactCell(title: "Tasks", icon: "checklist", color: .blue)
			}
			Button { scanCoordinator.presentScanner(withCode: "") } label: {
				HomeCompactCell(title: "Scanner", icon: "barcode.viewfinder", color: .purple)
			}
		}
		.buttonStyle(.plain)
	}
}

private struct HomeCompactCell: View {
	let title: String
	let icon: String
	let color: Color

	private static let sizeScale: CGFloat = 1.12
	private var tileSize: CGFloat { 48 * Self.sizeScale }
	private var cornerRadius: CGFloat { 12 * Self.sizeScale }

	var body: some View {
		VStack(spacing: 6) {
			Image(systemName: icon)
				.font(.system(size: 20 * Self.sizeScale, weight: .medium))
				.foregroundStyle(color.opacity(0.92))
				.frame(width: tileSize, height: tileSize)
				.background(
					RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
						.fill(color.opacity(0.14))
				)
				.overlay(
					RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
						.strokeBorder(color.opacity(0.12), lineWidth: 1)
				)

			Text(title)
				.font(.system(size: 11, weight: .medium))
				.foregroundStyle(.secondary)
				.lineLimit(1)
		}
		.frame(maxWidth: .infinity)
	}
}

