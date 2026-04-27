import SwiftUI
import UIKit

/// Shared between `MapScreen` (bottom query + FAB) and `ProjectDetailsView` (mode menu overlay).
/// - `mapScoped: true` — map row’s FAB drives the menu; the duplicate floating FAB is hidden.
/// - `mapScoped: false` — use a shared `inactive` instance for project details opened elsewhere (floating FAB stays).
@MainActor
final class ProjectDetailsMapChromeBridge: ObservableObject {
    /// True for the bridge owned by `MapScreen`; false for `inactive` used from lists / search.
    let mapScoped: Bool

    /// True while a project details screen is visible (map or non-map).
    @Published var isProjectDetailsPresented: Bool = false
    @Published var isModeMenuExpanded: Bool = false
    @Published var activeMode: ProjectInteractionMode = .manager

    /// Long-press “quick layer” thumbnails (same-phase blueprints); driven by the in-canvas FAB or the map bar FAB.
    @Published var isQuickLayerSwitcherActive: Bool = false
    @Published var quickSwitcherHoveredBlueprintId: UUID?

    /// Set while `ProjectDetailsView` is visible so the map-hosted FAB can run quick-switch without a duplicate `StateObject`.
    weak var detailsViewModel: ProjectDetailsViewModel?

    /// Same as the old floating control: hide FAB while Pages sidebar is up.
    var mapFABIsHidden: Bool { activeMode == .pages }

    /// Matches `QuickLayerPicker` layout; used for index math + haptic cadence while dragging.
    private let quickThumbSize: CGFloat = 64
    private let quickThumbSpacing: CGFloat = 12

    private var quickRowStep: CGFloat { quickThumbSize + quickThumbSpacing }

    /// Discrete “tick” when the highlighted layer changes (picker-style; not force-based).
    private let quickSwitchSelectionFeedback = UISelectionFeedbackGenerator()

    init(mapScoped: Bool) {
        self.mapScoped = mapScoped
    }

    /// For `NavigationLink` / search flows that are not under the map stack.
    static let inactive = ProjectDetailsMapChromeBridge(mapScoped: false)

    func noteProjectDetailsAppeared(activeMode: ProjectInteractionMode) {
        isProjectDetailsPresented = true
        self.activeMode = activeMode
    }

    func noteProjectDetailsDisappeared() {
        isProjectDetailsPresented = false
        isModeMenuExpanded = false
        clearQuickLayerSwitcherState()
        detailsViewModel = nil
    }

    func updateActiveMode(_ mode: ProjectInteractionMode) {
        activeMode = mode
    }

    func attachDetailsViewModel(_ vm: ProjectDetailsViewModel) {
        detailsViewModel = vm
    }

    func clearQuickLayerSwitcherState() {
        isQuickLayerSwitcherActive = false
        quickSwitcherHoveredBlueprintId = nil
    }

    private var samePhaseBlueprints: [Blueprint] {
        guard let vm = detailsViewModel,
              let phaseId = vm.currentBlueprint?.phaseId else { return [] }
        return vm.blueprints.filter { $0.phaseId == phaseId }
    }

