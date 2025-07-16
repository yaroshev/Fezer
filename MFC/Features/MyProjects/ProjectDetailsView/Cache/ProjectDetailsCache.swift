import Foundation

/// Thread-safe disk backed cache for Project Details data.
/// All public methods must be awaited from outside the actor.
actor ProjectDetailsCache {
    // MARK: - Singleton
    static let shared = ProjectDetailsCache()

    // MARK: - Private properties
    private let fileManager = FileManager.default
    private let cacheDirectory: URL
    private var inMemory: [UUID: CachedProjectDetails] = [:]

    private init() {
        // Create a sub-directory inside Library/Caches to store our JSON snapshots.
        let base = fileManager.urls(for: .cachesDirectory, in: .userDomainMask).first!
        cacheDirectory = base.appendingPathComponent("project_details_cache", isDirectory: true)
        if !fileManager.fileExists(atPath: cacheDirectory.path) {
            try? fileManager.createDirectory(at: cacheDirectory, withIntermediateDirectories: true)
        }
    }

    // MARK: - Public API

    /// Returns the cached snapshot for a project if it exists on disk or in memory.
    func cachedSnapshot(for projectId: UUID) -> CachedProjectDetails? {
        if let snapshot = inMemory[projectId] { return snapshot }
        let url = fileURL(for: projectId)
        guard let data = try? Data(contentsOf: url) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard let snapshot = try? decoder.decode(CachedProjectDetails.self, from: data) else { return nil }
        inMemory[projectId] = snapshot
        return snapshot
    }

    /// Persists a snapshot both in memory and on disk.
    func save(snapshot: CachedProjectDetails) {
        inMemory[snapshot.projectId] = snapshot
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(snapshot) else { return }
        try? data.write(to: fileURL(for: snapshot.projectId), options: .atomic)
    }

    /// Synchronises cache with backend. If remote data hasn't changed, returns cached snapshot (if any).
    /// Otherwise, downloads fresh data, updates cache and returns new snapshot.
    @discardableResult
    func sync(projectId: UUID) async throws -> CachedProjectDetails {
        // 1. Fetch remote data using existing ports
        let remotePhases = try await ProjectDetailsPort.IN.fetchPhases(projectId: projectId)
        // Fetch **all** blueprints for the project (across every phase). We intentionally pass
        // `phaseId: nil` so that the backend returns drawings regardless of phase assignment.
        // This fixes a bug where projects that have multiple phases but no blueprints in the
        // *first* phase would render an empty screen even though other phases contained data.
        let remoteBlueprints = try await ProjectDetailsPort.IN.fetchBlueprints(
            projectId: projectId,
            phaseId: nil,
            showUnassigned: false
        )

        let remoteLast = CachedProjectDetails.computeLastModified(phases: remotePhases, blueprints: remoteBlueprints)

        if let cached = cachedSnapshot(for: projectId), cached.lastModified >= remoteLast {
            // Cached data is up-to-date – no need to overwrite disk.
            return cached
        }

        // 2. Update cache with new snapshot.
        let snapshot = CachedProjectDetails(projectId: projectId, phases: remotePhases, blueprints: remoteBlueprints, lastModified: remoteLast)
        save(snapshot: snapshot)
        return snapshot
    }

    /// Forces a fresh sync with the backend, ignoring cache timestamps.
    /// Use this when you want to ensure the latest data is fetched (e.g., after deletions).
    @discardableResult
    func forceSync(projectId: UUID) async throws -> CachedProjectDetails {
        // 1. Fetch remote data using existing ports
        let remotePhases = try await ProjectDetailsPort.IN.fetchPhases(projectId: projectId)
        let remoteBlueprints = try await ProjectDetailsPort.IN.fetchBlueprints(
            projectId: projectId,
            phaseId: nil,
            showUnassigned: false
        )

        let remoteLast = CachedProjectDetails.computeLastModified(phases: remotePhases, blueprints: remoteBlueprints)

        // 2. Always update cache with new snapshot (force refresh)
        let snapshot = CachedProjectDetails(projectId: projectId, phases: remotePhases, blueprints: remoteBlueprints, lastModified: remoteLast)
        save(snapshot: snapshot)
        return snapshot
    }

    /// Invalidates the cache for a specific project, forcing fresh data on next access.
    func invalidate(projectId: UUID) {
        inMemory.removeValue(forKey: projectId)
        let url = fileURL(for: projectId)
        try? fileManager.removeItem(at: url)
    }

    /// Convenience helper to update cache when only blueprints are mutated locally (e.g. after add/delete).
    func updateSnapshot(projectId: UUID, phases: [ProjectPhase], blueprints: [Blueprint]) {
        let newLast = CachedProjectDetails.computeLastModified(phases: phases, blueprints: blueprints)
        let snapshot = CachedProjectDetails(projectId: projectId, phases: phases, blueprints: blueprints, lastModified: newLast)
        save(snapshot: snapshot)
    }

    // MARK: - Helpers
    private func fileURL(for projectId: UUID) -> URL {
        cacheDirectory.appendingPathComponent("\(projectId).json", isDirectory: false)
    }
} 