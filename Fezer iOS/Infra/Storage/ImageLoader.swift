import CryptoKit
import Foundation
import UIKit
import Supabase

enum ImageLoader {
    private static let memory = NSCache<NSString, UIImage>()
    private static let diskFolder: URL = {
        let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first!
        let u = base.appendingPathComponent("fezer-storage-images", isDirectory: true)
        try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
        return u
    }()

    static func loadImage(from urlString: String, supabase: SupabaseClient) async -> UIImage? {
        let trimmed = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let cacheKey = stableCacheKey(for: trimmed)
        if let cached = memory.object(forKey: cacheKey as NSString) {
            return cached
        }

        let diskURL = diskFolder.appendingPathComponent(digestHex(cacheKey) + ".img")
        if let data = try? Data(contentsOf: diskURL), let image = UIImage(data: data) {
            memory.setObject(image, forKey: cacheKey as NSString)
            return image
        }

        guard let url = URL(string: trimmed) else { return nil }

        let data: Data?
        if let (bucket, path) = parseSupabaseStoragePath(from: url) {
            data = try? await SupabaseStorageRemoteData.load(bucket: bucket, path: path, supabase: supabase)
        } else {
            data = try? await fetchHTTPData(url: url)
        }

        guard let raw = data, let image = UIImage(data: raw) else { return nil }
        try? raw.write(to: diskURL, options: .atomic)
        memory.setObject(image, forKey: cacheKey as NSString)
        return image
    }

    /// Normalizes storage URLs so cache keys stay stable when query tokens rotate.
    private static func stableCacheKey(for urlString: String) -> String {
        guard let url = URL(string: urlString),
              let (bucket, path) = parseSupabaseStoragePath(from: url)
        else {
            return urlString
        }
        return "supabase:\(bucket):\(path)"
    }

    private static func fetchHTTPData(url: URL) async throws -> Data {
        var request = URLRequest(url: url)
        request.timeoutInterval = 20
        request.cachePolicy = .returnCacheDataElseLoad
        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw URLError(.badServerResponse)
        }
        return data
    }

    private static func digestHex(_ string: String) -> String {
        let digest = SHA256.hash(data: Data(string.utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    private static func parseSupabaseStoragePath(from url: URL) -> (bucket: String, path: String)? {
        let parts = url.pathComponents.filter { $0 != "/" }
        guard let objectIdx = parts.firstIndex(of: "object") else { return nil }
        var idx = objectIdx + 1
        if idx < parts.count, parts[idx] == "public" || parts[idx] == "authenticated" { idx += 1 }
        guard idx < parts.count else { return nil }
        let bucket = parts[idx]
        let pathParts = parts.suffix(from: idx + 1)
        guard !bucket.isEmpty, !pathParts.isEmpty else { return nil }
        return (bucket, pathParts.joined(separator: "/"))
    }
}
