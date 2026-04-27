import Foundation

// MARK: - Inspection Draft (persistent, per-tool)

struct InspectionDraft: Codable, Identifiable {
    let id: UUID
    let toolId: UUID
    let toolName: String
    let templateId: UUID
    var state: [String: InspectionFieldValue]
    var photoData: [Data]
    var nextInspectionDue: Date
    var enableReminder: Bool
    let savedAt: Date

    init(
        id: UUID = UUID(),
        toolId: UUID,
        toolName: String,
        templateId: UUID,
        state: [String: InspectionFieldValue] = [:],
        photoData: [Data] = [],
        nextInspectionDue: Date,
        enableReminder: Bool,
        savedAt: Date = Date()
    ) {
        self.id = id
        self.toolId = toolId
        self.toolName = toolName
        self.templateId = templateId
        self.state = state
        self.photoData = photoData
        self.nextInspectionDue = nextInspectionDue
        self.enableReminder = enableReminder
        self.savedAt = savedAt
    }
}

// MARK: - Inspection Draft Store

final class InspectionDraftStore: ObservableObject {
    static let shared = InspectionDraftStore()

    @Published private(set) var draftsByToolId: [UUID: InspectionDraft] = [:]
    private let queue = DispatchQueue(label: "InspectionDraftStore")
    private let fileManager = FileManager.default

    private init() {
        loadFromDisk()
    }

    func draft(for toolId: UUID) -> InspectionDraft? {
        queue.sync { draftsByToolId[toolId] }
    }

    func drafts(for toolIds: [UUID]) -> [UUID: InspectionDraft] {
        queue.sync {
            var result: [UUID: InspectionDraft] = [:]
            for id in toolIds {
                if let d = draftsByToolId[id] { result[id] = d }
            }
            return result
        }
    }

    func save(_ draft: InspectionDraft) {
        queue.async { [weak self] in
            guard let self else { return }
            self.draftsByToolId[draft.toolId] = draft
            self.persist()
        }
    }

    func remove(toolId: UUID) {
        queue.async { [weak self] in
            guard let self else { return }
            self.draftsByToolId.removeValue(forKey: toolId)
            self.persist()
        }
    }

    func removeAll() {
        queue.async { [weak self] in
            guard let self else { return }
            self.draftsByToolId.removeAll()
            self.persist()
        }
    }

    func hasDraft(for toolId: UUID) -> Bool {
        draft(for: toolId) != nil
    }

    // MARK: - Persistence

    private var fileURL: URL {
        fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
            .appendingPathComponent("InspectionDrafts", isDirectory: true)
            .appendingPathComponent("drafts.json")
    }

    private struct Storage: Codable {
        let entries: [Entry]
    }
    private struct Entry: Codable {
        let toolId: String
        let draft: InspectionDraft
    }

    private func persist() {
        let url = fileURL
        let dir = url.deletingLastPathComponent()
        try? fileManager.createDirectory(at: dir, withIntermediateDirectories: true)
        let entries = draftsByToolId.map { Entry(toolId: $0.key.uuidString, draft: $0.value) }
        let storage = Storage(entries: entries)
        let data = (try? JSONEncoder().encode(storage)) ?? Data()
        try? data.write(to: url, options: .atomic)
        DispatchQueue.main.async { [weak self] in
            self?.objectWillChange.send()
        }
    }

    private func loadFromDisk() {
        queue.async { [weak self] in
            guard let self else { return }
            let url = self.fileURL
            guard let data = try? Data(contentsOf: url),
                  let storage = try? JSONDecoder().decode(Storage.self, from: data) else {
                return
            }
            var result: [UUID: InspectionDraft] = [:]
            for entry in storage.entries {
                if let uuid = UUID(uuidString: entry.toolId) { result[uuid] = entry.draft }
            }
            self.draftsByToolId = result
            DispatchQueue.main.async { self.objectWillChange.send() }
        }
    }
}
