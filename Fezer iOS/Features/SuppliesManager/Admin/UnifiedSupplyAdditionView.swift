import SwiftUI

// MARK: - Unified Supply Addition View
struct UnifiedSupplyAdditionView: View {
    @Environment(\.dismiss) private var dismiss
    let onSave: ([Supply]) async -> Void
    
    @StateObject private var projectManager = ProjectManager.shared
    @State private var pendingSupplies: [PendingSupply] = [PendingSupply()]
    @State private var isSaving = false
    @State private var errorMessage: String?
    @State private var showingError = false
    
    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                // Header
                headerSection
                
                // Supplies List
                ScrollView {
                    LazyVStack(spacing: 16) {
                        ForEach(pendingSupplies.indices, id: \.self) { index in
                            SupplyFormCard(
                                tool: $pendingSupplies[index],
                                index: index,
                                canDelete: pendingSupplies.count > 1,
                                onDelete: {
                                    deleteSupply(at: index)
                                }
                            )
                        }
                        
                        // Add Another Button
                        addAnotherButton
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 20)
                }
                
                // Bottom Action Bar
                bottomActionBar
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Add Supplies")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                    .disabled(isSaving)
                }
            }
            .task {
                if projectManager.projects.isEmpty {
                    await projectManager.loadProjects()
                }
            }
            .alert("Error", isPresented: $showingError) {
                Button("OK") {
                    errorMessage = nil
                }
            } message: {
                if let errorMessage = errorMessage {
                    Text(errorMessage)
                }
            }
        }
    }
    
    // MARK: - View Components
    
    private var headerSection: some View {
        VStack(spacing: 12) {
            HStack {
                Image(systemName: "plus.circle.fill")
                    .font(.system(size: 40))
                    .foregroundColor(.blue)
                
                VStack(alignment: .leading, spacing: 4) {
                    Text("Add Supplies to Inventory")
                        .font(.title2)
                        .fontWeight(.bold)
                        .foregroundColor(.primary)
                    
                    Text("Add one or multiple tools at once")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)
            
            // Progress Indicator
            HStack {
                Text("\(validSuppliesCount) of \(pendingSupplies.count) tools ready")
                    .font(.caption)
                    .foregroundColor(.secondary)
                
                Spacer()
                
                if validSuppliesCount > 0 {
                    Text("Total Value: \(totalValue)")
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundColor(.green)
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 8)
        }
        .background(Color(.systemBackground))
        .shadow(color: .black.opacity(0.05), radius: 1, x: 0, y: 1)
    }
    
    private var addAnotherButton: some View {
        Button {
            addAnotherSupply()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "plus.circle")
                    .font(.title2)
                    .foregroundColor(.blue)
                
                Text("Add Another Supply")
                    .font(.headline)
                    .foregroundColor(.blue)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 56)
            .background(Color.blue.opacity(0.1))
            .cornerRadius(16)
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(Color.blue, lineWidth: 1)
            )
        }
        .buttonStyle(PlainButtonStyle())
    }
    
    private var bottomActionBar: some View {
        VStack(spacing: 12) {
            if validSuppliesCount > 0 {
                Button {
                    Task {
                        await saveAllSupplies()
                    }
                } label: {
                    HStack {
                        if isSaving {
                            ProgressView()
                                .progressViewStyle(CircularProgressViewStyle(tint: .white))
                                .scaleEffect(0.8)
                        } else {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.title3)
                        }
                        
                        Text(isSaving ? "Adding Supplies..." : "Add \(validSuppliesCount) Supply\(validSuppliesCount == 1 ? "" : "s")")
                            .font(.headline)
                            .fontWeight(.semibold)
                    }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 56)
                    .background(Color.blue)
                    .cornerRadius(16)
                }
                .disabled(isSaving)
                .buttonStyle(PlainButtonStyle())
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
        .background(Color(.systemBackground))
        .shadow(color: .black.opacity(0.1), radius: 4, x: 0, y: -2)
    }
    
    // MARK: - Computed Properties
    
    private var validSuppliesCount: Int {
        pendingSupplies.filter { $0.isValid }.count
    }
    
    private var totalValue: String {
        let total = pendingSupplies
            .filter { $0.isValid }
            .compactMap { Double($0.purchasePrice) }
            .reduce(0, +)
        return String(format: "$%.2f", total)
    }
    
    // MARK: - Actions
    
    private func addAnotherSupply() {
        withAnimation(.easeInOut(duration: 0.3)) {
            pendingSupplies.append(PendingSupply())
        }
    }
    
    private func deleteSupply(at index: Int) {
        guard pendingSupplies.count > 1 else { return }
        
        withAnimation(.easeInOut(duration: 0.3)) {
            pendingSupplies.remove(at: index)
        }
    }
    
    private func saveAllSupplies() async {
        isSaving = true
        errorMessage = nil
        
        let validSupplies = pendingSupplies.filter { $0.isValid }
        
        guard !validSupplies.isEmpty else {
            errorMessage = "Please add at least one valid tool"
            showingError = true
            isSaving = false
            return
        }
        
        // Convert pending tools to Supply objects
        let tools = validSupplies.map { pendingSupply in
            Supply(
                name: pendingSupply.name,
                qrCode: pendingSupply.qrCode.isEmpty ? nil : pendingSupply.qrCode,
                status: pendingSupply.status,
                category: pendingSupply.category.isEmpty ? nil : pendingSupply.category,
                purchasePrice: Double(pendingSupply.purchasePrice),
                serialNumber: pendingSupply.serialNumber.isEmpty ? nil : pendingSupply.serialNumber,
                projectId: pendingSupply.selectedProject?.id,
                projectName: pendingSupply.selectedProject?.name,
                projectLocation: pendingSupply.selectedProject?.location
            )
        }
        
        await onSave(tools)
        
        isSaving = false
        dismiss()
    }
}

