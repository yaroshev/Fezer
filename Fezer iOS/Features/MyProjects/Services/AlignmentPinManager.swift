import SwiftUI
import Combine

@MainActor
final class AlignmentPinManager: ObservableObject {
    static let shared = AlignmentPinManager()
    
    // Published collection for current layer's pins
    @Published var alignmentPins: [AlignmentPin] = []
    
    // Store pins per layer
    private var layerPins: [UUID: [AlignmentPin]] = [:]
    
    // Store calculated transforms between layers
    private var layerTransforms: [LayerPair: CGAffineTransform] = [:]
    
    private let storageKey = "alignment_pins_per_layer"
    private let transformsKey = "layer_transforms"
    
    private init() {
        loadData()
    }
    
    // MARK: - Layer Pair for Transform Storage
    private struct LayerPair: Hashable, Codable {
        let fromLayer: UUID
        let toLayer: UUID
    }
    
    // MARK: - Persistence
    private func loadData() {
        // Load pins per layer
        if let data = UserDefaults.standard.data(forKey: storageKey),
           let pins = try? JSONDecoder().decode([UUID: [AlignmentPin]].self, from: data) {
            layerPins = pins
        }
        
        // Load transforms
        if let data = UserDefaults.standard.data(forKey: transformsKey),
           let transforms = try? JSONDecoder().decode([LayerPair: CGAffineTransform].self, from: data) {
            layerTransforms = transforms
        }
    }
    
    private func saveData() {
        // Save pins per layer
        if let data = try? JSONEncoder().encode(layerPins) {
        UserDefaults.standard.set(data, forKey: storageKey)
    }
    
        // Save transforms
        if let data = try? JSONEncoder().encode(layerTransforms) {
            UserDefaults.standard.set(data, forKey: transformsKey)
        }
    }
    
    // MARK: - Layer Management
    func switchToLayer(_ layerId: UUID) {
        // Get pins for this layer, or create defaults if none exist
        if let pins = layerPins[layerId] {
            alignmentPins = pins
        } else {
            // Create default pins for new layer
            alignmentPins = AlignmentPin.defaultPins()
            layerPins[layerId] = alignmentPins
            saveData()
        }
    }
    
    func updatePin(id: UUID, point: CGPoint, layerId: UUID) {
        guard let index = alignmentPins.firstIndex(where: { $0.id == id }) else { return }
        alignmentPins[index].point = point
        
        // Update stored pins for this layer
        layerPins[layerId] = alignmentPins
        
        // Recalculate transforms involving this layer
        recalculateTransforms(for: layerId)
        
        saveData()
    }
    
    func renamePin(id: UUID, newName: String, layerId: UUID) {
        guard let index = alignmentPins.firstIndex(where: { $0.id == id }) else { return }
        alignmentPins[index].name = newName
        
        // Update stored pins for this layer
        layerPins[layerId] = alignmentPins
        saveData()
    }
    
    // MARK: - Transform Calculation
    private func recalculateTransforms(for layerId: UUID) {
        guard let currentPins = layerPins[layerId] else { return }
        
        // Recalculate transforms between this layer and all other layers
        for (otherLayerId, otherPins) in layerPins {
            guard otherLayerId != layerId else { continue }
            
            // Calculate transform from current layer to other layer
            if let transform = calculateTransform(from: currentPins, to: otherPins) {
                layerTransforms[LayerPair(fromLayer: layerId, toLayer: otherLayerId)] = transform
            }
            
            // Calculate reverse transform
            if let reverseTransform = calculateTransform(from: otherPins, to: currentPins) {
                layerTransforms[LayerPair(fromLayer: otherLayerId, toLayer: layerId)] = reverseTransform
            }
        }
    }
    
    private func calculateTransform(from sourcePins: [AlignmentPin], to targetPins: [AlignmentPin]) -> CGAffineTransform? {
        // We need at least 3 corresponding points for affine transform
        guard sourcePins.count >= 3 && targetPins.count >= 3 else { return nil }
        
        // Match pins by name (A->A, B->B, etc.)
        var sourcePoints: [CGPoint] = []
        var targetPoints: [CGPoint] = []
        
        for sourcePin in sourcePins {
            if let targetPin = targetPins.first(where: { $0.name == sourcePin.name }) {
                sourcePoints.append(sourcePin.point)
                targetPoints.append(targetPin.point)
            }
        }
        
        guard sourcePoints.count >= 3 else { return nil }
        
        // Calculate affine transform using first 3 points
        return calculateAffineTransform(
            from: Array(sourcePoints.prefix(3)),
            to: Array(targetPoints.prefix(3))
        )
    }
    
