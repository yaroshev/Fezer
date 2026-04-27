import Foundation

/// Secure configuration for AI service API keys.
///
/// Resolution order for `apiKey`:
/// 1. Keychain (Developer → Environment, or `setApiKey`)
/// 2. **Info.plist** `GEMINI_API_KEY` in `Misc/Fezer-Info.plist` (empty / placeholder ignored)
/// 3. **DEBUG:** `FEZER_GEMINI_API_KEY` environment variable (Xcode scheme)
/// 4. **DEBUG:** `LocalSecrets.plist` in the app bundle — copy `Misc/LocalSecrets.plist.example`
///    to `Misc/LocalSecrets.plist`, add your key, rebuild (file is gitignored; embedded only on Debug via XcodeGen script)
class AIConfig {
    static let shared = AIConfig()
    
    private let keychainApiKeyKey = "gemini_api_key"
    
    private static let placeholderGeminiKey = "PASTE_YOUR_GOOGLE_GEMINI_OR_VERTEX_API_KEY_HERE"
    
    private init() {}
    
    private func trimmedKeychainApiKey() -> String? {
        do {
            if let data = try AIKeychain.get(key: keychainApiKeyKey) {
                let str = String(decoding: data, as: UTF8.self)
                let trimmed = str.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines)
                if !trimmed.isEmpty { return trimmed }
            }
        } catch {
            // Ignore and fall through
        }
        return nil
    }
    
    private func trimmedInfoPlistGeminiKey() -> String? {
        guard let raw = Bundle.main.object(forInfoDictionaryKey: "GEMINI_API_KEY") as? String else { return nil }
        let trimmed = raw.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines)
        if trimmed.isEmpty { return nil }
        if trimmed == Self.placeholderGeminiKey { return nil }
        return trimmed
    }
    
    /// Gemini API key: Keychain, then Info.plist, then DEBUG-only env / LocalSecrets.
    var apiKey: String? {
        if let k = trimmedKeychainApiKey() { return k }
        if let k = trimmedInfoPlistGeminiKey() { return k }
        #if DEBUG
        if let env = ProcessInfo.processInfo.environment["FEZER_GEMINI_API_KEY"] {
            let trimmed = env.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines)
            if !trimmed.isEmpty { return trimmed }
        }
        if let url = Bundle.main.url(forResource: "LocalSecrets", withExtension: "plist"),
           let dict = NSDictionary(contentsOf: url) as? [String: Any],
           let raw = dict["GEMINI_API_KEY"] as? String {
            let trimmed = raw.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines)
            if !trimmed.isEmpty, trimmed != Self.placeholderGeminiKey {
                return trimmed
            }
        }
        #endif
        return nil
    }
    
    /// Where the active key is coming from (for Developer → Environment).
    var apiKeySourceLabel: String {
        if trimmedKeychainApiKey() != nil { return "Keychain" }
        if trimmedInfoPlistGeminiKey() != nil { return "Info.plist" }
        #if DEBUG
        if let env = ProcessInfo.processInfo.environment["FEZER_GEMINI_API_KEY"],
           !env.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines).isEmpty {
            return "Environment"
        }
        if let url = Bundle.main.url(forResource: "LocalSecrets", withExtension: "plist"),
           let dict = NSDictionary(contentsOf: url) as? [String: Any],
           let raw = dict["GEMINI_API_KEY"] as? String {
            let trimmed = raw.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines)
            if !trimmed.isEmpty, trimmed != Self.placeholderGeminiKey {
                return "LocalSecrets.plist"
            }
        }
        #endif
        return "Not set"
    }
    
    /// Configure or rotate the API key at runtime. Stored in Keychain.
    func setApiKey(_ value: String?) {
        let trimmed = value?.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines) ?? ""
        if trimmed.isEmpty {
            _ = try? AIKeychain.delete(key: keychainApiKeyKey)
            return
        }
        if let data = trimmed.data(using: .utf8) {
            _ = try? AIKeychain.set(key: keychainApiKeyKey, value: data)
        }
    }
    
    /// Check if AI is properly configured
    var isConfigured: Bool {
        return apiKey != nil
    }
}
