import SwiftUI
import PDFKit

// MARK: – Behavioural helpers extracted from ReportModeView
extension ReportModeView {
    // MARK: – Draft / lifecycle helpers
    func handleOnAppear() {
        setupInitialState()
        // Create default draft if none
        if drafts.isEmpty {
            let defaultPages: Set<UUID> = detailsViewModel.blueprints.isEmpty ? [] : [detailsViewModel.blueprints.first!.id]
            let defaultDraft = ReportDraft(title: "Draft 1", description: "", pages: defaultPages)
            drafts = [defaultDraft]
            currentDraftId = defaultDraft.id
            pageDrafts = defaultDraft.pageAnnotations
        }

        currentPageId = detailsViewModel.currentBlueprint?.id ?? pageDrafts.keys.first
        if let pageId = currentPageId, pageDrafts[pageId] == nil {
            pageDrafts[pageId] = []
        }
        isDrawingEnabled = false
    }

    func syncPageDrafts(_ newValue: [ReportAnnotation]) {
        if let pageId = currentPageId {
            pageDrafts[pageId] = newValue
            syncCurrentDraftModel()
        }
    }

    func handlePageSwitch(_ newId: UUID?) {
        guard let newPageId = newId else { return }
        if let oldId = currentPageId {
            pageDrafts[oldId] = reportAnnotations
            syncCurrentDraftModel()
        }
        reportAnnotations = pageDrafts[newPageId] ?? []
        currentPageId = newPageId
    }

    // MARK: – Live style updates
    func applySelectedColor(_ newColor: Color) {
        if let target = selectedAnnotation, let binding = binding(for: target) {
            if binding.wrappedValue.color != newColor {
                saveCurrentState()
                var copy = binding.wrappedValue
                copy.color = newColor.opacity(selectedOpacity)
                binding.wrappedValue = copy
                redoStack.removeAll()
            }
        } else {
            defaultColor = newColor
        }
    }

    func applySelectedStrokeWidth(_ new: CGFloat) {
        if let target = selectedAnnotation, let binding = binding(for: target) {
            if binding.wrappedValue.strokeWidth != new {
                saveCurrentState()
                var copy = binding.wrappedValue
                copy.strokeWidth = new
                binding.wrappedValue = copy
                redoStack.removeAll()
            }
        } else {
            defaultStrokeWidth = new
        }
    }

    func applySelectedOpacity(_ new: Double) {
        if let target = selectedAnnotation, let binding = binding(for: target) {
            saveCurrentState()
            var copy = binding.wrappedValue
            copy.color = copy.color.opacity(new)
            if let fill = copy.fillColor {
                copy.fillColor = fill.opacity(new)
            }
            binding.wrappedValue = copy
            redoStack.removeAll()
        }
    }

    // Toggle filling the selected shape
    func toggleFillForSelected() {
        guard let target = selectedAnnotation, let binding = binding(for: target) else { return }
        saveCurrentState()
        var copy = binding.wrappedValue
        if copy.fillColor == nil {
            copy.fillColor = selectedColor
        } else {
            copy.fillColor = nil
        }
        binding.wrappedValue = copy
        redoStack.removeAll()
    }

    // MARK: – Annotation bindings & utilities
    var allAnnotations: [ReportAnnotation] {
        var unique: [ReportAnnotation] = []
        var seen = Set<UUID>()
        for list in pageDrafts.values {
            for anno in list where seen.insert(anno.id).inserted { unique.append(anno) }
        }
        for anno in reportAnnotations where seen.insert(anno.id).inserted { unique.append(anno) }
        return unique
    }

    var hasAnyAnnotations: Bool { !allAnnotations.isEmpty }

