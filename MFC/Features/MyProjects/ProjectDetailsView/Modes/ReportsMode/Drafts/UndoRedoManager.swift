import Foundation

/// Simple undo/redo manager that stores snapshots of `ReportDraft.shapes` and `annotations` arrays.
/// It is not optimized for memory but good enough for local draft editing sessions.
final class UndoRedoManager {
    static let shared = UndoRedoManager()
    private init() {}

    private struct Snapshot {
        let shapes: [ShapeModel]
        let annotations: [AnnotationModel]
    }

    private var undoStack: [Snapshot] = []
    private var redoStack: [Snapshot] = []

    // MARK: - Public API
    func pushCurrentState() {
        guard let draft = DraftManager.shared.currentDraft else { return }
        let snap = Snapshot(shapes: draft.shapes, annotations: draft.annotations)
        undoStack.append(snap)
        // Clear redo stack whenever new action performed
        redoStack.removeAll()
    }

    func undo() {
        guard let draft = DraftManager.shared.currentDraft, let last = undoStack.popLast() else { return }
        let redoSnap = Snapshot(shapes: draft.shapes, annotations: draft.annotations)
        redoStack.append(redoSnap)
        apply(snapshot: last)
    }

    func redo() {
        guard let snap = redoStack.popLast() else { return }
        // Push current state to undo stack
        pushCurrentState()
        apply(snapshot: snap)
    }

    // MARK: - Helper
    private func apply(snapshot: Snapshot) {
        guard var draft = DraftManager.shared.currentDraft else { return }
        draft.shapes = snapshot.shapes
        draft.annotations = snapshot.annotations
        DraftManager.shared.currentDraft = draft
        try? LocalDraftStore.shared.save(draft)
        NotificationCenter.default.post(name: NotificationNames.draftReloaded, object: nil)
    }
} 