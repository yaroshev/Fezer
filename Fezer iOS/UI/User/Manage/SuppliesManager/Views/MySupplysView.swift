import SwiftUI

struct MySuppliesView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var toolService = SupplyTrackingService.shared
    @StateObject private var toolsManager = SuppliesManagerService.shared
    @StateObject private var filterState = SuppliesFilterState()
    
    @State private var tools: [Supply] = []
    @State private var isLoading = true
    @State private var errorMessage: String?
    @State private var showingAddSupply = false
    @State private var showingSupplyDetail = false
    @State private var showingBatchActions = false
    @State private var selectedSupply: Supply?
    
    var body: some View {
        VStack(spacing: 0) {
            if isLoading {
                loadingView
            } else if tools.isEmpty {
                emptyStateView
            } else {
                // Main Content
                ScrollView {
                    VStack(spacing: 12) {
                        // Filter and Organization Controls
                        SuppliesFilterView(filterState: filterState)
                        
                        // Organized Supplies Content
                        organizedSuppliesContent
                    }
                }
                .refreshable {
                    await loadSupplies()
                }
                
                // Summary Stats at bottom
                SuppliesStatsView(stats: toolsManager.calculateSuppliesStats(from: filteredSupplies))
            }
            
            // Batch Actions Bar (appears when in batch mode with selections)
            if filterState.isInBatchMode && !filterState.selectedSupplyIds.isEmpty {
                batchActionsBar
            }
        }
        .navigationTitle("My Supplies")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                NavigationLink(destination: SupplyManagementMenuView(
                    onAddSupplies: {
                        showingAddSupply = true
                    },
                    onPrintQRCodes: {
                        // TODO: Implement print QR codes
                        print("Print QR codes - Coming soon")
                    },
                    onBulkAssign: {
                        // TODO: Implement bulk assign to project
                        print("Bulk assign to project - Coming soon")
                    }
                )) {
                    HStack(spacing: 6) {
                        Image(systemName: "gearshape")
                            .font(.system(size: 14, weight: .medium))
                        Text("Manage")
                            .font(.subheadline)
                            .fontWeight(.medium)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(
                        // Adaptive chip background for visibility in dark mode
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(Color(.tertiarySystemFill))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(Color.primary.opacity(0.12), lineWidth: 1)
                    )
                    .foregroundStyle(Color.accentColor)
                }
            }
        }
        .sheet(isPresented: $showingAddSupply) {
            UnifiedSupplyAdditionView { newSupplies in
                await addSupplies(newSupplies)
            }
        }
        .sheet(isPresented: $showingSupplyDetail) {
            if let tool = selectedSupply {
                SupplyDetailView(tool: tool) {
                    await loadSupplies()
                }
            }
        }
        .sheet(isPresented: $showingBatchActions) {
            BatchSuppliesManagerView(
                selectedSupplyIds: filterState.selectedSupplyIds,
                tools: tools
            ) { updatedSupplies in
                tools = updatedSupplies
                filterState.clearSelection()
                filterState.isInBatchMode = false
            }
        }
        .onAppear {
            Task {
                await loadSupplies()
            }
        }
        .alert("Error", isPresented: .constant(errorMessage != nil)) {
            Button("OK") {
                errorMessage = nil
            }
        } message: {
            if let errorMessage = errorMessage {
                Text(errorMessage)
            }
        }
    }
    
    // MARK: - Computed Properties
    
    private var filteredSupplies: [Supply] {
        toolsManager.filterSupplies(tools, with: filterState)
    }
    
    // MARK: - View Components
    
    private var loadingView: some View {
        VStack(spacing: 16) {
            ProgressView()
                .scaleEffect(1.5)
            Text("Loading tools...")
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    
    private var emptyStateView: some View {
        VStack(spacing: 20) {
            Image(systemName: "wrench.and.screwdriver")
                .font(.system(size: 60))
                .foregroundColor(.orange)
            
            Text("No Supplies in Inventory")
                .font(.title2)
                .fontWeight(.semibold)
            
            Text("Add tools to start tracking your equipment")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
            
            Button("Add First Supply") {
                showingAddSupply = true
            }
            .padding()
            .background(Color.orange)
            .foregroundColor(.white)
            .cornerRadius(12)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding()
    }
    
    @ViewBuilder
    private var organizedSuppliesContent: some View {
        switch filterState.organizationMode {
        case .project:
            let projectGroups = toolsManager.organizeSuppliesByProject(filteredSupplies)
            ForEach(projectGroups) { group in
                ProjectSuppliesCardView(
                    projectGroup: group,
                    filterState: filterState,
                    onSupplyTap: { tool in
                        selectedSupply = tool
                        showingSupplyDetail = true
                    }
                )
            }
            
        case .category:
            let categoryGroups = toolsManager.organizeSuppliesByCategory(filteredSupplies)
            ForEach(categoryGroups) { group in
                CategorySuppliesCardView(
                    categoryGroup: group,
                    filterState: filterState,
                    onSupplyTap: { tool in
                        selectedSupply = tool
                        showingSupplyDetail = true
                    }
                )
            }
            
        case .status:
            let statusGroups = toolsManager.organizeSuppliesByStatus(filteredSupplies)
            ForEach(statusGroups) { group in
                StatusSuppliesCardView(
                    statusGroup: group,
                    filterState: filterState,
                    onSupplyTap: { tool in
                        selectedSupply = tool
                        showingSupplyDetail = true
                    }
                )
            }
        }
    }
    
    private var batchActionsBar: some View {
        VStack(spacing: 0) {
            Divider()
            
            HStack(spacing: 16) {
                // Selection Info
                Text("\(filterState.selectedSupplyIds.count) selected")
                    .font(.caption)
                    .foregroundColor(.secondary)
                
                Spacer()
                
                // Quick Actions
                Button("Move to Project") {
                    showingBatchActions = true
                }
                .font(.caption)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Color.blue)
                .foregroundColor(.white)
                .cornerRadius(8)
                
                Button("Clear") {
                    filterState.clearSelection()
                }
                .font(.caption)
                .foregroundColor(.secondary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(Color(.systemBackground))
        }
    }
    
    // MARK: - Methods
    
    private func loadSupplies() async {
        isLoading = true
        errorMessage = nil
        
        do {
            tools = try await toolService.fetchSupplies()
        } catch {
            errorMessage = "Failed to load tools: \(error.localizedDescription)"
            print("Error loading tools: \(error)")
        }
        
        isLoading = false
    }
    
    private func addSupplies(_ tools: [Supply]) async {
        do {
            let newSupplies = try await toolService.addSupplies(tools)
            self.tools.insert(contentsOf: newSupplies, at: 0)
        } catch {
            errorMessage = "Failed to add tools: \(error.localizedDescription)"
            print("Error adding tools: \(error)")
        }
    }
} 