// MARK: - Pending Supply Model
struct PendingSupply {
    var name: String = ""
    var category: String = ""
    var serialNumber: String = ""
    var purchasePrice: String = ""
    var qrCode: String = ""
    var status: SupplyStatus = .available
    var selectedProject: Project?
    
    var isValid: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}

// MARK: - Supply Form Card
struct SupplyFormCard: View {
    @Binding var tool: PendingSupply
    let index: Int
    let canDelete: Bool
    let onDelete: () -> Void
    
    @StateObject private var projectManager = ProjectManager.shared
    @State private var isExpanded = true
    
    var body: some View {
        VStack(spacing: 0) {
            // Card Header
            cardHeader
            
            // Form Content (expandable)
            if isExpanded {
                formContent
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(.systemBackground))
                .shadow(color: .black.opacity(0.05), radius: 4, x: 0, y: 2)
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(tool.isValid ? Color.green.opacity(0.3) : Color(.systemGray4), lineWidth: 1)
                )
        )
    }
    
    private var cardHeader: some View {
        HStack(spacing: 12) {
            // Status Indicator
            Circle()
                .fill(tool.isValid ? Color.green : Color(.systemGray4))
                .frame(width: 12, height: 12)
            
            // Supply Info
            VStack(alignment: .leading, spacing: 2) {
                Text(tool.name.isEmpty ? "Supply #\(index + 1)" : tool.name)
                    .font(.headline)
                    .fontWeight(.semibold)
                    .foregroundColor(.primary)
                
                if !tool.category.isEmpty {
                    Text(tool.category)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            
            Spacer()
            
            // Actions
            HStack(spacing: 8) {
                // Delete Button
                if canDelete {
                    Button {
                        onDelete()
                    } label: {
                        Image(systemName: "trash")
                            .font(.subheadline)
                            .foregroundColor(.red)
                            .frame(width: 32, height: 32)
                            .background(Color.red.opacity(0.1))
                            .cornerRadius(8)
                    }
                    .buttonStyle(PlainButtonStyle())
                }
                
                // Expand/Collapse Button
                Button {
                    withAnimation(.easeInOut(duration: 0.3)) {
                        isExpanded.toggle()
                    }
                } label: {
                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .font(.subheadline)
                        .foregroundColor(.blue)
                        .frame(width: 32, height: 32)
                        .background(Color.blue.opacity(0.1))
                        .cornerRadius(8)
                }
                .buttonStyle(PlainButtonStyle())
            }
        }
        .padding(16)
    }
    
    private var formContent: some View {
        VStack(spacing: 16) {
            Divider()
                .padding(.horizontal, 16)
            
            VStack(spacing: 16) {
                // Basic Information
                VStack(alignment: .leading, spacing: 12) {
                    SupplyFormSectionHeader(title: "Basic Information")
                    
                    VStack(spacing: 12) {
                        SupplyFormField(title: "Supply Name", text: $tool.name, placeholder: "Enter supply name", isRequired: true)
                        FormField(title: "Category", text: $tool.category, placeholder: "e.g., Power Supplies, Hand Supplies")
                        FormField(title: "Serial Number", text: $tool.serialNumber, placeholder: "Optional")
                        FormField(title: "QR Code", text: $tool.qrCode, placeholder: "Auto-generated if empty")
                    }
                }
                
                // Project Assignment
                VStack(alignment: .leading, spacing: 12) {
                    SupplyFormSectionHeader(title: "Project Assignment")
                    
                    Menu {
                        Button("No Project") {
                            tool.selectedProject = nil
                        }
                        
                        if !projectManager.projects.filter({ $0.isActive }).isEmpty {
                            Divider()
                            
                            ForEach(projectManager.projects.filter { $0.isActive }) { project in
                                Button {
                                    tool.selectedProject = project
                                } label: {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(project.name)
                                        if let location = project.location {
                                            Text(location)
                                                .font(.caption)
                                                .foregroundColor(.secondary)
                                        }
                                    }
                                }
                            }
                        }
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Project")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                
                                Text(tool.selectedProject?.name ?? "No Project")
                                    .font(.subheadline)
                                    .foregroundColor(.primary)
                            }
                            
                            Spacer()
                            
                            Image(systemName: "chevron.up.chevron.down")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        .padding(12)
                        .background(Color(.secondarySystemGroupedBackground))
                        .cornerRadius(8)
                    }
                    .buttonStyle(PlainButtonStyle())
                }
                
                // Additional Details
                VStack(alignment: .leading, spacing: 12) {
                    SupplyFormSectionHeader(title: "Additional Details")
                    
                    VStack(spacing: 12) {
                        FormField(title: "Purchase Price", text: $tool.purchasePrice, placeholder: "$0.00", keyboardType: .decimalPad)
                        
                        // Status Picker
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Status")
                                .font(.caption)
                                .foregroundColor(.secondary)
                            
                            Menu {
                                ForEach(SupplyStatus.allCases, id: \.self) { status in
                                    Button {
                                        tool.status = status
                                    } label: {
                                        HStack {
                                            Text(status.displayName)
                                            if tool.status == status {
                                                Spacer()
                                                Image(systemName: "checkmark")
                                            }
                                        }
                                    }
                                }
                            } label: {
                                HStack {
                                    Text(tool.status.displayName)
                                        .font(.subheadline)
                                        .foregroundColor(.primary)
                                    
                                    Spacer()
                                    
                                    Image(systemName: "chevron.up.chevron.down")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                                .padding(12)
                                .background(Color(.secondarySystemGroupedBackground))
                                .cornerRadius(8)
                            }
                            .buttonStyle(PlainButtonStyle())
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 16)
        }
    }
}

// MARK: - Supporting Views

struct SupplyFormSectionHeader: View {
    let title: String
    
    var body: some View {
        Text(title)
            .font(.subheadline)
            .fontWeight(.semibold)
            .foregroundColor(.primary)
    }
}

struct SupplyFormField: View {
    let title: String
    @Binding var text: String
    let placeholder: String
    var isRequired: Bool = false
    var keyboardType: UIKeyboardType = .default
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title)
                    .font(.caption)
                    .foregroundColor(.secondary)
                
                if isRequired {
                    Text("*")
                        .font(.caption)
                        .foregroundColor(.red)
                }
            }
            
            TextField(placeholder, text: $text)
                .textFieldStyle(PlainTextFieldStyle())
                .padding(12)
                .background(Color(.secondarySystemGroupedBackground))
                .cornerRadius(8)
                .keyboardType(keyboardType)
        }
    }
} 