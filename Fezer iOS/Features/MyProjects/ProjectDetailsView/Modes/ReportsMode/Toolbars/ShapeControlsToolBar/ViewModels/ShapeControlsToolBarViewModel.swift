import SwiftUI
import Combine

@MainActor
final class ShapeControlsToolBarViewModel: ObservableObject {
    // MARK: - Published Toggle State
    @Published var showBorderCard: Bool = false
    @Published var showFillCard: Bool = false
    @Published var showOpacityCard: Bool = false

    // Selected shape style binding
    @Published var currentStyle: ShapeStyle = ShapeStyle()
    private var selectedShapeId: UUID? = nil

    private var sub: AnyCancellable?

    // (Color picker sheets removed — now inline)

    init() {
        sub = NotificationCenter.default.publisher(for: NotificationNames.shapeSelectionChanged)
            .receive(on: RunLoop.main)
            .sink { [weak self] notif in
                guard let self = self else { return }
                if let id = notif.object as? UUID {
                    self.selectedShapeId = id
                    if let draft = DraftManager.shared.currentDraft, let shape = draft.shapes.first(where: { $0.id == id }) {
                        self.currentStyle = shape.style
                    }
                } else {
                    self.selectedShapeId = nil
                }
            }
    }

    // MARK: - Opacity interaction
    func setOpacity(_ value: Double) {
        var style = currentStyle
        style.opacity = value
        currentStyle = style
        applyStyle()
    }

    private func applyStyle() {
        guard let id = selectedShapeId, var draft = DraftManager.shared.currentDraft, let idx = draft.shapes.firstIndex(where: { $0.id == id }) else { return }
        draft.shapes[idx].style = currentStyle
        DraftManager.shared.currentDraft = draft
        try? LocalDraftStore.shared.save(draft)
        NotificationCenter.default.post(name: NotificationNames.shapeStyleUpdated, object: nil, userInfo: ["id": id, "style": currentStyle])
    }

    // MARK: - Color Updates
    func updateStrokeColor(_ color: Color) {
        var style = currentStyle
        style.strokeColor = color
        currentStyle = style
        applyStyle()
    }

    func updateFillColor(_ color: Color?) {
        var style = currentStyle
        style.fillColor = color
        currentStyle = style
        applyStyle()
    }

    // MARK: - Stroke width & pattern
    func setStrokeWidth(_ width: Double) {
        var style = currentStyle
        style.lineWidth = CGFloat(width)
        currentStyle = style
        applyStyle()
    }

    func setStrokePattern(_ pattern: StrokePattern) {
        var style = currentStyle
        style.strokePattern = pattern
        currentStyle = style
        applyStyle()
    }

    // MARK: - Fill pattern
    func cycleFillPattern() {
        var style = currentStyle
        let patterns = FillPattern.allCases
        let currentIndex = patterns.firstIndex(of: style.fillPattern) ?? 0
        style.fillPattern = patterns[(currentIndex + 1) % patterns.count]

        // Ensure there is a fill color when using patterns other than solid
        if style.fillPattern != .solid && style.fillColor == nil {
            style.fillColor = style.strokeColor
        }
        currentStyle = style
        applyStyle()
    }

    func setFillPattern(_ pattern: FillPattern) {
        var style = currentStyle
        style.fillPattern = pattern
        if pattern != .solid && style.fillColor == nil {
            style.fillColor = style.strokeColor
        }
        currentStyle = style
        applyStyle()
    }

    // MARK: - Public API
    func toggleBorderCard() {
        showBorderCard.toggle()
        if showBorderCard {
            showFillCard = false
            showOpacityCard = false
        }
    }

    func toggleFillCard() {
        showFillCard.toggle()
        if showFillCard {
            showBorderCard = false
            showOpacityCard = false
        }
    }

    func toggleOpacityCard() {
        showOpacityCard.toggle()
        if showOpacityCard {
            showBorderCard = false
            showFillCard = false
        }
    }

    func reset() {
        showBorderCard = false
        showFillCard = false
        showOpacityCard = false
    }

    // MARK: - Delete
    func deleteSelectedShape() {
        guard let id = selectedShapeId else { return }
        DraftManager.shared.removeShape(id: id)
        selectedShapeId = nil
    }
} 