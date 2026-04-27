import Foundation

/// `Cache-Control` values for Supabase Storage uploads (`FileOptions.cacheControl`).
/// Also set default cache rules on buckets in the Supabase Dashboard (Storage → bucket → configuration).
enum StorageCacheControl {
    /// Same storage key is overwritten (avatar, logo, upsert replace). Browsers/CDN should revalidate often.
    static let revalidatedHourly = "3600"
    /// Unique object path per version (UUID in key); safe to cache aggressively on CDN and device.
    static let immutableOneYear = "31536000"
}