    private func calculateAffineTransform(from sourcePoints: [CGPoint], to targetPoints: [CGPoint]) -> CGAffineTransform? {
        guard sourcePoints.count == 3 && targetPoints.count == 3 else { return nil }
        
        let p1 = sourcePoints[0], p2 = sourcePoints[1], p3 = sourcePoints[2]
        let q1 = targetPoints[0], q2 = targetPoints[1], q3 = targetPoints[2]
        
        // Set up system of equations for affine transform
        // [a c tx] [x]   [x']
        // [b d ty] [y] = [y']
        // [0 0 1 ] [1]   [1 ]
        
        let det = (p1.x - p3.x) * (p2.y - p3.y) - (p2.x - p3.x) * (p1.y - p3.y)
        guard abs(det) > 1e-10 else { return nil } // Points are collinear
        
        let a = ((q1.x - q3.x) * (p2.y - p3.y) - (q2.x - q3.x) * (p1.y - p3.y)) / det
        let b = ((q1.y - q3.y) * (p2.y - p3.y) - (q2.y - q3.y) * (p1.y - p3.y)) / det
        let c = ((q2.x - q3.x) * (p1.x - p3.x) - (q1.x - q3.x) * (p2.x - p3.x)) / det
        let d = ((q2.y - q3.y) * (p1.x - p3.x) - (q1.y - q3.y) * (p2.x - p3.x)) / det
        let tx = q3.x - a * p3.x - c * p3.y
        let ty = q3.y - b * p3.x - d * p3.y
        
        return CGAffineTransform(a: a, b: b, c: c, d: d, tx: tx, ty: ty)
    }
    
    // MARK: - Public API
    func getTransform(from sourceLayer: UUID, to targetLayer: UUID) -> CGAffineTransform? {
        return layerTransforms[LayerPair(fromLayer: sourceLayer, toLayer: targetLayer)]
    }
    
    func hasAlignment(between layer1: UUID, and layer2: UUID) -> Bool {
        return layerTransforms[LayerPair(fromLayer: layer1, toLayer: layer2)] != nil
    }
    
    func resetLayer(_ layerId: UUID) {
        layerPins[layerId] = AlignmentPin.defaultPins()
        
        // Remove all transforms involving this layer
        layerTransforms = layerTransforms.filter { pair, _ in
            pair.fromLayer != layerId && pair.toLayer != layerId
        }
        
        if alignmentPins.first?.id == layerPins[layerId]?.first?.id {
            alignmentPins = layerPins[layerId] ?? []
        }
        
        saveData()
    }
    
    func getAlignmentQuality(for layerId: UUID) -> AlignmentQuality {
        guard let pins = layerPins[layerId] else { return .none }
        
        // Check if pins are still at default positions (not aligned)
        let defaultPins = AlignmentPin.defaultPins()
        let isDefault = pins.enumerated().allSatisfy { index, pin in
            guard index < defaultPins.count else { return false }
            let defaultPin = defaultPins[index]
            return abs(pin.x - defaultPin.x) < 0.01 && abs(pin.y - defaultPin.y) < 0.01
        }
        
        if isDefault {
            return .none
        }
        
        // Count how many other layers this layer is aligned with
        let alignedLayerCount = layerTransforms.keys.filter { $0.fromLayer == layerId }.count
        
        switch alignedLayerCount {
        case 0:
            return .partial
        case 1...2:
            return .good
        default:
            return .excellent
        }
    }
}

// MARK: - Alignment Quality Enum
enum AlignmentQuality {
    case none
    case partial
    case good
    case excellent
    
    var color: Color {
        switch self {
        case .none: return .gray
        case .partial: return .orange
        case .good: return .blue
        case .excellent: return .green
        }
    }
    
    var description: String {
        switch self {
        case .none: return "Not Aligned"
        case .partial: return "Pins Moved"
        case .good: return "Well Aligned"
        case .excellent: return "Perfectly Aligned"
        }
    }
}

// MARK: - CGAffineTransform Codable Extension
extension CGAffineTransform: Codable {
    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(a, forKey: .a)
        try container.encode(b, forKey: .b)
        try container.encode(c, forKey: .c)
        try container.encode(d, forKey: .d)
        try container.encode(tx, forKey: .tx)
        try container.encode(ty, forKey: .ty)
    }
    
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let a = try container.decode(CGFloat.self, forKey: .a)
        let b = try container.decode(CGFloat.self, forKey: .b)
        let c = try container.decode(CGFloat.self, forKey: .c)
        let d = try container.decode(CGFloat.self, forKey: .d)
        let tx = try container.decode(CGFloat.self, forKey: .tx)
        let ty = try container.decode(CGFloat.self, forKey: .ty)
        
        self.init(a: a, b: b, c: c, d: d, tx: tx, ty: ty)
    }
    
    private enum CodingKeys: String, CodingKey {
        case a, b, c, d, tx, ty
    }
} 