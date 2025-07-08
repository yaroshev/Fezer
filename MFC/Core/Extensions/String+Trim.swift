import Foundation

extension String {
    /// Returns the string with surrounding whitespace/newlines removed.
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
    /// Returns `nil` if the string is empty after trimming, otherwise the trimmed string.
    var trimmedIfNotEmpty: String? {
        let t = trimmed
        return t.isEmpty ? nil : t
    }
} 