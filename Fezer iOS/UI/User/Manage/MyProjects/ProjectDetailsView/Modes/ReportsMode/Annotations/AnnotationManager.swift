/// AnnotationManager.swift
/// ----------------------
/// Central point for CRUD operations on `AnnotationModel` objects stored inside
/// the currently active `ReportDraft` (via `DraftManager`). All write
/// operations automatically persist through `LocalDraftStore`.

import Foundation

@MainActor
final class AnnotationManager {
    static let shared = AnnotationManager()
    private init() {}

    // MARK: - Read helpers
    func annotations(for shapeId: UUID) -> [AnnotationModel] {
        guard let draft = DraftManager.shared.currentDraft else { return [] }
        return draft.annotations.filter { $0.shapeId == shapeId }
    }

    func annotation(id: UUID) -> AnnotationModel? {
        DraftManager.shared.currentDraft?.annotations.first { $0.id == id }
    }

    // MARK: - Write helpers
    func add(_ annotation: AnnotationModel) {
        DraftManager.shared.add(annotation: annotation)
    }

    /// Replace entire annotation record with provided value and persist.
    func update(annotation: AnnotationModel) {
        guard var draft = DraftManager.shared.currentDraft,
              let idx = draft.annotations.firstIndex(where: { $0.id == annotation.id }) else { return }
        draft.annotations[idx] = annotation
        draft.annotations[idx].updatedAt = Date()
        DraftManager.shared.currentDraft = draft
        try? LocalDraftStore.shared.save(draft)
    }

    /// Text-only convenience for legacy callers.
    func update(annotationId: UUID, text: String) {
        guard var a = annotation(id: annotationId) else { return }
        a.text = text
        update(annotation: a)
    }

    /// Delete annotation from draft.
    func delete(annotationId: UUID) {
        guard var draft = DraftManager.shared.currentDraft else { return }
        draft.annotations.removeAll { $0.id == annotationId }
        DraftManager.shared.currentDraft = draft
        try? LocalDraftStore.shared.save(draft)
    }
} 