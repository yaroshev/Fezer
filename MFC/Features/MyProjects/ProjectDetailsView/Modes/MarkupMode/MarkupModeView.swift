import SwiftUI

/// Overlay view for the **Markup** interaction mode.
///
/// Responsibilities:
/// 1. Provide entry points for creating **Task Pins** and **Progress Reports**.
/// 2. Handle the user flow for task-pin placement (tap-to-place → present `CreateTaskSheet`).
/// 3. Present the `CreateReportSheet` when requested.
///
/// The implementation purposefully keeps all UI & state local to the mode so it can
/// evolve independently without polluting the main `ProjectDetailsView`.
public struct MarkupModeView: View {
    // MARK: – Dependencies
    @EnvironmentObject private var detailsViewModel: ProjectDetailsViewModel

    // MARK: – Pin placement state
    @State private var isPlacingPin = false            // True while the user is selecting a location
    @State private var pendingPinLocation: CGPoint?    // Normalised (0…1) location tapped by the user

    // MARK: – Sheet presentation
    @State private var showingCreateTaskSheet = false
    
    // MARK: – Tab state
    @State private var selectedTab: MarkupTab = .tasks

    // MARK: – View
    public init() {}

    public var body: some View {
        if detailsViewModel.modeManager.activeMode == .markup {
            GeometryReader { proxy in
                ZStack {
                    // Content based on selected tab
                    switch selectedTab {
                    case .tasks:
                        // Task pin placement mode
                        if isPlacingPin {
                            Color.clear
                                .contentShape(Rectangle())
                                .ignoresSafeArea()
                                .gesture(
                                    DragGesture(minimumDistance: 0, coordinateSpace: .local)
                                        .onEnded { value in
                                            guard isPlacingPin else { return }
                                            let location = value.location
                                            pendingPinLocation = CGPoint(x: location.x / proxy.size.width,
                                                                        y: location.y / proxy.size.height)
                                            showingCreateTaskSheet = true
                                            isPlacingPin = false
                                        }
                                )
                        }

                        // Helper text while placing a pin
                        if isPlacingPin {
                            Text("Tap blueprint to place task pin")
                                .font(.callout.weight(.medium))
                                .padding(12)
                                .background(.regularMaterial, in: Capsule())
                                .padding(.bottom, 40)
                                .transition(.opacity)
                        }
                        
                    case .reports:
                        // Report mode with markup tools
                        ReportModeView()
                            .transition(.opacity)
                    }

                    // Elegant tab bar at the top
                    VStack {
                        if !detailsViewModel.blueprints.isEmpty {
                            HStack {
                                Spacer()
                                tabBar
                                Spacer()
                            }
                            .padding(.top, 60) // Position below the header
                            .padding(.horizontal, 20)
                        }
                        Spacer()
                    }
                    .allowsHitTesting(!isPlacingPin && !showingCreateTaskSheet)
                }
                .animation(.spring(response: 0.35, dampingFraction: 0.85), value: isPlacingPin)
                .animation(.spring(response: 0.35, dampingFraction: 0.85), value: showingCreateTaskSheet)
                .sheet(isPresented: $showingCreateTaskSheet) {
                    CreateTaskSheet(
                        blueprint: detailsViewModel.currentBlueprint,
                        pinLocation: pendingPinLocation,
                        project: detailsViewModel.project,
                        onDismiss: { pendingPinLocation = nil },
                        onTaskCreated: {
                            Task {
                                guard let layerId = detailsViewModel.currentBlueprint?.id else { return }
                                await TaskPinManager.shared.refreshTaskPins(for: detailsViewModel.project.id, layerId: layerId)
                            }
                        }
                    )
                }

            }
        }
    }

    // MARK: – Subviews
    private var tabBar: some View {
        HStack(spacing: 0) {
            ForEach(MarkupTab.allCases, id: \.self) { tab in
                Button(action: {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        selectedTab = tab
                    }
                    
                    // Trigger appropriate action based on tab
                    switch tab {
                    case .tasks:
                        if !showingCreateTaskSheet {
                            isPlacingPin = true
                        }
                    case .reports:
                        // Report mode is handled by the tab selection itself
                        break
                    }
                }) {
                    Text(tab.title)
                        .font(.system(size: 16, weight: .medium))
                        .foregroundColor(selectedTab == tab ? .white : .primary)
                        .padding(.vertical, 8)
                        .padding(.horizontal, 20)
                        .background(
                            RoundedRectangle(cornerRadius: 8)
                                .fill(selectedTab == tab ? Color.accentColor : Color.clear)
                        )
                }
                .buttonStyle(.plain)
                .disabled(showingCreateTaskSheet)
            }
        }
        .padding(4)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color(.systemBackground).opacity(0.92))
                .shadow(color: .black.opacity(0.08), radius: 4, x: 0, y: 2)
        )
    }

    private func label(icon: String, title: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(.white)
                .frame(width: 28, height: 28)
                .background(Circle().fill(Color.accentColor))
            Text(title)
                .font(.headline)
                .foregroundColor(.primary)
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 16)
        .background(.regularMaterial)
        .clipShape(Capsule())
        .shadow(color: .black.opacity(0.15), radius: 3, x: 0, y: 2)
    }
}

// MARK: - Tab enum
enum MarkupTab: String, CaseIterable {
    case tasks = "tasks"
    case reports = "reports"
    
    var title: String {
        switch self {
        case .tasks: return "Tasks"
        case .reports: return "Reports"
        }
    }
}

// MARK: - Preview removed to avoid dependency on mock data 