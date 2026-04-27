import SwiftUI
import PDFKit
import UIKit

private final class QuickLayerPickerSelectionFeedback {
    static let shared = QuickLayerPickerSelectionFeedback()
    private let gen = UISelectionFeedbackGenerator()
    func tick() {
        gen.selectionChanged()
    }
}

/// Represents the high-level interaction modes available on the Project Details screen.
public enum ProjectInteractionMode: String, CaseIterable, Identifiable {
    case none
    case reports // Reports mode
    case pages
    case manager
    case align
    case clear

    public var id: String { rawValue }

    /// Display title shown in the action menu.
    var displayName: String {
        switch self {
        case .none:     return "None"
        case .reports:  return "Mark Up"
        case .pages:    return "Pages"
        case .manager:  return "PM"
        case .align:    return "Align"
        case .clear:    return "Clear"
        }
    }

    /// SF Symbol for quick visual identification.
    var iconName: String {
        switch self {
        case .none:     return "circle"
        case .reports:  return "doc.on.doc"
        case .pages:    return "square.3.stack.3d"
        case .manager:  return "person.3"
        case .align:    return "mappin.and.ellipse"
        case .clear:    return "eye"
        }
    }

    /// Primary tint color used in the circular icon.
    var tint: Color {
        switch self {
        case .none:     return .gray
        case .reports:  return .teal
        case .pages:    return .blue
        case .manager:  return .purple
        case .align:    return .orange
        case .clear:    return .gray
        }
    }
}

/// A floating action button that expands into a radial menu letting the user pick an interaction mode.
/// This view is UI-only; it exposes the selected mode via binding so the parent feature controls behavior.
public struct ModeToggleButton: View {
    // Access to the Project Details context (blueprints & switching helper)
    @EnvironmentObject private var detailsViewModel: ProjectDetailsViewModel
    @EnvironmentObject private var projectDetailsMapChrome: ProjectDetailsMapChromeBridge
    @Binding var activeMode: ProjectInteractionMode
    @Binding var isExpanded: Bool
    /// When false, the primary circular FAB is omitted (e.g. map bottom row provides the control).
    var showsMainFAB: Bool

    /// Quick layer thumbnails + hover id live on `projectDetailsMapChrome` so the map bar FAB can drive the same UI.

    public init(activeMode: Binding<ProjectInteractionMode>, isExpanded: Binding<Bool>, showsMainFAB: Bool = true) {
        _activeMode = activeMode
        _isExpanded = isExpanded
        self.showsMainFAB = showsMainFAB
    }

    private var quickSwitcherHoveredBinding: Binding<Blueprint?> {
        Binding(
            get: {
                guard let id = projectDetailsMapChrome.quickSwitcherHoveredBlueprintId else { return nil }
                return detailsViewModel.blueprints.first { $0.id == id }
            },
            set: { newVal in
                projectDetailsMapChrome.quickSwitcherHoveredBlueprintId = newVal?.id
            }
        )
    }

