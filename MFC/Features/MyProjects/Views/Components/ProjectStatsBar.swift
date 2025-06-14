import SwiftUI

struct ProjectStatsBar: View {
    @ObservedObject var viewModel: ProjectDetailViewModel
    
    var body: some View {
        HStack(spacing: 8) {
            CompactStatCard(title: "ATTENDANCE", value: "12") {
                viewModel.showingAttendanceSheet = true
            }
            CompactStatCard(title: "ACTIVE", value: "7") {
                viewModel.showingActiveTasksSheet = true
            }
            CompactStatCard(title: "DONE", value: "23") {
                viewModel.showingCompletedTasksSheet = true
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Color(.systemGray6))
    }
}

struct CompactStatCard: View {
    let title: String
    let value: String
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            VStack(spacing: 2) {
                Text(value)
                    .font(.system(size: 18, weight: .bold))
                .foregroundColor(.primary)
                
                Text(title)
                    .font(.caption2)
                    .fontWeight(.medium)
                .foregroundColor(.secondary)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 45)
            .background(Color(.systemBackground))
            .cornerRadius(8)
        }
        .buttonStyle(PlainButtonStyle())
    }
} 