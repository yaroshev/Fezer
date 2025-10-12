import Foundation
import SwiftUI
import Combine

// MARK: - Project Coordinate Manager
/// Manages coordinate systems, layer mappings, and viewport state for projects
@MainActor
final class ProjectCoordinateManager: ObservableObject {
    static let shared = ProjectCoordinateManager()
    
    // MARK: - Published State
    @Published var coordinateSystem: ProjectCoordinateSystem?
    @Published var layerMappings: [UUID: LayerMapping] = [:]
    @Published var viewportState: ViewportState?
    @Published var isLoading = false
    
    // MARK: - Caching
    private var coordinateSystemCache: [UUID: ProjectCoordinateSystem] = [:]
    private var layerMappingCache: [UUID: [UUID: LayerMapping]] = [:] // [ProjectId: [LayerId: LayerMapping]]
    private var viewportStateCache: [UUID: ViewportState] = [:] // [ProjectId: ViewportState]
    private var transformCache: [String: CGAffineTransform] = [:]
    
    private init() {}
    
    // MARK: - Coordinate System Management
    
    /// Initialize coordinate system for a project
    func initializeCoordinateSystem(for projectId: UUID, blueprints: [Blueprint]) async {
        isLoading = true
        
        // Check cache first
        if let cachedSystem = coordinateSystemCache[projectId],
           let cachedMappings = layerMappingCache[projectId] {
            coordinateSystem = cachedSystem
            layerMappings = cachedMappings
            viewportState = viewportStateCache[projectId]
            isLoading = false
            return
        }
        
        // Create coordinate system from blueprints
        let system = await createCoordinateSystem(for: projectId, blueprints: blueprints)
        let mappings = await createLayerMappings(for: blueprints, coordinateSystem: system)
        
        coordinateSystem = system
        layerMappings = mappings
        
        // Cache the results
        coordinateSystemCache[projectId] = system
        layerMappingCache[projectId] = mappings
        
        // Initialize viewport state to center of first blueprint
        if let firstBlueprint = blueprints.first,
           let firstMapping = mappings[firstBlueprint.id] {
            let center = CGPoint(
                x: firstMapping.bounds.minX + firstMapping.bounds.width / 2,
                y: firstMapping.bounds.minY + firstMapping.bounds.height / 2
            )
            let viewport = ViewportState(
                centerPoint: center,
                zoomLevel: 1.0,
                layerId: firstBlueprint.id
            )
            viewportState = viewport
            viewportStateCache[projectId] = viewport
        }
        
        isLoading = false
    }
    
    /// Create unified coordinate system for project
    private func createCoordinateSystem(for projectId: UUID, blueprints: [Blueprint]) async -> ProjectCoordinateSystem {
        // Find the bounds that encompass all blueprints
        var minX = Double.infinity
        var maxX = -Double.infinity
        var minY = Double.infinity
        var maxY = -Double.infinity
        
        for blueprint in blueprints {
            // For now, assume each blueprint has standard bounds
            // In a real implementation, we'd analyze the actual document bounds
            let bounds = estimateDocumentBounds(for: blueprint)
            
            minX = min(minX, bounds.minX)
            maxX = max(maxX, bounds.maxX)
            minY = min(minY, bounds.minY)
            maxY = max(maxY, bounds.maxY)
        }
        
        // Add padding to ensure no pins are at the edge
        let padding = 0.1
        let width = maxX - minX
        let height = maxY - minY
        
        let bounds = CoordinateBounds(
            minX: minX - (width * padding),
            maxX: maxX + (width * padding),
            minY: minY - (height * padding),
            maxY: maxY + (height * padding)
        )
        
        return ProjectCoordinateSystem(
            projectId: projectId,
            bounds: bounds,
            baseScale: 1.0,
            referenceLayerId: blueprints.first?.id
        )
    }
    
