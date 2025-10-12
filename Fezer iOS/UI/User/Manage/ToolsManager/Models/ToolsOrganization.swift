import Foundation

// MARK: - Tools Organization Modes
enum ToolsOrganization: String, CaseIterable {
    case project = "project"
    case category = "category"
    case status = "status"
    
    var displayName: String {
        switch self {
        case .project:
            return "By Project"
        case .category:
            return "By Category"
        case .status:
            return "By Status"
        }
    }
    
    var icon: String {
        switch self {
        case .project:
            return "building.2"
        case .category:
            return "folder"
        case .status:
            return "checkmark.circle"
        }
    }
}

// MARK: - Tools Filter State
class ToolsFilterState: ObservableObject {
    @Published var searchText: String = ""
    @Published var organizationMode: ToolsOrganization = .project
    @Published var selectedStatuses: Set<ToolStatus> = Set(ToolStatus.allCases)
    @Published var isInBatchMode: Bool = false
    @Published var selectedToolIds: Set<UUID> = []
    
    var hasActiveFilters: Bool {
        return !searchText.isEmpty || selectedStatuses.count != ToolStatus.allCases.count
    }
    
    func clearFilters() {
        searchText = ""
        selectedStatuses = Set(ToolStatus.allCases)
    }
    
    func toggleToolSelection(_ toolId: UUID) {
        if selectedToolIds.contains(toolId) {
            selectedToolIds.remove(toolId)
        } else {
            selectedToolIds.insert(toolId)
        }
    }
    
    func clearSelection() {
        selectedToolIds.removeAll()
    }
    
    func selectAll(tools: [Tool]) {
        selectedToolIds = Set(tools.map { $0.id })
    }
} 