import SwiftUI

struct InventorySelectionHeader: View {
    let selectedCount: Int
    let totalCount: Int
    let onToggleAll: () -> Void
    var rangeHint: Bool = true

    var body: some View {
        Section {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("\(selectedCount) selected")
                        .font(.body)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button(selectedCount == totalCount ? "Deselect All" : "Select All", action: onToggleAll)
                        .font(.body.weight(.medium))
                        .padding(.vertical, 6)
                        .padding(.horizontal, 4)
                        .contentShape(Rectangle())
                }
                if rangeHint {
                    Text("Long-press for range selection")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
            }
            .padding(.vertical, 4)
        }
    }
}

struct InventorySelectionRow<Content: View>: View {
    let isSelected: Bool
    let accentColor: Color
    let onToggle: () -> Void
    var onLongPress: (() -> Void)? = nil
    @ViewBuilder let content: () -> Content

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                .font(.title2)
                .foregroundStyle(isSelected ? accentColor : Color(.tertiaryLabel))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
            content()
        }
        .contentShape(Rectangle())
        .animation(nil, value: isSelected)
        .gesture(
            LongPressGesture(minimumDuration: 0.5)
                .onEnded { _ in onLongPress?() }
                .exclusively(before: TapGesture().onEnded { _ in onToggle() })
        )
    }
}
