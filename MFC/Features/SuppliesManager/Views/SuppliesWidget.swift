import SwiftUI

struct SuppliesWidget: View {
    @StateObject private var suppliesService = SuppliesService.shared
    let onSuppliesWidgetTap: () -> Void
    @State private var showingSuppliesDetail = false
    
    var body: some View {
        Button(action: {
            showingSuppliesDetail = true
        }) {
            VStack(spacing: 12) {
                // Header
                HStack {
                    Image(systemName: hasIssues ? "exclamationmark.triangle.fill" : "cube.fill")
                        .font(.title2)
                        .foregroundColor(hasIssues ? .red : .blue)
                    
                    Text("Supplies")
                        .font(.headline)
                        .fontWeight(.semibold)
                        .foregroundColor(.primary)
                    
                    Spacer()
                    
                    // Smart indicator badge
                    if let stats = suppliesService.stats, stats.needReorderCount > 0 {
                        Text("\(stats.needReorderCount)")
                            .font(.caption)
                            .fontWeight(.bold)
                            .foregroundColor(.white)
                            .frame(minWidth: 16, minHeight: 16)
                            .background(Color.red)
                            .clipShape(Circle())
                    }
                }
                
                // Content - Shows either insights or status
                VStack(spacing: 8) {
                    if let topInsight = suppliesService.topInsight() {
                        // Show top insight with smart messaging
                        Text(topInsight.supply.name)
                            .font(.subheadline)
                            .fontWeight(.semibold)
                            .foregroundColor(.primary)
                            .lineLimit(1)
                        
                        Text(topInsight.message)
                            .font(.caption)
                            .foregroundColor(Color(topInsight.priority.color))
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                    } else if let stats = suppliesService.stats {
                        // Show optimization status
                        Text("$\(Int(stats.totalValue))")
                            .font(.title2)
                            .fontWeight(.bold)
                            .foregroundColor(.blue)
                        
                        Text("\(Int(stats.utilizationRate * 100))% optimized")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    } else {
                        // Loading state
                        ProgressView()
                            .scaleEffect(0.8)
                        
                        Text("Loading...")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity)
            .frame(minHeight: 120)
            .background(Color(.systemBackground))
            .cornerRadius(16)
            .shadow(color: .black.opacity(0.1), radius: 4, x: 0, y: 2)
        }
        .buttonStyle(PlainButtonStyle())
        .onAppear {
            Task {
                await suppliesService.refreshSupplies()
            }
        }
        .sheet(isPresented: $showingSuppliesDetail) {
            SuppliesDetailView(onSuppliesAction: onSuppliesWidgetTap)
        }
    }
    
    // Smart logic to determine if there are issues needing attention
    private var hasIssues: Bool {
        guard let stats = suppliesService.stats else { return false }
        return stats.needReorderCount > 0 || 
               suppliesService.insights.contains { $0.priority == .high }
    }
}

// MARK: - Supplies Detail View

struct SuppliesDetailView: View {
    @StateObject private var suppliesService = SuppliesService.shared
    @Environment(\.dismiss) private var dismiss
    let onSuppliesAction: (() -> Void)?
    @State private var selectedSupply: Supply?
    @State private var showingAddSupply = false
    
    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                // Header with stats
                suppliesStatsHeader
                
                // Insights section (genius part!)
                if !suppliesService.insights.isEmpty {
                    insightsSection
                }
                
                // Supplies list
                suppliesList
            }
            .navigationTitle("Supply Management")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Done") {
                        dismiss()
                    }
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        showingAddSupply = true
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .foregroundColor(.blue)
                    }
                }
            }
        }
        .sheet(isPresented: $showingAddSupply) {
            AddSupplySheet()
        }
        .sheet(item: $selectedSupply) { supply in
            SupplyDetailSheet(supply: supply)
        }
    }
    
    // MARK: - Stats Header
    
    private var suppliesStatsHeader: some View {
        VStack(spacing: 16) {
            if let stats = suppliesService.stats {
                HStack(spacing: 20) {
                    statCard(title: "Total Value", value: "$\(Int(stats.totalValue))", color: .blue)
                    statCard(title: "Items", value: "\(stats.totalItems)", color: .green)
                    statCard(title: "Need Reorder", value: "\(stats.needReorderCount)", color: stats.needReorderCount > 0 ? .red : .gray)
                }
                
                // Optimization score
                VStack(spacing: 4) {
                    Text("Optimization Score")
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.secondary)
                    
                    Text("\(Int(stats.utilizationRate * 100))%")
                        .font(.title)
                        .fontWeight(.bold)
                        .foregroundColor(optimizationColor(stats.utilizationRate))
                }
                .padding(.top, 8)
            }
        }
        .padding()
        .background(Color(.secondarySystemBackground))
    }
    
    private func statCard(title: String, value: String, color: Color) -> some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.title2)
                .fontWeight(.bold)
                .foregroundColor(color)
            
            Text(title)
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
    
    private func optimizationColor(_ rate: Double) -> Color {
        if rate < 0.3 { return .blue }    // Low usage - room for improvement
        if rate < 0.7 { return .green }   // Good usage
        if rate < 0.9 { return .orange }  // High usage - monitor closely
        return .red                       // Critical usage - reorder needed
    }
    
    // MARK: - Insights Section (The Genius Part!)
    
    private var insightsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "lightbulb.fill")
                    .foregroundColor(.yellow)
                
                Text("Smart Insights")
                    .font(.headline)
                    .fontWeight(.semibold)
                
                Spacer()
            }
            .padding(.horizontal)
            
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(Array(suppliesService.insights.prefix(3).enumerated()), id: \.offset) { _, insight in
                        insightCard(insight)
                    }
                }
                .padding(.horizontal)
            }
        }
        .padding(.vertical)
        .background(Color(.systemBackground))
    }
    
    private func insightCard(_ insight: SupplyInsight) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: insight.supply.category.icon)
                    .foregroundColor(Color(insight.priority.color))
                
                Text(insight.supply.name)
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .lineLimit(1)
                
                Spacer()
            }
            
            Text(insight.message)
                .font(.caption)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.leading)
                .lineLimit(3)
            
            if insight.actionable {
                Text("TAP TO FIX")
                    .font(.caption2)
                    .fontWeight(.bold)
                    .foregroundColor(Color(insight.priority.color))
            }
        }
        .padding(12)
        .frame(width: 160, height: 100, alignment: .topLeading)
        .background(Color(.secondarySystemBackground))
        .cornerRadius(12)
        .onTapGesture {
            selectedSupply = insight.supply
        }
    }
    
    // MARK: - Supplies List
    
    private var suppliesList: some View {
        List {
            ForEach(suppliesService.supplies) { supply in
                SupplyRowView(supply: supply) {
                    selectedSupply = supply
                }
            }
        }
        .listStyle(PlainListStyle())
    }
}

