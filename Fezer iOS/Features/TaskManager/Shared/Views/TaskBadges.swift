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
        }
    }
}

// MARK: - Priority Badge
struct PriorityBadge: View {
    let priority: FezerTaskPriority
    
    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: priorityIcon)
                .font(.caption2)
            
            Text(priority.displayName)
                .font(.caption2)
                .fontWeight(.medium)
        }
        .foregroundColor(priorityColor)
        .padding(.horizontal, 6)
        .padding(.vertical, 3)
        .background(priorityColor.opacity(0.15))
        .cornerRadius(4)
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