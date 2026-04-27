import SwiftUI

// MARK: - Task Status Badge
struct TaskStatusBadge: View {
    let status: FezerTaskStatus
    
    var body: some View {
        Text(status.displayName)
            .font(.caption)
            .fontWeight(.semibold)
            .foregroundColor(.white)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(statusColor)
            .cornerRadius(6)
    }
    
    private var statusColor: Color {
        switch status {
        case .upcoming:
            return .gray
        case .active:
            return .blue
        case .completed:
            return .green
        case .onHold:
            return .orange
        case .cancelled:
            return .red
        case .pendingCompletionReview:
            return .teal
        }
    }
}

// MARK: - Priority Badge
struct PriorityBadge: View {
    let priority: FezerTaskPriority
    
    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: priorityIcon)
                .font(.system(size: 10, weight: .semibold))
            
            Text(priority.displayName)
                .font(.system(size: 11, weight: .semibold))
        }
        .foregroundColor(priorityColor)
        .padding(.horizontal, 7)
        .padding(.vertical, 4)
        .background(priorityColor.opacity(0.12))
        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
    }
    
    private var priorityColor: Color {
        switch priority {
        case .low:
            return .green
        case .medium:
            return .blue
        case .high:
            return .orange
        case .urgent:
            return .red
        case .extreme:
            return .red
        }
    }
    
    private var priorityIcon: String {
        switch priority {
        case .low:
            return "arrow.down.circle.fill"
        case .medium:
            return "minus.circle.fill"
        case .high:
            return "arrow.up.circle.fill"
        case .urgent:
            return "exclamationmark.triangle.fill"
        case .extreme:
            return "flame.fill"
        }
    }
}

#Preview {
    VStack(spacing: 16) {
        VStack(alignment: .leading, spacing: 8) {
            Text("Task Status Badges")
                .font(.headline)
            
            HStack(spacing: 8) {
                TaskStatusBadge(status: .upcoming)
                TaskStatusBadge(status: .active)
                TaskStatusBadge(status: .completed)
                TaskStatusBadge(status: .onHold)
                TaskStatusBadge(status: .cancelled)
            }
        }
        
        VStack(alignment: .leading, spacing: 8) {
            Text("Priority Badges")
                .font(.headline)
            
            HStack(spacing: 8) {
                PriorityBadge(priority: .low)
                PriorityBadge(priority: .medium)
                PriorityBadge(priority: .high)
                PriorityBadge(priority: .urgent)
            }
        }
    }
    .padding()
} 