// MARK: - Supply Row View

struct SupplyRowView: View {
    let supply: Supply
    let onTap: () -> Void
    
    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                // Category icon with status indicator
                ZStack {
                    Image(systemName: supply.category.icon)
                        .font(.title2)
                        .foregroundColor(.blue)
                        .frame(width: 40, height: 40)
                        .background(Color.blue.opacity(0.1))
                        .cornerRadius(8)
                    
                    if supply.needsReorder {
                        Circle()
                            .fill(Color.red)
                            .frame(width: 12, height: 12)
                            .overlay(
                                Text("!")
                                    .font(.caption2)
                                    .fontWeight(.bold)
                                    .foregroundColor(.white)
                            )
                            .offset(x: 15, y: -15)
                    }
                }
                
                // Supply info
                VStack(alignment: .leading, spacing: 4) {
                    Text(supply.name)
                        .font(.headline)
                        .foregroundColor(.primary)
                    
                    HStack {
                        Text("\(Int(supply.availableQuantity)) \(supply.unit.rawValue) available")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        
                        Spacer()
                        
                        Text("\(Int(supply.utilizationRate * 100))% used")
                            .font(.caption)
                            .foregroundColor(utilizationColor(supply.utilizationRate))
                    }
                }
                
                // Cost
                VStack(alignment: .trailing) {
                    Text("$\(Int(supply.totalCost))")
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .foregroundColor(.primary)
                    
                    if supply.needsReorder {
                        Text("REORDER")
                            .font(.caption2)
                            .fontWeight(.bold)
                            .foregroundColor(.red)
                    }
                }
            }
            .padding(.vertical, 4)
        }
        .buttonStyle(PlainButtonStyle())
    }
    
    private func utilizationColor(_ rate: Double) -> Color {
        if rate < 0.3 { return .blue }    // Low usage
        if rate < 0.7 { return .green }   // Good usage
        if rate < 0.9 { return .orange }  // High usage
        return .red                       // Critical usage
    }
}

