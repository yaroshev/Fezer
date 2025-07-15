import Foundation

/// Caches signed URLs generated for individual blueprints so we don't
/// request a new presigned link every time the user switches pages.
/// The store lives in-memory for the lifetime of the application because
/// Supabase URLs have relatively short TTLs (≤ 1 h) and should not be
/// persisted across launches.
actor SignedURLCache {
    // MARK: - Singleton
    static let shared = SignedURLCache()

    // MARK: - Types
    private struct Entry {
        let url: URL
        let expiry: Date
    }

    // MARK: - Storage
    private var storage: [UUID: Entry] = [:]

    // MARK: - Public API
    /// Returns a valid cached URL for the given blueprint if one exists and
    /// hasn't expired yet.
    func urlIfValid(for blueprintId: UUID) -> URL? {
        if let entry = storage[blueprintId], entry.expiry > Date() {
            return entry.url
        }
        // Drop stale entry
        storage.removeValue(forKey: blueprintId)
        return nil
    }

    /// Stores a newly minted signed URL.
    /// - Parameters:
    ///   - url: The signed URL returned by Supabase.
    ///   - blueprintId: ID of the blueprint the URL belongs to.
    ///   - expiresIn: TTL in seconds (the same value we passed when creating the link).
    func store(url: URL, for blueprintId: UUID, expiresIn: TimeInterval) {
        // Keep a 2-minute safety margin to avoid using an already invalid link.
        let expiry = Date().addingTimeInterval(expiresIn - 120)
        storage[blueprintId] = Entry(url: url, expiry: expiry)
    }

    /// Removes any cached URL for the supplied blueprint.
    func invalidate(blueprintId: UUID) {
        storage.removeValue(forKey: blueprintId)
    }
} 