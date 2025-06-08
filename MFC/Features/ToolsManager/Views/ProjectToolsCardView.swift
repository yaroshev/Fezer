import SwiftUI

struct ProjectToolsCardView: View {
    let projectGroup: ProjectToolsGroup
    let filterState: ToolsFilterState
    let onToolTap: (Tool) -> Void
    
    @State private var isExpanded = false
    
    var body: some View {
        VStack(spacing: 0) {
            // Project Header
            Button {
                withAnimation(.easeInOut(duration: 0.3)) {
                    isExpanded.toggle()
                }
            } label: {
                HStack(spacing: 12) {
                    // Project Icon
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Color.blue.opacity(0.1))
                        .frame(width: 50, height: 50)
                        .overlay(
                            Image(systemName: "building.2")
                                .font(.title2)
                                .foregroundColor(.blue)
                        )
                    
                    // Project Info
                    VStack(alignment: .leading, spacing: 4) {
                        Text(projectGroup.projectName)
                            .font(.headline)
                            .fontWeight(.semibold)
                            .foregroundColor(.primary)
                            .lineLimit(1)
                        
                        HStack(spacing: 16) {
                            Text("\(projectGroup.tools.count) tools")
                                .font(.caption)
                                .foregroundColor(.secondary)
                            
                            Text(projectGroup.formattedValue)
                                .font(.caption)
                                .foregroundColor(.green)
                                .fontWeight(.medium)
                        }
                        
                        // Status breakdown
                        HStack(spacing: 8) {
                            ForEach(ToolStatus.allCases, id: \.self) { status in
                                let count = projectGroup.tools.filter { $0.status == status }.count
                                if count > 0 {
                                    HStack(spacing: 2) {
                                        Circle()
                                            .fill(statusColor(for: status))
                                            .frame(width: 6, height: 6)
                                        Text("\(count)")
                                            .font(.caption2)
                                            .foregroundColor(.secondary)
                                    }
                                }
                            }
                        }
                    }
                    
                    Spacer()
                    
                    // Expand/Collapse Icon
                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .rotationEffect(.degrees(isExpanded ? 0 : 0))
                        .animation(.easeInOut(duration: 0.3), value: isExpanded)
                }
                .padding(16)
            }
            .buttonStyle(PlainButtonStyle())
            
            // Tools List (expandable)
            if isExpanded {
                VStack(spacing: 6) {
                    ForEach(projectGroup.tools) { tool in
                        ToolCardView(
                            tool: tool,
                            isSelected: filterState.selectedToolIds.contains(tool.id),
                            isInBatchMode: filterState.isInBatchMode,
                            onTap: {
                                onToolTap(tool)
                            },
                            onToggleSelection: {
                                filterState.toggleToolSelection(tool.id)
                            }
                        )
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 16)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color(.systemBackground))
                .shadow(color: .black.opacity(0.05), radius: 2, x: 0, y: 1)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color(.systemGray5), lineWidth: 0.5)
        )
        .padding(.horizontal, 16)
    }
    
    private func statusColor(for status: ToolStatus) -> Color {
        switch status {
        case .available:
            return .green
        case .checkedOut:
            return .orange
        case .maintenance:
            return .red
        case .lost:
            return .black
        }
    }
}

struct CategoryToolsCardView: View {
    let categoryGroup: CategoryToolsGroup
    let filterState: ToolsFilterState
    let onToolTap: (Tool) -> Void
    
    @State private var isExpanded = false
    