// MARK: - Add Supply Sheet

struct AddSupplySheet: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var suppliesService = SuppliesService.shared
    
    @State private var name = ""
    @State private var category: SupplyCategory = .other
    @State private var unit: SupplyUnit = .pieces
    @State private var quantity = ""
    @State private var costPerUnit = ""
    @State private var reorderLevel = ""
    @State private var supplier = ""
    
    var body: some View {
        NavigationView {
            Form {
                Section("Basic Info") {
                    TextField("Supply Name", text: $name)
                    
                    Picker("Category", selection: $category) {
                        ForEach(SupplyCategory.allCases, id: \.self) { category in
                            Label(category.rawValue, systemImage: category.icon)
                                .tag(category)
                        }
                    }
                    
                    Picker("Unit", selection: $unit) {
                        ForEach(SupplyUnit.allCases, id: \.self) { unit in
                            Text(unit.displayName).tag(unit)
                        }
                    }
                }
                
                Section("Quantities") {
                    TextField("Initial Quantity", text: $quantity)
                        .keyboardType(.decimalPad)
                    
                    TextField("Cost per Unit", text: $costPerUnit)
                        .keyboardType(.decimalPad)
                    
                    TextField("Reorder Level", text: $reorderLevel)
                        .keyboardType(.decimalPad)
                }
                
                Section("Supplier") {
                    TextField("Supplier (Optional)", text: $supplier)
                }
            }
            .navigationTitle("Add Supply")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Add") {
                        addSupply()
                    }
                    .disabled(name.isEmpty || quantity.isEmpty)
                }
            }
        }
    }
    
    private func addSupply() {
        let supply = Supply(
            name: name,
            category: category,
            unit: unit,
            totalQuantity: Double(quantity) ?? 0,
            costPerUnit: Double(costPerUnit) ?? 0,
            reorderLevel: Double(reorderLevel) ?? 0,
            supplier: supplier.isEmpty ? nil : supplier
        )
        
        suppliesService.addSupply(supply)
        dismiss()
    }
}

// MARK: - Supply Detail Sheet

