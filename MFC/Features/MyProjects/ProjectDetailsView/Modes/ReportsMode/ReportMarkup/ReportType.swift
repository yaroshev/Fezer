import Foundation
import SwiftUI

/// High‐level classification of reports. This will be chosen by the user when starting a new draft.
public enum ReportType: String, CaseIterable, Identifiable, Codable {
    case progress
    case inspection
    case safety

    // MARK: – Identifiable
    public var id: String { rawValue }

    // MARK: – Convenience helpers
    public var displayName: String {
        switch self {
        case .progress: return "Progress"
        case .inspection: return "Inspection"
        case .safety: return "Safety"
        }
    }

    /// Primary brand colour that represents the report kind in the UI (badges, chips, etc.).
    public var accentColor: Color {
        switch self {
        case .progress: return .accentColor
        case .inspection: return .orange
        case .safety: return .red
        }
    }
} 