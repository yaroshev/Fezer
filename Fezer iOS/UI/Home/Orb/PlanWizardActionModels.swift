import Foundation

// MARK: - Internal primitives (not user-facing copy)

/// Stable action primitive selected in plan wizard step 1. Separate from localized / marketing labels.
enum PlanWizardInternalActionType: String, Codable, Hashable, Sendable {
    case create
    case move
    case modify
    case remove
    case inspect
    case other
}

// MARK: - Catalog (data-driven)

/// One entry in the plan wizard action catalog. UI renders from `[PlanWizardActionOption]` only.
struct PlanWizardActionOption: Identifiable, Hashable, Sendable {
    /// Stable key for persistence, analytics, and future context-specific catalogs.
    let id: String
    let displayLabel: String
    /// SF Symbol name shown on the grid button (presentation only; not the internal action primitive).
    let systemImage: String
    let internalKind: PlanWizardInternalActionType

    init(id: String, displayLabel: String, systemImage: String, internalKind: PlanWizardInternalActionType) {
        self.id = id
        self.displayLabel = displayLabel
        self.systemImage = systemImage
        self.internalKind = internalKind
    }
}

enum PlanCreateWizardActionCatalog {
    /// Default step-1 grid. Replace or filter per context later without touching views.
    static let stepOneOptions: [PlanWizardActionOption] = [
        PlanWizardActionOption(id: "build", displayLabel: "Build", systemImage: "hammer.fill", internalKind: .create),
        PlanWizardActionOption(id: "get", displayLabel: "Get", systemImage: "tray.and.arrow.down.fill", internalKind: .move),
        PlanWizardActionOption(id: "move", displayLabel: "Move", systemImage: "arrow.left.arrow.right", internalKind: .move),
        PlanWizardActionOption(id: "fix", displayLabel: "Fix", systemImage: "wrench.and.screwdriver.fill", internalKind: .modify),
        PlanWizardActionOption(id: "install", displayLabel: "Install", systemImage: "gearshape.fill", internalKind: .modify),
        PlanWizardActionOption(id: "clean", displayLabel: "Clean", systemImage: "sparkles", internalKind: .modify),
        PlanWizardActionOption(id: "remove", displayLabel: "Remove", systemImage: "trash.fill", internalKind: .remove),
        PlanWizardActionOption(id: "inspect", displayLabel: "Inspect", systemImage: "magnifyingglass", internalKind: .inspect),
        PlanWizardActionOption(id: "other", displayLabel: "Other", systemImage: "ellipsis.circle.fill", internalKind: .other),
    ]
}

// MARK: - Selection snapshot

/// Values captured when the user confirms an action on step 1.
struct PlanWizardActionSelection: Equatable, Sendable {
    /// Matches `PlanWizardActionOption.id` (e.g. `build`, `get`) for Step 2 category rules.
    var actionId: String
    var displayLabel: String
    var internalKind: PlanWizardInternalActionType

    init(actionId: String, displayLabel: String, internalKind: PlanWizardInternalActionType) {
        self.actionId = actionId
        self.displayLabel = displayLabel
        self.internalKind = internalKind
    }

    init(option: PlanWizardActionOption) {
        self.actionId = option.id
        self.displayLabel = option.displayLabel
        self.internalKind = option.internalKind
    }

    /// Machine-readable line stored on the created task (`FezerTask.instructions`) for sync / future automation.
    var persistedInstructionLine: String {
        "fezer.planIntent|\(internalKind.rawValue)|\(displayLabel)"
    }
}
