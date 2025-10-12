import SwiftUI

struct ScannedSupplyRow: View {
    let tool: Supply
    let logic: SupplyScannerLogic
    let onRemove: () -> Void
    
    var body: some View {
        HStack(spacing: 12) {
            toolIcon
            toolInfo
            Spacer()
            statusIndicator
            removeButton
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 16)
        .background(backgroundColor)
        .cornerRadius(12)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(borderColor, lineWidth: 1)
        )
    }
    
    private var toolIcon: some View {
        Image(systemName: "wrench.and.screwdriver.fill")
            .font(.title3)
            .foregroundColor(iconColor)
            .frame(width: 36, height: 36)
            .background(iconColor.opacity(0.15))
            .cornerRadius(8)
    }
    
    private var toolInfo: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(tool.name)
                .font(.subheadline)
                .fontWeight(.semibold)
                .lineLimit(1)
                .foregroundColor(.primary)
            
            HStack(spacing: 8) {
                statusBadge
                
                if let category = tool.category {
                    Text(category)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color(.systemGray5))
                        .cornerRadius(4)
                }
            }
        }
    }
    
    private var statusBadge: some View {
        Text(statusText)
            .font(.caption)
            .fontWeight(.medium)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(statusColor)
            .foregroundColor(.white)
            .cornerRadius(6)
    }
    
    private var statusIndicator: some View {
        Group {
            if tool.status == .maintenance {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.title3)
                    .foregroundColor(.red)
            } else {
                Image(systemName: statusIcon)
                    .font(.title3)
                    .foregroundColor(statusColor)
            }
        }
    }
    
    private var removeButton: some View {
        Button(action: onRemove) {
            Image(systemName: "xmark.circle.fill")
                .font(.title3)
                .foregroundColor(.gray)
                .background(Color.white)
                .clipShape(Circle())
        }
        .buttonStyle(PlainButtonStyle())
    }
    
    // MARK: - Computed Properties
    
    private var backgroundColor: Color {
        switch tool.status {
        case .maintenance:
            return Color.red.opacity(0.08)
        case .available:
            return Color.green.opacity(0.05)
        case .checkedOut:
            if tool.assignedTo == logic.user.id {
                return Color.blue.opacity(0.05)
            } else {
                return Color.orange.opacity(0.05)
            }
        default:
            return Color(.systemBackground)
        }
    }
    
    private var borderColor: Color {
        switch tool.status {
        case .maintenance:
            return Color.red.opacity(0.3)
        case .available:
            return Color.green.opacity(0.3)
        case .checkedOut:
            if tool.assignedTo == logic.user.id {
                return Color.blue.opacity(0.3)
            } else {
                return Color.orange.opacity(0.3)
            }
        default:
            return Color(.systemGray4)
        }
    }
    
    private var iconColor: Color {
        switch tool.status {
        case .available:
            return .green
        case .checkedOut:
            if tool.assignedTo == logic.user.id {
                return .blue
            } else {
                return .orange
            }
        case .maintenance:
            return .red
        case .lost:
            return .gray
        }
    }
    
    private var statusColor: Color {
        switch tool.status {
        case .available:
            return .green
        case .checkedOut:
            if tool.assignedTo == logic.user.id {
                return .blue
            } else {
                return .orange
            }
        case .maintenance:
            return .red
        case .lost:
            return .gray
        }
    }
    
    private var statusText: String {
        return logic.getSupplyStatusDisplay(for: tool)
    }
    
    private var statusIcon: String {
        switch tool.status {
        case .available:
            return "checkmark.circle.fill"
        case .checkedOut:
            if tool.assignedTo == logic.user.id {
                return "person.crop.circle.badge.checkmark"
            } else {
                return "person.circle.fill"
            }
        case .maintenance:
            return "exclamationmark.triangle.fill"
        case .lost:
            return "questionmark.circle.fill"
        }
    }
} 