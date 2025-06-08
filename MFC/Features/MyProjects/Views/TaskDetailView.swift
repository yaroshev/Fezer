import SwiftUI

struct TaskDetailView: View {
    let task: ProjectTask
    let project: Project
    
    @Environment(\.dismiss) private var dismiss
    @StateObject private var taskManager = ProjectTaskManager.shared
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 24) {
                    // Header
                    VStack(spacing: 12) {
                        Image(systemName: "list.bullet.clipboard")
                            .font(.system(size: 60))
                            .foregroundColor(.blue)
                        
                        Text(task.title)
                            .font(.title2)
                            .fontWeight(.bold)
                            .multilineTextAlignment(.center)
                        
                        HStack(spacing: 16) {
                            TaskStatusBadge(status: task.status)
                            TaskPriorityBadge(priority: task.priority)
                        }
                    }
                    .padding(.top, 20)
                    
                    // Task Details
                    VStack(spacing: 20) {
                        DetailSection(
                            title: "Description",
                            content: task.description,
                            icon: "text.alignleft"
                        )
                        
                        if let dueDate = task.formattedDueDate {
                            DetailSection(
                                title: "Due Date",
                                content: dueDate,
                                icon: "calendar",
                                isOverdue: task.isOverdue
                            )
                        }
                        
                        DetailSection(
                            title: "Project",
                            content: project.name,
                            icon: "building.2"
                        )
                        
                        if let location = project.location {
                            DetailSection(
                                title: "Location",
                                content: location,
                                icon: "location"
                            )
                        }
                    }
                    
                    Spacer(minLength: 40)
                }
                .padding(.horizontal, 20)
            }
            .navigationTitle("Task Details")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
    }
}

// MARK: - Detail Section
struct DetailSection: View {
    let title: String
    let content: String
    let icon: String
    var isOverdue: Bool = false
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(title, systemImage: icon)
                .font(.headline)
                .foregroundColor(isOverdue ? .red : .primary)
            
            Text(content)
                .font(.body)
                .foregroundColor(isOverdue ? .red : .secondary)
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(.systemGray6))
                .cornerRadius(12)
        }
    }
}

#Preview {
    TaskDetailView(
        task: ProjectTask(
            taskPhotoId: UUID(),
            projectId: UUID(),
            title: "Install electrical outlet",
            description: "Install new electrical outlet in the main conference room according to the marked location in the photo.",
            priority: .high,
            status: .inProgress,
            dueDate: Date().addingTimeInterval(86400 * 3), // 3 days from now
            annotationX: 0.5,
            annotationY: 0.3,
            createdBy: UUID()
        ),
        project: Project(
            name: "Office Renovation",
            description: "Complete office renovation project",
            location: "123 Main St",
            isActive: true
        )
    )
} 