import Foundation
import SwiftUI

/// Lightweight wrapper used by the Pages UI to present a blueprint.
/// Keeps UI requirements separate from the persistence model.
struct PagesDisplayModel: Identifiable, Hashable {
    let id: UUID
    let blueprint: Blueprint
    var isSelected: Bool
} 