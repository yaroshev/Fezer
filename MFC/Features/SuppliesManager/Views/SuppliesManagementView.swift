import SwiftUI

struct SuppliesManagementView: View {
    @StateObject private var suppliesService = SuppliesService.shared
    @State private var selectedSegment = 0
    @State private var selectedSupply: Supply?
    @State private var showingAddSupply = false
    @State private var showingInsights = false
    @State private var showingEditSupply = false
    @State private var showingDeleteConfirmation = false
    @State private var showingBulkDeleteConfirmation = false
    @State private var supplyToDelete: Supply?
    @State private var searchText = ""
    @State private var isInEditMode = false
    @State private var selectedSuppliesForDeletion: Set<UUID> = []
    
    private let segments = ["All", "Need Reorder", "High Usage", "Insights"]
    
    var body: some View {
        VStack(spacing: 0) {
            // Smart Stats Header
            smartStatsHeader
            
            // Segment Control
            segmentControl
            
            // Search Bar
            searchBar
            
            // Content based on selected segment
            TabView(selection: $selectedSegment) {
                allSuppliesView.tag(0)
                needReorderView.tag(1)
                highUsageView.tag(2)
                insightsView.tag(3)
            }
            .tabViewStyle(PageTabViewStyle(indexDisplayMode: .never))
        }
        .navigationTitle("Supply Management")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                if selectedSegment == 0 {
                    Button(isInEditMode ? "Done" : "Edit") {
                        withAnimation {
                            isInEditMode.toggle()
                            if !isInEditMode {
                                selectedSuppliesForDeletion.removeAll()
                            }
                        }
                    }
                    .foregroundColor(isInEditMode ? .orange : .blue)
                }
            }
            
            ToolbarItem(placement: .navigationBarTrailing) {
                HStack {
                    if isInEditMode && !selectedSuppliesForDeletion.isEmpty {
                        Button {
                            showingBulkDeleteConfirmation = true
                        } label: {
                            Image(systemName: "trash")
                                .foregroundColor(.red)
                        }
                    }
                    
                    Button {
                        showingAddSupply = true
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.title2)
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
        .sheet(isPresented: $showingEditSupply) {
            if let supply = selectedSupply {
                EditSupplySheet(supply: supply)
            }
        }
        .alert("Delete Supply", isPresented: $showingDeleteConfirmation) {
            Button("Cancel", role: .cancel) { }
            Button("Delete", role: .destructive) {
                if let supply = supplyToDelete {
                    suppliesService.deleteSupply(supply)
                }
            }
        } message: {
            Text("Are you sure you want to delete '\(supplyToDelete?.name ?? "")'? This action cannot be undone.")
        }
        .alert("Delete Selected Supplies", isPresented: $showingBulkDeleteConfirmation) {
            Button("Cancel", role: .cancel) { }
            Button("Delete All", role: .destructive) {
                suppliesService.deleteSupplies(selectedSuppliesForDeletion)
                selectedSuppliesForDeletion.removeAll()
                isInEditMode = false
            }
        } message: {
            Text("Are you sure you want to delete \(selectedSuppliesForDeletion.count) supplies? This action cannot be undone.")
        }
        .onAppear {
            Task {
                await suppliesService.refreshSupplies()
            }
        }
        .refreshable {
            Task {
                await suppliesService.refreshSupplies()
            }
        }
    }
    
    // MARK: - Smart Stats Header (Genius Part!)
    
    private var smartStatsHeader: some View {
        VStack(spacing: 16) {
            if let stats = suppliesService.stats {
                // Top row stats
                HStack(spacing: 12) {
                    statBox("Total Value", "$\(Int(stats.totalValue))", .blue)
                    statBox("Items", "\(stats.totalItems)", .green)
                    statBox("Alerts", "\(stats.needReorderCount)", stats.needReorderCount > 0 ? .red : .gray)
                }
                
                // Optimization score with visual indicator
                VStack(spacing: 8) {
                    HStack {
                        Text("Optimization Score")
                            .font(.headline)
                            .fontWeight(.semibold)
                        
                        Spacer()
                        
                        Text("\(Int(stats.utilizationRate * 100))%")
                            .font(.title2)
                            .fontWeight(.bold)
                            .foregroundColor(optimizationColor(stats.utilizationRate))
                    }
                    
                    // Progress bar
                    GeometryReader { geometry in
                        ZStack(alignment: .leading) {
                            Rectangle()
                                .fill(Color(.systemGray5))
                                .frame(height: 8)
                                .cornerRadius(4)
                            
                            Rectangle()
                                .fill(optimizationColor(stats.utilizationRate))
                                .frame(width: geometry.size.width * CGFloat(stats.utilizationRate), height: 8)
                                .cornerRadius(4)
                        }
                    }
                    .frame(height: 8)
                }
                
                // Top insights preview
                if let topInsight = suppliesService.topInsight() {
                    insightPreviewCard(topInsight)
                }
            }
        }
        .padding()
        .background(Color(.secondarySystemBackground))
    }
    
    private func statBox(_ title: String, _ value: String, _ color: Color) -> some View {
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
        .padding(.vertical, 12)
        .background(Color(.systemBackground))
        .cornerRadius(12)
    }
    
    private func optimizationColor(_ rate: Double) -> Color {
        if rate < 0.3 { return .blue }
        if rate < 0.7 { return .green }
        if rate < 0.9 { return .orange }
        return .red
    }
    
    private func insightPreviewCard(_ insight: SupplyInsight) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "lightbulb.fill")
                .foregroundColor(.yellow)
                .font(.title3)
            
