import SwiftUI

struct ProjectSuppliesCardView: View {
    let projectGroup: ProjectSuppliesGroup
    let filterState: SuppliesFilterState
    let onSupplyTap: (Supply) -> Void
    
    @State private var isExpanded = false
    
    var body: some View {
        DisclosureGroup(isExpanded: $isExpanded) {
            // Supplies list when expanded
            VStack(spacing: 6) {
                ForEach(projectGroup.tools) { tool in
                    SupplyCardView(
                        tool: tool,
                        isSelected: filterState.selectedSupplyIds.contains(tool.id),
                        isInBatchMode: filterState.isInBatchMode,
                        onTap: { onSupplyTap(tool) },
                        onToggleSelection: { filterState.toggleSupplySelection(tool.id) }
                    )
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 12)
        } label: {
            HStack(alignment: .top, spacing: 14) {
                // Icon circle
                ZStack {
                    Circle()
                        .fill(LinearGradient(colors: [.blue.opacity(0.25), .blue.opacity(0.05)], startPoint: .top, endPoint: .bottom))
                        .frame(width: 44, height: 44)
                    Image(systemName: "building.2")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundColor(.blue)
                }
                
                // Info stack
                VStack(alignment: .leading, spacing: 6) {
                    // Title
                    Text(projectGroup.projectName)
                        .font(.headline)
                        .fontWeight(.semibold)
                        .foregroundColor(.primary)
                        .lineLimit(1)
                    
                    // Quick stats
                    HStack(spacing: 12) {
                        Text("\(projectGroup.tools.count) items")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Text(projectGroup.formattedValue)
                            .font(.caption)
                            .fontWeight(.medium)
                            .foregroundColor(.green)
                    }
                    
                    // Status chips
                    HStack(spacing: 6) {
                        ForEach(SupplyStatus.allCases, id: \.self) { status in
                            let count = projectGroup.tools.filter { $0.status == status }.count
                            if count > 0 {
                                Text("\(count) \(status.displayName)")
                                    .font(.caption2)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(statusColor(for: status).opacity(0.15))
                                    .foregroundColor(statusColor(for: status).opacity(0.9))
                                    .clipShape(Capsule())
                            }
                        }
                    }
                }
                Spacer()
            }
        }
        .padding(16)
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
    
    private func statusColor(for status: SupplyStatus) -> Color {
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

struct CategorySuppliesCardView: View {
    let categoryGroup: CategorySuppliesGroup
    let filterState: SuppliesFilterState
    let onSupplyTap: (Supply) -> Void
    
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
            
            // Supplies List (expandable)
            if isExpanded {
                VStack(spacing: 6) {
                    ForEach(categoryGroup.tools) { tool in
                        SupplyCardView(
                            tool: tool,
                            isSelected: filterState.selectedSupplyIds.contains(tool.id),
                            isInBatchMode: filterState.isInBatchMode,
                            onTap: {
                                onSupplyTap(tool)
                            },
                            onToggleSelection: {
                                filterState.toggleSupplySelection(tool.id)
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

struct StatusSuppliesCardView: View {
    let statusGroup: StatusSuppliesGroup
    let filterState: SuppliesFilterState
    let onSupplyTap: (Supply) -> Void
    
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
            
            // Supplies List (expandable)
            if isExpanded {
                VStack(spacing: 6) {
                    ForEach(statusGroup.tools) { tool in
                        SupplyCardView(
                            tool: tool,
                            isSelected: filterState.selectedSupplyIds.contains(tool.id),
                            isInBatchMode: filterState.isInBatchMode,
                            onTap: {
                                onSupplyTap(tool)
                            },
                            onToggleSelection: {
                                filterState.toggleSupplySelection(tool.id)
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
    
    private func statusColor(for status: SupplyStatus) -> Color {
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
    
    private func statusIcon(for status: SupplyStatus) -> String {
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