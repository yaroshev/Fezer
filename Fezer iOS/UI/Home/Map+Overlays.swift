import SwiftUI
import MapKit

extension MapScreen {
    /// Layers / filter / pins / Find me; primary toggle is the FAB in `FloatingSearchAssistControlsRow`.
    var mapFabExpandedMenuOverlay: some View {
        MapFabExpandedMenuOverlay(
            fabStackBottomInset: 20 + keyboardBottomOverlap,
            isFabExpanded: $mapFabExpanded,
            showPinsToolbar: $showPinsToolbar,
            onPinsToolbarOpened: {},
            onShowLayers: { showLayersDialog = true },
            onShowFilters: { showFilterSheet = true },
            onFindMe: { homeLocationManager.recenterOnUser() }
        )
    }

    var quickPreviewOverlay: some View {
        Group {
            if let pin = selectedHomePin, pin.kind != .project {
                QuickPreviewOverlayView(
                    pin: pin,
                    title: titleFor(pin),
                    subtitle: subtitleFor(pin),
                    address: pin.project?.meta.string("location"),
                    onClose: { selectedHomePin = nil },
                    onNavigate: { if let addr = pin.project?.meta.string("location") { openMaps(to: addr) } },
                    onViewProject: {
                        if let proj = pin.project {
                            selectedHomePin = nil
                            projectToPush = proj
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
                    selectedHomePin = nil
                    projectToPush = proj
                },
                onTapPeople: {
                    activeCreationSheet = nil
                    selectedHomePin = nil
                    projectToPush = pin.project
                },
                onTapInventory: {
                    activeCreationSheet = nil
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                        mapFabExpanded = false
                        selectedHomePin = nil
                    }
                    inventoryViewPresenter.present()
                },
                onTapAttention: {
                    activeCreationSheet = .report
                }
            )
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
                onSelectSite: { instantCreateSite(at: coord, address: pendingInitialLocationText); draftCoordinate = nil },
                onSelectInventory: { instantCreateInventoryPin(at: coord, address: pendingInitialLocationText); draftCoordinate = nil },
                onClose: { draftCoordinate = nil }
            )
            .zIndex(1500)
        }
    }
}


