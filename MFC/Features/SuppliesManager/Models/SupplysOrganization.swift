import Foundation

// MARK: - Supplies Organization Modes
enum SuppliesOrganization: String, CaseIterable {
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

// MARK: - Supplies Filter State
class SuppliesFilterState: ObservableObject {
    @Published var searchText: String = ""
    @Published var organizationMode: SuppliesOrganization = .project
    @Published var selectedStatuses: Set<SupplyStatus> = Set(SupplyStatus.allCases)
    @Published var isInBatchMode: Bool = false
    @Published var selectedSupplyIds: Set<UUID> = []
    
    var hasActiveFilters: Bool {
        return !searchText.isEmpty || selectedStatuses.count != SupplyStatus.allCases.count
    }
    
    func clearFilters() {
        searchText = ""
        selectedStatuses = Set(SupplyStatus.allCases)
    }
    
    func toggleSupplySelection(_ toolId: UUID) {
        if selectedSupplyIds.contains(toolId) {
            selectedSupplyIds.remove(toolId)
        } else {
            selectedSupplyIds.insert(toolId)
        }
    }
    
    func clearSelection() {
        selectedSupplyIds.removeAll()
    }
    
    func selectAll(tools: [Supply]) {
        selectedSupplyIds = Set(tools.map { $0.id })
    }
} 