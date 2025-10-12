import SwiftUI

struct MyToolsView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var toolService = ToolTrackingService.shared
    @StateObject private var toolsManager = ToolsManagerService.shared
    @StateObject private var filterState = ToolsFilterState()
    
    @State private var tools: [Tool] = []
    @State private var isLoading = true
    @State private var errorMessage: String?
    @State private var showingAddTool = false
    @State private var showingToolDetail = false
    @State private var showingBatchActions = false
    @State private var selectedTool: Tool?
    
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
                        ToolsFilterView(filterState: filterState)
                        
                        // Organized Tools Content
                        organizedToolsContent
                    }
                }
                .refreshable {
                    await loadTools()
                }
                
                // Summary Stats at bottom
                ToolsStatsView(stats: toolsManager.calculateToolsStats(from: filteredTools))
            }
            
            // Batch Actions Bar (appears when in batch mode with selections)
            if filterState.isInBatchMode && !filterState.selectedToolIds.isEmpty {
                batchActionsBar
            }
        }
        .navigationTitle("My Tools")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                NavigationLink(destination: ToolManagementMenuView(
                    onAddTools: {
                        showingAddTool = true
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
        .sheet(isPresented: $showingAddTool) {
            UnifiedToolAdditionView { newTools in
                await addTools(newTools)
            }
        }
        .sheet(isPresented: $showingToolDetail) {
            if let tool = selectedTool {
                ToolDetailView(tool: tool) {
                    await loadTools()
                }
            }
        }
        .sheet(isPresented: $showingBatchActions) {
            BatchToolsManagerView(
                selectedToolIds: filterState.selectedToolIds,
                tools: tools
            ) { updatedTools in
                tools = updatedTools
                filterState.clearSelection()
                filterState.isInBatchMode = false
            }
        }
        .onAppear {
            Task {
                await loadTools()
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
    
    private var filteredTools: [Tool] {
        toolsManager.filterTools(tools, with: filterState)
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
            
            Text("No Tools in Inventory")
                .font(.title2)
                .fontWeight(.semibold)
            
            Text("Add tools to start tracking your equipment")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
            
            Button("Add First Tool") {
                showingAddTool = true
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
    private var organizedToolsContent: some View {
        switch filterState.organizationMode {
        case .project:
            let projectGroups = toolsManager.organizeToolsByProject(filteredTools)
            ForEach(projectGroups) { group in
                ProjectToolsCardView(
                    projectGroup: group,
                    filterState: filterState,
                    onToolTap: { tool in
                        selectedTool = tool
                        showingToolDetail = true
                    }
                )
            }
            
        case .category:
            let categoryGroups = toolsManager.organizeToolsByCategory(filteredTools)
            ForEach(categoryGroups) { group in
                CategoryToolsCardView(
                    categoryGroup: group,
                    filterState: filterState,
                    onToolTap: { tool in
                        selectedTool = tool
                        showingToolDetail = true
                    }
                )
            }
            
        case .status:
            let statusGroups = toolsManager.organizeToolsByStatus(filteredTools)
            ForEach(statusGroups) { group in
                StatusToolsCardView(
                    statusGroup: group,
                    filterState: filterState,
                    onToolTap: { tool in
                        selectedTool = tool
                        showingToolDetail = true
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
                Text("\(filterState.selectedToolIds.count) selected")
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
    
    private func loadTools() async {
        isLoading = true
        errorMessage = nil
        
        do {
            tools = try await toolService.fetchTools()
        } catch {
            errorMessage = "Failed to load tools: \(error.localizedDescription)"
            print("Error loading tools: \(error)")
        }
        
        isLoading = false
    }
    
    private func addTools(_ tools: [Tool]) async {
        do {
            let newTools = try await toolService.addTools(tools)
            self.tools.insert(contentsOf: newTools, at: 0)
        } catch {
            errorMessage = "Failed to add tools: \(error.localizedDescription)"
            print("Error adding tools: \(error)")
        }
    }
} 