struct SupplyDetailSheet: View {
    let supply: Supply
    @Environment(\.dismiss) private var dismiss
    @StateObject private var suppliesService = SuppliesService.shared
    @State private var showingAllocationSheet = false
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 20) {
                    // Header
                    VStack(spacing: 8) {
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
                    .padding(.top)
                    
                    // Quick stats
                    LazyVGrid(columns: [
                        GridItem(.flexible()),
                        GridItem(.flexible()),
                        GridItem(.flexible())
                    ], spacing: 16) {
                        quickStat("Available", "\(Int(supply.availableQuantity)) \(supply.unit.rawValue)")
                        quickStat("Total Cost", "$\(Int(supply.totalCost))")
                        quickStat("Utilization", "\(Int(supply.utilizationRate * 100))%")
                    }
                    
                    // Smart Actions Section
                    VStack(spacing: 12) {
                        // Allocate to Project button (only if there are available projects)
                        if !suppliesService.getAvailableProjects().isEmpty && supply.availableQuantity > 0 {
                            Button {
                                showingAllocationSheet = true
                            } label: {
                                HStack {
                                    Image(systemName: "building.2.crop.circle")
                                        .font(.title3)
                                    
                                    Text("Allocate to Project")
                                        .font(.headline)
                                }
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .frame(height: 50)
                                .background(Color.blue)
                                .cornerRadius(12)
                            }
                        }
                        
                        // Reorder button if needed
                        if supply.needsReorder {
                            Button {
                                // TODO: Implement reorder functionality
                            } label: {
                                HStack {
                                    Image(systemName: "cart.badge.plus")
                                        .font(.title3)
                                    
                                    Text("Reorder Now")
                                        .font(.headline)
                                }
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .frame(height: 50)
                                .background(Color.red)
                                .cornerRadius(12)
                            }
                        }
                    }
                    .padding(.horizontal)
                    
                    // Project allocations
                    if !supply.projectAllocations.isEmpty {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Project Allocations")
                                .font(.headline)
                                .fontWeight(.semibold)
                            
                            ForEach(supply.projectAllocations) { allocation in
                                allocationRow(allocation)
                            }
                        }
                        .padding()
                        .background(Color(.secondarySystemBackground))
                        .cornerRadius(12)
                    }
                    
                    // Supplier info
                    if let supplier = supply.supplier {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Supplier Information")
                                .font(.headline)
                                .fontWeight(.semibold)
                            
                            HStack {
                                Image(systemName: "building.2")
                                    .foregroundColor(.blue)
                                Text(supplier)
                                    .font(.subheadline)
                                Spacer()
                            }
                        }
                        .padding()
                        .background(Color(.secondarySystemBackground))
                        .cornerRadius(12)
                    }
                }
                .padding()
            }
            .navigationTitle("Supply Details")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
        .sheet(isPresented: $showingAllocationSheet) {
            SupplyAllocationSheet(supply: supply)
        }
    }
    
    private func quickStat(_ title: String, _ value: String) -> some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.headline)
                .fontWeight(.semibold)
            
            Text(title)
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding()
        .background(Color(.secondarySystemBackground))
        .cornerRadius(8)
    }
    
    private func allocationRow(_ allocation: ProjectAllocation) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(allocation.projectName)
                    .font(.subheadline)
                    .fontWeight(.medium)
                
                Text("Used: \(Int(allocation.usedQuantity))/\(Int(allocation.allocatedQuantity)) \(supply.unit.rawValue)")
                    .font(.caption)
                    .foregroundColor(.secondary)
                
                // Progress bar for allocation usage
                GeometryReader { geometry in
                    ZStack(alignment: .leading) {
                        Rectangle()
                            .fill(Color(.systemGray5))
                            .frame(height: 4)
                            .cornerRadius(2)
                        
                        Rectangle()
                            .fill(allocation.usagePercentage > 0.8 ? Color.red : Color.green)
                            .frame(width: geometry.size.width * CGFloat(allocation.usagePercentage), height: 4)
                            .cornerRadius(2)
                    }
                }
                .frame(height: 4)
            }
            
            Spacer()
            
            VStack(alignment: .trailing, spacing: 2) {
                Text("\(Int(allocation.usagePercentage * 100))%")
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundColor(allocation.usagePercentage > 0.8 ? .red : .green)
                
                Text("\(Int(allocation.remainingQuantity)) left")
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
        }
        .padding(.vertical, 8)
    }
}

struct SuppliesWidget_Previews: PreviewProvider {
    static var previews: some View {
        VStack(spacing: 20) {
            SuppliesWidget(onSuppliesWidgetTap: {})
        }
        .padding()
        .background(Color(.systemGray6))
    }
} 