import Foundation
import Combine

/// Abstraction over draft persistence. Allows local-first storage with future cloud sync.
protocol ReportRepository {
    var draftsPublisher: AnyPublisher<[ReportDraft], Never> { get }
    func drafts(for projectId: UUID) -> [ReportDraft]
    func save(_ draft: ReportDraft) throws
    func delete(id: UUID, projectId: UUID) throws
}

/// File-based repository storing drafts in JSON under ~/Application Support/Reports/{projectId}.json
final class LocalDraftStore: ReportRepository, ObservableObject {
    static let shared = LocalDraftStore()

    @Published private var draftsByProject: [UUID: [ReportDraft]] = [:]
    private let queue = DispatchQueue(label: "LocalDraftStore")

    private init() { loadAllFromDisk() }

    // MARK: - ReportRepository
    var draftsPublisher: AnyPublisher<[ReportDraft], Never> {
        $draftsByProject.map { $0.values.flatMap { $0 } }.eraseToAnyPublisher()
    }

    func drafts(for projectId: UUID) -> [ReportDraft] {
        draftsByProject[projectId] ?? []
    }

    func save(_ draft: ReportDraft) throws {
        try queue.sync {
            var arr = draftsByProject[draft.projectId] ?? []
            if let idx = arr.firstIndex(where: { $0.id == draft.id }) {
                arr[idx] = draft
            } else {
                arr.append(draft)
            }
            draftsByProject[draft.projectId] = arr
            try persist(projectId: draft.projectId, drafts: arr)
        }
    }

    func delete(id: UUID, projectId: UUID) throws {
        try queue.sync {
            guard var arr = draftsByProject[projectId] else { return }
            arr.removeAll { $0.id == id }
            draftsByProject[projectId] = arr
            try persist(projectId: projectId, drafts: arr)
        }
    }

    // MARK: - Persistence helpers
    private func persist(projectId: UUID, drafts: [ReportDraft]) throws {
        let url = fileURL(for: projectId)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let data = try JSONEncoder().encode(drafts)
        try data.write(to: url, options: .atomic)
    }

    private func loadAllFromDisk() {
        let dir = baseDirectory()
        guard let files = try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil) else { return }
        for file in files where file.pathExtension == "json" {
            guard let data = try? Data(contentsOf: file),
                  let drafts = try? JSONDecoder().decode([ReportDraft].self, from: data),
                  let projectId = UUID(uuidString: file.deletingPathExtension().lastPathComponent) else { continue }
            draftsByProject[projectId] = drafts
        }
    }

    private func fileURL(for projectId: UUID) -> URL {
        baseDirectory().appendingPathComponent(projectId.uuidString).appendingPathExtension("json")
    }

    private func baseDirectory() -> URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
            .appendingPathComponent("Reports", isDirectory: true)
    }
} 