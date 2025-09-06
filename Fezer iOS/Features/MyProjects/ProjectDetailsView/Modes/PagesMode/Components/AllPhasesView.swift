import SwiftUI

struct AllPhasesView: View {
    @EnvironmentObject var viewModel: ProjectDetailsViewModel
    let addAction: () -> Void
    let onBack: () -> Void
    private let cardWidth: CGFloat = 120
    private let cardHeight: CGFloat = 80
    private let spacing: CGFloat = 16
    private let columnSpacing: CGFloat = 24
    
    @State private var showingMoveSheet = false
    @State private var blueprintToMove: Blueprint? = nil
    @State private var showingAddSheet = false
    @State private var selectedPhaseForAdd: ProjectPhase? = nil
    @State private var allBlueprints: [Blueprint] = []

    var body: some View {
        VStack(spacing: 0) {
            // Header with back button, title, and add button
            HStack {
                Button(action: onBack) {
                    HStack(spacing: 6) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 16, weight: .medium))
                            .foregroundColor(.accentColor)
                        Text("Back")
                            .font(.subheadline)
                            .fontWeight(.medium)
                            .foregroundColor(.accentColor)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(
                        RoundedRectangle(cornerRadius: 8)
                            .fill(Color.accentColor.opacity(0.1))
                    )
                }
                .buttonStyle(.plain)
                
                Spacer()
                
                Text("All Phases")
                    .font(.headline)
                    .fontWeight(.semibold)
                    .foregroundColor(.primary)
                
                Spacer()
                
                // Top add button
                Button(action: {
                    selectedPhaseForAdd = nil
                    showingAddSheet = true
                }) {
                    HStack(spacing: 6) {
                        Image(systemName: "plus.circle.fill")
                            .font(.system(size: 16, weight: .medium))
                            .foregroundColor(.accentColor)
                        Text("Add")
                            .font(.subheadline)
                            .fontWeight(.medium)
                            .foregroundColor(.accentColor)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(
                        RoundedRectangle(cornerRadius: 8)
                            .fill(Color.accentColor.opacity(0.1))
                    )
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
            
            Divider()
            
            // Horizontal scrolling phase columns
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: columnSpacing) {
                    // Unassigned phase column - show pages with no phase assigned
                    PhaseColumn(
                        title: "Unassigned",
                        blueprints: allBlueprints.filter { $0.phaseId == nil },
                        cardWidth: cardWidth,
                        onPageTap: { blueprint in
                            withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) {
                                viewModel.switchToLayer(blueprint)
                            }
                            // Set mode to none after selecting a page
                            withAnimation { viewModel.modeManager.activeMode = .none }
                        },
                        onPageLongPress: { blueprint in
                            viewModel.presentRevisionGallery(for: blueprint)
                        },
                        onPageMove: { blueprint in
                            blueprintToMove = blueprint
                            showingMoveSheet = true
                        },
                        onAddPage: {
                            selectedPhaseForAdd = nil
                            showingAddSheet = true
                        }
                    )
                    .transition(.asymmetric(
                        insertion: .move(edge: .leading).combined(with: .opacity),
                        removal: .move(edge: .trailing).combined(with: .opacity)
                    ))
                    
                    // Individual phase columns
                    ForEach(Array(viewModel.phases.enumerated()), id: \.element.id) { index, phase in
                        PhaseColumn(
                            title: phase.name,
                            blueprints: allBlueprints.filter { $0.phaseId == phase.id },
                            cardWidth: cardWidth,
                            onPageTap: { blueprint in
                                withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) {
                                    viewModel.switchToLayer(blueprint)
                                }
                                // Set mode to none after selecting a page
                                withAnimation { viewModel.modeManager.activeMode = .none }
                            },
                            onPageLongPress: { blueprint in
                                viewModel.presentRevisionGallery(for: blueprint)
                            },
                            onPageMove: { blueprint in
                                blueprintToMove = blueprint
                                showingMoveSheet = true
                            },
                            onAddPage: {
                                selectedPhaseForAdd = phase
                                showingAddSheet = true
                            }
                        )
                        .transition(.asymmetric(
                            insertion: .move(edge: .leading).combined(with: .opacity),
                            removal: .move(edge: .trailing).combined(with: .opacity)
                        ))
                        .animation(.spring(response: 0.6, dampingFraction: 0.8).delay(Double(index) * 0.1), value: allBlueprints.count)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 24)
            }
        }
        .task {
            // Load all blueprints for all phases when entering this view
            await loadAllBlueprints()
        }
        .sheet(isPresented: $showingMoveSheet) {
            if let blueprint = blueprintToMove {
                MovePageSheet(blueprint: blueprint)
                    .environmentObject(viewModel)
            }
        }
        .sheet(isPresented: $showingAddSheet, onDismiss: {
            // Refresh all blueprints after adding
            Task { await loadAllBlueprints() }
        }) {
            AddBlueprintSheet(
                project: viewModel.project,
                blueprintService: viewModel.blueprintServiceAccess,
                currentPhase: selectedPhaseForAdd
            )
        }
    }
    
    private func loadAllBlueprints() async {
        do {
            // Load all blueprints without phase filtering
            let blueprints = try await ProjectDetailsPort.IN.fetchBlueprints(
                projectId: viewModel.project.id,
                phaseId: nil,
                showUnassigned: false
            )
            await MainActor.run {
                self.allBlueprints = blueprints.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
            }
        } catch {
            print("Error loading all blueprints: \(error)")
        }
    }
}

struct PhaseColumn: View {
    let title: String
    let blueprints: [Blueprint]
    let cardWidth: CGFloat
    let onPageTap: (Blueprint) -> Void
    let onPageLongPress: (Blueprint) -> Void
    let onPageMove: (Blueprint) -> Void
    let onAddPage: () -> Void
    
    @EnvironmentObject var viewModel: ProjectDetailsViewModel
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Phase header
            VStack(alignment: .leading, spacing: 8) {
                Text(title)
                    .font(.headline)
                    .fontWeight(.semibold)
                    .foregroundColor(.primary)
                
                Text("\(blueprints.count) page\(blueprints.count == 1 ? "" : "s")")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .padding(.horizontal, 8)
            
            // Pages in this phase
            ScrollView(.vertical, showsIndicators: false) {
                LazyVStack(spacing: 12) {
                    ForEach(blueprints) { blueprint in
                        let displayModel = PagesDisplayModel(
                            id: blueprint.id,
                            blueprint: blueprint,
                            isSelected: viewModel.currentBlueprint?.id == blueprint.id
                        )
                        
                        PagesCard(
                            model: displayModel,
                            cardWidth: cardWidth
                        ) {
                            onPageTap(blueprint)
                        } longPressAction: {
                            onPageLongPress(blueprint)
                        } onMove: {
                            onPageMove(blueprint)
                        }
                    }
                    
                    // Add page button for this phase - twice as tall
                    AddPageButtonForPhase(
                        width: cardWidth,
                        action: onAddPage
                    )
                }
            }
            .frame(maxHeight: 600) // Limit height for better UX
        }
        .frame(width: cardWidth + 16) // Account for padding
    }
}

struct AddPageButtonForPhase: View {
    let width: CGFloat
    let action: () -> Void

    var body: some View {
        Button(action: {
            action()
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        }) {
            HStack(spacing: 8) {
                Image(systemName: "plus.circle.fill")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(.accentColor)
                Text("Add")
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(.primary)
            }
            .frame(width: width, height: 40)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color(.secondarySystemBackground))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(Color.accentColor.opacity(0.2), lineWidth: 1)
                    )
            )
        }
        .buttonStyle(.plain)
    }
} 