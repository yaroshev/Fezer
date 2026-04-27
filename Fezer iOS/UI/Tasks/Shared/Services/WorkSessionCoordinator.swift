import Foundation
import UIKit

// MARK: - End-session documents (staged in UI, uploaded with session end)

struct WorkSessionEndDocument: Identifiable, Equatable {
    let id: UUID
    let fileName: String
    let data: Data
    let mimeType: String

    init(fileName: String, data: Data, mimeType: String) {
        self.id = UUID()
        self.fileName = fileName
        self.data = data
        self.mimeType = mimeType
    }
}

// MARK: - UIImage (session photos)

private extension UIImage {
    /// `jpegData` can fail for some picker images (wide gamut / non-standard backing); flatten then encode.
    func fezerWorkSessionJPEGData(compressionQuality: CGFloat = 0.85) -> Data? {
        if let d = jpegData(compressionQuality: compressionQuality) { return d }
        let format = UIGraphicsImageRendererFormat.default()
        format.opaque = false
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        let flattened = renderer.image { _ in
            draw(in: CGRect(origin: .zero, size: size))
        }
        return flattened.jpegData(compressionQuality: compressionQuality)
    }
}

enum WorkSessionError: LocalizedError {
    case invalidInput
    case emptyWorkSummary
    case noActiveSession
    case unauthorized
    /// Another task already has an in-progress work session (timer).
    case anotherTaskInProgress
    /// Submitting completion for creator review requires a photo or document.
    case missingCompletionEvidence

    var errorDescription: String? {
        switch self {
        case .invalidInput: return "Please describe what you will be doing."
        case .emptyWorkSummary: return "Please describe what you have done."
        case .noActiveSession: return "No active session to end."
        case .unauthorized: return "You must be signed in."
        case .anotherTaskInProgress:
            return "End your current task session before starting a different one."
        case .missingCompletionEvidence:
            return "Add at least one photo or document for the creator to review your completion."
        }
    }
}

/// Begins / ends task work sessions through `Store` (single gateway), keeping `UserDefaults` + `TaskWorkSessionStore` in sync.
enum WorkSessionCoordinator {

    /// Sign-out clears local `UserDefaults` blobs; the server may still show an open session (start comment without end).
    /// Rebuild local timer state from the task timeline so Stop / `endSession` work after the same user signs back in.
    /// - Important: Pass an empty `events` array only before the first fetch — we skip clearing stale local state when `events` is empty.
    @MainActor
    static func rehydrateLocalSessionIfNeeded(taskId: UUID, events: [Evt]) {
        guard let user = AuthManager.shared.currentUser else { return }
        TaskWorkSessionStore.shared.publishFromDisk()

        let openOnThisTask = PlanWorkSessionActivityBuilder.activeRowsOnly(from: events)
            .filter { $0.start.objectId == taskId && $0.actorId == user.id }

        if let row = openOnThisTask.first {
            if TaskWorkSessionStore.shared.isLocalWorkSessionActive(for: taskId, currentUserId: user.id) {
                return
            }
            if let active = TaskWorkSessionStore.shared.activeTaskId, active != taskId {
                return
            }
            let sessionNum = row.start.workSessionStartNumber ?? 1
            let data: [String: Any] = [
                "startedAt": row.start.occurredAt.timeIntervalSince1970,
                "sessionNumber": sessionNum,
                "userId": user.id.uuidString,
            ]
            let ud = UserDefaults.standard
            ud.set(data, forKey: TaskWorkSessionStore.sessionKey(for: taskId, userId: user.id))
            ud.set(taskId.uuidString, forKey: TaskWorkSessionStore.activeWorkKey(for: user.id))
            TaskWorkSessionStore.shared.publishFromDisk()
        } else if !events.isEmpty,
                  TaskWorkSessionStore.shared.isLocalWorkSessionActive(for: taskId, currentUserId: user.id) {
            TaskWorkSessionStore.removePersistedSession(for: taskId, userId: user.id, userDefaults: .standard)
            TaskWorkSessionStore.shared.publishFromDisk()
        }
    }

    @MainActor
    static func beginSession(taskId: UUID, workDescription: String, photos: [UIImage]) async throws {
        let trimmed = workDescription.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw WorkSessionError.invalidInput }
        guard let user = AuthManager.shared.currentUser else { throw WorkSessionError.unauthorized }
        TaskWorkSessionStore.shared.publishFromDisk()
        /// One in-flight session per user; same task + double tap = idempotent (avoids duplicate start comments).
        if TaskWorkSessionStore.shared.isLocalWorkSessionActive(for: taskId, currentUserId: user.id) {
            return
        }
        if let active = TaskWorkSessionStore.shared.activeTaskId, active != taskId {
            throw WorkSessionError.anotherTaskInProgress
        }
        guard let taskObj = try await Store.shared.object(id: taskId), taskObj.isTask else {
            throw TaskError.invalidData
        }

        let priorSessions = try await Store.shared.events(objectId: taskId, limit: 200)
            .filter { $0.updateDisplay == .workSession }
            .count
        let sessionNum = priorSessions + 1