            VStack(alignment: .leading, spacing: 2) {
                Text("Smart Insight")
                    .font(.caption)
                    .foregroundColor(.secondary)
                
                Text(insight.message)
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(.primary)
                    .lineLimit(2)
            }
            
            Spacer()
            
            Button("View All") {
                selectedSegment = 3
            }
            .font(.caption)
            .foregroundColor(.blue)
        }
        .padding(12)
        .background(Color(.systemBackground))
        .cornerRadius(12)
    }
    
    // MARK: - Segment Control
    
    private var segmentControl: some View {
        HStack(spacing: 0) {
            ForEach(Array(segments.enumerated()), id: \.offset) { index, title in
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        selectedSegment = index
                    }
                } label: {
                    VStack(spacing: 4) {
                        Text(title)
                            .font(.system(size: 14, weight: .medium))
                            .foregroundColor(selectedSegment == index ? .blue : .secondary)
                        
                        // Badge for counts
                        if let count = getSegmentCount(index), count > 0 {
                            Text("\(count)")
                                .font(.caption2)
                                .fontWeight(.bold)
                                .foregroundColor(.white)
                                .frame(minWidth: 16, minHeight: 16)
                                .background(selectedSegment == index ? Color.blue : Color.gray)
                                .clipShape(Circle())
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                }
                .buttonStyle(PlainButtonStyle())
            }
        }
        .padding(.horizontal)
        .background(Color(.systemBackground))
    }
    
    private func getSegmentCount(_ index: Int) -> Int? {
        switch index {
        case 1: return suppliesService.stats?.needReorderCount
        case 2: return suppliesService.supplies.filter { $0.utilizationRate > 0.8 }.count
        case 3: return suppliesService.insights.count
        default: return nil
        }
    }
    
    // MARK: - Search Bar
    
    private var searchBar: some View {
        HStack {
            Image(systemName: "magnifyingglass")
                .foregroundColor(.secondary)
            
            TextField("Search supplies...", text: $searchText)
                .textFieldStyle(PlainTextFieldStyle())
            
            if !searchText.isEmpty {
                Button {
                    searchText = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(.secondary)
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color(.systemGray6))
        .cornerRadius(10)
        .padding(.horizontal)
        .padding(.bottom, 8)
    }
    
    // MARK: - Content Views
    
    private var allSuppliesView: some View {
        List {
            ForEach(filteredSupplies) { supply in
                SupplyRow(
                    supply: supply,
                    isInEditMode: isInEditMode,
                    isSelected: selectedSuppliesForDeletion.contains(supply.id),
                    onTap: {
                        if isInEditMode {
                            if selectedSuppliesForDeletion.contains(supply.id) {
                                selectedSuppliesForDeletion.remove(supply.id)
                            } else {
                                selectedSuppliesForDeletion.insert(supply.id)
                            }
                        } else {
                            selectedSupply = supply
                        }
                    },
                    onEdit: {
                        selectedSupply = supply
                        showingEditSupply = true
                    }
                )
            }
            .onDelete(perform: deleteSupplies)
        }
        .listStyle(PlainListStyle())
        .environment(\.editMode, isInEditMode ? .constant(.active) : .constant(.inactive))
    }
    
    private var needReorderView: some View {
        List {
            ForEach(suppliesService.supplies.filter { $0.needsReorder }) { supply in
                SupplyRow(supply: supply, showAlert: true, onTap: {
                    selectedSupply = supply
                }, onEdit: {
                    selectedSupply = supply
                    showingEditSupply = true
                })
            }
            .onDelete(perform: deleteSupplies)
        }
        .listStyle(PlainListStyle())
    }
    
    // MARK: - Delete Functions
    
    private func deleteSupplies(at offsets: IndexSet) {
        let suppliesToDelete = offsets.map { filteredSupplies[$0] }
        for supply in suppliesToDelete {
            supplyToDelete = supply
            showingDeleteConfirmation = true
            break // Show confirmation for first one, then handle others
        }
    }
    
    private var highUsageView: some View {
        List {
            ForEach(suppliesService.supplies.filter { $0.utilizationRate > 0.8 }) { supply in
                SupplyRow(supply: supply, showUsage: true, onTap: {
                    selectedSupply = supply
                }, onEdit: {
                    selectedSupply = supply
                    showingEditSupply = true
                })
            }
            .onDelete(perform: deleteSupplies)
        }
        .listStyle(PlainListStyle())
    }
    
    private var insightsView: some View {
        ScrollView {
            LazyVStack(spacing: 16) {
                ForEach(Array(suppliesService.insights.enumerated()), id: \.offset) { _, insight in
                    InsightCard(insight: insight) {
                        selectedSupply = insight.supply
                    }
                }
            }
            .padding()
        }
    }
    
    private var filteredSupplies: [Supply] {
        if searchText.isEmpty {
            return suppliesService.supplies
        } else {
            return suppliesService.supplies.filter { supply in
                supply.name.localizedCaseInsensitiveContains(searchText) ||
                supply.category.rawValue.localizedCaseInsensitiveContains(searchText) ||
                supply.supplier?.localizedCaseInsensitiveContains(searchText) == true
            }
        }
    }
}

// MARK: - Supply Row Component

struct SupplyRow: View {
    let supply: Supply
    var showAlert = false
    var showUsage = false
    var isInEditMode = false
    var isSelected = false
    let onTap: () -> Void
    var onEdit: (() -> Void)?
    
    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 16) {
                // Selection circle for edit mode
                if isInEditMode {
                    Button(action: onTap) {
                        Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                            .foregroundColor(isSelected ? .blue : .gray)
                            .font(.title2)
                    }
                    .buttonStyle(PlainButtonStyle())
                }
                
                // Category icon with status
                ZStack {
                    Image(systemName: supply.category.icon)
                        .font(.title2)
                        .foregroundColor(.blue)
                        .frame(width: 50, height: 50)
                        .background(Color.blue.opacity(0.1))
                        .cornerRadius(12)
                    
                    if supply.needsReorder {
                        Circle()
                            .fill(Color.red)
                            .frame(width: 16, height: 16)
                            .overlay(
                                Text("!")
                                    .font(.caption2)
                                    .fontWeight(.bold)
                                    .foregroundColor(.white)
                            )
                            .offset(x: 18, y: -18)
                    }
                }
                
                // Supply details
                VStack(alignment: .leading, spacing: 4) {
                    Text(supply.name)
                        .font(.headline)
                        .foregroundColor(.primary)
                    
                    Text(supply.category.rawValue)
                        .font(.caption)
                        .foregroundColor(.secondary)
                    
                    HStack {
                        Text("\(Int(supply.availableQuantity)) \(supply.unit.rawValue) available")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        
                        if showUsage {
                            Spacer()
                            Text("\(Int(supply.utilizationRate * 100))% used")
                                .font(.caption)
                                .fontWeight(.medium)
                                .foregroundColor(utilizationColor(supply.utilizationRate))
                        }
                    }
                }
                
                Spacer()
                
                // Right side info and actions
                HStack(spacing: 12) {
                    VStack(alignment: .trailing, spacing: 4) {
                        Text("$\(Int(supply.totalCost))")
                            .font(.subheadline)
                            .fontWeight(.semibold)
                            .foregroundColor(.primary)
                        
                        if showAlert && supply.needsReorder {
                            Text("REORDER NOW")
                                .font(.caption2)
                                .fontWeight(.bold)
                                .foregroundColor(.white)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 2)
                                .background(Color.red)
                                .cornerRadius(4)
                        }
                    }
                    
                    // Edit button (only show when not in edit mode)
                    if !isInEditMode, let onEdit = onEdit {
                        Button(action: onEdit) {
                            Image(systemName: "pencil.circle.fill")
                                .foregroundColor(.blue)
                                .font(.title2)
                        }
                        .buttonStyle(PlainButtonStyle())
                    }
                }
            }
            .padding(.vertical, 8)
        }
        .buttonStyle(PlainButtonStyle())
        .contextMenu {
            if let onEdit = onEdit {
                Button {
                    onEdit()
                } label: {
                    Label("Edit Supply", systemImage: "pencil")
                }
            }
            
            Button(role: .destructive) {
                // This will be handled by the parent view
            } label: {
                Label("Delete Supply", systemImage: "trash")
            }
        }
    }
    
    private func utilizationColor(_ rate: Double) -> Color {
        if rate < 0.3 { return .blue }
        if rate < 0.7 { return .green }
        if rate < 0.9 { return .orange }
        return .red
    }
}