    func binding(for annotation: ReportAnnotation) -> Binding<ReportAnnotation>? {
        if let idx = reportAnnotations.firstIndex(where: { $0.id == annotation.id }) {
            return Binding(
                get: { reportAnnotations[idx] },
                set: { newValue in
                    // Reassign the whole array element so SwiftUI detects the change.
                    reportAnnotations[idx] = newValue
                }
            )
        }
        for pageId in pageDrafts.keys {
            if let innerIdx = pageDrafts[pageId]?.firstIndex(where: { $0.id == annotation.id }) {
                return Binding(
                    get: { pageDrafts[pageId]![innerIdx] },
                    set: { newValue in
                        // Persist the updated annotation back into the dictionary – we must
                        // replace the array entry to ensure the mutation is stored.
                        var list = pageDrafts[pageId] ?? []
                        list[innerIdx] = newValue
                        pageDrafts[pageId] = list
                    }
                )
            }
        }
        return nil
    }

    // NEW: Removes a given annotation from every storage location and exits edit mode
    func delete(annotation: ReportAnnotation) {
        saveCurrentState()
        // Remove from current page list
        reportAnnotations.removeAll { $0.id == annotation.id }
        // Remove from dictionary copies
        for key in pageDrafts.keys {
            pageDrafts[key]?.removeAll { $0.id == annotation.id }
        }
        selectedAnnotation = nil
        isShapeEditMode = false
        redoStack.removeAll()
    }

    // MARK: – Undo / redo implementation
    struct AnnotationState {
        let reportAnnotations: [ReportAnnotation]
        let pdfAnnotations: [MarkupAnnotation]
    }

    func saveCurrentState() {
        undoStack.append(AnnotationState(reportAnnotations: reportAnnotations, pdfAnnotations: pdfAnnotations))
        if undoStack.count > 50 { undoStack.removeFirst() }
    }

    func performUndo() {
        guard let last = undoStack.popLast() else { return }
        redoStack.append(AnnotationState(reportAnnotations: reportAnnotations, pdfAnnotations: pdfAnnotations))
        reportAnnotations = last.reportAnnotations
        pdfAnnotations = last.pdfAnnotations
    }

    func performRedo() {
        guard let next = redoStack.popLast() else { return }
        saveCurrentState()
        reportAnnotations = next.reportAnnotations
        pdfAnnotations = next.pdfAnnotations
    }

    // MARK: – Draft Review sheet
    var draftReviewSheetView: some View {
        ReportDraftReviewSheet(
            annotations: Binding(get: { allAnnotations }, set: { _ in }),
            onAnnotationTap: { tapped in selectedAnnotation = tapped },
            onSubmit: submitDrafts
        )
        .environmentObject(detailsViewModel)
    }

