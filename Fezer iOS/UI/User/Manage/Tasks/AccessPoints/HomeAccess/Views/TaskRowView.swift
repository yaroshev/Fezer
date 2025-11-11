import SwiftUI

// MARK: - Task Row View
struct TaskRowView: View {
    let task: TaskDetailed
    let user: User
    let onTaskTap: () -> Void
    let onTaskUpdate: () -> Void
    let isTappable: Bool
    let isSharedWithMe: Bool
    
    @StateObject private var taskManager = TaskManagerService.shared
    @State private var showingActionSheet = false
    @State private var isUpdating = false
    
    init(
        task: TaskDetailed,
        user: User,
        onTaskTap: @escaping () -> Void,
        onTaskUpdate: @escaping () -> Void,
        isTappable: Bool = true,
        isSharedWithMe: Bool = false
    ) {
        self.task = task
        self.user = user
        self.onTaskTap = onTaskTap
        self.onTaskUpdate = onTaskUpdate
        self.isTappable = isTappable
        self.isSharedWithMe = isSharedWithMe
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
                    
                    // Shared/Assignment marker
                    if isSharedWithMe {
                        HStack(spacing: 6) {
                            Image(systemName: task.assignedTo == user.id ? "person.fill.checkmark" : "person.badge.plus")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(.blue)
                            Text(task.assignedTo == user.id ? "My assignment" : "Shared with you")
                                .font(.caption2)
                                .foregroundColor(.blue)
                                .padding(.vertical, 2)
                                .padding(.horizontal, 6)
                                .background(Capsule().fill(Color.blue.opacity(0.12)))
                        }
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
                .padding(.leading, isSharedWithMe ? 10 : 8)
                .padding(.trailing, 8)
                .padding(.vertical, 12)
                
                // Progress section when progress value exists
                if let _ = task.progress {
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
            .overlay(alignment: .leading) {
                if isSharedWithMe {
                    Rectangle()
                        .fill(Color.blue)
                        .frame(width: 4)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                Button {
                    Task {
                        let success: Bool
                        switch task.status {
                        case .active:
                            success = await taskManager.completeTask(task)
                        case .upcoming, .completed:
                            success = await taskManager.activateTask(task)
                        default:
                            success = await taskManager.completeTask(task)
                        }
                        if success { onTaskUpdate() }
                    }
                } label: {
                    switch task.status {
                    case .active:
                        Label("Complete", systemImage: "checkmark.circle")
                    case .upcoming, .completed:
                        Label("Activate", systemImage: "play.circle")
                    default:
                        Label("Complete", systemImage: "checkmark.circle")
                    }
                }
                .tint(task.status == .active ? .green : .blue)

                Button(role: .destructive) {
                    Task {
                        let success = await taskManager.deleteTask(task)
                        if success { onTaskUpdate() }
                    }
                } label: {
                    Label("Delete", systemImage: "trash")
                }
            }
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
                
                if let progress = task.progress {
                    Text("\(Int(progress))%")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            
            if let progress = task.progress {
                let clamped = max(0.0, min(progress, 100.0))
                ProgressView(value: clamped / 100.0)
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
        guard let progress = task.progress else { return .blue }
        let clamped = max(0.0, min(progress, 100.0))
        if clamped >= 70 { return .green } // turn green after 70%
        if clamped <= 25 { return .red }
        return .orange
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
