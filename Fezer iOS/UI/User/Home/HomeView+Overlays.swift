import SwiftUI
import MapKit

extension HomeView {
    var topOverlay: some View {
        HomeTopOverlayView(
            user: user,
            showScoreSheet: $viewModel.showScoreSheet,
            showingSearchView: $showingSearchView,
            onClose: { dismiss() }
        )
    }

    var fabOverlay: some View {
        HomeFABOverlayView(
            clockInOutManager: clockInOutManager,
            isFabExpanded: $isFabExpanded,
            isAssignmentExpanded: $isAssignmentExpanded,
            onShowLayers: { showLayersDialog = true },
            onShowFilters: { showFilterSheet = true }
        )
    }

    // Two mini FABs (25% smaller -> 42px)
    var miniFabsOverlay: some View {
        HomeMiniFABsOverlayView(
            onRecenter: { homeLocationManager.recenterOnUser() },
            showPinsToolbar: $showPinsToolbar,
            onPinsToolbarOpened: { isAssignmentExpanded = false }
        )
    }

    var assignmentOverlay: some View {
        AssignmentOverlayView(
            isExpanded: $isAssignmentExpanded,
            activeAssignment: $activeAssignment,
            onNavigate: { address in openMaps(to: address) },
            onViewTask: { id in Task { await openTask(withId: id) } },
            onOpenTasksList: { isNavigatingToTasksList = true },
            onCreateTask: { activeCreationSheet = .task },
            onOpenSummary: { showAssignmentDetails = true }
        )
    }

    var quickPreviewOverlay: some View {
        Group {
            if let pin = selectedHomePin, pin.kind != .project {
                QuickPreviewOverlayView(
                    pin: pin,
                    title: titleFor(pin),
                    subtitle: subtitleFor(pin),
                    address: pin.project?.location,
                    onClose: { selectedHomePin = nil },
                    onNavigate: { if let addr = pin.project?.location { openMaps(to: addr) } },
                    onViewProject: {
                        if let proj = pin.project {
                            projectToShow = proj
                        }
                    }
                )
            }
        }
        .animation(.spring(response: 0.25, dampingFraction: 0.85), value: selectedHomePin != nil)
        .allowsHitTesting(selectedHomePin != nil)
    }

    @ViewBuilder
    var projectCardOverlay: some View {
        if let pin = selectedHomePin, pin.kind == .project {
            ProjectCardOverlayView(
                pin: pin,
                namespace: pinToCardNamespace,
                onNavigate: { address in openMaps(to: address) },
                onViewProject: { proj in
                    projectToPush = proj
                    isNavigatingToProject = true
                },
                onTapPeople: {
                    activeCreationSheet = nil
                    if let project = pin.project {
                        projectToPush = project
                        isNavigatingToProject = true
                    }
                },
                onTapInventory: {
                    isNavigatingToTasksList = false
                    activeCreationSheet = .tools
                },
                onTapAttention: {
                    activeCreationSheet = .report
                }
            )
        }
    }

    // Custom Pin Editor Overlay
    @ViewBuilder
    var customPinEditorOverlay: some View {
        if let editingId = editingCustomPinId,
           let pin = selectedHomePin, pin.id == editingId, pin.kind == .custom {
            CustomPinEditorOverlayView(
                pin: pin,
                region: homeLocationManager.region,
                iconOptions: customIconOptions,
                colorOptions: customColorOptions,
                onApplyIcon: { applyCustomIcon($0) },
                onApplyColor: { applyCustomColor($0) },
                onClose: { cancelCustomPinEditing() },
                onSave: { saveCustomPin() }
            )
            .zIndex(1600)
        }
    }

    // Draft Type Chooser Overlay (on long press)
    @ViewBuilder
    var draftTypeChooserOverlay: some View {
        if let coord = draftCoordinate {
            DraftTypeChooserOverlayView(
                coordinate: coord,
                region: homeLocationManager.region,
                onSelectProject: { instantCreateProject(at: coord, address: pendingInitialLocationText); draftCoordinate = nil },
                onSelectTask: { instantCreateTask(at: coord, address: pendingInitialLocationText); draftCoordinate = nil },
                onSelectTeam: { instantCreateTeam(at: coord, address: pendingInitialLocationText); draftCoordinate = nil },
                onSelectInventory: { instantCreateInventoryPin(at: coord, address: pendingInitialLocationText); draftCoordinate = nil },
                onSelectCustom: {
                    let pinId = UUID()
                    let pin = HomeMapPin(id: pinId, coordinate: coord, kind: .custom, isPersisted: false)
                    homePins.append(pin)
                    selectedHomePin = pin
                    editingCustomPinId = pinId
                    draftCoordinate = nil
                },
                onClose: { draftCoordinate = nil }
            )
            .zIndex(1500)
        }
    }
}