    public var body: some View {
        GeometryReader { proxy in
            ZStack {
                // Blur overlay when expanded (tap to dismiss)
                if isExpanded {
                    Rectangle()
                        .fill(.ultraThinMaterial)
                        .ignoresSafeArea()
                        .transition(.opacity)
                        .onTapGesture {
                            withAnimation { isExpanded = false }
                            projectDetailsMapChrome.clearQuickLayerSwitcherState()
                        }
                }

                // Button stack (slides in/out from bottom-right)
                VStack {
                    Spacer()
                    HStack {
                        Spacer()
                        VStack(alignment: .trailing, spacing: 14) {
                            // Quick layer picker (appears on long-press)
                            if projectDetailsMapChrome.isQuickLayerSwitcherActive {
                                // Show only layers from the same phase as the current layer (or unassigned)
                                let currentPhaseId = detailsViewModel.currentBlueprint?.phaseId
                                let samePhaseLayers = detailsViewModel.blueprints.filter { $0.phaseId == currentPhaseId }
                                QuickLayerPicker(
                                    blueprints: samePhaseLayers,
                                    hovered: quickSwitcherHoveredBinding,
                                    onSelection: { selected in
                                        projectDetailsMapChrome.quickLayerSwitchCompleteFromPicker(selecting: selected)
                                    }
                                )
                                .transition(.move(edge: .bottom).combined(with: .opacity))
                            }

                            if isExpanded {
                                ForEach(ProjectInteractionMode.allCases.filter { $0 != .clear && $0 != .none && $0 != .align }, id: \.id) { mode in
                                    let isCurrent = mode == activeMode
                                    let anyModeActive = activeMode != .none
                                    ActionMenuButton(title: mode.displayName,
                                                     systemImage: mode.iconName,
                                                     color: mode.tint,
                                                     isActive: isCurrent,
                                                     anyModeActive: anyModeActive) {
                                        withAnimation {
                                            if isCurrent {
                                                // Toggle off → return to no-mode
                                                activeMode = .none
                                            } else {
                                                // Activate the selected mode
                                                activeMode = mode
                                            }
                                            // Collapse the menu in either case
                                            isExpanded = false
                                        }
                                    }
                                }
                                // --- New Clear/Show toggle button ---
                                ClearShowToggleButton(activeMode: $activeMode, isExpanded: $isExpanded)
                            }

                            // Main FAB — plus icon (hidden when map query row owns the affordance)
                            if showsMainFAB {
                            Button {
                                withAnimation { isExpanded.toggle() }
                            } label: {
                                ZStack {
                                    Circle()
                                        .fill(Color.accentColor)
                                        .frame(width: 56, height: 56)
                                        .shadow(color: .black.opacity(0.25), radius: 8, x: 0, y: 4)
                                        .scaleEffect(isExpanded ? 0.01 : 1)
                                        .opacity(isExpanded ? 0 : 1)
                                    Image(systemName: "plus")
                                        .font(.system(size: 22, weight: .bold))
                                        .foregroundColor(.white)
                                        .scaleEffect(isExpanded ? 0.01 : 1)
                                        .opacity(isExpanded ? 0 : 1)
                                }
                            }
                            .buttonStyle(.plain)
                            .projectDetailsQuickLayerFABGestures(projectDetailsMapChrome)
                            }
                        }
                        .padding(.trailing, 20)
                        .padding(.bottom, 14) // match button spacing for bottom padding
                    }
                }
                // (Clear toggle removed – modes are now selected solely via radial menu)
            }
        }
    }

    // MARK: - Quick Layer Picker (nested helper view)
    private struct QuickLayerPicker: View {
        let blueprints: [Blueprint]
        @Binding var hovered: Blueprint?
        let onSelection: (Blueprint?) -> Void

        // Layout constants
        private let thumbSize: CGFloat = 64
        private let spacing: CGFloat = 12

        var body: some View {
            VStack(spacing: spacing) {
                ForEach(Array(blueprints.enumerated()), id: \.element.id) { _, bp in
                    QuickBlueprintThumb(
                        blueprint: bp,
                        isHovered: hovered?.id == bp.id,
                        size: thumbSize
                    )
                }
            }
            .padding(.bottom, thumbSize) // include area under list so initial touch counts
            .contentShape(Rectangle())
            // Drag detection across the whole stack
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        // Convert drag location to nearest index, clamped to valid range
                        var idx = Int(round(value.location.y / (thumbSize + spacing)))
                        idx = max(0, min(idx, blueprints.count - 1))
                        let candidate = blueprints[idx]
                        if hovered?.id != candidate.id {
                            QuickLayerPickerSelectionFeedback.shared.tick()
                            withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                                hovered = candidate
                            }
                        }
                    }
                    .onEnded { _ in
                        onSelection(hovered)
                    }
            )
        }
    }

    // MARK: - Thumbnail helper
    private struct QuickBlueprintThumb: View {
        let blueprint: Blueprint
        let isHovered: Bool
        let size: CGFloat

        @State private var thumbnail: Image? = nil
        @State private var isLoading = false
        private let blueprintService = BlueprintService()

        var body: some View {
            ZStack(alignment: .bottomLeading) {
                // Thumbnail
                if let thumb = thumbnail {
                    thumb.resizable().scaledToFill()
                } else if isLoading {
                    ProgressView().scaleEffect(0.8)
                } else {
                    Color(.secondarySystemBackground)
                        .overlay(
                            Image(systemName: "photo")
                                .font(.system(size: 18))
                                .foregroundColor(.secondary)
                        )
                }

                // Title overlay similar to PagesCard
                HStack {
                    Text(blueprint.displayName)
                        .font(.caption2)
                        .fontWeight(.semibold)
                        .foregroundColor(.white)
                        .lineLimit(1)
                        .shadow(color: .black.opacity(0.25), radius: 1, x: 0, y: 1)
                    Spacer(minLength: 4)
                }
                .padding(.horizontal, 6)
                .padding(.vertical, 4)
                .background(
                    LinearGradient(colors: [Color.black.opacity(0), Color.black.opacity(0.7)], startPoint: .top, endPoint: .bottom)
                )
            }
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(isHovered ? Color.accentColor : .clear, lineWidth: 3)
            )
            .scaleEffect(isHovered ? 1.15 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: isHovered)
            .shadow(color: .black.opacity(isHovered ? 0.25 : 0.08), radius: isHovered ? 6 : 3, x: 0, y: 2)
            .task { await loadThumbnail() }
        }

        private func loadThumbnail() async {
            guard thumbnail == nil, !isLoading else { return }
            isLoading = true
            defer { isLoading = false }
            do {
                let url = try await blueprintService.getCachedFileURL(for: blueprint)
                if blueprint.isPDF {
                    if let doc = PDFDocument(url: url), let page = doc.page(at: 0) {
                        let img = page.thumbnail(of: CGSize(width: 256, height: 256), for: .cropBox)
                        await MainActor.run { thumbnail = Image(uiImage: img) }
                    }
                } else {
                    let data: Data
                    if url.isFileURL {
                        data = try Data(contentsOf: url)
                    } else {
                        let (remoteData, _) = try await URLSession.shared.data(from: url)
                        data = remoteData
                    }
                    if let ui = UIImage(data: data) {
                        await MainActor.run { thumbnail = Image(uiImage: ui) }
                    }
                }
            } catch {
                // Silently fail – placeholder already displayed
            }
        }
    }
}

