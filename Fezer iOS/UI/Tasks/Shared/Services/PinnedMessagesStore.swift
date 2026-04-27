import Foundation

final class PinnedMessagesStore {
    private let defaults = UserDefaults.standard
    private func key(_ taskId: UUID) -> String { "fezer.pins.\(taskId.uuidString)" }
    func loadPins(for taskId: UUID) -> Set<UUID> {
        if let arr = defaults.array(forKey: key(taskId)) as? [String] {
            return Set(arr.compactMap { UUID(uuidString: $0) })
        }
        return []
    }
    func savePins(_ pins: [UUID], for taskId: UUID) {
        let arr = pins.map { $0.uuidString }
        defaults.set(arr, forKey: key(taskId))
    }
}
