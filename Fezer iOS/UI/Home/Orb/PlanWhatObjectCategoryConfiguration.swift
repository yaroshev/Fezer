import Foundation

// MARK: - Primary object categories (Step 2 chips)

/// User-facing categories for the plan **What** step. Mapped to `V2ObjectType` queries and optional global search buckets.
enum PlanWhatPrimaryObjectCategory: String, CaseIterable, Identifiable, Hashable, Sendable {
    case form
    case structure
    case assembly
    case layout
    case materials
    case material
    case tools
    case equipment
    case supplies
    case garbage
    case debris
    case fixture
    case device
    case component
    case area
    case unit
    case work
    case document
    case other

    var id: String { rawValue }

    var chipTitle: String {
        switch self {
        case .form: return "Form"
        case .structure: return "Structure"
        case .assembly: return "Assembly"
        case .layout: return "Layout"
        case .materials: return "Materials"
        case .material: return "Material"
        case .tools: return "Tools"
        case .equipment: return "Equipment"
        case .supplies: return "Supplies"
        case .garbage: return "Garbage"
        case .debris: return "Debris"
        case .fixture: return "Fixture"
        case .device: return "Device"
        case .component: return "Component"
        case .area: return "Area"
        case .unit: return "Unit"
        case .work: return "Work"
        case .document: return "Document"
        case .other: return "Other"
        }
    }

    /// Org-scoped object types loaded for the primary picker (search filters this list).
    var primaryQueryTypes: [V2ObjectType] {
        switch self {
        case .form: [.drawing, .project]
        case .structure: [.project, .drawing]
        case .assembly: [.bundle, .project]
        case .layout: [.drawing, .project]
        case .materials, .material, .garbage, .debris: [.supply]
        case .tools, .equipment, .fixture, .device: [.tool]
        case .supplies: [.supply]
        case .component: [.tool, .supply]
        case .area: [.site, .project]
        case .unit: [.project, .site]
        case .work: [.task, .project]
        case .document: [.drawing, .attachment]
        case .other: [.tool, .supply, .bundle, .project, .site, .drawing, .task, .attachment]
        }
    }

    /// Limits the home search strip + action card mirror while this category is active.
    func globalSearchFilter() -> PlanWhatGlobalSearchFilter {
        switch self {
        case .form, .structure, .layout:
            return PlanWhatGlobalSearchFilter(
                includeProjects: true,
                includeTools: false,
                includeSupplies: false,
                includePeople: false,
                includeCompanies: false
            )
        case .assembly:
            return PlanWhatGlobalSearchFilter(
                includeProjects: true,
                includeTools: false,
                includeSupplies: false,
                includePeople: false,
                includeCompanies: false
            )
        case .materials, .material, .supplies, .garbage, .debris:
            return PlanWhatGlobalSearchFilter(
                includeProjects: false,
                includeTools: false,
                includeSupplies: true,
                includePeople: false,
                includeCompanies: false
            )
        case .tools, .equipment, .fixture, .device:
            return PlanWhatGlobalSearchFilter(
                includeProjects: false,
                includeTools: true,
                includeSupplies: false,
                includePeople: false,
                includeCompanies: false
            )
        case .component:
            return PlanWhatGlobalSearchFilter(
                includeProjects: false,
                includeTools: true,
                includeSupplies: true,
                includePeople: false,
                includeCompanies: false
            )
        case .area, .unit:
            return PlanWhatGlobalSearchFilter(
                includeProjects: true,
                includeTools: false,
                includeSupplies: false,
                includePeople: false,
                includeCompanies: false
            )
        case .work:
            return PlanWhatGlobalSearchFilter(
                includeProjects: true,
                includeTools: false,
                includeSupplies: false,
                includePeople: false,
                includeCompanies: false
            )
        case .document:
            return PlanWhatGlobalSearchFilter(
                includeProjects: false,
                includeTools: false,
                includeSupplies: false,
                includePeople: false,
                includeCompanies: false
            )
        case .other:
            return PlanWhatGlobalSearchFilter(
                includeProjects: true,
                includeTools: true,
                includeSupplies: true,
                includePeople: false,
                includeCompanies: false
            )
        }
    }
}

// MARK: - Action → allowed categories (data-driven)

enum PlanWhatActionCategoryCatalog {
    /// Primary chips shown for the Step 1 action id (`PlanWizardActionOption.id`).
    static func primaryCategories(forActionId actionId: String) -> [PlanWhatPrimaryObjectCategory] {
        switch actionId {
        case "build":
            return [.form, .structure, .assembly, .layout, .other]
        case "get":
            return [.materials, .tools, .equipment, .supplies, .other]
        case "move":
            return [.materials, .tools, .equipment, .garbage, .other]
        case "fix":
            return [.equipment, .fixture, .structure, .area, .other]
        case "install":
            return [.equipment, .fixture, .device, .component, .other]
        case "clean":
            return [.area, .garbage, .debris, .equipment, .other]
        case "remove":
            return [.garbage, .debris, .material, .equipment, .structure, .other]
        case "inspect":
            return [.area, .unit, .equipment, .work, .document, .other]
        case "other":
            return broadDefaultCategories
        default:
            return broadDefaultCategories
        }
    }

    /// Default / “Other action” wide set (still excludes people & companies from primary object search).
    private static let broadDefaultCategories: [PlanWhatPrimaryObjectCategory] = [
        .structure, .area, .work, .tools, .equipment, .supplies, .materials, .document, .other,
    ]
}

// MARK: - Home search strip filter (mirrored action card)

struct PlanWhatGlobalSearchFilter: Equatable, Sendable {
    var includeProjects: Bool
    var includeTools: Bool
    var includeSupplies: Bool
    var includePeople: Bool
    var includeCompanies: Bool

    func filter(_ r: SearchService.Results) -> SearchService.Results {
        var o = SearchService.Results()
        if includeProjects { o.projects = r.projects }
        if includeTools { o.tools = r.tools }
        if includeSupplies { o.supplies = r.supplies }
        if includePeople { o.people = r.people }
        if includeCompanies { o.companies = r.companies }
        return o
    }
}