        var firstPhotoPath: String?
        for (i, photo) in photos.enumerated() {
            guard let data = photo.fezerWorkSessionJPEGData() else { continue }
            let fileName = "session_start_\(sessionNum)_\(i + 1).jpg"
            let (path, _) = try await TaskService.shared.uploadTaskAttachmentStorageOnly(
                taskId: taskId,
                fileData: data,
                fileName: fileName
            )
            if firstPhotoPath == nil { firstPhotoPath = path }
        }

        try await Store.shared.addTaskComment(
            taskId: taskId,
            text: trimmed,
            by: user.id,
            photoUrl: firstPhotoPath,
            workSessionStartNumber: sessionNum
        )

        if taskObj.taskStatus == .upcoming {
            try await Store.shared.setTaskStatus(taskId, status: .active, by: user.id)
        }

        let data: [String: Any] = [
            "startedAt": Date().timeIntervalSince1970,
            "sessionNumber": sessionNum,
            "userId": user.id.uuidString,
        ]
        let ud = UserDefaults.standard
        ud.set(data, forKey: TaskWorkSessionStore.sessionKey(for: taskId, userId: user.id))
        ud.set(taskId.uuidString, forKey: TaskWorkSessionStore.activeWorkKey(for: user.id))

        TaskWorkSessionStore.shared.publishFromDisk()
    }

    @MainActor
    static func endSession(
        taskId: UUID,
        workDone: String,
        challenges: String,
        markTaskComplete: Bool,
        photos: [UIImage] = [],
        documents: [WorkSessionEndDocument] = []
    ) async throws {
        let trimmedDone = workDone.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedDone.isEmpty else { throw WorkSessionError.emptyWorkSummary }

        guard let user = AuthManager.shared.currentUser else { throw WorkSessionError.unauthorized }
        let ud = UserDefaults.standard
        let sessionKey = TaskWorkSessionStore.sessionKey(for: taskId, userId: user.id)
        guard let data = ud.dictionary(forKey: sessionKey),
              let startTs = data["startedAt"] as? TimeInterval else {
            throw WorkSessionError.noActiveSession
        }
        if let uidStr = data["userId"] as? String,
           let stored = UUID(uuidString: uidStr),
           stored != user.id {
            throw WorkSessionError.noActiveSession
        }
        let sessionNum = data["sessionNumber"] as? Int ?? 1

        let start = Date(timeIntervalSince1970: startTs)
        let duration = Date().timeIntervalSince(start)
        let hours = duration / 3600

        guard let taskObj = try await Store.shared.object(id: taskId) else {
            throw TaskError.invalidData
        }
        /// Must match `Store.completeTask` (non-creator → creator review) — do not rely on UI flags (`orbOpenTasks` can omit `created_by`).
        let completionNotifiesCreator = (taskObj.createdBy != nil && taskObj.createdBy != user.id)

        var firstPhotoPath: String?
        for (i, photo) in photos.enumerated() {
            guard let jpeg = photo.fezerWorkSessionJPEGData() else { continue }
            let fileName = "session_end_\(sessionNum)_\(i + 1).jpg"
            let (path, _) = try await TaskService.shared.uploadTaskAttachmentStorageOnly(
                taskId: taskId,
                fileData: jpeg,
                fileName: fileName
            )
            if firstPhotoPath == nil { firstPhotoPath = path }
            else {
                _ = try await Store.shared.addTaskComment(
                    taskId: taskId,
                    text: "Completion photo \(i + 1)",
                    by: user.id,
                    photoUrl: path
                )
            }
        }

        var firstDocumentPath: String?
        for doc in documents {
            let (path, _) = try await TaskService.shared.uploadTaskAttachmentStorageOnly(
                taskId: taskId,
                fileData: doc.data,
                fileName: doc.fileName
            )
            if firstDocumentPath == nil { firstDocumentPath = path }
            _ = try await Store.shared.addTaskComment(
                taskId: taskId,
                text: "Completion document: \(doc.fileName)",
                by: user.id,
                photoUrl: path
            )
        }

        let hasCompletionEvidence = firstPhotoPath != nil || firstDocumentPath != nil
        if completionNotifiesCreator, markTaskComplete, !hasCompletionEvidence {
            throw WorkSessionError.missingCompletionEvidence
        }

        let workLogAttachmentPath = firstPhotoPath ?? firstDocumentPath

        let ch = challenges.trimmingCharacters(in: .whitespacesAndNewlines)
        let challengesLine = ch.isEmpty ? "None noted" : ch
        let completeLine = markTaskComplete ? "Yes" : "No"
        let sessionComment = [
            "What I did: \(trimmedDone)",
            "Challenges: \(challengesLine)",
            "Task complete: \(completeLine)",
        ].joined(separator: "\n")

        try await Store.shared.logWorkSession(
            taskId: taskId,
            hours: hours,
            by: user.id,
            photoUrl: workLogAttachmentPath,
            comment: sessionComment
        )

        let currentActual = taskObj.actualHours ?? 0
        let newActual = currentActual + hours
        try await Store.shared.setTaskProgress(
            taskId,
            percent: taskObj.progress ?? 0,
            estimatedHours: taskObj.estimatedHours,
            actualHours: newActual
        )

        if markTaskComplete {
            try await Store.shared.completeTask(taskId, by: user.id, hoursLogged: nil)
        }

        TaskWorkSessionStore.removePersistedSession(for: taskId, userId: user.id, userDefaults: ud)

        TaskWorkSessionStore.shared.publishFromDisk()
    }
}
