import Foundation

struct Assignment: Identifiable, Equatable {
    let id: UUID
    let projectName: String
    let address: String
    let taskSummary: String
    let whenText: String?
    var isNew: Bool = false
    let taskId: UUID?
    let priority: FezerTaskPriority?

    init(
        id: UUID,
        projectName: String,
        address: String,
        taskSummary: String,
        whenText: String? = nil,
        isNew: Bool = false,
        taskId: UUID? = nil,
        priority: FezerTaskPriority? = nil
    ) {
        self.id = id
        self.projectName = projectName
        self.address = address
        self.taskSummary = taskSummary
        self.whenText = whenText
        self.isNew = isNew
        self.taskId = taskId
        self.priority = priority
    }
}