// MARK: - Helper button identical to old ActionMenuButton
private struct ActionMenuButton: View {
    let title: String
    let systemImage: String
    let color: Color
    var isActive: Bool = false
    var anyModeActive: Bool = false // New: is any mode active?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack(alignment: .topTrailing) {
                HStack(spacing: 12) {
                    Text(title)
                        .font(.headline)
                        .foregroundColor(.primary)
                    ZStack {
                        Circle()
                            .fill((!anyModeActive || isActive) ? color : color.opacity(0.4)) // New logic
                            .frame(width: 40, height: 40) // Constant size
                        Image(systemName: systemImage)
                            .foregroundColor(.white)
                            .font(.system(size: 17, weight: .bold))
                    }
                }
                .padding(.vertical, 8)
                .padding(.horizontal, 12)
                .background(.regularMaterial)
                .clipShape(Capsule())
                .shadow(color: .black.opacity(0.1), radius: 3, x: 0, y: 2)
                if isActive {
                    Image(systemName: "checkmark.circle.fill")
                        .resizable()
                        .frame(width: 20, height: 20)
                        .foregroundColor(.blue)
                        .background(Color.white.opacity(0.8).clipShape(Circle()))
                        .offset(x: 2, y: -2) // Moved slightly down and left for overlap
                        .zIndex(1)
                }
            }
        }
        .buttonStyle(.plain)
        .transition(.move(edge: .trailing).combined(with: .opacity))
    }
}

// ClearModeToggle removed – dark/light mode already supported via system materials

// MARK: - Preview
struct ModeToggleButton_Previews: PreviewProvider {
    struct Demo: View {
        @StateObject private var vm = ProjectDetailsViewModel(project: Project(name: "Preview"), modeManager: ModeManager())
        @State private var expanded: Bool = false
        var body: some View {
            ZStack {
                Color(.systemBackground)
                Text("Active mode: \(vm.modeManager.activeMode.displayName)")
                ModeToggleButton(
                    activeMode: Binding(
                        get: { vm.modeManager.activeMode },
                        set: { vm.modeManager.activeMode = $0 }
                    ),
                    isExpanded: $expanded
                )
                .environmentObject(vm)
                .environmentObject(ProjectDetailsMapChromeBridge.inactive)
            }
            .ignoresSafeArea()
        }
    }
    static var previews: some View {
        Demo()
            .preferredColorScheme(.light)
        Demo()
            .preferredColorScheme(.dark)
    }
}

// --- Update ClearShowToggleButton to accept isExpanded as a Binding ---
private struct ClearShowToggleButton: View {
    @Binding var activeMode: ProjectInteractionMode
    @Binding var isExpanded: Bool
    @State private var previousMode: ProjectInteractionMode? = nil
    var body: some View {
        let isClearMode = activeMode == .clear
        let title = isClearMode ? "Show" : "Clear"
        let icon = "eye"
        let color: Color = .gray
        ActionMenuButton(title: title, systemImage: icon, color: color, isActive: isClearMode, anyModeActive: activeMode != .none) {
            withAnimation {
                if isClearMode {
                    activeMode = previousMode ?? .none
                    // Dismiss menu when returning from clear mode
                    isExpanded = false
                } else {
                    previousMode = activeMode
                    activeMode = .clear
                    // Dismiss the menu after activating clear mode
                    isExpanded = false
                }
            }
        }
    }
} 