import SwiftUI

/// Overlay that lets the user position named alignment pins on the current blueprint layer.
/// The pins are used to calculate affine transforms so that different blueprint layers can be
/// geometrically aligned. The overlay is only visible when the `ProjectInteractionMode` is `.align`.
public struct AlignModeView: View {
    // MARK: - Dependencies
    @EnvironmentObject private var detailsViewModel: ProjectDetailsViewModel
    @StateObject private var pinManager = AlignmentPinManager.shared

    // MARK: - Workflow Phase
    private enum AlignPhase: String {
        case edit  // user placing / moving pins
        case view  // preview alignment without editing
    }

    @State private var phase: AlignPhase = .edit

    // MARK: - Rename alert state
    @State private var pinBeingRenamed: AlignmentPin? = nil
    @State private var newPinName: String = ""

    // Page selection
    @State private var isSelectingPages: Bool = false
    // Alignment scope is stored in view model

    public init() {}

    public var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .topTrailing) {
                // Transparent background captures taps/gestures for the pins
                Color.clear
                    .contentShape(Rectangle()) // ensures the full area can receive gestures
                    .ignoresSafeArea()
                    .allowsHitTesting(phase == .edit)

                // Draggable pins (only interactive in Edit phase)
                if phase == .edit {
                    ForEach(pinManager.alignmentPins, id: \.id) { pin in
                        AlignmentDraggablePinView(
                            pin: pin,
                            containerSize: proxy.size,
                            onMove: { newPoint in
                                guard let layerId = detailsViewModel.currentBlueprint?.id else { return }
                                pinManager.updatePin(id: pin.id, point: newPoint, layerId: layerId)
                            },
                            onRenameRequest: {
                                pinBeingRenamed = pin
                                newPinName = pin.name
                            }
                        )
                    }
                } 

                // Phase Control Button (bottom-right)
                VStack {
                    Spacer()
                    HStack {
                        Spacer()
                        Button(action: handlePhaseAction) {
                            Text(phase == .edit ? "Preview Alignment" : "Approve")
                                .fontWeight(.semibold)
                                .padding(.horizontal, 24)
                                .padding(.vertical, 14)
                                .background(Color.accentColor, in: Capsule())
                                .foregroundColor(.white)
                                .shadow(radius: 4)
                        }
                        .padding(.bottom, 30)
                        .padding(.trailing, 24)
                    }
                }

                // Top controls: phase banner + page selector
                HStack {
                    Text(phase == .edit ? "Edit Pins" : "Preview")
                        .font(.headline)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(.ultraThinMaterial, in: Capsule())
                    Spacer()
                    Button(action: { isSelectingPages = true }) {
                        HStack(spacing: 4) {
                            Image(systemName: "square.on.square")
                            Text("Pages")
                        }
                        .font(.subheadline)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(.thinMaterial, in: Capsule())
                    }
                }
                .padding(.top, 50)
                .padding(.horizontal, 20)
                Spacer()
            }
            .onAppear { switchToCurrentLayer() }
            .onChange(of: detailsViewModel.currentBlueprint?.id) { _, _ in
                switchToCurrentLayer()
            }
            .alert("Rename Pin", isPresented: Binding<Bool>(
                get: { pinBeingRenamed != nil },
                set: { value in if !value { pinBeingRenamed = nil } }
            )) {
                TextField("Name", text: $newPinName)
                Button("Cancel", role: .cancel) { pinBeingRenamed = nil }
                Button("Save") { saveRenamedPin() }
            } message: {
                Text("Enter a descriptive name for this alignment pin.")
            }
        }
        .sheet(isPresented: $isSelectingPages) {
            PageSelectionSheet(selected: $detailsViewModel.alignmentScope)
        }
    }

    // MARK: - Helpers
    private func switchToCurrentLayer() {
        if let layerId = detailsViewModel.currentBlueprint?.id {
            pinManager.switchToLayer(layerId)
        }
    }

    private func handlePhaseAction() {
        switch phase {
        case .edit:
            withAnimation { phase = .view }
        case .view:
            // Approve alignment for current layer, then exit Align mode
            if let layerId = detailsViewModel.currentBlueprint?.id {
                // Approval could be stored; for now, we'll interpret as having good alignment quality
                // Future: write a dedicated approval flag
                _ = pinManager.getAlignmentQuality(for: layerId) // triggers evaluation
            }
            withAnimation {
                detailsViewModel.modeManager.activeMode = .none
            }
        }
    }

    private func saveRenamedPin() {
        guard let pin = pinBeingRenamed,
              !newPinName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              let layerId = detailsViewModel.currentBlueprint?.id else {
            pinBeingRenamed = nil
            return
        }
        pinManager.renamePin(id: pin.id, newName: newPinName, layerId: layerId)
        pinBeingRenamed = nil
    }
}

// MARK: - Draggable Pin View
private struct AlignmentDraggablePinView: View {
    let pin: AlignmentPin
    let containerSize: CGSize
    let onMove: (CGPoint) -> Void
    let onRenameRequest: () -> Void

    @State private var dragOffset: CGSize = .zero

    private var basePosition: CGPoint {
        CGPoint(x: pin.x * containerSize.width, y: pin.y * containerSize.height)
    }

    var body: some View {
        ZStack {
            Circle()
                .fill(Color.orange)
                .frame(width: 20, height: 20)
                .shadow(color: .black.opacity(0.3), radius: 4, x: 0, y: 2)
            Text(pin.name)
                .font(.caption2)
                .fontWeight(.bold)
                .foregroundColor(.white)
                .offset(y: -24)
        }
        .position(x: basePosition.x + dragOffset.width, y: basePosition.y + dragOffset.height)
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in
                    dragOffset = value.translation
                }
                .onEnded { value in
                    let newAbsolutePoint = CGPoint(
                        x: basePosition.x + value.translation.width,
                        y: basePosition.y + value.translation.height
                    )
                    // Normalise to 0...1 range
                    let normalised = CGPoint(
                        x: newAbsolutePoint.x / containerSize.width,
                        y: newAbsolutePoint.y / containerSize.height
                    )
                    onMove(normalised)
                    dragOffset = .zero
                }
        )
        .contextMenu {
            Button("Rename") { onRenameRequest() }
        }
        .animation(.easeInOut, value: dragOffset)
    }
} 
