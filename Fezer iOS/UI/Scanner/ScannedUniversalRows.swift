import SwiftUI

struct ScannedToolRow: View {
    let tool: Tool
    let logic: ScannerLogic
    let onTap: () -> Void
    let onRemove: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            ToolAvatarView(tool: tool, size: 36)

            VStack(alignment: .leading, spacing: 6) {
                Text(tool.name).font(.subheadline).fontWeight(.semibold).lineLimit(1).foregroundColor(.primary)
                HStack(spacing: 8) {
                    Text(logic.statusDisplay(for: tool))
                        .font(.caption).fontWeight(.medium)
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(statusColor).foregroundColor(.white).cornerRadius(6)
                    if let category = tool.category {
                        Text(category).font(.caption).foregroundColor(.secondary)
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background(Color(.systemGray5)).cornerRadius(4)
                    }
                }
            }

            Spacer()

            Image(systemName: statusIcon).font(.title3).foregroundColor(statusColor)

            Button(action: onRemove) {
                Image(systemName: "xmark.circle.fill")
                    .font(.title3).foregroundColor(.gray)
                    .background(Color.white).clipShape(Circle())
            }
            .buttonStyle(.plain)
        }
        .padding(.vertical, 12).padding(.horizontal, 16)
        .background(backgroundColor).cornerRadius(12)
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(borderColor, lineWidth: 1))
        .contentShape(Rectangle())
        .onTapGesture { onTap() }
    }

    // MARK: - Styling

    private var isMyTool: Bool { tool.assignedTo == logic.user.id }

    private var backgroundColor: Color {
        switch tool.itemStatus {
        case .available: return Color.green.opacity(0.05)
        case .checkedOut: return Color.orange.opacity(0.05)
        case .maintenance: return Color(red: 0.9, green: 0.55, blue: 0.1).opacity(0.08)
        case .lost: return Color.red.opacity(0.05)
        case .low: return Color.orange.opacity(0.05)
        }
    }

    private var borderColor: Color {
        switch tool.itemStatus {
        case .available: return Color.green.opacity(0.3)
        case .checkedOut: return Color.orange.opacity(0.3)
        case .maintenance: return Color(red: 0.9, green: 0.55, blue: 0.1).opacity(0.3)
        case .lost: return Color.red.opacity(0.3)
        case .low: return Color.orange.opacity(0.3)
        }
    }

    private var iconColor: Color {
        switch tool.itemStatus {
        case .available: return .green
        case .checkedOut: return .orange
        case .maintenance: return Color(red: 0.9, green: 0.55, blue: 0.1)
        case .lost: return .red
        case .low: return .orange
        }
    }

    private var statusColor: Color { iconColor }

    private var statusIcon: String {
        switch tool.itemStatus {
        case .available: return "checkmark.circle.fill"
        case .checkedOut: return isMyTool ? "person.crop.circle.badge.checkmark" : "person.circle.fill"
        case .maintenance: return "exclamationmark.triangle.fill"
        case .lost: return "questionmark.circle.fill"
        case .low: return "exclamationmark.triangle.fill"
        }
    }
}

// Keep old names
typealias ScannedUniversalToolRow = ScannedToolRow
typealias ScannedUniversalSupplyRow = ScannedToolRow
