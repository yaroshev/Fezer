import SwiftUI
import Foundation

// MARK: - ProjectSheet
/// Enum of all sheet destinations that can be presented from ProjectDetail context.
/// Conforms to Identifiable so it can be used with SwiftUI `.sheet(item:)` modifier.
/// Extend with additional associated data if needed in future (e.g. task id).
enum ProjectSheet: Identifiable {
    case taskDetail
    case attendance
    case activeTasks
    case completedTasks
    case addLevel
    case addTask
    case createTask
    case addBlueprint
    case createPhase
    case editPhase(ProjectPhase)
    case taskFilters
    case editProject
    case teams
    case notes(Annotation)
    case createReport

    var id: String {
        switch self {
        case .taskDetail:       return "taskDetail"
        case .attendance:       return "attendance"
        case .activeTasks:      return "activeTasks"
        case .completedTasks:   return "completedTasks"
        case .addLevel:         return "addLevel"
        case .addTask:          return "addTask"
        case .createTask:       return "createTask"
        case .addBlueprint:     return "addBlueprint"
        case .createPhase:      return "createPhase"
        case .editPhase(let phase): return "editPhase_\(phase.id)"
        case .taskFilters:      return "taskFilters"
        case .editProject:      return "editProject"
        case .teams:            return "teams"
        case .notes(let a): return "notes_\(a.id)"
        case .createReport:    return "createReport"
        }
    }
} 