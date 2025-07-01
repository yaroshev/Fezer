import SwiftUI

struct EditSupplySheet: View {
    let supply: Supply
    @StateObject private var suppliesService = SuppliesService.shared
    @Environment(\.dismiss) private var dismiss
    
    @State private var name: String = ""
    @State private var totalQuantity: String = ""
    @State private var unitCost: String = ""
    @State private var reorderLevel: String = ""
    @State private var supplier: String = ""
    @State private var notes: String = ""
    @State private var selectedCategory: SupplyCategory
    @State private var selectedUnit: SupplyUnit
    
    @State private var showingDeleteConfirmation = false
    @State private var isDeleting = false
    
    init(supply: Supply) {
        self.supply = supply
        self._selectedCategory = State(initialValue: supply.category)
        self._selectedUnit = State(initialValue: supply.unit)
    }
    
    var body: some View {
        NavigationView {
            Form {
                // Basic Information
                Section("Basic Information") {
                    TextField("Supply Name", text: $name)
                    
                    Picker("Category", selection: $selectedCategory) {
                        ForEach(SupplyCategory.allCases, id: \.self) { category in
                            HStack {
                                Image(systemName: category.icon)
                                Text(category.rawValue)
                            }
                            .tag(category)
                        }
                    }
                    .pickerStyle(MenuPickerStyle())
                    
                    TextField("Supplier", text: $supplier)
                        .autocapitalization(.words)
                }
                
                // Quantity & Pricing
                Section("Quantity & Pricing") {
                    HStack {
                        TextField("Total Quantity", text: $totalQuantity)
                            .keyboardType(.decimalPad)
                        
                        Picker("Unit", selection: $selectedUnit) {
                            ForEach(SupplyUnit.allCases, id: \.self) { unit in
                                Text(unit.rawValue).tag(unit)
                            }
                        }
                        .pickerStyle(MenuPickerStyle())
                        .frame(width: 80)
                    }
                    
                    HStack {
                        Text("$")
                        TextField("Unit Cost", text: $unitCost)
                            .keyboardType(.decimalPad)
                        Text("per \(selectedUnit.rawValue)")
                            .foregroundColor(.secondary)
                    }
                    
                    HStack {
                        TextField("Reorder Level", text: $reorderLevel)
                            .keyboardType(.decimalPad)
                        Text(selectedUnit.rawValue)
                            .foregroundColor(.secondary)
                    }
                }
                
                // Current Allocations
                Section("Project Allocations") {
                    if supply.projectAllocations.isEmpty {
                        Text("No current allocations")
                            .foregroundColor(.secondary)
                            .font(.callout)
                    } else {
                        ForEach(supply.projectAllocations) { allocation in
                            allocationRow(allocation)
                        }
                    }
                    
                    Button("Add Allocation") {
                        // This could open another sheet or expand inline
                    }
                    .foregroundColor(.blue)
                }
                
                // Usage Stats
                Section("Usage Statistics") {
                    HStack {
                        Text("Available")
                        Spacer()
                        Text("\(Int(supply.availableQuantity)) \(supply.unit.rawValue)")
                            .foregroundColor(.green)
                    }
                    
                    HStack {
                        Text("Reserved")
                        Spacer()
                        Text("\(Int(supply.reservedQuantity)) \(supply.unit.rawValue)")
                            .foregroundColor(.orange)
                    }
                    
                    HStack {
                        Text("Utilization Rate")
                        Spacer()
                        Text("\(Int(supply.utilizationRate * 100))%")
                            .foregroundColor(utilizationColor(supply.utilizationRate))
                    }
                }
                
                // Notes
                Section("Notes") {
                    TextField("Additional notes...", text: $notes, axis: .vertical)
                        .lineLimit(3...6)
                }
                
                // Danger Zone
                Section("Danger Zone") {
                    Button("Delete Supply") {
                        showingDeleteConfirmation = true
                    }
                    .foregroundColor(.red)
                    .disabled(isDeleting)
                }
            }
            .navigationTitle("Edit Supply")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Save") {
                        saveChanges()
                    }
                    .fontWeight(.semibold)
                    .disabled(!isValid)
                }
            }
        }
        .onAppear {
            loadSupplyData()
        }
        .alert("Delete Supply", isPresented: $showingDeleteConfirmation) {
            Button("Cancel", role: .cancel) { }
            Button("Delete", role: .destructive) {
                deleteSupply()
            }
        } message: {
            Text("Are you sure you want to delete '\(supply.name)'? This action cannot be undone.")
        }
    }
    
    private func allocationRow(_ allocation: ProjectAllocation) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(allocation.projectName)
                    .font(.subheadline)
                    .fontWeight(.medium)
                
                Text("Allocated: \(Int(allocation.allocatedQuantity)) \(supply.unit.rawValue)")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
            
            Button {
                suppliesService.removeAllocation(supplyId: supply.id, allocationId: allocation.id)
            } label: {
                Image(systemName: "minus.circle.fill")
                    .foregroundColor(.red)
            }
        }
    }
    
    private func loadSupplyData() {
        name = supply.name
        totalQuantity = String(Int(supply.totalQuantity))
        unitCost = String(format: "%.2f", supply.costPerUnit)
        reorderLevel = String(Int(supply.reorderLevel))
        supplier = supply.supplier ?? ""
        notes = supply.notes ?? ""
    }
    
    private func saveChanges() {
        guard let quantity = Double(totalQuantity),
              let cost = Double(unitCost),
              let reorder = Double(reorderLevel) else { return }
        
        // Update the entire supply with all changes
        suppliesService.updateSupply(
            supplyId: supply.id,
            name: name,
            category: selectedCategory,
            unit: selectedUnit,
            totalQuantity: quantity,
            costPerUnit: cost,
            reorderLevel: reorder,
            supplier: supplier.isEmpty ? nil : supplier,
            notes: notes.isEmpty ? nil : notes
        )
        
        dismiss()
    }
    
    private func deleteSupply() {
        isDeleting = true
        suppliesService.deleteSupply(supply)
        dismiss()
    }
    
    private var isValid: Bool {
        !name.isEmpty && 
        !totalQuantity.isEmpty && 
        !unitCost.isEmpty && 
        !reorderLevel.isEmpty &&
        Double(totalQuantity) != nil &&
        Double(unitCost) != nil &&
        Double(reorderLevel) != nil
    }
    
    private func utilizationColor(_ rate: Double) -> Color {
        if rate < 0.3 { return .blue }
        if rate < 0.7 { return .green }
        if rate < 0.9 { return .orange }
        return .red
    }
}

struct EditSupplySheet_Previews: PreviewProvider {
    static var previews: some View {
        EditSupplySheet(supply: Supply(
            name: "2x4 Lumber",
            category: .lumber,
            unit: .pieces, totalQuantity: 100,
            costPerUnit: 3.5,
            reorderLevel: 20,
            supplier: "Home Depot",
            projectAllocations: []
        ))
    }
} 
