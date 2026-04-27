import SwiftUI

/// Central source of truth for the active interaction mode on the Project Details screen.
final class ModeManager: ObservableObject {
    @Published var activeMode: ProjectInteractionMode = .manager

    init() {}
} 