import Combine
import Foundation

/// Loads floor-plan files attached to any location in a project (`location_drawings` + `photos` bucket).
/// IDs match `Location.drawingId` / `locations.drawing_id` until site geometry migrates to pure graph records.
@MainActor
final class LocationBlueprintService: ObservableObject {
    @Published private(set) var availableBlueprints: [LocationDrawing] = []

    private let locationService = LocationService.shared

    private var cacheDirectory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        return base.appendingPathComponent("Fezer/storage/blueprint-files", isDirectory: true)
    }

    var isEmpty: Bool {
        availableBlueprints.isEmpty
    }

    func loadBlueprints(for projectId: UUID) async {
        do {
            let locations = try await locationService.fetchLocations(projectId: projectId, activeOnly: true)
            var collected: [LocationDrawing] = []
            collected.reserveCapacity(locations.count * 2)
            for loc in locations {
                let drawings = try await locationService.fetchDrawings(locationId: loc.id)
                collected.append(contentsOf: drawings)
            }
            availableBlueprints = collected.sorted {
                if $0.sortOrder != $1.sortOrder { return $0.sortOrder < $1.sortOrder }
                if $0.name != $1.name {
                    return $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
                }
                return $0.id.uuidString < $1.id.uuidString
            }
        } catch {
            availableBlueprints = []
        }
    }

    /// Local file URL for rendering (PDF / image). Persists under Application Support; invalidated when `updatedAt` changes.
    func getCachedFileURL(for drawing: LocationDrawing) async throws -> URL {
        try FileManager.default.createDirectory(at: cacheDirectory, withIntermediateDirectories: true)
        let safeName = drawing.fileName.replacingOccurrences(of: "/", with: "_")
        let version = Int(drawing.updatedAt.timeIntervalSince1970)
        let local = cacheDirectory.appendingPathComponent("\(drawing.id.uuidString)_\(version)_\(safeName)")
        if FileManager.default.fileExists(atPath: local.path) {
            return local
        }
        let client = SupabaseService.shared.supabaseClient
        let data = try await SupabaseStorageRemoteData.load(bucket: "photos", path: drawing.filePath, supabase: client)
        try data.write(to: local, options: .atomic)
        return local
    }
}