    func quickLayerSwitchRevealFromLongPressOnly() {
        guard let vm = detailsViewModel else { return }
        quickSwitcherHoveredBlueprintId = vm.currentBlueprint?.id
        quickSwitchSelectionFeedback.prepare()
        withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
            isQuickLayerSwitcherActive = true
        }
    }

    /// During long-press + drag: show picker if needed and update hovered blueprint from vertical drag.
    func quickLayerSwitchUpdateDuringDrag(translation: CGSize) {
        if !isQuickLayerSwitcherActive {
            quickSwitcherHoveredBlueprintId = detailsViewModel?.currentBlueprint?.id
            quickSwitchSelectionFeedback.prepare()
            withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                isQuickLayerSwitcherActive = true
            }
        }
        let layers = samePhaseBlueprints
        guard !layers.isEmpty else { return }
        // Vertical drag: finger up/down maps to earlier/later layers (same convention as `QuickLayerPicker`).
        var idx = (layers.count - 1) + Int(round(translation.height / quickRowStep))
        idx = max(0, min(idx, layers.count - 1))
        let candidate = layers[idx]
        if quickSwitcherHoveredBlueprintId != candidate.id {
            quickSwitchSelectionFeedback.selectionChanged()
            withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                quickSwitcherHoveredBlueprintId = candidate.id
            }
        }
    }

    func quickLayerSwitchSequencedEnded() {
        guard let vm = detailsViewModel else {
            clearQuickLayerSwitcherState()
            return
        }
        if let id = quickSwitcherHoveredBlueprintId,
           let bp = vm.blueprints.first(where: { $0.id == id }) {
            vm.switchToLayer(bp)
            vm.modeManager.activeMode = .none
        }
        quickSwitcherHoveredBlueprintId = nil
        withAnimation(.spring(response: 0.3, dampingFraction: 0.9)) {
            isQuickLayerSwitcherActive = false
        }
    }

    func quickLayerSwitchCompleteFromPicker(selecting selected: Blueprint?) {
        guard let vm = detailsViewModel else {
            clearQuickLayerSwitcherState()
            return
        }
        if let selected {
            vm.switchToLayer(selected)
            vm.modeManager.activeMode = .none
        }
        quickSwitcherHoveredBlueprintId = nil
        withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
            isQuickLayerSwitcherActive = false
        }
    }
}

// MARK: - FAB long-press + drag (in-canvas FAB + map bottom bar FAB)

/// Long-press is **time + movement** only (no force/3D Touch). Short duration + large tolerance reads as a light tap-and-hold.
private enum QuickLayerFABGesture {
    static let minimumPressDuration: Double = 0.2
    /// Allow finger drift while the long press is recognizing so it doesn’t feel like a “hard” press.
    static let maximumMovementWhilePressing: CGFloat = 100
    /// Start drag immediately after the long press succeeds for smooth vertical scrubbing.
    static let dragMinimumDistance: CGFloat = 0
}

extension View {
    /// Applies quick-layer gestures only when the map bottom bar hosts the project FAB (`showsMainFAB` is false on `ModeToggleButton`).
    @ViewBuilder
    func projectDetailsQuickLayerFABIfMapProjectContext(
        _ chrome: ProjectDetailsMapChromeBridge?,
        hideProjectFAB: Bool
    ) -> some View {
        if let chrome, chrome.mapScoped, chrome.isProjectDetailsPresented, !hideProjectFAB {
            self.projectDetailsQuickLayerFABGestures(chrome)
        } else {
            self
        }
    }

    /// Long-press then drag vertically to scrub same-phase blueprint thumbnails; optional second long-press opens picker without drag.
    func projectDetailsQuickLayerFABGestures(_ chrome: ProjectDetailsMapChromeBridge) -> some View {
        self
            .simultaneousGesture(
                LongPressGesture(
                    minimumDuration: QuickLayerFABGesture.minimumPressDuration,
                    maximumDistance: QuickLayerFABGesture.maximumMovementWhilePressing
                )
                    .sequenced(before: DragGesture(minimumDistance: QuickLayerFABGesture.dragMinimumDistance))
                    .onChanged { value in
                        switch value {
                        case .second(true, let drag?):
                            chrome.quickLayerSwitchUpdateDuringDrag(translation: drag.translation)
                        default:
                            break
                        }
                    }
                    .onEnded { _ in
                        chrome.quickLayerSwitchSequencedEnded()
                    }
            )
            .simultaneousGesture(
                LongPressGesture(
                    minimumDuration: QuickLayerFABGesture.minimumPressDuration,
                    maximumDistance: QuickLayerFABGesture.maximumMovementWhilePressing
                )
                    .onEnded { success in
                        guard success else { return }
                        if !chrome.isQuickLayerSwitcherActive {
                            chrome.quickLayerSwitchRevealFromLongPressOnly()
                        }
                    }
            )
    }
}
