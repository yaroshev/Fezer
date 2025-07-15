import SwiftUI
import UniformTypeIdentifiers

struct PagesModeView: View {
    @EnvironmentObject var viewModel: ProjectDetailsViewModel
    @GestureState private var dragOffset: CGFloat = 0
    @State private var showAddSheet = false
    @State private var localDragOffset: CGFloat = 0 // for immediate reset
    private let sidebarWidth: CGFloat = 148

    // Shared drag gesture to dismiss
    private var dismissDrag: some Gesture {
        DragGesture()
            .updating($dragOffset) { value, state, _ in
                state = value.translation.width > 0 ? value.translation.width : 0
            }
            .onEnded { value in
                if value.translation.width > 80 {
                    close()
                } else {
                    // Reset drag offset if not dismissed
                    localDragOffset = 0
                }
            }
    }

    var body: some View {
        ZStack(alignment: .trailing) {
            // Less blurry, lighter overlay – also reacts to swipe
            Rectangle()
                .fill(.thinMaterial)
                .opacity(0.6)
                .ignoresSafeArea()
                .onTapGesture { close() }
                .gesture(dismissDrag)
                .transition(.opacity)
                .animation(.easeInOut(duration: 0.35), value: viewModel.modeManager.activeMode)

            VStack(spacing: 0) {
                PagesGrid(addAction: openAddSheet)
                    .environmentObject(viewModel)
                    .padding(.top, 24)
            }
            .frame(width: sidebarWidth)
            .background(Color.clear)
            .offset(x: max(0, dragOffset + localDragOffset))
            .gesture(dismissDrag)
            .transition(.opacity)
            .animation(.easeInOut(duration: 0.35), value: viewModel.modeManager.activeMode)
        }
        .onChange(of: viewModel.modeManager.activeMode) { _ in
            // Reset drag offset when mode changes
            localDragOffset = 0
        }
        .sheet(isPresented: $showAddSheet, onDismiss: {
            Task { try? await viewModel.refreshBlueprints(phaseId: viewModel.phases.first?.id) }
        }) {
            AddBlueprintSheet(
                project: viewModel.project,
                blueprintService: viewModel.blueprintServiceAccess,
                currentPhase: viewModel.phases.first
            )
        }
        .sheet(isPresented: $viewModel.isShowingGallery) {
            RevisionGalleryView()
                .environmentObject(viewModel)
        }
    }

    private func openAddSheet() {
        showAddSheet = true
    }

    private func close() {
        withAnimation {
            viewModel.modeManager.activeMode = .markup
            localDragOffset = 0
        }
    }
} 