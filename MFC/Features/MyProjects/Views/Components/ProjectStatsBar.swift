import SwiftUI

struct ProjectStatsBar: View {
    @ObservedObject var viewModel: ProjectDetailViewModel
    @StateObject private var tasksOverview: ProjectTasksOverviewViewModel

    init(viewModel: ProjectDetailViewModel) {
        self.viewModel = viewModel
        _tasksOverview = StateObject(wrappedValue: ProjectTasksOverviewViewModel(projectId: viewModel.project.id))
    }

    var body: some View {
        HStack(spacing: 8) {
            CompactStatCard(title: "ATTENDANCE", value: "12") {
                viewModel.presentAttendance()
            }
            CompactStatCard(title: "TASKS", value: "\(tasksOverview.totalTaskCount)") {
                viewModel.presentActiveTasks()
            }
            CompactStatCard(title: "DONE", value: "23") {
                viewModel.presentCompletedTasks()
            }
        }
        .onAppear {
            Task { await tasksOverview.loadTasksData() }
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