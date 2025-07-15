import SwiftUI

/// Represents the high-level interaction modes available on the Project Details screen.
public enum ProjectInteractionMode: String, CaseIterable, Identifiable {
    case none
    case markup
    case pages
    case manager // Project Manager (PM) mode
    case align
    case clear

    public var id: String { rawValue }

    /// Display title shown in the action menu.
    var displayName: String {
        switch self {
        case .none:     return "None"
        case .markup:   return "Markup"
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
        case .markup:   return "pencil"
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
        case .markup:   return .green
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
    @Binding var activeMode: ProjectInteractionMode
    @Binding var isExpanded: Bool

    public init(activeMode: Binding<ProjectInteractionMode>, isExpanded: Binding<Bool>) {
        _activeMode = activeMode
        _isExpanded = isExpanded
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
                        .onTapGesture { withAnimation { isExpanded = false } }
                }

                // Button stack (slides in/out from bottom-right)
                VStack {
                    Spacer()
                    HStack {
                        Spacer()
                        VStack(alignment: .trailing, spacing: 14) {
                            if isExpanded {
                                ForEach(ProjectInteractionMode.allCases.filter { $0 != .clear && $0 != .none }, id: \.id) { mode in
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

                            // Main FAB — plus icon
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
                        }
                        .padding(.trailing, 20)
                        .padding(.bottom, 14) // match button spacing for bottom padding
                    }
                }
                // (Clear toggle removed – modes are now selected solely via radial menu)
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
        @State private var mode: ProjectInteractionMode = .markup
        @State private var expanded: Bool = false
        var body: some View {
            ZStack {
                Color(.systemBackground)
                Text("Active mode: \(mode.displayName)")
                ModeToggleButton(activeMode: $mode, isExpanded: $expanded)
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