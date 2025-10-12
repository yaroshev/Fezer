import SwiftUI

struct SuppliesStatsView: View {
    let stats: SuppliesStats
    
    var body: some View {
        VStack(spacing: 0) {
            Divider()
                .padding(.horizontal, 16)
            
            HStack(spacing: 20) {
                // Total Supplies
                CompactStatItem(
                    value: "\(stats.totalSupplies)",
                    label: "Supplies",
                    icon: "wrench.and.screwdriver",
                    color: .blue
                )
                
                Divider()
                    .frame(height: 30)
                
                // Total Value
                CompactStatItem(
                    value: stats.formattedTotalValue,
                    label: "Value",
                    icon: "dollarsign.circle",
                    color: .green
                )
                
                Divider()
                    .frame(height: 30)
                
                // Need Attention
                CompactStatItem(
                    value: "\(stats.toolsNeedingAttention)",
                    label: "Attention",
                    icon: "exclamationmark.triangle",
                    color: stats.toolsNeedingAttention > 0 ? .red : .gray
                )
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
            .background(Color(.secondarySystemBackground))
        }
    }
}

private struct CompactStatItem: View {
    let value: String
    let label: String
    let icon: String
    let color: Color
    
    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.caption)
                    .foregroundColor(color)
                
                Text(value)
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundColor(.primary)
            }
            
            Text(label)
                .font(.caption2)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
} 