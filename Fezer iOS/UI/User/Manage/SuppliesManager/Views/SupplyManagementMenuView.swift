import SwiftUI

struct SupplyManagementMenuView: View {
    let onAddSupplies: () -> Void
    let onPrintQRCodes: () -> Void
    let onBulkAssign: () -> Void
    
    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                // Header Section
                VStack(spacing: 12) {
                    Image(systemName: "wrench.and.screwdriver.fill")
                        .font(.system(size: 50))
                        .foregroundColor(.orange)
                    
                    Text("Supply Management")
                        .font(.title2)
                        .fontWeight(.bold)
                        .foregroundColor(.primary)
                    
                    Text("Manage your tools and inventory")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                .padding(.top, 20)
                
                // Management Options
                VStack(spacing: 16) {
                    // Add Supplies
                    SupplyManagementCard(
                        title: "Add Supplies",
                        description: "Add new tools to inventory",
                        icon: "plus.circle.fill",
                        color: .green,
                        action: onAddSupplies
                    )
                    
                    // Print QR Codes
                    NavigationLink(destination: SupplyPrintQRCodesView()) {
                        SupplyManagementCardContent(
                            title: "Print QR Codes",
                            description: "Generate printable QR codes",
                            icon: "qrcode",
                            color: .blue
                        )
                    }
                    .buttonStyle(PlainButtonStyle())
                    
                    // Assign Supplies to Projects
                    NavigationLink(destination: BulkAssignSuppliesView()) {
                        SupplyManagementCardContent(
                            title: "Assign Supplies to Projects",
                            description: "Move tools to different jobsites",
                            icon: "building.2.crop.circle",
                            color: .purple
                        )
                    }
                    .buttonStyle(PlainButtonStyle())
                }
                .padding(.horizontal, 16)
                
                Spacer(minLength: 40)
            }
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Supply Management")
        .navigationBarTitleDisplayMode(.large)
    }
}

// MARK: - Management Card
struct SupplyManagementCard: View {
    let title: String
    let description: String
    let icon: String
    let color: Color
    var action: (() -> Void)? = nil
    
    var body: some View {
        Button(action: { action?() }) {
            HStack(spacing: 16) {
                // Icon Container
                RoundedRectangle(cornerRadius: 12)
                    .fill(color.opacity(0.1))
                    .frame(width: 60, height: 60)
                    .overlay(
                        Image(systemName: icon)
                            .font(.system(size: 24, weight: .medium))
                            .foregroundColor(color)
                    )
                
                // Content
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.headline)
                        .fontWeight(.semibold)
                        .foregroundColor(.primary)
                        .multilineTextAlignment(.leading)
                    
                    Text(description)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.leading)
                }
                
                Spacer()
                
                // Arrow
                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(.secondary)
            }
            .padding(20)
            .background(Color(.systemBackground))
            .cornerRadius(16)
            .shadow(color: .black.opacity(0.05), radius: 4, x: 0, y: 2)
        }
        .buttonStyle(PlainButtonStyle())
    }
}

struct SupplyManagementCardContent: View {
    let title: String
    let description: String
    let icon: String
    let color: Color
    
    var body: some View {
        HStack(spacing: 16) {
            // Icon Container
            RoundedRectangle(cornerRadius: 12)
                .fill(color.opacity(0.1))
                .frame(width: 60, height: 60)
                .overlay(
                    Image(systemName: icon)
                        .font(.system(size: 24, weight: .medium))
                        .foregroundColor(color)
                )
            
            // Content
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.headline)
                    .fontWeight(.semibold)
                    .foregroundColor(.primary)
                    .multilineTextAlignment(.leading)
                
                Text(description)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.leading)
            }
            
            Spacer()
            
            // Arrow
            Image(systemName: "chevron.right")
                .font(.system(size: 14, weight: .medium))
                .foregroundColor(.secondary)
        }
        .padding(20)
        .background(Color(.systemBackground))
        .cornerRadius(16)
        .shadow(color: .black.opacity(0.05), radius: 4, x: 0, y: 2)
    }
} 