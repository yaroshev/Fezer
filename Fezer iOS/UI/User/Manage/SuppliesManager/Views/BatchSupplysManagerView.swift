import SwiftUI

struct BatchSuppliesManagerView: View {
    let selectedSupplyIds: Set<UUID>
    let tools: [Supply]
    let onComplete: ([Supply]) -> Void
    
    @Environment(\.dismiss) private var dismiss
    @StateObject private var projectManager = ProjectManager.shared
    @State private var selectedProject: Project?
    @State private var selectedStatus: SupplyStatus?
    @State private var isProcessing = false
    @State private var errorMessage: String?
    
    private var selectedSupplies: [Supply] {
        tools.filter { selectedSupplyIds.contains($0.id) }
    }
    
    var body: some View {
        NavigationView {
            VStack(spacing: 24) {
                // Header
                VStack(spacing: 8) {
                    Text("Batch Supply Management")
                        .font(.title2)
                        .fontWeight(.bold)
                    
                    Text("\(selectedSupplyIds.count) tools selected")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                .padding(.top, 20)
                
                // Selected Supplies Preview
                selectedSuppliesPreview
                
                // Actions Section
                VStack(spacing: 20) {
                    // Move to Project
                    projectSelectionSection
                    
                    // Update Status
                    statusSelectionSection
                }
                .padding(.horizontal, 20)
                
                Spacer()
                
                // Action Buttons
                actionButtons
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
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
    
    // MARK: - View Components
    
    private var selectedSuppliesPreview: some View {
        VStack(spacing: 12) {
            HStack {
                Text("Selected Supplies")
                    .font(.headline)
                    .fontWeight(.semibold)
                
                Spacer()
            }
            .padding(.horizontal, 20)
            
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(selectedSupplies.prefix(10)) { tool in
                        VStack(spacing: 4) {
                            RoundedRectangle(cornerRadius: 8)
                                .fill(statusColor(for: tool.status).opacity(0.1))
                                .frame(width: 50, height: 50)
                                .overlay(
                                    Image(systemName: toolIcon(for: tool.category))
                                        .font(.title3)
                                        .foregroundColor(statusColor(for: tool.status))
                                )
                            
                            Text(tool.name)
                                .font(.caption)
                                .lineLimit(1)
                                .frame(width: 60)
                        }
                    }
                    
                    if selectedSupplies.count > 10 {
                        VStack {
                            RoundedRectangle(cornerRadius: 8)
                                .fill(Color(.systemGray4))
                                .frame(width: 50, height: 50)
                                .overlay(
                                    Text("+\(selectedSupplies.count - 10)")
                                        .font(.caption)
                                        .fontWeight(.medium)
                                )
                            
                            Text("more")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                }
                .padding(.horizontal, 20)
            }
        }
    }
    
    private var projectSelectionSection: some View {
        VStack(spacing: 12) {
            HStack {
                Image(systemName: "building.2")
                    .foregroundColor(.blue)
                
                Text("Move to Project")
                    .font(.headline)
                    .fontWeight(.semibold)
                
                Spacer()
            }
            
            if projectManager.projects.isEmpty {
                HStack {
                    Image(systemName: "building.2")
                        .foregroundColor(.secondary)
                    Text("No projects available")
                        .foregroundColor(.secondary)
                }
                .padding()
                .frame(maxWidth: .infinity)
                .background(Color(.systemGray6))
                .cornerRadius(12)
            } else {
                VStack(spacing: 8) {
                    // No Project Option
                    Button {
                        selectedProject = nil
                    } label: {
                        HStack {
                            Image(systemName: selectedProject == nil ? "checkmark.circle.fill" : "circle")
                                .foregroundColor(selectedProject == nil ? .blue : .secondary)
                            
                            Text("No Project")
                                .foregroundColor(.primary)
                            
                            Spacer()
                        }
                        .padding()
                        .background(Color(.systemGray6))
                        .cornerRadius(8)
                    }
                    .buttonStyle(PlainButtonStyle())
                    
                    // Project Options
                    ForEach(projectManager.projects.filter { $0.isActive }) { project in
                        Button {
                            selectedProject = project
                        } label: {
                            HStack {
                                Image(systemName: selectedProject?.id == project.id ? "checkmark.circle.fill" : "circle")
                                    .foregroundColor(selectedProject?.id == project.id ? .blue : .secondary)
                                
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(project.name)
                                        .fontWeight(.medium)
                                        .foregroundColor(.primary)
                                    
                                    if let location = project.location {
                                        Text(location)
                                            .font(.caption)
                                            .foregroundColor(.secondary)
                                    }
                                }
                                
                                Spacer()
                            }
                            .padding()
                            .background(Color(.systemGray6))
                            .cornerRadius(8)
                        }
                        .buttonStyle(PlainButtonStyle())
                    }
                }
            }
        }
    }
    
    private var statusSelectionSection: some View {
        VStack(spacing: 12) {
            HStack {
                Image(systemName: "checkmark.circle")
                    .foregroundColor(.green)
                
                Text("Update Status")
                    .font(.headline)
                    .fontWeight(.semibold)
                
                Spacer()
            }
            
            VStack(spacing: 8) {
                ForEach(SupplyStatus.allCases, id: \.self) { status in
                    Button {
                        selectedStatus = selectedStatus == status ? nil : status
                    } label: {
                        HStack {
                            Image(systemName: selectedStatus == status ? "checkmark.circle.fill" : "circle")
                                .foregroundColor(selectedStatus == status ? .blue : .secondary)
                            
                            Text(status.displayName)
                                .foregroundColor(.primary)
                            
                            Spacer()
                            
                            Circle()
                                .fill(statusColor(for: status))
                                .frame(width: 12, height: 12)
                        }
                        .padding()
                        .background(Color(.systemGray6))
                        .cornerRadius(8)
                    }
                    .buttonStyle(PlainButtonStyle())
                }
            }
        }
    }
    
    private var actionButtons: some View {
        VStack(spacing: 12) {
            if selectedProject != nil || selectedStatus != nil {
                Button {
                    Task {
                        await applyChanges()
                    }
                } label: {
                    HStack {
                        if isProcessing {
                            ProgressView()
                                .scaleEffect(0.8)
                                .foregroundColor(.white)
                        }
                        
                        Text(isProcessing ? "Processing..." : "Apply Changes")
                            .fontWeight(.medium)
                    }
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color.blue)
                    .foregroundColor(.white)
                    .cornerRadius(12)
                }
                .disabled(isProcessing)
                .padding(.horizontal, 20)
            }
            
            Button("Cancel") {
                dismiss()
            }
            .frame(maxWidth: .infinity)
            .padding()
            .background(Color(.systemGray5))
            .foregroundColor(.primary)
            .cornerRadius(12)
            .padding(.horizontal, 20)
            .padding(.bottom, 20)
        }
    }
    
    // MARK: - Methods
    
    private func applyChanges() async {
        isProcessing = true
        
        do {
            var updatedSupplies = tools
            let toolsManager = SuppliesManagerService.shared
            
            // Apply project changes
            if let project = selectedProject {
                try await toolsManager.moveSuppliesToProject(
                    selectedSupplyIds,
                    to: project.id,
                    tools: &updatedSupplies
                )
            } else if selectedProject == nil && projectManager.projects.count > 0 {
                // Moving to "No Project"
                try await toolsManager.moveSuppliesToProject(
                    selectedSupplyIds,
                    to: nil,
                    tools: &updatedSupplies
                )
            }
            
            // Apply status changes
            if let status = selectedStatus {
                try await toolsManager.updateSuppliesStatus(
                    selectedSupplyIds,
                    to: status,
                    tools: &updatedSupplies
                )
            }
            
            onComplete(updatedSupplies)
            dismiss()
            
        } catch {
            errorMessage = "Failed to apply changes: \(error.localizedDescription)"
        }
        
        isProcessing = false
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
    
    private func toolIcon(for category: String?) -> String {
        guard let category = category?.lowercased() else {
            return "wrench.and.screwdriver"
        }
        
        if category.contains("power") {
            return "bolt"
        } else if category.contains("hand") {
            return "hammer"
        } else if category.contains("measuring") {
            return "ruler"
        } else if category.contains("safety") {
            return "shield"
        } else {
            return "wrench.and.screwdriver"
        }
    }
} 