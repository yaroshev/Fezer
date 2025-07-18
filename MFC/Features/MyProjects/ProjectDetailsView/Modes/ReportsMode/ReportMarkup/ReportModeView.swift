import SwiftUI
import PDFKit

/// Root view for the report‐markup workflow.
/// Heavy UI building blocks were moved into companion files to speed up
/// compilation and keep every file well under 300 LOC.
struct ReportModeView: View {
    // MARK: – Dependencies
    @EnvironmentObject var detailsViewModel: ProjectDetailsViewModel
    // All write-operations are channelled through this port to keep a single source of truth.
    @StateObject var reportPort = SupabaseReportPortOUT.shared

    // MARK: – Drafts
    @State var drafts: [ReportDraft] = []
    @State var currentDraftId: UUID? = nil
    @State var showNewDraftSheet = false

    // MARK: – Annotation / drawing state
    @State var selectedReportTool: ReportMarkupTool = .pin
    @State var selectedPDFTool: PDFMarkupTool = .pen
    @State var selectedColor: Color = .blue
    @State var strokeWidth: CGFloat = 2
    @State var selectedOpacity: Double = 1.0
    // Defaults for new shapes when nothing is selected
    @State var defaultColor: Color = .blue
    @State var defaultStrokeWidth: CGFloat = 2

    @State var isDrawingEnabled = false

    @State var reportAnnotations: [ReportAnnotation] = []
    @State var pdfAnnotations: [MarkupAnnotation] = []
    @State var pageDrafts: [UUID: [ReportAnnotation]] = [:]
    @State var currentPageId: UUID? = nil

    // MARK: – Selection / navigation helpers
    @State var selectedBlueprintIds: Set<UUID> = []
    @State var selectedAnnotation: ReportAnnotation?
    @State var annotationEditorTarget: ReportAnnotation?

    // MARK: – Undo / redo
    @State var undoStack: [AnnotationState] = []
    @State var redoStack: [AnnotationState] = []

    // MARK: – UI State
    // Main toolbars shown only after a draft is chosen.
    @State var showToolbars = false
    @State var showDraftReview = false
    @State var showDraftsList = false
    @State var showConfirmationBanner = false

    // NEW: True when user is actively editing a shape via long-press gesture
    @State var isShapeEditMode = false

    // Report type chosen when the user taps "New Draft" row button.
    @State var pendingReportType: ReportType? = nil

    // Editing existing draft
    @State private var editingDraft: ReportDraft? = nil

    // Draft overlay visibility
    @State var showDraftOverlay = true

    // MARK: – Constants
    private let bottomControlsHeight: CGFloat = 0

    // MARK: – Body
    var body: some View {
        GeometryReader { geometry in
            ZStack {
                overlayView
                if showToolbars { toolbarsView(in: geometry) }
                // Removed page picker & floating review button per new requirements
                confirmationBanner

                // Bottom shape toolbar removed – editing handled via top toolbar.

                // Draft selection overlay (slides from bottom)
                if showDraftOverlay {
                    DraftOverlayView(
                        drafts: drafts,
                        onNewDraft: { type in
                            pendingReportType = type
                            showNewDraftSheet = true
                        },
                        onSelectDraft: { draft in
                            selectDraft(draft)
                            showDraftOverlay = false
                            withAnimation { showToolbars = true }
                        },
                        onEditDraft: { draft in
                            editingDraft = draft
                        },
                        onDeleteDraft: { draft in
                            deleteDraft(draft)
                        }
                    )
                    .transition(.move(edge: .bottom))
                    .zIndex(50)
                }

                // Bottom-left info chip when a draft is active
                if !showDraftOverlay, let activeDraft = drafts.first(where: { $0.id == currentDraftId }) {
                    DraftInfoChip(type: activeDraft.type, draftTitle: activeDraft.title)
                        .padding(.leading, 16)
                        .padding(.bottom, 16)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                        .zIndex(20)
                }
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.85), value: isDrawingEnabled)
        .sheet(item: $annotationEditorTarget) { target in
            if let binding = binding(for: target) {
                ReportAnnotationEditorSheet(annotation: binding)
                    .presentationDetents([.large])
                    .presentationDragIndicator(.visible)
            }
        }
        .sheet(item: $editingDraft) { draft in
            EditReportDraftSheet(
                isPresented: Binding(get: { editingDraft != nil }, set: { if !$0 { editingDraft = nil } }),
                draft: draft,
                availablePageIds: detailsViewModel.blueprints.map { $0.id },
                onSave: { updated in
                    updateDraft(updated)
                }
            ).environmentObject(detailsViewModel)
        }
        .sheet(isPresented: $showDraftReview) { draftReviewSheetView }
        .sheet(isPresented: $showNewDraftSheet) {
            NewReportDraftSheet(
                isPresented: $showNewDraftSheet,
                availablePageIds: detailsViewModel.blueprints.map { $0.id },
                onCreate: addDraft
            )
            .environmentObject(detailsViewModel)
        }
        .sheet(isPresented: $showDraftsList) {
            DraftsGroupedSheet(
                isPresented: $showDraftsList,
                drafts: drafts,
                onSelectDraft: { draft in
                    selectDraft(draft)
                    showDraftReview = true
                },
                onNewDraft: { type in
                    pendingReportType = type
                    showNewDraftSheet = true
                }
            )
        }
        .onAppear(perform: handleOnAppear)
        .onChange(of: reportAnnotations, perform: syncPageDrafts)
        .onChange(of: detailsViewModel.currentBlueprint?.id, perform: handlePageSwitch)
        .onChange(of: selectedColor, perform: applySelectedColor)
        .onChange(of: strokeWidth, perform: applySelectedStrokeWidth)
        .onChange(of: selectedOpacity, perform: applySelectedOpacity)
        // Floating top toolbar overlay
        .overlay(alignment: .top) {
            if showToolbars { topToolbarView.padding(.top, 38).transition(.move(edge: .top).combined(with: .opacity)) }
        }
        .navigationBarHidden(true)
    }
} 
