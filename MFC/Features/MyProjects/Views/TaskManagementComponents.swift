import SwiftUI

// MARK: - Tab Button
struct TabButton: View {
    let title: String
    let count: Int?
    let isSelected: Bool
    let onTap: () -> Void
    
    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 8) {
                Text(title)
                    .font(.subheadline)
                    .fontWeight(isSelected ? .semibold : .medium)
                
                if let count = count {
                    Text("\(count)")
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundColor(isSelected ? .white : .secondary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(
                            Capsule()
                                .fill(isSelected ? Color.white.opacity(0.3) : Color.secondary.opacity(0.2))
                        )
                }
            }
            .foregroundColor(isSelected ? .white : .primary)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(
                Capsule()
                    .fill(isSelected ? Color.blue : Color(.systemGray6))
            )
        }
        .buttonStyle(PlainButtonStyle())
    }
}

// MARK: - Task Photo Card
struct TaskPhotoCard: View {
    let photo: ProjectTaskPhoto
    let taskCount: Int
    let onTap: () -> Void
    let onDelete: (() -> Void)?
    
    @State private var image: UIImage?
    @State private var isLoadingImage = true
    
    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 0) {
                // Image
                ZStack {
                    Rectangle()
                        .fill(Color(.systemGray5))
                        .aspectRatio(4/3, contentMode: .fit)
                    
                    if isLoadingImage {
                        ProgressView()
                            .scaleEffect(0.8)
                    } else if let image = image {
                        Image(uiImage: image)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .clipped()
                    } else {
                        VStack(spacing: 8) {
                            Image(systemName: "photo")
                                .font(.title2)
                                .foregroundColor(.secondary)
                            Text("Image not available")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                    
                    // Delete button (admin only)
                    if let onDelete = onDelete {
                        VStack {
                            HStack {
                                Spacer()
                                Button(action: onDelete) {
                                    Image(systemName: "trash")
                                        .font(.caption)
                                        .foregroundColor(.white)
                                        .padding(8)
                                        .background(Color.red)
                                        .clipShape(Circle())
                                }
                                .buttonStyle(PlainButtonStyle())
                            }
                            Spacer()
                        }
                        .padding(8)
                    }
                    
                    // Task count badge
                    if taskCount > 0 {
                        VStack {
                            Spacer()
                            HStack {
                                Spacer()
                                Text("\(taskCount)")
                                    .font(.caption)
                                    .fontWeight(.medium)
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(Color.blue)
                                    .clipShape(Capsule())
                            }
                        }
                        .padding(8)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 12))
                
                // Info
                VStack(alignment: .leading, spacing: 4) {
                    Text(photo.title)
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.primary)
                        .lineLimit(2)
                    
                    if let description = photo.description {
                        Text(description)
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .lineLimit(2)
                    }
                    
                    Text(formatDate(photo.createdAt))
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
                .padding(12)
            }
        }
        .buttonStyle(PlainButtonStyle())
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .shadow(color: .black.opacity(0.05), radius: 2, x: 0, y: 1)
        .task {
            await loadImage()
        }
    }
    
    private func loadImage() async {
        isLoadingImage = true
        let loadedImage = await ProjectTaskService.shared.loadImage(from: photo.photoUrl)
        await MainActor.run {
            self.image = loadedImage
            self.isLoadingImage = false
        }
    }
    
    private func formatDate(_ date: Date) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: date, relativeTo: Date())
    }
}

