import SwiftUI

extension PlanTaskDetailPage {
    // MARK: - Stream

    static let streamFirstPageCount = 7
    static let streamLoadMorePageCount = 20
    static let auxiliaryTimelineFetchLimit = 200

    var streamMergedRowsNewestFirst: [PlanHistoryDisplayItem] {
        PlanHistoryDisplayItem.merged(from: streamEvents)
            .sorted { $0.sortDate > $1.sortDate }
    }

    var streamSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button {
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                withAnimation(Self.planMetaDrawerAnimation) {
                    streamExpanded.toggle()
                }
            } label: {
                HStack(spacing: 8) {
                    Text("STREAM")
                        .font(.system(size: 10, weight: .bold))
                        .tracking(0.55)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 11, weight: .bold))
                        .rotationEffect(.degrees(streamExpanded ? 180 : 0))
                }
                .foregroundStyle(contextCardTitleColor(isActive: streamExpanded, accent: tint))
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
                .padding(.vertical, 12)
                .padding(.horizontal, 10)
                .background {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(contextCardInactiveSurface)
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Stream")
            .accessibilityHint(streamExpanded ? "Hide activity" : "Show activity")

            if streamExpanded {
                if !streamLoaded {
                    ProgressView()
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.vertical, 8)
                } else if streamEvents.isEmpty {
                    Text("No activity yet")
                        .font(.system(size: 13))
                        .foregroundStyle(.tertiary)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.vertical, 8)
                } else {
                    let streamRows = streamMergedRowsNewestFirst
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(streamRows.enumerated()), id: \.element.id) { idx, item in
                            PlanTaskHistoryEventRow(
                                item: item,
                                tint: tint,
                                style: .inline,
                                nameForActor: { historyActorDisplayName($0) }
                            )
                            .padding(.vertical, 10)
                            if idx < streamRows.count - 1 {
                                Divider()
                                    .opacity(0.28)
                                    .padding(.leading, 52)
                            }
                        }
                        if streamHasMore {
                            Button {
                                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                                Task { await loadStreamPage(reset: false) }
                            } label: {
                                HStack(spacing: 8) {
                                    if streamLoadingMore {
                                        ProgressView()
                                    }
                                    Text("Load more")
                                        .font(.system(size: 13, weight: .semibold))
                                        .foregroundStyle(tint)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.vertical, 4)
                            }
                            .buttonStyle(.plain)
                            .disabled(streamLoadingMore)
                            .accessibilityLabel("Load more events")
                        }
                    }
                }
            }
        }
    }

    /// Names for stream lines — prefers loaded participants, then task meta, then cached lookups (former participants stay named).
    func historyActorDisplayName(_ userId: UUID?) -> String {
        guard let userId else { return "Someone" }
        if let p = participantsVM.participants.first(where: { $0.userId == userId }) {
            return p.displayName
        }
        if let cached = historyActorNameCache[userId] {
            return cached
        }
        if userId == task.createdBy,
           let n = task.creatorFullName?.trimmingCharacters(in: .whitespacesAndNewlines),
           !n.isEmpty {
            return n
        }
        if userId == task.assignedTo,
           let n = task.assignedFullName?.trimmingCharacters(in: .whitespacesAndNewlines),
           !n.isEmpty {
            return n
        }
        if userId == authManager.currentUser?.id {
            return authManager.currentUser?.displayName ?? "You"
        }
        return "Someone"
    }

    // MARK: - Plan actions

    /// Matches `TaskDetailViewModel` / Who sheet: creator, assignee with flag, or collaborator edge.
    var planCanEditTaskDescription: Bool {
        guard let me = authManager.currentUser?.id else { return false }
        if task.createdBy == me { return true }
        if task.assignedTo == me { return task.assigneeCanEdit }
        if let p = participantsVM.participants.first(where: { $0.userId == me && $0.managedCollaboratorPermissions }) {
            return p.collaboratorCanEdit == true
        }
        return false
    }

    var isPlanTaskCreator: Bool {
        guard let me = authManager.currentUser?.id,
              let creator = task.createdBy else { return false }
        return me == creator
    }

    /// Non-creators only: assignee with `assignee_can_leave`, or collaborator with `can_leave` on their edge.
    var canLeavePlanTask: Bool {
        guard let me = authManager.currentUser?.id else { return false }
        guard task.createdBy != me else { return false }
        switch task.taskStatus {
        case .completed, .cancelled: return false
        default: break
        }
        if task.assignedTo == me {
            return task.assigneeCanLeave
        }
        if let p = participantsVM.participants.first(where: { $0.userId == me && $0.managedCollaboratorPermissions }) {
            return p.collaboratorCanLeave == true
        }
        return false
    }

    var planLeaveConfirmationDetail: String {
        guard let uid = authManager.currentUser?.id else { return "" }
        let isAssigneeLeaving = task.assignedTo == uid && task.createdBy != uid
        return isAssigneeLeaving
            ? "You will be unassigned from this task. The task creator can reassign it."
            : "You will be removed from this task (collaborator or shared access)."
    }

    func planActorDisplayName() -> String {
        let raw = authManager.currentUser?.displayName.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !raw.isEmpty { return raw }
        return authManager.currentUser?.email ?? "Someone"
    }

    func performPlanDelete() async {
        await MainActor.run { planParticipantActionBusy = true }
        do {
            try await Store.shared.deleteTask(task.id)
            await MainActor.run {
                UINotificationFeedbackGenerator().notificationOccurred(.success)
            }
        } catch {
            await MainActor.run { UINotificationFeedbackGenerator().notificationOccurred(.error) }
        }
        await MainActor.run { planParticipantActionBusy = false }
    }

    func performPlanLeave() async {
        guard let me = authManager.currentUser?.id else { return }
        let name = planActorDisplayName()
        await MainActor.run { planParticipantActionBusy = true }
        do {
            if task.assignedTo == me, task.createdBy != me {
                try await Store.shared.unassignTask(task.id, by: me)
                _ = try await Store.shared.addTaskComment(
                    taskId: task.id,
                    text: "\(name) left the task",
                    by: me,
                    photoUrl: nil
                )
            } else if let p = participantsVM.participants.first(where: { $0.userId == me && $0.managedCollaboratorPermissions }) {
                try await Store.shared.removeCollaborator(p.id)
                _ = try await Store.shared.addTaskComment(
                    taskId: task.id,
                    text: "\(name) left the task",
                    by: me,
                    photoUrl: nil
                )
            } else {
                await MainActor.run { planParticipantActionBusy = false }
                return
            }
            await MainActor.run {
                UINotificationFeedbackGenerator().notificationOccurred(.success)
            }
            await participantsVM.load(taskId: task.id)
        } catch {
            await MainActor.run { UINotificationFeedbackGenerator().notificationOccurred(.error) }
        }
        await MainActor.run { planParticipantActionBusy = false }
    }

    // MARK: - Helpers

    func populateHistoryActorCache(for eventBatch: [Evt]) async {
        let actorIds = Set(eventBatch.compactMap(\.actorId))
        var cache = await MainActor.run { historyActorNameCache }
        let participantsSnapshot = await MainActor.run { participantsVM.participants }
        for id in actorIds {
            if cache[id] != nil { continue }
            if let p = participantsSnapshot.first(where: { $0.userId == id }) {
                cache[id] = p.displayName
                continue
            }
            if id == task.createdBy,
               let n = task.creatorFullName?.trimmingCharacters(in: .whitespacesAndNewlines),
               !n.isEmpty {
                cache[id] = n
                continue
            }
            if id == task.assignedTo,
               let n = task.assignedFullName?.trimmingCharacters(in: .whitespacesAndNewlines),
               !n.isEmpty {
                cache[id] = n
                continue
            }
            if id == authManager.currentUser?.id {
                let dn = authManager.currentUser?.displayName.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                cache[id] = dn.isEmpty ? "You" : dn
                continue
            }
            if let u = try? await Store.shared.lookupUser(id) {
                let dn = u.displayName.trimmingCharacters(in: .whitespacesAndNewlines)
                if !dn.isEmpty { cache[id] = dn }
            }
        }
        await MainActor.run { historyActorNameCache = cache }
    }

    func loadAuxiliaryTimeline() async {
        do {
            var list = try await Store.shared.events(
                objectId: task.id,
                limit: Self.auxiliaryTimelineFetchLimit,
                offset: 0
            )
            list.sort { $0.occurredAt < $1.occurredAt }
            await populateHistoryActorCache(for: list)
            await MainActor.run {
                timelineEvents = list
                timelineLoaded = true
                planLeaveEndSessionVM.loadSessionState(for: task.id, timeline: list)
            }
        } catch {
            await MainActor.run {
                timelineEvents = []
                timelineLoaded = true
            }
        }
    }

    func loadStreamPage(reset: Bool) async {
        if reset {
            await MainActor.run { streamLoadingMore = false }
        } else {
            await MainActor.run { streamLoadingMore = true }
        }
        let limit = reset ? Self.streamFirstPageCount : Self.streamLoadMorePageCount
        let offset = reset ? 0 : await MainActor.run { streamEvents.count }
        do {
            let batch = try await Store.shared.events(objectId: task.id, limit: limit, offset: offset)
            await populateHistoryActorCache(for: batch)
            await MainActor.run {
                if reset {
                    streamEvents = batch
                } else {
                    streamEvents.append(contentsOf: batch)
                }
                streamHasMore = batch.count == limit
                streamLoaded = true
                streamLoadingMore = false
            }
        } catch {
            await MainActor.run {
                if reset { streamEvents = [] }
                streamLoaded = true
                streamHasMore = false
                streamLoadingMore = false
            }
        }
    }
}
