import Foundation

enum TaskDetailContext {
    static var currentTask: TaskDetailed = TaskDetailed(
        id: UUID(),
        title: "",
        description: nil,
        categoryId: nil,
        projectId: nil,
        parentTaskId: nil,
        priority: .medium,
        status: .upcoming,
        assignedTo: nil,
        createdBy: UUID(),
        dueDate: nil,
        completedAt: nil,
        estimatedHours: nil,
        actualHours: nil,
        progress: nil,
        location: nil,
        safetyRequirements: nil,
        materialsNeeded: nil,
        dependencies: nil,
        createdAt: Date(),
        updatedAt: nil,
        isActive: true,
        categoryName: nil,
        categoryColor: nil,
        categoryIcon: nil,
        projectName: nil,
        projectLocation: nil,
        assignedFullName: nil,
        creatorFullName: nil
    )
}
