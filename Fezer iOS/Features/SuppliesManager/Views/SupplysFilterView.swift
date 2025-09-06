import SwiftUI

struct SuppliesFilterView: View {
    @ObservedObject var filterState: SuppliesFilterState
    @State private var showingStatusFilter = false
    
    var body: some View {
        VStack(spacing: 20) {
            // Search Bar - Clean and prominent
            HStack {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(.secondary)
                    .font(.system(size: 16))
                
                TextField("Search tools, projects, categories...", text: $filterState.searchText)
                    .textFieldStyle(PlainTextFieldStyle())
                
                if !filterState.searchText.isEmpty {
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            filterState.searchText = ""
                        }
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(.secondary)
                            .font(.system(size: 16))
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: 16)
                    .fill(Color(.systemGray6))
            )
            .padding(.horizontal, 20)
            
            // Organization Picker - Modern segmented style
            SuppliesOrganizationPicker(selectedMode: $filterState.organizationMode)
                .padding(.horizontal, 20)
            
            // Status Filter Chips - Clean and minimal
            if showingStatusFilter || filterState.hasActiveStatusFilters {
                VStack(spacing: 12) {
                    HStack {
                        Text("Filter by status")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        
                        Spacer()
                        
                        if filterState.hasActiveStatusFilters {
                            Button("Clear") {
                                withAnimation(.easeInOut(duration: 0.2)) {
                                    filterState.selectedStatuses = Set(SupplyStatus.allCases)
                                }
                            }
                            .font(.caption)
                            .foregroundColor(.blue)
                        }
                    }
                    
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 2), spacing: 8) {
                        ForEach(SupplyStatus.allCases, id: \.self) { status in
                            SupplyStatusChip(
                                status: status,
                                isSelected: filterState.selectedStatuses.contains(status),
                                onTap: {
                                    withAnimation(.easeInOut(duration: 0.2)) {
                                        if filterState.selectedStatuses.contains(status) {
                                            filterState.selectedStatuses.remove(status)
                                        } else {
                                            filterState.selectedStatuses.insert(status)
                                        }
                                    }
                                }
                            )
                        }
                    }
                }
                .padding(.horizontal, 20)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(.vertical, 8)
    }
}

struct SupplyStatusChip: View {
    let status: SupplyStatus
    let isSelected: Bool
    let onTap: () -> Void
    
    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 6) {
                Circle()
                    .fill(statusColor)
                    .frame(width: 8, height: 8)
                
                Text(status.displayName)
                    .font(.caption)
                    .fontWeight(.medium)
            }
            .foregroundColor(isSelected ? .white : .primary)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(isSelected ? statusColor : Color(.systemGray6))
            )
        }
        .buttonStyle(PlainButtonStyle())
    }
    
    private var statusColor: Color {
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

// Extension to check if status filters are active
extension SuppliesFilterState {
    var hasActiveStatusFilters: Bool {
        return selectedStatuses.count != SupplyStatus.allCases.count
    }
} 