// MARK: - Task Card
struct TaskCard: View {
    let task: ProjectTask
    let project: Project
    let onTap: () -> Void
    
    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 16) {
                // Priority indicator
                Rectangle()
                    .fill(priorityColor)
                    .frame(width: 4)
                
                VStack(alignment: .leading, spacing: 8) {
                    // Header
                    HStack {
                        Text(task.title)
                            .font(.subheadline)
                            .fontWeight(.semibold)
                            .foregroundColor(.primary)
                            .lineLimit(1)
                        
                        Spacer()
                        
                        // Status badge
                        TaskStatusBadge(status: task.status)
                    }
                    
                    // Description
                    if !task.description.isEmpty {
                        Text(task.description)
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .lineLimit(2)
                    }
                    
                    // Footer info
                    HStack {
                        // Priority
                        TaskPriorityBadge(priority: task.priority)
                        
                        Spacer()
                        
                        // Due date
                        if let dueDate = task.formattedDueDate {
                            HStack(spacing: 4) {
                                Image(systemName: task.isOverdue ? "exclamationmark.triangle.fill" : "calendar")
                                    .font(.caption2)
                                    .foregroundColor(task.isOverdue ? .red : .secondary)
                                
                                Text(dueDate)
                                    .font(.caption2)
                                    .foregroundColor(task.isOverdue ? .red : .secondary)
                            }
                        }
                    }
                }
                
                // Chevron
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .padding(16)
        }
        .buttonStyle(PlainButtonStyle())
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .shadow(color: .black.opacity(0.05), radius: 1, x: 0, y: 1)
    }
    
    private var priorityColor: Color {
        switch task.priority {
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
}

// MARK: - Task Status Badge
struct TaskStatusBadge: View {
    let status: TaskStatus
    
    var body: some View {
        Text(status.displayName)
            .font(.caption2)
            .fontWeight(.medium)
            .foregroundColor(.white)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(statusColor)
            .clipShape(Capsule())
    }
    
    private var statusColor: Color {
        switch status {
        case .notStarted:
            return .gray
        case .inProgress:
            return .blue
        case .completed:
            return .green
        case .onHold:
            return .orange
        }
    }
}

// MARK: - Task Priority Badge
struct TaskPriorityBadge: View {
    let priority: TaskPriority
    
    var body: some View {
        HStack(spacing: 4) {
            Circle()
                .fill(priorityColor)
                .frame(width: 8, height: 8)
            
            Text(priority.displayName)
                .font(.caption2)
                .foregroundColor(.secondary)
        }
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
}

// MARK: - Task Statistics View
struct TaskStatsView: View {
    let statistics: ProjectTaskStatistics
    
    var body: some View {
        HStack(spacing: 12) {
            StatItem(
                value: "\(statistics.completed)",
                label: "Done",
                color: .green
            )
            
            StatItem(
                value: "\(statistics.inProgress)",
                label: "Active",
                color: .blue
            )
            
            StatItem(
                value: "\(Int(statistics.completionPercentage))%",
                label: "Complete",
                color: .purple
            )
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}

// MARK: - Stat Item
struct StatItem: View {
    let value: String
    let label: String
    let color: Color
    
    var body: some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.caption)
                .fontWeight(.semibold)
                .foregroundColor(color)
            
            Text(label)
                .font(.caption2)
                .foregroundColor(.secondary)
        }
    }
}

// MARK: - Empty States
struct EmptyTaskPhotosView: View {
    let canAdd: Bool
    let onAdd: () -> Void
    
    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "photo.stack")
                .font(.system(size: 48))
                .foregroundColor(.secondary)
            
            VStack(spacing: 8) {
                Text("No Task Photos")
                    .font(.headline)
                    .fontWeight(.semibold)
                    .foregroundColor(.primary)
                
                Text("Upload reference photos to create tasks and track work progress")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            }
            
            if canAdd {
                Button(action: onAdd) {
                    HStack(spacing: 8) {
                        Image(systemName: "plus")
                        Text("Add First Photo")
                    }
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(.white)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 12)
                    .background(Color.blue)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                }
            }
        }
        .padding(40)
    }
}

struct EmptyTasksView: View {
    let title: String
    let subtitle: String
    let systemImage: String
    
    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: systemImage)
                .font(.system(size: 48))
                .foregroundColor(.secondary)
            
            VStack(spacing: 8) {
                Text(title)
                    .font(.headline)
                    .fontWeight(.semibold)
                    .foregroundColor(.primary)
                
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(40)
    }
}

#Preview {
    VStack(spacing: 20) {
        HStack {
            TabButton(title: "Overview", count: nil, isSelected: true) { }
            TabButton(title: "Tasks", count: 5, isSelected: false) { }
        }
        
        TaskStatusBadge(status: .inProgress)
        TaskPriorityBadge(priority: .high)
        
        EmptyTasksView(
            title: "No Tasks",
            subtitle: "Create tasks to track work progress",
            systemImage: "checkmark.circle"
        )
    }
    .padding()
} 