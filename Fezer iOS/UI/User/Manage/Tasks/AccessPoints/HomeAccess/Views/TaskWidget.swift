import SwiftUI

// MARK: - Home Access: Task Widget Component
/// Widget component for displaying tasks overview on the home screen
/// Contains ONLY widget-related code
struct TaskWidget: View {
    @StateObject private var viewModel = TaskWidgetViewModel()
    
    let onTaskWidgetTap: () -> Void
    
    var body: some View {
        VStack(spacing: 12) {
            // Header
            HStack {
                Image(systemName: viewModel.hasActiveTasks ? "checklist.checked" : "checklist")
                    .font(.title2)
                    .foregroundColor(viewModel.hasActiveTasks ? .orange : .gray)
                
                Text("My Tasks")
                    .font(.headline)
                    .fontWeight(.semibold)
                
                Spacer()
                
                // Notification dot for unread tasks
                if viewModel.hasUnreadTasks && viewModel.hasActiveTasks {
                    Circle()
                        .fill(Color.red)
                        .frame(width: 12, height: 12)
                        .overlay(
                            Text("\(min(viewModel.unreadTaskCount, 9))")
                                .font(.system(size: 8, weight: .bold))
                                .foregroundColor(.white)
                        )
                }
            }
            
            // Content
            VStack(spacing: 8) {
                if viewModel.isLoading {
                    ProgressView()
                        .scaleEffect(0.8)
                        .tint(.gray)
                    
                    Text("Loading tasks...")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                } else if viewModel.hasActiveTasks {
                    Text("\(viewModel.taskCount)")
                        .font(.title2)
                        .fontWeight(.bold)
                        .foregroundColor(.orange)
                    
                    Text(viewModel.taskCountText)
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                } else {
                    Text("No Active Tasks")
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.gray)
                    
                    Text("Tap to view tasks")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, minHeight: 120)
        .background(Color(.systemBackground))
        .cornerRadius(16)
        .shadow(color: .black.opacity(0.1), radius: 4, x: 0, y: 2)
        .onTapGesture {
            onTaskWidgetTap()
            Task {
                await viewModel.markAllTaskNotificationsAsRead()
            }
        }
        .onAppear {
            Task {
                await viewModel.loadTaskData()
            }
        }
    }
}

#Preview {
    TaskWidget(onTaskWidgetTap: {})
        .padding()
} 