import Foundation

/// Secure configuration for AI service API keys
/// Keys are provided at runtime and stored in Keychain. Nothing is shipped in the app bundle.
class AIConfig {
    static let shared = AIConfig()
    
    private let keychainApiKeyKey = "gemini_api_key"
    
    private init() {}
    
    /// Gemini API key loaded from Keychain (preferred) or DEBUG environment.
    var apiKey: String? {
        // 1) Keychain
        if let data = try? AIKeychain.get(key: keychainApiKeyKey), let str = data.flatMap({ String(data: $0, encoding: .utf8) }) {
            let trimmed = str.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty { return trimmed }
        }
        // 2) DEBUG only: environment variable for local dev
        #if DEBUG
        if let env = ProcessInfo.processInfo.environment["FEZER_GEMINI_API_KEY"] {
            let trimmed = env.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty { return trimmed }
        }
        #endif
        return nil
    }
    
    /// Configure or rotate the API key at runtime. Stored in Keychain.
    func setApiKey(_ value: String?) {
        let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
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
