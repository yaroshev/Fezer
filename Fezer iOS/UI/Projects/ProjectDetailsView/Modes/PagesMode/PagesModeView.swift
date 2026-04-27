import SwiftUI
import UniformTypeIdentifiers

struct PagesModeView: View {
    @EnvironmentObject var viewModel: ProjectDetailsViewModel
    @State private var showAddSheet = false
    @State private var selectedPhase: ProjectPhase? = nil
    @State private var showAllPhases: Bool = false
    @State private var showingCreatePhase = false
    @State private var editingPhase: ProjectPhase? = nil
    @State private var phasePendingDelete: ProjectPhase? = nil
    @State private var showUnassignedLabelSheet = false
    @State private var draftUnassignedLabel = ""

    var body: some View {
        ZStack(alignment: .trailing) {
            // Background overlay that only covers the left side (outside the content)
            HStack(spacing: 0) {
                Rectangle()
                    .fill(.thinMaterial)
                    .opacity(0.6)
                    .onTapGesture {
                        withAnimation(.spring(response: 0.6, dampingFraction: 0.8)) {
                            close()
                        }
                    }
                    .transition(.opacity)
                
                // Content area - no overlay
                Color.clear
                    .frame(maxWidth: .infinity)
            }
            .ignoresSafeArea()

            // Full-width content
            VStack(spacing: 0) {
                if showAllPhases {
                    // All Phases view
                    AllPhasesView(
                        addAction: openAddSheet,
                        onBack: { 
                            withAnimation(.spring(response: 0.6, dampingFraction: 0.8)) {
                                showAllPhases = false
                            }
                        }
                    )
                    .environmentObject(viewModel)
                    .transition(.asymmetric(
                        insertion: .move(edge: .trailing).combined(with: .opacity),
                        removal: .move(edge: .leading).combined(with: .opacity)
                    ))
                } else {
                    // Single phase view with inline header
                    VStack(spacing: 0) {
                        // Header with back button, title, and add button - inline layout
                        HStack {
                            Button(action: close) {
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
                            
                            Text("Pages")
                                .font(.headline)
                                .fontWeight(.semibold)
                                .foregroundColor(.primary)
                            
                            Spacer()
                            
                            Button(action: {
                                withAnimation(.spring(response: 0.6, dampingFraction: 0.8)) {
                                    showAllPhases = true
                                }
                            }) {
                                HStack(spacing: 6) {
                                    Image(systemName: "square.stack.3d.up")
                                        .font(.system(size: 16, weight: .medium))
                                        .foregroundColor(.accentColor)
                                    Text("All Phases")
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
                        
                        // Phase selector without the header (since we moved it inline)
                        if !viewModel.phases.isEmpty {
                            ProjectPhaseSwitcherBar(
                                phases: viewModel.phases,
                                selectedPhase: Binding(
                                    get: { selectedPhase },
                                    set: { newPhase in
                                        selectedPhase = newPhase
                                        viewModel.selectedPhase = newPhase
                                        Task { try? await viewModel.refreshBlueprints(phaseId: newPhase?.id) }
                                    }
                                ),
                                onAddPhase: { showingCreatePhase = true },
                                onEditPhase: { editingPhase = $0 },
                                onDeletePhase: { phasePendingDelete = $0 },
                                unassignedTitle: viewModel.project.displayUnassignedPhaseTitle,
                                onEditUnassigned: {
                                    draftUnassignedLabel = viewModel.project.unassignedPhaseLabel ?? ""
                                    showUnassignedLabelSheet = true
                                }
                            )
                            .background(Color.clear)
                            .padding(.bottom, 12)
                        }
                        
                        PagesGrid(addAction: openAddSheet, selectedPhase: selectedPhase)
                            .environmentObject(viewModel)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(.systemBackground))
            .transition(.move(edge: .trailing))
            .animation(.spring(response: 0.6, dampingFraction: 0.8), value: showAllPhases)
        }

        .onAppear {
            // Initialize with the phase that contains the current blueprint
            if selectedPhase == nil && !viewModel.phases.isEmpty {
                if let currentBlueprint = viewModel.currentBlueprint,
                   let currentPhase = viewModel.phases.first(where: { $0.id == currentBlueprint.phaseId }) {
                    // Set to the phase that contains the current file
                    selectedPhase = currentPhase
                    viewModel.selectedPhase = currentPhase
                } else {
                    // Fallback to first phase
                    selectedPhase = viewModel.phases.first
                    viewModel.selectedPhase = selectedPhase
                }
                
                // Refresh blueprints for the selected phase
                Task { try? await viewModel.refreshBlueprints(phaseId: selectedPhase?.id) }
            }
        }
        .sheet(isPresented: $showAddSheet, onDismiss: {
            Task { try? await viewModel.refreshBlueprints(phaseId: selectedPhase?.id) }
        }) {
            AddBlueprintSheet(
                project: viewModel.project,
                blueprintService: viewModel.blueprintServiceAccess,
                currentPhase: selectedPhase
            )
        }
        .sheet(isPresented: $viewModel.isShowingGallery) {
            RevisionGalleryView()
                .environmentObject(viewModel)
        }
        .sheet(isPresented: $showingCreatePhase, onDismiss: {
            Task { await viewModel.refreshPhasesAfterMutation(blueprintPhaseId: selectedPhase?.id) }
        }) {
            NewPhaseSheet(project: viewModel.project, mode: .create)
        }
        .sheet(item: $editingPhase, onDismiss: {
            Task { await viewModel.refreshPhasesAfterMutation(blueprintPhaseId: selectedPhase?.id) }
        }) { phase in
            NewPhaseSheet(project: viewModel.project, mode: .edit(phase))
        }
        .confirmationDialog(
            "Delete phase?",
            isPresented: Binding(
                get: { phasePendingDelete != nil },
                set: { if !$0 { phasePendingDelete = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive) {
                guard let phase = phasePendingDelete else { return }
                phasePendingDelete = nil
                Task {
                    await viewModel.deletePhase(phase)
                    await MainActor.run {
                        selectedPhase = viewModel.selectedPhase
                    }
                }
            }
            Button("Cancel", role: .cancel) {
                phasePendingDelete = nil
            }
        } message: {
            if let name = phasePendingDelete?.name {
                Text("“\(name)” will be removed. Drawings stay on the project and can be moved to another phase.")
            }
        }
        .sheet(isPresented: $showUnassignedLabelSheet) {
            NavigationStack {
                Form {
                    Section {
                        TextField("Unassigned", text: $draftUnassignedLabel, prompt: Text("Unassigned"))
                    } footer: {
                        Text("Label for drawings without a phase. Leave empty to use the default.")
                    }
                }
                .navigationTitle("Unassigned bucket")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { showUnassignedLabelSheet = false }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save") {
                            Task {
                                await viewModel.saveUnassignedPhaseLabel(draftUnassignedLabel)
                                showUnassignedLabelSheet = false
                            }
                        }
                    }
                }
            }
        }
    }

    private func openAddSheet() {
        showAddSheet = true
    }

    private func close() {
        withAnimation(.spring(response: 0.6, dampingFraction: 0.8)) {
            viewModel.modeManager.activeMode = .none
        }
    }
} 