    /// Create layer mappings for all blueprints
    private func createLayerMappings(for blueprints: [Blueprint], coordinateSystem: ProjectCoordinateSystem) async -> [UUID: LayerMapping] {
        var mappings: [UUID: LayerMapping] = [:]
        
        for blueprint in blueprints {
            let bounds = estimateDocumentBounds(for: blueprint)
            let mapping = LayerMapping(
                layerId: blueprint.id,
                bounds: bounds,
                scale: blueprint.scaleFactor ?? 1.0,
                rotation: 0, // TODO: Extract from blueprint metadata
                offset: .zero // TODO: Extract from blueprint metadata
            )
            mappings[blueprint.id] = mapping
        }
        
        return mappings
    }
    
    /// Estimate document bounds for a blueprint
    private func estimateDocumentBounds(for blueprint: Blueprint) -> CoordinateBounds {
        // For now, use normalized coordinates
        // In a real implementation, we'd analyze the actual document dimensions
        return CoordinateBounds(
            minX: 0,
            maxX: 1000, // Arbitrary units - could be feet, meters, etc.
            minY: 0,
            maxY: 1000
        )
    }
    
    // MARK: - Coordinate Transformations
    
    /// Convert task coordinates from project to layer coordinates
    func transformTaskToLayer(task: ProjectTask, layerId: UUID) -> CGPoint? {
        guard let mapping = layerMappings[layerId] else { return nil }
        
        // Task coordinates are stored as normalized values (0-1)
        let projectCoord = CGPoint(x: task.annotationX, y: task.annotationY)
        let layerCoord = mapping.documentToLayer(projectCoord)
        
        return layerCoord
    }
    
    /// Convert screen coordinates to project coordinates for task creation
    func transformScreenToProject(screenPoint: CGPoint, layerId: UUID, containerSize: CGSize) -> CGPoint? {
        guard let mapping = layerMappings[layerId] else { return nil }
        
        // Convert screen to document coordinates
        let docCoord = CGPoint(
            x: screenPoint.x / containerSize.width,
            y: screenPoint.y / containerSize.height
        )
        
        // Convert document to layer coordinates
        let layerCoord = mapping.documentToLayer(docCoord)
        
        // Convert layer to project coordinates
        return mapping.layerToProject(layerCoord)
    }
    
    /// Get cached transform for performance
    func getCachedTransform(from fromLayerId: UUID, to toLayerId: UUID) -> CGAffineTransform? {
        let cacheKey = "\(fromLayerId)_to_\(toLayerId)"
        return transformCache[cacheKey]
    }
    
    /// Cache transform for performance
    func cacheTransform(_ transform: CGAffineTransform, from fromLayerId: UUID, to toLayerId: UUID) {
        let cacheKey = "\(fromLayerId)_to_\(toLayerId)"
        transformCache[cacheKey] = transform
    }
    
    // MARK: - Viewport State Management
    
    /// Update viewport state
    func updateViewportState(centerPoint: CGPoint, zoomLevel: Double, layerId: UUID) {
        guard let coordinateSystem = coordinateSystem else { return }
        
        let newViewport = ViewportState(
            centerPoint: centerPoint,
            zoomLevel: zoomLevel,
            layerId: layerId
        )
        
        viewportState = newViewport
        viewportStateCache[coordinateSystem.projectId] = newViewport
    }
    
    /// Get viewport state for layer switching
    func getViewportForLayer(_ layerId: UUID) -> LayerViewportState? {
        guard let viewport = viewportState,
              let mapping = layerMappings[layerId] else { return nil }
        
        return viewport.toLayerViewport(using: mapping)
    }
    