// MARK: - Insight Card Component

struct InsightCard: View {
    let insight: SupplyInsight
    let onTap: () -> Void
    
    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Image(systemName: insight.supply.category.icon)
                        .foregroundColor(Color(insight.priority.color))
                        .font(.title3)
                    
                    VStack(alignment: .leading, spacing: 2) {
                        Text(insight.supply.name)
                            .font(.headline)
                            .fontWeight(.semibold)
                            .foregroundColor(.primary)
                        
                        Text(insight.supply.category.rawValue)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    
                    Spacer()
                    
                    // Priority indicator
                    Circle()
                        .fill(Color(insight.priority.color))
                        .frame(width: 12, height: 12)
                }
                
                Text(insight.message)
                    .font(.body)
                    .foregroundColor(.primary)
                    .multilineTextAlignment(.leading)
                
                if insight.actionable {
                    HStack {
                        Text("TAP TO TAKE ACTION")
                            .font(.caption)
                            .fontWeight(.bold)
                            .foregroundColor(Color(insight.priority.color))
                        
                        Spacer()
                        
                        Image(systemName: "arrow.right.circle.fill")
                            .foregroundColor(Color(insight.priority.color))
                            .font(.title3)
                    }
                }
            }
            .padding(16)
            .background(Color(.systemBackground))
            .cornerRadius(16)
            .shadow(color: .black.opacity(0.05), radius: 4, x: 0, y: 2)
        }
        .buttonStyle(PlainButtonStyle())
    }
}

struct SuppliesManagementView_Previews: PreviewProvider {
    static var previews: some View {
        NavigationView {
            SuppliesManagementView()
        }
    }
} 