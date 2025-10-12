import SwiftUI

// MARK: - My Inventory View
struct MyInventoryView: View {
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        VStack(spacing: 24) {
            // Header
            VStack(spacing: 8) {
                Text("My Inventory")
                    .font(.largeTitle)
                    .fontWeight(.bold)
                
                Text("Manage your tools and materials")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            .padding(.top, 20)
            
            // Inventory Options
            VStack(spacing: 16) {
                // My Tools Button
                NavigationLink(destination: MyToolsView()) {
                    InventoryOptionCard(
                        title: "My Tools",
                        description: "View and manage all tools in inventory",
                        icon: "wrench.and.screwdriver",
                        color: .orange
                    )
                }
                .buttonStyle(PlainButtonStyle())
                
                // GENIUS SUPPLIES MANAGEMENT - FULLY FUNCTIONAL!
                NavigationLink(destination: MySuppliesView()) {
                    InventoryOptionCard(
                        title: "My Supplies",
                        description: "Smart optimization & usage tracking",
                        icon: "cube.fill",
                        color: .blue,
                        isEnabled: true
                    )
                }
                .buttonStyle(PlainButtonStyle())
            }
            .padding(.horizontal, 20)
            
            Spacer()
        }
        .navigationTitle("Inventory")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Inventory Option Card
struct InventoryOptionCard: View {
    let title: String
    let description: String
    let icon: String
    let color: Color
    var isEnabled: Bool = true
    
    var body: some View {
        HStack(spacing: 16) {
            // Icon
            RoundedRectangle(cornerRadius: 12)
                .fill(isEnabled ? color : Color.gray)
                .frame(width: 60, height: 60)
                .overlay(
                    Image(systemName: icon)
                        .font(.system(size: 24, weight: .medium))
                        .foregroundColor(.white)
                )
            
            // Content
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.headline)
                    .fontWeight(.semibold)
                    .foregroundColor(isEnabled ? .primary : .secondary)
                
                Text(description)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.leading)
            }
            
            Spacer()
            
            // Arrow
            if isEnabled {
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .padding(20)
        .background(
            // Use a material-like elevated surface to ensure contrast in dark mode
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color(.secondarySystemBackground))
        )
        .overlay(
            // Subtle separator stroke for both light/dark
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color.primary.opacity(0.06), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.08), radius: 4, x: 0, y: 2)
        .opacity(isEnabled ? 1.0 : 0.6)
    }
} 