    var body: some View {
        VStack(spacing: 0) {
            // Category Header
            Button {
                withAnimation(.easeInOut(duration: 0.3)) {
                    isExpanded.toggle()
                }
            } label: {
                HStack(spacing: 12) {
                    // Category Icon
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Color.purple.opacity(0.1))
                        .frame(width: 50, height: 50)
                        .overlay(
                            Image(systemName: categoryIcon(for: categoryGroup.categoryName))
                                .font(.title2)
                                .foregroundColor(.purple)
                        )
                    
                    // Category Info
                    VStack(alignment: .leading, spacing: 4) {
                        Text(categoryGroup.categoryName)
                            .font(.headline)
                            .fontWeight(.semibold)
                            .foregroundColor(.primary)
                            .lineLimit(1)
                        
                        HStack(spacing: 16) {
                            Text("\(categoryGroup.tools.count) tools")
                                .font(.caption)
                                .foregroundColor(.secondary)
                            
                            Text(categoryGroup.formattedValue)
                                .font(.caption)
                                .foregroundColor(.green)
                                .fontWeight(.medium)
                        }
                    }
                    
                    Spacer()
                    
                    // Expand/Collapse Icon
                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .padding(16)
            }
            .buttonStyle(PlainButtonStyle())
            
            // Tools List (expandable)
            if isExpanded {
                VStack(spacing: 6) {
                    ForEach(categoryGroup.tools) { tool in
                        ToolCardView(
                            tool: tool,
                            isSelected: filterState.selectedToolIds.contains(tool.id),
                            isInBatchMode: filterState.isInBatchMode,
                            onTap: {
                                onToolTap(tool)
                            },
                            onToggleSelection: {
                                filterState.toggleToolSelection(tool.id)
                            }
                        )
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 16)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color(.systemBackground))
                .shadow(color: .black.opacity(0.05), radius: 2, x: 0, y: 1)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color(.systemGray5), lineWidth: 0.5)
        )
        .padding(.horizontal, 16)
    }
    
    private func categoryIcon(for category: String) -> String {
        let lowercased = category.lowercased()
        if lowercased.contains("power") {
            return "bolt"
        } else if lowercased.contains("hand") {
            return "hammer"
        } else if lowercased.contains("measuring") {
            return "ruler"
        } else if lowercased.contains("safety") {
            return "shield"
        } else {
            return "folder"
        }
    }
}

struct StatusToolsCardView: View {
    let statusGroup: StatusToolsGroup
    let filterState: ToolsFilterState
    let onToolTap: (Tool) -> Void
    
    @State private var isExpanded = false
    
    var body: some View {
        VStack(spacing: 0) {
            // Status Header
            Button {
                withAnimation(.easeInOut(duration: 0.3)) {
                    isExpanded.toggle()
                }
            } label: {
                HStack(spacing: 12) {
                    // Status Icon
                    RoundedRectangle(cornerRadius: 8)
                        .fill(statusColor(for: statusGroup.status).opacity(0.1))
                        .frame(width: 50, height: 50)
                        .overlay(
                            Image(systemName: statusIcon(for: statusGroup.status))
                                .font(.title2)
                                .foregroundColor(statusColor(for: statusGroup.status))
                        )
                    
                    // Status Info
                    VStack(alignment: .leading, spacing: 4) {
                        Text(statusGroup.status.displayName)
                            .font(.headline)
                            .fontWeight(.semibold)
                            .foregroundColor(.primary)
                            .lineLimit(1)
                        
                        HStack(spacing: 16) {
                            Text("\(statusGroup.tools.count) tools")
                                .font(.caption)
                                .foregroundColor(.secondary)
                            
                            Text(statusGroup.formattedValue)
                                .font(.caption)
                                .foregroundColor(.green)
                                .fontWeight(.medium)
                        }
                    }
                    
                    Spacer()
                    
                    // Expand/Collapse Icon
                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .padding(16)
            }
            .buttonStyle(PlainButtonStyle())
            
            // Tools List (expandable)
            if isExpanded {
                VStack(spacing: 6) {
                    ForEach(statusGroup.tools) { tool in
                        ToolCardView(
                            tool: tool,
                            isSelected: filterState.selectedToolIds.contains(tool.id),
                            isInBatchMode: filterState.isInBatchMode,
                            onTap: {
                                onToolTap(tool)
                            },
                            onToggleSelection: {
                                filterState.toggleToolSelection(tool.id)
                            }
                        )
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 16)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color(.systemBackground))
                .shadow(color: .black.opacity(0.05), radius: 2, x: 0, y: 1)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color(.systemGray5), lineWidth: 0.5)
        )
        .padding(.horizontal, 16)
    }
    
    private func statusColor(for status: ToolStatus) -> Color {
        switch status {
        case .available:
            return .green
        case .checkedOut:
            return .orange
        case .maintenance:
            return .red
        case .lost:
            return .black
        }
    }
    
    private func statusIcon(for status: ToolStatus) -> String {
        switch status {
        case .available:
            return "checkmark.circle"
        case .checkedOut:
            return "person.circle"
        case .maintenance:
            return "wrench"
        case .lost:
            return "questionmark.circle"
        }
    }
} 