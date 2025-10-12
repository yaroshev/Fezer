import SwiftUI

// MARK: - Task Row View
struct TaskRowView: View {
    let task: TaskDetailed
    let user: User
    let onTaskTap: () -> Void
    let onTaskUpdate: () -> Void
    let isTappable: Bool
    
    @StateObject private var taskManager = TaskManagerService.shared
    @State private var showingActionSheet = false
    @State private var isUpdating = false
    
    init(
        task: TaskDetailed,
        user: User,
        onTaskTap: @escaping () -> Void,
        onTaskUpdate: @escaping () -> Void,
        isTappable: Bool = true
    ) {
        self.task = task
        self.user = user
        self.onTaskTap = onTaskTap
        self.onTaskUpdate = onTaskUpdate
        self.isTappable = isTappable
    }

    var body: some View {
        Group {
            if isTappable {
                Button(action: onTaskTap) {
                    rowContentView()
                }
                .buttonStyle(PlainButtonStyle())
            } else {
                rowContentView()
            }
        }
        .disabled(isUpdating)
        .opacity(isUpdating ? 0.6 : 1.0)
    }

    // MARK: - Row Content
    private func rowContentView() -> some View {
        VStack(spacing: 0) {
                // Main task content
                VStack(alignment: .leading, spacing: 12) {
                    // Top row: Title and Priority
                    HStack(alignment: .top, spacing: 12) {
                        // Status indicator and title
                        HStack(alignment: .center, spacing: 10) {
                            Circle()
                                .fill(statusColor)
                                .frame(width: 8, height: 8)
                            
                            Text(task.title)
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundColor(.primary)
                                .lineLimit(1)
                        }
                        
                        Spacer()
                        
                        // Priority badge
                        PriorityBadge(priority: task.priority)
                    }
                    
                    // Description if available
                    if let description = task.description, !description.isEmpty {
                        Text(description)
                            .font(.system(size: 15))
                            .foregroundColor(.secondary)
                            .lineLimit(2)
                    }
                    
                    // Bottom row: Metadata
                    HStack(alignment: .center, spacing: 16) {
                        // Due date with icon
                        if let dueDate = task.dueDate {
                            HStack(spacing: 4) {
                                Image(systemName: "calendar")
                                    .font(.system(size: 13))
                                    .foregroundColor(task.isOverdue ? .red : .secondary)
                                Text(formatDueDate(dueDate))
                                    .font(.system(size: 13, weight: task.isOverdue ? .medium : .regular))
                                    .foregroundColor(task.isOverdue ? .red : .secondary)
                            }
                        }
                        
                        // Project if available
                        if let projectName = task.projectName {
                            HStack(spacing: 4) {
                                Image(systemName: "building.2")
                                    .font(.system(size: 13))
                                    .foregroundColor(.blue.opacity(0.8))
                                Text(projectName)
                                    .font(.system(size: 13))
                                    .foregroundColor(.secondary)
                            }
                        }
                        
                        // Assigned to
                        if let assignedName = task.assignedFullName {
                            HStack(spacing: 4) {
                                Image(systemName: "person")
                                    .font(.system(size: 13))
                                    .foregroundColor(.secondary)
                                Text(assignedName)
                                    .font(.system(size: 13))
                                    .foregroundColor(.secondary)
                                    .lineLimit(1)
                            }
                        }
                        
                        Spacer()
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                
                // Progress bar for active tasks
                if task.status == .active, let estimatedHours = task.estimatedHours, estimatedHours > 0 {
                    progressBar
                }
            }
            .frame(minHeight: 92)
            .background(Color(.secondarySystemGroupedBackground))
            .cornerRadius(12)
            .shadow(color: .black.opacity(0.05), radius: 2, x: 0, y: 1)
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(borderColor, lineWidth: task.isOverdue ? 1.5 : 0.5)
                    .opacity(task.isOverdue ? 1.0 : 0.1)
            )
    }
    
    // MARK: - Progress Bar
    private var progressBar: some View {
        VStack(spacing: 0) {
            Divider()
            
            HStack {
                Text("Progress")
                    .font(.caption)
                    .foregroundColor(.secondary)
                
                Spacer()
                
                if let actualHours = task.actualHours, let estimatedHours = task.estimatedHours {
                    Text("\(actualHours, specifier: "%.1f")/\(estimatedHours, specifier: "%.1f")h")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            
            if let actualHours = task.actualHours, let estimatedHours = task.estimatedHours, estimatedHours > 0 {
                ProgressView(value: actualHours, total: estimatedHours)
                    .progressViewStyle(LinearProgressViewStyle(tint: progressColor))
                    .padding(.horizontal, 16)
                    .padding(.bottom, 8)
            }
        }
    }
    
    // MARK: - Computed Properties
    private var statusColor: Color {
        switch task.status {
        case .upcoming: return .gray
        case .active: return .blue
        case .completed: return .green
        case .onHold: return .orange
        case .cancelled: return .red
        }
    }
    
    private var borderColor: Color {
        if task.isOverdue {
            return .red
        }
        return .blue
    }
    
    private var progressColor: Color {
        guard let actualHours = task.actualHours, let estimatedHours = task.estimatedHours else {
            return .blue
        }
        
        let progress = actualHours / estimatedHours
        if progress >= 1.0 {
            return .red
        } else if progress >= 0.8 {
            return .orange
        } else {
            return .green
        }
    }
    
    // MARK: - Helper Methods
private func formatDueDate(_ date: Date) -> String {
    let calendar = Calendar.current
    let now = Date()
    
    if calendar.isDateInToday(date) {
        let formatter = DateFormatter()
        formatter.dateFormat = "h:mm a"
        return "Today, " + formatter.string(from: date)
    } else if calendar.isDateInTomorrow(date) {
        let formatter = DateFormatter()
        formatter.dateFormat = "h:mm a"
        return "Tomorrow, " + formatter.string(from: date)
    } else if calendar.isDate(date, equalTo: now, toGranularity: .weekOfYear) {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEEE, h:mm a"
        return formatter.string(from: date)
    } else {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d, h:mm a"
        return formatter.string(from: date)
    }
}
}
