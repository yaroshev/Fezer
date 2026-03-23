import SwiftUI

struct CollapsibleSectionHeader: View {
    let title: String
    let count: Int
    let systemImage: String
    let tint: Color
    let isCollapsed: Bool
    let onToggle: () -> Void
    var compact: Bool = false
    var onDelete: (() -> Void)?
    var sectionIds: Set<UUID>?
    var onSelectSection: (() -> Void)?
    var onDeselectSection: (() -> Void)?

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Button(action: onToggle) {
            if compact {
                HStack(spacing: 6) {
                    Text("\(title) · \(count)")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.tertiary)
                        .rotationEffect(.degrees(isCollapsed ? 0 : 90))
                        .animation(.snappy(duration: 0.2), value: isCollapsed)
                }
                .padding(.vertical, 6)
            } else {
                HStack(spacing: 14) {
                    Image(systemName: systemImage)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(tint)
                        .frame(width: 38, height: 38)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(tint.opacity(0.12))
                        )

                    Text("\(count)")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(tint)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(tint.opacity(0.12)))

                    Text(title)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)

                    Spacer(minLength: 0)

                    Image(systemName: "chevron.right")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.tertiary)
                        .rotationEffect(.degrees(isCollapsed ? 0 : 90))
                        .animation(.snappy(duration: 0.2), value: isCollapsed)
                }
                .padding(.vertical, 10)
            }
        }
        .buttonStyle(.plain)
        .listRowBackground(
            Group {
                if compact {
                    Color(.systemGroupedBackground)
                } else {
                    Color(UIColor.secondarySystemGroupedBackground)
                        .overlay(colorScheme == .dark
                                 ? Color.black.opacity(0.18)
                                 : Color.white.opacity(0.22))
                }
            }
        )
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            if let onDelete {
                Button(role: .destructive, action: onDelete) {
                    Label("Delete All", systemImage: "trash")
                }
            }
        }
        .contextMenu {
            if let onSelectSection, let onDeselectSection, sectionIds != nil {
                Button("Select all in section", systemImage: "checkmark.circle") { onSelectSection() }
                Button("Deselect all in section", systemImage: "circle") { onDeselectSection() }
            }
        }
        .accessibilityLabel("\(title), \(count) item\(count == 1 ? "" : "s")")
        .accessibilityValue(isCollapsed ? "Collapsed" : "Expanded")
    }
}

struct CollapsibleCategorySubheader: View {
    let title: String
    let count: Int
    let isCollapsed: Bool
    let onToggle: () -> Void
    var categoryIds: Set<UUID>?
    var onSelectCategory: (() -> Void)?
    var onDeselectCategory: (() -> Void)?

    var body: some View {
        Button(action: onToggle) {
            HStack(spacing: 8) {
                Image(systemName: "folder")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text("\(count)")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(Color(.tertiarySystemFill)))
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
                    .rotationEffect(.degrees(isCollapsed ? 0 : 90))
                    .animation(.snappy(duration: 0.2), value: isCollapsed)
            }
            .padding(.top, 14)
            .padding(.bottom, 6)
        }
        .buttonStyle(.plain)
        .listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 0, trailing: 16))
        .contextMenu {
            if let onSelectCategory, let onDeselectCategory, categoryIds != nil {
                Button("Select all in category", systemImage: "checkmark.circle") { onSelectCategory() }
                Button("Deselect all in category", systemImage: "circle") { onDeselectCategory() }
            }
        }
        .accessibilityAddTraits(.isHeader)
        .accessibilityValue(isCollapsed ? "Collapsed" : "Expanded")
    }
}
