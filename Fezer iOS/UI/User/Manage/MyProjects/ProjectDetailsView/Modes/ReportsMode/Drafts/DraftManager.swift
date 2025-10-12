/// DraftManager.swift
/// ------------------
/// Bridges `ReportsModeViewModel`, `LocalDraftStore`, and canvas layer.
/// Ensures a draft exists for current drawing session and persists
/// newly created or modified `ShapeModel` & `AnnotationModel`.
///
/// Integrates with `ShapeDrawingManager` (save new shapes) and
/// `ShapeEditor` (persist edits/ deletes).

import Foundation
import Combine

final class DraftManager: ObservableObject {
    static let shared = DraftManager()
    private init() {}

    private let repository: ReportRepository = LocalDraftStore.shared

    /// Tracks draft selected/created in current session.
    @Published var currentDraft: ReportDraft? = nil

    // In-memory store for shapes/annotations until LocalDraftStore schema updated
    private var shapesByDraft: [UUID: [ShapeModel]] = [:]
    private var annotationsByDraft: [UUID: [AnnotationModel]] = [:]
    private var annotationPinsByDraft: [UUID: [AnnotationPin]] = [:]

    // Publisher for newly added shapes to let canvas subscribe
    let shapeAdded = PassthroughSubject<ShapeModel, Never>()
    let pinAdded = PassthroughSubject<AnnotationPin, Never>()
    let pinRemoved = PassthroughSubject<UUID, Never>()

    private func snapshot() { UndoRedoManager.shared.pushCurrentState() }

    // MARK: - Shapes & Annotations CRUD
    func add(shape: ShapeModel) {
        guard var draft = currentDraft else { return }
        snapshot()
        shapesByDraft[draft.id, default: []].append(shape)
        // Reflect in draft object and persist
        draft.shapes.append(shape)
        currentDraft = draft
        try? repository.save(draft)
        shapeAdded.send(shape)
    }

    // MARK: - Annotations
    func add(annotation: AnnotationModel) {
        guard var draft = currentDraft else { return }
        snapshot()
        annotationsByDraft[draft.id, default: []].append(annotation)
        draft.annotations.append(annotation)
        currentDraft = draft
        try? repository.save(draft)
    }

    func shapes(for draftId: UUID) -> [ShapeModel] { shapesByDraft[draftId] ?? [] }

    /// Ensures there is an active draft for a given project. If none exists,
    /// creates an empty one and persists it via repository.
    func ensureDraftExists(for projectId: UUID) {
        if let curr = currentDraft, curr.projectId == projectId { return }
        // Try to fetch first existing draft
        let drafts = repository.drafts(for: projectId)
        if let first = drafts.first {
            currentDraft = first
            // Preload caches
            shapesByDraft[first.id] = first.shapes
            annotationsByDraft[first.id] = first.annotations
            annotationPinsByDraft[first.id] = first.annotationPins
            return
        }
        // Create minimal draft placeholder
        let newDraft = ReportDraft(projectId: projectId, title: "Untitled", description: nil, type: .progress, pageIds: [], shapes: [], annotations: [], annotationPins: [])
        try? repository.save(newDraft)
        currentDraft = newDraft
    }

    // Remove shape
    func removeShape(id: UUID) {
        guard var draft = currentDraft else { return }
        snapshot()
        draft.shapes.removeAll { $0.id == id }
        currentDraft = draft
        try? repository.save(draft)
        NotificationCenter.default.post(name: NotificationNames.shapeRemoved, object: nil, userInfo: ["id": id])
    }

    // MARK: - Annotation Pins
    func add(pin: AnnotationPin) {
        guard var draft = currentDraft else { return }
        snapshot()
        annotationPinsByDraft[draft.id, default: []].append(pin)
        draft.annotationPins.append(pin)
        currentDraft = draft
        try? repository.save(draft)
        pinAdded.send(pin)
    }



    func update(pinId: UUID, x: Double, y: Double) {
        guard var draft = currentDraft else { return }
        guard let idx = draft.annotationPins.firstIndex(where: { $0.id == pinId }) else { return }
        snapshot()
        draft.annotationPins[idx].x = x
        draft.annotationPins[idx].y = y
        draft.annotationPins[idx].updatedAt = Date()
        currentDraft = draft
        annotationPinsByDraft[draft.id] = draft.annotationPins
        try? repository.save(draft)
    }

    func annotationPins(for draftId: UUID) -> [AnnotationPin] {
        annotationPinsByDraft[draftId] ?? []
    }

    // Remove pin
    func removePin(id: UUID) {
        guard var draft = currentDraft else { return }
        snapshot()
        draft.annotationPins.removeAll { $0.id == id }
        annotationPinsByDraft[draft.id] = draft.annotationPins
        currentDraft = draft
        try? repository.save(draft)
        pinRemoved.send(id)
        NotificationCenter.default.post(name: NotificationNames.pinRemoved, object: nil, userInfo: ["id": id])
    }
} 