    func submitDrafts() {
        // Ensure the current local edits are captured before submitting.
        syncCurrentDraftModel()

        let projectId = detailsViewModel.project.id
        guard let idx = drafts.firstIndex(where: { $0.id == currentDraftId }) else {
            return
        }

        let draft = drafts[idx]

        Task {
            do {
                // Persist via OUT port. The returned report is currently unused but can
                // be forwarded to the parent view once the backend flow is ready.
                _ = try await reportPort.submitDraft(draft, projectId: projectId)

                // Success feedback
                await MainActor.run {
                    showDraftReview = false
                    withAnimation { showConfirmationBanner = true }
                }

                // Auto-dismiss banner after delay
                DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                    withAnimation { showConfirmationBanner = false }
                }
            } catch {
                await MainActor.run {
                    detailsViewModel.errorMessage = error.localizedDescription
                }
            }
        }
    }

    // MARK: – Progress / mode buttons
    var progressButton: some View {
        Button {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                let willShow = !showToolbars
                showToolbars = willShow
                isDrawingEnabled = willShow
                if willShow, let pageId = detailsViewModel.currentBlueprint?.id {
                    selectedBlueprintIds = [pageId]
                    if pageDrafts[pageId] == nil { pageDrafts[pageId] = [] }
                }
            }
        } label: {
            Text("Progress")
                .font(.subheadline.weight(.semibold))
                .foregroundColor(showToolbars ? .white : .primary)
                .padding(.vertical, 8)
                .padding(.horizontal, 16)
                .background(
                    RoundedRectangle(cornerRadius: 8)
                        .fill(showToolbars ? Color.accentColor : Color(.systemBackground).opacity(0.9))
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .stroke(Color.primary.opacity(0.1), lineWidth: 1)
                        )
                )
        }
        .buttonStyle(.plain)
    }

    func disabledButton(title: String) -> some View {
        Text(title)
            .font(.subheadline.weight(.semibold))
            .foregroundColor(.secondary)
            .padding(.vertical, 8)
            .padding(.horizontal, 16)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color(.systemBackground).opacity(0.6))
            )
            .opacity(0.5)
    }

    // MARK: – Setup helpers
    func setupInitialState() {
        selectedColor = selectedReportTool.defaultColor
        strokeWidth = selectedReportTool.strokeWidth
        defaultColor = selectedColor
        defaultStrokeWidth = strokeWidth
    }

    // MARK: – Draft helpers
    func addDraft(_ draft: ReportDraft) {
        var newDraft = draft
        // Ensure the draft inherits the chosen report type if provided
        if let pType = pendingReportType {
            newDraft.type = pType
        }
        drafts.append(newDraft)
        currentDraftId = newDraft.id

        // Attempt to persist the new draft immediately so we obtain a backend id.
        Task {
            do {
                let saved = try await reportPort.createDraft(newDraft, projectId: detailsViewModel.project.id)
                if let idx = drafts.firstIndex(where: { $0.id == saved.id }) {
                    drafts[idx] = saved // Replace with version containing remoteId
                }
            } catch {
                await MainActor.run {
                    detailsViewModel.errorMessage = error.localizedDescription
                }
            }
        }

        // Adopt the newly created draft's annotations map (likely empty)
        pageDrafts = newDraft.pageAnnotations
        // Reset current canvas
        reportAnnotations = []
        if let firstPage = newDraft.pageAnnotations.keys.first {
            currentPageId = firstPage
        }
        selectedBlueprintIds = Set(newDraft.pageAnnotations.keys)

        // UI – hide overlay and show toolbars
        showDraftOverlay = false
        withAnimation { showToolbars = true }

        // Clear pending type
        pendingReportType = nil
    }

    func syncCurrentDraftModel() {
        guard let idx = drafts.firstIndex(where: { $0.id == currentDraftId }) else { return }
        drafts[idx].pageAnnotations = pageDrafts

        // Fire-and-forget remote update to keep server in sync.
        let draftCopy = drafts[idx]
        Task { [draftCopy] in
            try? await reportPort.updateDraft(draftCopy)
        }
    }

    // Switch to an existing draft
    func selectDraft(_ draft: ReportDraft) {
        // Persist current draft edits first
        syncCurrentDraftModel()

        currentDraftId = draft.id
        pageDrafts = draft.pageAnnotations

        // Pick a valid page
        if let first = pageDrafts.keys.first {
            currentPageId = first
            reportAnnotations = pageDrafts[first] ?? []
        } else {
            currentPageId = nil
            reportAnnotations = []
        }

        selectedBlueprintIds = Set(pageDrafts.keys)

        // UI – hide overlay and show toolbars
        showDraftOverlay = false
        withAnimation { showToolbars = true }
    }

    // MARK: – Edit / delete helpers
    func updateDraft(_ updated: ReportDraft) {
        if let idx = drafts.firstIndex(where: { $0.id == updated.id }) {
            drafts[idx] = updated
            // Persist remote change (fire-and-forget)
            Task { try? await reportPort.updateDraft(updated) }
        }
    }

    func deleteDraft(_ draft: ReportDraft) {
        // Remove local copy
        drafts.removeAll { $0.id == draft.id }

        // If deleting the active draft, reset UI and go back to overlay
        if draft.id == currentDraftId {
            currentDraftId = nil
            showToolbars = false
            showDraftOverlay = true
        }

        Task { try? await reportPort.deleteDraft(id: draft.id) }
    }
} 