    /// Preserve viewport across layer switches
    func preserveViewport(from fromLayerId: UUID, to toLayerId: UUID, currentCenter: CGPoint, currentZoom: Double) -> LayerViewportState? {
        guard let fromMapping = layerMappings[fromLayerId],
              let toMapping = layerMappings[toLayerId] else { return nil }
        
        // Convert current viewport to project coordinates
        let projectCenter = fromMapping.documentToLayer(currentCenter)
        let projectCenterTransformed = fromMapping.layerToProject(projectCenter)
        
        // Update viewport state
        updateViewportState(
            centerPoint: projectCenterTransformed,
            zoomLevel: currentZoom,
            layerId: toLayerId
        )
        
        // Convert to target layer coordinates
        let targetLayerCenter = toMapping.projectToLayer(projectCenterTransformed)
        let targetDocumentCenter = toMapping.layerToDocument(targetLayerCenter)
        
        return LayerViewportState(
            documentCenter: targetDocumentCenter,
            zoomLevel: currentZoom * (toMapping.scale / fromMapping.scale),
            bounds: toMapping.bounds
        )
    }
    
    // MARK: - Pin Clustering
    
    /// Cluster pins based on zoom level and proximity
    func clusterPins(_ pins: [TaskPin], zoomLevel: Double, containerSize: CGSize) -> [PinCluster] {
        let clusterRadius = calculateClusterRadius(zoomLevel: zoomLevel, containerSize: containerSize)
        
        // Skip clustering if zoom level is high enough
        if zoomLevel > 2.0 || pins.count < 2 {
            return []
        }
        
        var clusters: [PinCluster] = []
        var unclustered = pins
        
        while !unclustered.isEmpty {
            let centerPin = unclustered.removeFirst()
            var clusterPins = [centerPin]
            
            // Find nearby pins
            unclustered.removeAll { pin in
                let distance = sqrt(
                    pow(pin.projectCoordinate.x - centerPin.projectCoordinate.x, 2) +
                    pow(pin.projectCoordinate.y - centerPin.projectCoordinate.y, 2)
                )
                
                if distance <= clusterRadius {
                    clusterPins.append(pin)
                    return true
                }
                return false
            }
            
            // Create cluster if multiple pins
            if clusterPins.count > 1 {
                let centerCoordinate = CGPoint(
                    x: clusterPins.map { $0.projectCoordinate.x }.reduce(0, +) / Double(clusterPins.count),
                    y: clusterPins.map { $0.projectCoordinate.y }.reduce(0, +) / Double(clusterPins.count)
                )
                
                let cluster = PinCluster(
                    pins: clusterPins,
                    centerCoordinate: centerCoordinate,
                    radius: clusterRadius
                )
                clusters.append(cluster)
            }
        }
        
        return clusters
    }
    
    /// Calculate cluster radius based on zoom level
    private func calculateClusterRadius(zoomLevel: Double, containerSize: CGSize) -> Double {
        // Larger radius at lower zoom levels
        let baseRadius = 50.0 // Base radius in points
        let scaleFactor = max(0.5, 1.0 / zoomLevel)
        return baseRadius * scaleFactor
    }
    
    // MARK: - Cache Management
    
    /// Clear cache for a specific project
    func clearCache(for projectId: UUID) {
        coordinateSystemCache.removeValue(forKey: projectId)
        layerMappingCache.removeValue(forKey: projectId)
        viewportStateCache.removeValue(forKey: projectId)
        
        // Clear transform cache entries for this project
        let projectLayerIds = layerMappings.keys.map { $0.uuidString }
        transformCache = transformCache.filter { key, _ in
            !projectLayerIds.contains { layerId in
                key.contains(layerId)
            }
        }
    }
    
    /// Clear all caches
    func clearAllCaches() {
        coordinateSystemCache.removeAll()
        layerMappingCache.removeAll()
        viewportStateCache.removeAll()
        transformCache.removeAll()
    }
}

// MARK: - Extensions

extension ProjectCoordinateManager {
    /// Get layer mapping for a specific layer
    func getLayerMapping(for layerId: UUID) -> LayerMapping? {
        return layerMappings[layerId]
    }
    
    /// Check if coordinate system is initialized
    var isInitialized: Bool {
        return coordinateSystem != nil
    }
    
    /// Get available layer IDs
    var availableLayerIds: [UUID] {
        return Array(layerMappings.keys)
    }
} 