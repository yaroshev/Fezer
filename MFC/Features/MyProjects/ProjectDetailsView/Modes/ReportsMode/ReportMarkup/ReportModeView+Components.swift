import SwiftUI
import PDFKit

// MARK: – Presentational building blocks extracted from ReportModeView
extension ReportModeView {
    // Overlay that handles drawing and annotation selection
    var overlayView: some View {
        ReportAnnotationOverlay(
            annotations: $reportAnnotations,
            selectedTool: $selectedReportTool,
            selectedColor: $selectedColor,
            selectedOpacity: $selectedOpacity,
            strokeWidth: $strokeWidth,
            isDrawingEnabled: $isDrawingEnabled,
            selectedAnnotation: $selectedAnnotation,
            isShapeEditMode: $isShapeEditMode,
            onAnnotationTapped: { annotation in
                // Double-tap opens the editor sheet
                annotationEditorTarget = annotation
                selectedAnnotation = annotation
                isDrawingEnabled = false
                // Stay in current edit mode; user exits via toolbar.
                // Adopt the annotation's current style so the toolbar reflects it
                selectedColor = annotation.color
                strokeWidth = annotation.strokeWidth
                selectedOpacity = 1.0 // approximation; Color doesn’t expose alpha directly
            },
            onAnnotationLongPressed: { annotation in
                selectedAnnotation = annotation
                isShapeEditMode = true
                isDrawingEnabled = false
                // Adopt annotation style for live editing
                selectedColor = annotation.color
                strokeWidth = annotation.strokeWidth
                selectedOpacity = 1.0
            },
            onAnnotationUpdated: { updated in
                saveCurrentState()
                if let idx = reportAnnotations.firstIndex(where: { $0.id == updated.id }) {
                    reportAnnotations[idx] = updated
                }
                redoStack.removeAll()
            },
            onAnnotationCreated: { newAnno in
                saveCurrentState()
                var withBlueprint = newAnno
                withBlueprint.blueprintId = detailsViewModel.currentBlueprint?.id
                reportAnnotations.append(withBlueprint)
                redoStack.removeAll()
            }
        )
        .allowsHitTesting(showToolbars || isShapeEditMode)
    }

    // Right vertical toolbar + any bottom controls
    func toolbarsView(in geometry: GeometryProxy) -> some View {
        VerticalMarkupToolbar(
            selectedTool: $selectedReportTool,
            selectedColor: $selectedColor,
            strokeWidth: $strokeWidth,
            isDrawingEnabled: $isDrawingEnabled
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
        .padding(.trailing, geometry.safeAreaInsets.trailing + 16)
    }

    // Page picker & floating review button removed per new requirements

    // Simple confirmation banner displayed after submission
    @ViewBuilder var confirmationBanner: some View {
        if showConfirmationBanner {
            VStack {
                HStack {
                    Spacer()
                    Text("Report submitted!")
                        .font(.subheadline.weight(.semibold))
                        .padding(.vertical, 8)
                        .padding(.horizontal, 16)
                        .background(RoundedRectangle(cornerRadius: 12).fill(Color.green.opacity(0.9)))
                        .foregroundColor(.white)
                    Spacer()
                }
                Spacer()
            }
            .transition(.move(edge: .top).combined(with: .opacity))
        }
    }

    // MARK: – Safe-area insets
    @ViewBuilder
    var topToolbarView: some View {
        if showToolbars {
            TopReportToolbar(
                selectedColor: $selectedColor,
                strokeWidth: $strokeWidth,
                opacity: $selectedOpacity,
                isDrawingEnabled: $isDrawingEnabled,
                isShapeSelected: (selectedAnnotation != nil),
                isShapeEditMode: isShapeEditMode,
                isFilled: (selectedAnnotation?.fillColor != nil),
                onToggleFill: {
                    toggleFillForSelected()
                },
                deleteAction: {
                    if let selected = selectedAnnotation {
                        delete(annotation: selected)
                    }
                },
                exitEditModeAction: {
                    isShapeEditMode = false
                    selectedAnnotation = nil
                    isDrawingEnabled = false
                },
                undoAction: performUndo,
                redoAction: performRedo,
                closeAction: {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                        showToolbars = false
                        isDrawingEnabled = false
                    }
                },
                onNewDraft: {
                    pendingReportType = drafts.first(where: { $0.id == currentDraftId })?.type ?? .progress
                    showNewDraftSheet = true
                },
                onShowDrafts: {
                    showDraftsList = true
                }
            )
            .transition(.move(edge: .top).combined(with: .opacity))
        }
    }

    // Collapsed bottom mode buttons removed per new toolbar behaviour.
} 