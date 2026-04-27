import SwiftUI

struct CollapsibleSectionHeader<TrailingAccessory: View>: View {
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
    @ViewBuilder var trailingAccessory: () -> TrailingAccessory

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        HStack(spacing: compact ? 8 : 12) {
            Button(action: onToggle) {
                if compact {
                    HStack(spacing: 6) {
                        Text("\(title) · \(count)")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.tertiary)
                            .rotationEffect(.degrees(isCollapsed ? 0 : 90))
                            .animation(.snappy(duration: 0.2), value: isCollapsed)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 6)
                } else {
                    HStack(alignment: .center, spacing: 12) {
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
                            .layoutPriority(1)

                        Text(title)
                            .font(.body.weight(.semibold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                            .frame(maxWidth: .infinity, alignment: .leading)

                        Image(systemName: "chevron.right")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.tertiary)
                            .rotationEffect(.degrees(isCollapsed ? 0 : 90))
                            .animation(.snappy(duration: 0.2), value: isCollapsed)
                            .layoutPriority(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 10)
                }
            }
            .buttonStyle(.plain)
            .frame(maxWidth: .infinity, alignment: .leading)

            trailingAccessory()
                .fixedSize(horizontal: true, vertical: false)
        }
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
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title), \(count) item\(count == 1 ? "" : "s")")
        .accessibilityValue(isCollapsed ? "Collapsed" : "Expanded")
    }
}

extension CollapsibleSectionHeader where TrailingAccessory == EmptyView {
    init(
        title: String,
        count: Int,
        systemImage: String,
        tint: Color,
        isCollapsed: Bool,
        onToggle: @escaping () -> Void,
        compact: Bool = false,
        onDelete: (() -> Void)? = nil,
        sectionIds: Set<UUID>? = nil,
        onSelectSection: (() -> Void)? = nil,
        onDeselectSection: (() -> Void)? = nil
    ) {
        self.init(
            title: title,
            count: count,
            systemImage: systemImage,
            tint: tint,
            isCollapsed: isCollapsed,
            onToggle: onToggle,
            compact: compact,
            onDelete: onDelete,
            sectionIds: sectionIds,
            onSelectSection: onSelectSection,
            onDeselectSection: onDeselectSection,
            trailingAccessory: { EmptyView() }
        )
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
