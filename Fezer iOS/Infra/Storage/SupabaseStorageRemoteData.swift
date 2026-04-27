import Foundation
import Supabase

/// Loads storage objects via HTTP (public or signed URL) so responses honor `Cache-Control` and `URLCache`.
/// Falls back to the Storage SDK `download` only when HTTP fetch fails.
enum SupabaseStorageRemoteData {
    static func load(bucket: String, path: String, supabase: SupabaseClient) async throws -> Data {
        let publicURL = try supabase.storage.from(bucket).getPublicURL(path: path)
        if let data = try await fetchGET(url: publicURL, cachePolicy: .returnCacheDataElseLoad) {
            return data
        }

        let signed = try await supabase.storage.from(bucket).createSignedURL(path: path, expiresIn: 3600)
        if let data = try await fetchGET(url: signed, cachePolicy: .returnCacheDataElseLoad) {
            return data
        }

        return try await supabase.storage.from(bucket).download(path: path)
    }

    private static func fetchGET(url: URL, cachePolicy: URLRequest.CachePolicy) async throws -> Data? {
        var request = URLRequest(url: url)
        request.cachePolicy = cachePolicy
        request.timeoutInterval = 45
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { return nil }
        guard (200...299).contains(http.statusCode), !data.isEmpty else { return nil }
        return data
    }
}
