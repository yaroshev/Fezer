import SwiftUI

struct InventoryStatusWidget: View {
    let userRole: User.UserRole
    let onReturnTap: () -> Void
    
    // Employee services
    @StateObject private var toolsService = UserToolsService.shared
    @StateObject private var suppliesService = UserSuppliesService.shared
    
    // Admin aggregated stats
    @State private var adminTotalCount: Int = 0
    @State private var adminTotalValue: Double = 0
    
    @State private var showingDetail = false
    
    private var totalCount: Int {
        (userRole == .admin || userRole == .developer) ? adminTotalCount : toolsService.assignedToolCount + suppliesService.assignedSupplyCount
    }
    private var totalValue: Double {
        (userRole == .admin || userRole == .developer) ? adminTotalValue : toolsService.totalAssignedValue + suppliesService.totalAssignedValue
    }
    private var formattedValue: String {
        let f = NumberFormatter(); f.numberStyle = .currency
        return f.string(from: NSNumber(value: totalValue)) ?? "$0.00"
    }
    
    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Image(systemName: totalCount > 0 ? "shippingbox.fill" : "shippingbox")
                    .font(.title2)
                    .foregroundColor(.teal)
                Text((userRole == .admin || userRole == .developer) ? "Inventory" : "My Inventory")
                    .font(.headline)
                    .fontWeight(.semibold)
                Spacer()
            }
            
            VStack(spacing: 4) {
                if totalCount > 0 {
                    Text(formattedValue)
                        .font(.title2)
                        .fontWeight(.bold)
                        .foregroundColor(.teal)
                    Text((userRole == .admin || userRole == .developer) ? "Total items tracked: \(totalCount)" : "You are responsible for \(totalCount) items")
                        .font(.caption)
                        .foregroundColor(.secondary)
                } else {
                    Text((userRole == .admin || userRole == .developer) ? "No inventory data" : "No items assigned")
                        .font(.subheadline)
                        .foregroundColor(.gray)
                    if !(userRole == .admin || userRole == .developer) {
                        Text("Tap to scan")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, minHeight: 120)
        .background(Color(.systemBackground))
        .cornerRadius(16)
        .shadow(color: .black.opacity(0.1), radius: 4, x: 0, y: 2)
        .onTapGesture { showingDetail = true }
        .task {
            if userRole == .admin || userRole == .developer {
                await loadAdminStats()
            } else {
                await toolsService.refreshAssignedTools()
                await suppliesService.refreshAssignedSupplies()
            }
        }
        .sheet(isPresented: $showingDetail) {
            if userRole == .admin || userRole == .developer {
                AdminInventoryDetailView()
            } else {
                EmployeeInventoryDetailView(onReturnTap: onReturnTap)
            }
        }
    }
    
    // MARK: - Admin Stats Loader
    private func loadAdminStats() async {
        async let tools = try? ToolTrackingService.shared.fetchTools()
        async let supplies = try? SupplyTrackingService.shared.fetchSupplies()
        let allTools = await tools ?? []
        let allSupplies = await supplies ?? []
        adminTotalCount = allTools.count + allSupplies.count
        adminTotalValue = (allTools.compactMap { $0.purchasePrice }.reduce(0, +)) + (allSupplies.compactMap { $0.purchasePrice }.reduce(0, +))
    }
}

// MARK: - Detail Sheets

// Employee sheet: shows personal tools & supplies lists
fileprivate struct EmployeeInventoryDetailView: View {
    let onReturnTap: () -> Void
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 24) {
                    ToolsStatusWidget(title: "My Tools", onReturnToolsTap: onReturnTap)
                    AssignedSuppliesListView()
                }
                .padding()
            }
            .navigationTitle("My Inventory")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }
}

fileprivate struct AssignedSuppliesListView: View {
    @StateObject private var suppliesService = UserSuppliesService.shared
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "shippingbox")
                    .foregroundColor(.teal)
                Text("My Supplies (\(suppliesService.assignedSupplyCount))")
                    .font(.headline)
                Spacer()
            }
            ForEach(suppliesService.assignedSupplies) { supply in
                SupplyCardView(
                    tool: supply,
                    isSelected: false,
                    isInBatchMode: false,
                    onTap: {},
                    onToggleSelection: {}
                )
            }
        }
    }
}

// Admin sheet: aggregated stats placeholder
fileprivate struct AdminInventoryDetailView: View {
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationView {
            VStack(spacing: 20) {
                Image(systemName: "shippingbox.fill")
                    .font(.system(size: 60))
                    .foregroundColor(.teal)
                Text("Company Inventory")
                    .font(.title2)
                    .fontWeight(.bold)
                Text("Detailed breakdown and management coming soon.")
                    .font(.body)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding()
            .navigationTitle("Inventory Overview")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }
}

struct InventoryStatusWidget_Previews: PreviewProvider {
    static var previews: some View {
        InventoryStatusWidget(userRole: .employee, onReturnTap: {})
            .previewLayout(.sizeThatFits)
            .padding()
    }
} 