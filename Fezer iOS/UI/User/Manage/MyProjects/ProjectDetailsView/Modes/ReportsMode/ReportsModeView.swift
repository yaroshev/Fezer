import SwiftUI
import PDFKit

/// Primary overlay for Reports interaction mode. Currently contains placeholder UI components that will be fleshed out in subsequent iterations.
public struct ReportsModeView: View {
    // Project context – used by sheets and child views
    @EnvironmentObject private var detailsViewModel: ProjectDetailsViewModel
    @StateObject private var viewModel = ReportsModeViewModel()
    @ObservedObject private var draftManager = DraftManager.shared
    @State private var showPageThumbnails: Bool = false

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
                            Button(action: { showPageThumbnails.toggle() }) {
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
            // Page thumbnails drop-down
            .overlay(alignment: .topTrailing) {
                if showPageThumbnails,
                   let draft = draftManager.currentDraft {
                    VStack(spacing: 8) {
                            Divider().opacity(0)
                            ForEach(draft.pageIds, id: \.self) { pid in
                                if let bp = detailsViewModel.blueprints.first(where: { $0.id == pid }) {
                                    PageThumbnailMini(blueprint: bp)
                                        .onTapGesture {
                                            NotificationCenter.default.post(name: NotificationNames.blueprintPageChanged, object: nil, userInfo: ["pageId": pid])
                                            showPageThumbnails = false
                                        }
                                }
                            }
                        }
                    .padding(4)
                    .offset(x: -16, y: 80) // positions under the button
                }
            }

            // Draft badge menu (left edge)
            .overlay(alignment: .topLeading) {
                if viewModel.isMarkUpModeActive, let current = draftManager.currentDraft {
                    Menu {
                        ForEach(LocalDraftStore.shared.drafts(for: detailsViewModel.project.id)) { draft in
                            Button("\(draft.title) (\(draft.type.displayName))") {
                                DraftManager.shared.currentDraft = draft
                                NotificationCenter.default.post(name: NotificationNames.draftReloaded, object: nil)
                                if let first = draft.pageIds.first {
                                    NotificationCenter.default.post(name: NotificationNames.blueprintPageChanged, object: nil, userInfo: ["pageId": first])
                                }
                            }
                        }
                    } label: {
                        Text("\(current.title) (\(current.type.displayName))")
                            .font(.caption2)
                            .foregroundColor(.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color.accentColor.opacity(0.8), in: Capsule())
                    }
                    .padding(.leading, 16)
                    .padding(.top, 56)
                }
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

// Mini page thumbnail used in drop-down menu
private struct PageThumbnailMini: View {
    let blueprint: Blueprint
    @State private var thumbnail: Image? = nil
    @State private var isLoading = false
    private let blueprintService = BlueprintService()

    var body: some View {
        VStack(spacing: 4) {
            thumbnailView
                .frame(width: 72, height: 56)
                .clipShape(RoundedRectangle(cornerRadius: 6))
            Text(blueprint.name)
                .font(.caption2)
                .foregroundColor(.primary)
                .lineLimit(1)
                .multilineTextAlignment(.center)
        }
        .frame(width: 80)
        .padding(6)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .shadow(color: .black.opacity(0.12), radius: 1, x: 0, y: 1)
        .task { await loadThumbnail() }
    }

    @ViewBuilder
    private var thumbnailView: some View {
        if let img = thumbnail {
            img.resizable().scaledToFill()
        } else if isLoading {
            ZStack {
                Color(.secondarySystemBackground)
                ProgressView().scaleEffect(0.6)
            }
        } else {
            Color(.secondarySystemBackground)
        }
    }

    private func loadThumbnail() async {
        guard thumbnail == nil, !isLoading else { return }
        isLoading = true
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
        } catch {}
        isLoading = false
    }
}
