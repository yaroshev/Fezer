import SwiftUI

/// Primary overlay for Reports interaction mode. Currently contains placeholder UI components that will be fleshed out in subsequent iterations.
public struct ReportsModeView: View {
    // Project context – used by sheets and child views
    @EnvironmentObject private var detailsViewModel: ProjectDetailsViewModel
    @StateObject private var viewModel = ReportsModeViewModel()

    public init() {}

    public var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .topTrailing) {
                Color.clear // Transparent overlay

                // Canvas overlay where shapes are rendered
                CanvasOverlayContainer(viewModel: viewModel, projectId: detailsViewModel.project.id)
                    .ignoresSafeArea()
                    .allowsHitTesting(viewModel.isMarkUpModeActive) // enable drawing gestures when Mark-Up mode is active
                    .opacity(viewModel.isMarkUpModeActive ? 1 : 0)

                ZStack(alignment: .trailing) {
                    // Semitransparent dynamic container
                    HStack(spacing: 16) {
                        // MARK: - Mark-Up Toggle Button
                        Button(action: viewModel.handleMarkUpTapped) {
                            Image(systemName: "pencil")
                                .font(.system(size: 16, weight: .bold))
                                .foregroundColor(.white)
                                .frame(width: 36, height: 36)
                                .background(viewModel.isMarkUpModeActive ? Color.red : Color.green, in: Circle())
                                .shadow(radius: 4)
                        }
                        if viewModel.isMarkUpModeActive {
                            Button(action: {
                                viewModel.handlePageDraftSwitcherTapped(projectId: detailsViewModel.project.id)
                            }) {
                                Image(systemName: "square.on.square")
                                    .font(.system(size: 16, weight: .bold))
                                    .foregroundColor(.white)
                                    .frame(width: 36, height: 36)
                                    .background(Color.accentColor, in: Circle())
                                    .shadow(radius: 4)
                            }
                            .transition(.scale.combined(with: .opacity))
                        }
                        if viewModel.isMarkUpModeActive {
                            Button(action: viewModel.resetToolbars) {
                                Image(systemName: "arrow.counterclockwise")
                                    .font(.system(size: 16, weight: .bold))
                                    .foregroundColor(.white)
                                    .frame(width: 36, height: 36)
                                    .background(Color.gray, in: Circle())
                                    .shadow(radius: 4)
                            }
                            .transition(.scale.combined(with: .opacity))
                        }
                        Button(action: viewModel.handleCreateNewReportTapped) {
                            Image(systemName: "plus")
                                .font(.system(size: 18, weight: .bold))
                                .foregroundColor(.white)
                                .frame(width: 36, height: 36)
                                .background(Color.cyan, in: Circle())
                                .shadow(radius: 4)
                        }
                    }
                    .padding(.vertical, 6)
                    .padding(.leading, 8)
                    .padding(.trailing, 56) // leave space for menu button overlap
                    .background(
                        BlurView(style: .systemMaterial)
                            .opacity(0.9)
                            .clipShape(Capsule())
                            .shadow(color: Color.black.opacity(0.08), radius: 8, x: 0, y: 4)
                    )
                    .frame(height: 36)
                    // Menu button sits on top, overlapping right edge
                    Menu {
                        Button("New Report") { viewModel.showNewReportSheet = true }
                        Button("Reports") { viewModel.showReportsListSheet = true }
                    } label: {
                        Image(systemName: "line.3.horizontal")
                            .font(.system(size: 20, weight: .bold))
                            .foregroundColor(.white)
                            .frame(width: 56, height: 56)
                            .background(Color.accentColor, in: Circle())
                            .shadow(radius: 4)
                    }
                    .offset(x: 12) // overlap the right tail
                }
                .padding(.top, 56)
                .padding(.trailing, 16)
            }
            // MARK: - Sheets & Overlays
            .sheet(isPresented: $viewModel.showNewReportSheet) {
                CreateNewReportSheet(
                    projectId: detailsViewModel.project.id,
                    repository: LocalDraftStore.shared,
                    onComplete: { _ in
                        viewModel.triggerSuccessToast()
                    }
                )
                .environmentObject(detailsViewModel)
            }
            .overlay(alignment: .center) {
                if viewModel.showSuccessToast {
                    SuccessToast()
                        .transition(.scale.combined(with: .opacity))
                }
            }
            .sheet(isPresented: $viewModel.showReportsListSheet) {
                ReportsListSheet(projectId: detailsViewModel.project.id)
                    .environmentObject(detailsViewModel)
            }
            .sheet(isPresented: $viewModel.showDraftOrPagePicker) {
                DraftOrPagePickerSheet(projectId: detailsViewModel.project.id)
            }

            .sheet(item: $viewModel.activeAnnotation) { annotation in
                AnnotationSheet(annotation: annotation)
            }

            // Drawers – shapes tool bar & controls
            .overlay(alignment: .leading) {
                if viewModel.isMarkUpModeActive {
                    ShapesToolBarView(viewModel: viewModel)
                        .transition(.move(edge: .leading))
                        .environmentObject(detailsViewModel)
                        .padding(.leading, 4)
                        .padding(.top, 56) // aligns with Mark-Up button
                }
            }

            .overlay(alignment: .bottomLeading) {
                if viewModel.isMarkUpModeActive {
                    ShapeControlsToolBarView(reportsVM: viewModel)
                        .frame(maxWidth: geometry.size.width * 0.75, alignment: .leading)
                        .transition(.move(edge: .bottom))
                        .padding(.bottom, 18)
                        .padding(.leading, 12)
                }
            }
        }
    }
} 
