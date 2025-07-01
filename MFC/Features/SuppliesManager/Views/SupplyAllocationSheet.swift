import SwiftUI

struct SupplyAllocationSheet: View {
    let supply: Supply
    @StateObject private var suppliesService = SuppliesService.shared
    @Environment(\.dismiss) private var dismiss
    
    @State private var selectedProject: Project?
    @State private var allocationQuantity = ""
    @State private var showingSuccessMessage = false
    
    private var availableProjects: [Project] {
        suppliesService.getAvailableProjects().filter { project in
            // Don't show projects that already have this supply allocated
            !supply.projectAllocations.contains { $0.projectId == project.id }
        }
    }
    
    private var suggestedProjects: [Project] {
        suppliesService.suggestAllocations(for: supply)
    }
    
    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                // Header
                headerSection
                
                // Available quantity info
                availabilitySection
                
                // Project selection
                Form {
                    if !suggestedProjects.isEmpty {
                        Section("Suggested Projects") {
                            ForEach(suggestedProjects) { project in
                                ProjectSelectionRow(
                                    project: project,
                                    isSelected: selectedProject?.id == project.id,
                                    supply: supply
                                ) {
                                    selectedProject = project
                                    allocationQuantity = String(Int(supply.availableQuantity * 0.3)) // Smart suggestion
                                }
                            }
                        }
                    }
                    
                    Section("All Available Projects") {
                        ForEach(availableProjects) { project in
                            ProjectSelectionRow(
                                project: project,
                                isSelected: selectedProject?.id == project.id,
                                supply: supply
                            ) {
                                selectedProject = project
                                allocationQuantity = String(Int(supply.availableQuantity * 0.2))
                            }
                        }
                    }
                    
                    if selectedProject != nil {
                        Section("Allocation Details") {
                            HStack {
                                Text("Quantity to allocate")
                                Spacer()
                                TextField("0", text: $allocationQuantity)
                                    .keyboardType(.numberPad)
                                    .multilineTextAlignment(.trailing)
                                    .frame(width: 80)
                                Text(supply.unit.rawValue)
                                    .foregroundColor(.secondary)
                            }
                            
                            if let quantity = Double(allocationQuantity), quantity > 0 {
                                HStack {
                                    Text("Estimated cost")
                                    Spacer()
                                    Text("$\(Int(quantity * supply.costPerUnit))")
                                        .fontWeight(.semibold)
                                        .foregroundColor(.blue)
                                }
                                
                                HStack {
                                    Text("Remaining available")
                                    Spacer()
                                    Text("\(Int(supply.availableQuantity - quantity)) \(supply.unit.rawValue)")
                                        .foregroundColor(quantity > supply.availableQuantity ? .red : .secondary)
                                }
                            }
                        }
                    }
                }
                
                // Allocation button
                if selectedProject != nil && !allocationQuantity.isEmpty {
                    allocationButton
                }
            }
            .navigationTitle("Allocate Supply")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
            }
        }
        .alert("Success!", isPresented: $showingSuccessMessage) {
            Button("Done") {
                dismiss()
            }
        } message: {
            Text("Supply allocated successfully to \(selectedProject?.name ?? "project")")
        }
    }
    
    private var headerSection: some View {
        VStack(spacing: 12) {
            Image(systemName: supply.category.icon)
                .font(.system(size: 50))
                .foregroundColor(.blue)
            
            Text(supply.name)
                .font(.title2)
                .fontWeight(.bold)
            
            Text(supply.category.rawValue)
                .font(.subheadline)
                .foregroundColor(.secondary)
        }
        .padding(.top, 20)
        .padding(.bottom, 16)
    }
    
    private var availabilitySection: some View {
        HStack(spacing: 20) {
            statCard("Available", "\(Int(supply.availableQuantity))", supply.unit.rawValue, .green)
            statCard("Total", "\(Int(supply.totalQuantity))", supply.unit.rawValue, .blue)
            statCard("Reserved", "\(Int(supply.reservedQuantity))", supply.unit.rawValue, .orange)
        }
        .padding(.horizontal)
        .padding(.bottom, 16)
        .background(Color(.secondarySystemBackground))
    }
    
    private func statCard(_ title: String, _ value: String, _ unit: String, _ color: Color) -> some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.title2)
                .fontWeight(.bold)
                .foregroundColor(color)
            
            Text(unit)
                .font(.caption)
                .foregroundColor(.secondary)
            
            Text(title)
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(Color(.systemBackground))
        .cornerRadius(12)
    }
    
    private var allocationButton: some View {
        Button {
            allocateSupply()
        } label: {
            HStack {
                Image(systemName: "plus.circle.fill")
                    .font(.title3)
                
                Text("Allocate to \(selectedProject?.name ?? "Project")")
                    .font(.headline)
            }
            .foregroundColor(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 56)
            .background(canAllocate ? Color.blue : Color.gray)
            .cornerRadius(16)
        }
        .disabled(!canAllocate)
        .padding(.horizontal)
        .padding(.bottom, 20)
    }
    
    private var canAllocate: Bool {
        guard let project = selectedProject,
              let quantity = Double(allocationQuantity) else { return false }
        
        return quantity > 0 && quantity <= supply.availableQuantity
    }
    
    private func allocateSupply() {
        guard let project = selectedProject,
              let quantity = Double(allocationQuantity) else { return }
        
        suppliesService.allocateToProject(
            supplyId: supply.id,
            projectId: project.id,
            quantity: quantity
        )
        
        showingSuccessMessage = true
    }
}

// MARK: - Project Selection Row

struct ProjectSelectionRow: View {
    let project: Project
    let isSelected: Bool
    let supply: Supply
    let onTap: () -> Void
    
    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 16) {
                // Selection indicator
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .foregroundColor(isSelected ? .blue : .gray)
                    .font(.title3)
                
                // Project info
                VStack(alignment: .leading, spacing: 4) {
                    Text(project.name)
                        .font(.headline)
                        .foregroundColor(.primary)
                    
                    if let location = project.location {
                        Text(location)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    
                    // Smart suggestion info
                    if hasExistingAllocations {
                        Text("Similar supplies already allocated")
                            .font(.caption2)
                            .foregroundColor(.blue)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                            .background(Color.blue.opacity(0.1))
                            .cornerRadius(4)
                    }
                }
                
                Spacer()
                
                // Project status
                VStack(alignment: .trailing, spacing: 2) {
                    Text(project.statusText)
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundColor(Color(project.statusColor))
                    
                    if let manager = project.managerName {
                        Text(manager)
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                }
            }
            .padding(.vertical, 4)
        }
        .buttonStyle(PlainButtonStyle())
    }
    
    private var hasExistingAllocations: Bool {
        // Check if this project already has supplies from the same category
        let suppliesService = SuppliesService.shared
        return suppliesService.supplies.contains { otherSupply in
            otherSupply.category == supply.category &&
            otherSupply.projectAllocations.contains { $0.projectId == project.id }
        }
    }
}

struct SupplyAllocationSheet_Previews: PreviewProvider {
    static var previews: some View {
        SupplyAllocationSheet(supply: Supply(
            name: "2x4 Lumber",
            category: .lumber,
            unit: .pieces,
            totalQuantity: 100,
            costPerUnit: 3.50,
            reorderLevel: 20
        ))
    }
} 