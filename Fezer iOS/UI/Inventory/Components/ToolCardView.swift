import SwiftUI

struct ToolCardView: View {
    let tool: Tool
    let isSelected: Bool
    let isInBatchMode: Bool
    let onTap: () -> Void
    let onToggleSelection: () -> Void
    
    var body: some View {
        HStack(spacing: 12) {
            // Selection indicator (only in batch mode)
            if isInBatchMode {
                Button {
                    onToggleSelection()
                } label: {
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .foregroundColor(isSelected ? .blue : .secondary)
                        .font(.title3)
                }
                .buttonStyle(PlainButtonStyle())
            }
            
            // Tool Icon - Make this tappable for main action
            Button {
                if isInBatchMode {
                    onToggleSelection()
                } else {
                    onTap()
                }
            } label: {
                RoundedRectangle(cornerRadius: 8)
                    .fill(tool.itemStatus.color.opacity(0.1))
                    .frame(width: 50, height: 50)
                    .overlay(
                        VStack(spacing: 2) {
                            Image(systemName: tool.iconSystemName)
                                .font(.title3)
                                .foregroundColor(tool.itemStatus.color)

                            Text(tool.itemStatus.compactName)
                                .font(.system(size: 9, weight: .semibold))
                                .foregroundColor(tool.itemStatus.color)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                        }
                    )
            }
            .buttonStyle(PlainButtonStyle())
            
            // Tool Information - Make this tappable for main action
            Button {
                if isInBatchMode {
                    onToggleSelection()
                } else {
                    onTap()
                }
            } label: {
                VStack(alignment: .leading, spacing: 4) {
                    // Tool Name
                    Text(tool.name)
                        .font(.headline)
                        .fontWeight(.semibold)
                        .foregroundColor(.primary)
                        .lineLimit(1)
                    
                    // Serial Number or ID
                    if let serialNumber = tool.serialNumber {
                        Text("S/N: \(serialNumber)")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    } else {
                        Text("ID: \(tool.id.uuidString.prefix(8))")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    
                    // Project and Category Info
                    HStack(spacing: 8) {
                        // Project
                        if let projectName = tool.projectName {
                            HStack(spacing: 2) {
                                Image(systemName: "building.2")
                                    .font(.caption2)
                                Text(projectName)
                                    .font(.caption)
                            }
                            .foregroundColor(.blue)
                        }
                        
                        // Category
                        if let category = tool.category {
                            HStack(spacing: 2) {
                                Image(systemName: "folder")
                                    .font(.caption2)
                                Text(category)
                                    .font(.caption)
                            }
                            .foregroundColor(.secondary)
                        }
                    }
                    
                    // Status and Price
                    HStack(spacing: 8) {
                        // Status Badge
                        Text(tool.itemStatus.displayName)
                            .font(.caption2)
                            .fontWeight(.medium)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(tool.itemStatus.color)
                            .foregroundColor(.white)
                            .cornerRadius(4)
                        
                        // Price
                        if tool.purchasePrice != nil {
                            Text(tool.formattedPrice)
                                .font(.caption)
                                .fontWeight(.semibold)
                                .monospacedDigit()
                                .foregroundColor(.primary)
                        }
                        
                        Spacer()
                    }
                }
            }
            .buttonStyle(PlainButtonStyle())
            
            Spacer()
            
            // Action Button (only when not in batch mode) - Keep this isolated
            if !isInBatchMode {
                Button {
                    // For now, just trigger the main tap action when QR is pressed
                    onTap()
                } label: {
                    Image(systemName: "qrcode")
                        .font(.title3)
                        .foregroundColor(.blue)
                }
                .buttonStyle(PlainButtonStyle())
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color(.systemBackground))
                .shadow(color: .black.opacity(0.05), radius: 2, x: 0, y: 1)
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(isSelected ? Color.blue : Color.clear, lineWidth: 2)
                )
        )
    }
} 
