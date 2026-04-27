import Combine
import Network
import SwiftUI
import UIKit

// MARK: - State

enum OrbState: Equatable {
    case idle
    case listening
    case talking
    case waiting
    case offline
}

// MARK: - Executive brief (attention items)

enum ExecutiveCTA: Equatable {
    case getDirections(URL)
    case openTask(UUID)
}

struct ExecutiveBriefItem: Identifiable, Equatable {
    let id: UUID
    let icon: String
    let tint: Color
    let title: String
    let subtitle: String?
    let timeNote: String?
    let primaryLabel: String
    let cta: ExecutiveCTA

    init(
        id: UUID = UUID(),
        icon: String,
        tint: Color = .blue,
        title: String,
        subtitle: String? = nil,
        timeNote: String? = nil,
        primaryLabel: String,
        cta: ExecutiveCTA
    ) {
        self.id = id
        self.icon = icon
        self.tint = tint
        self.title = title
        self.subtitle = subtitle
        self.timeNote = timeNote
        self.primaryLabel = primaryLabel
        self.cta = cta
    }
}

// MARK: - Chat

struct OrbMessage: Identifiable {
    let id: UUID
    let text: String
    let isUser: Bool
    var attachedImages: [UIImage] = []
    var attachedFileName: String? = nil
    /// Attached to the assistant reply that proposed an action. Lifts it onto the Home action card.
    var proposal: AIProposalCard? = nil

    /// Convenience for code that still reads the first (or only) image.
    var attachedImage: UIImage? { attachedImages.first }

    init(
        id: UUID = UUID(),
        text: String,
        isUser: Bool,
        attachedImage: UIImage? = nil,
        attachedImages: [UIImage] = [],
        attachedFileName: String? = nil,
        proposal: AIProposalCard? = nil
    ) {
        self.id = id
        self.text = text
        self.isUser = isUser
        self.attachedImages = attachedImage.map { [$0] + attachedImages } ?? attachedImages
        self.attachedFileName = attachedFileName
        self.proposal = proposal
    }
}

struct TeleportCard: Equatable {
    let icon: String
    let title: String
    let subtitle: String
    let action: TeleportAction

    enum TeleportAction: Equatable {
        case openTask(UUID)
        case getDirections(String)
        case openProject(UUID)
        case viewTools
        case none
    }

    init(icon: String, title: String, subtitle: String, action: TeleportAction = .none) {
        self.icon = icon
        self.title = title
        self.subtitle = subtitle
        self.action = action
    }
}

// MARK: - Expanded sheet chat pane (v2 orb)

/// What the orb **Chat** pane shows: in-orb assistant vs plan task thread.
enum OrbSheetChatPane: Equatable {
    case assistant
    case taskThread
}

// MARK: - ViewModel

@MainActor
final class OrbViewModel: ObservableObject {
    private static let orbSyntheticChatId = UUID(uuidString: "00000000-0000-4000-8000-00000000A11B")!

    @Published var state: OrbState = .idle
    @Published var isChatExpanded: Bool = false
    /// Bumps when UI should present the assistant pane (long-press orb, Ask AI). `OrbContainerView` opens sheet + Chat segment.
    @Published private(set) var assistantPresentationTick: UInt = 0
    /// Drives `expandedChatScroll` when the sheet is on the **Chat** segment.
    @Published var sheetChatPane: OrbSheetChatPane = .assistant
    /// True when the expanded orb **Chat** segment shows a plan task thread — home bottom bar composes into that chat.
    @Published var isOrbTaskThreadComposerActive = false
    /// Task currently bound to `taskChatDetailVM` for the orb task thread + home composer.
    @Published var orbTaskChatFocusedTask: Obj?
    /// Shared with `HomeView`’s floating query row while `isOrbTaskThreadComposerActive` is true.
    let taskChatDetailVM = TaskDetailViewModel()
    @Published var messages: [OrbMessage] = []
    @Published var teleportCard: TeleportCard? = nil
    /// Photos staged in the input bar, sent together with the next message. Max 7.
    @Published var pendingPhotos: [UIImage] = []
    let maxPendingPhotos: Int = 7
    @Published var steps: [NextStep] = []
    @Published var completedStepIDs: Set<UUID> = []
    @Published var executiveBrief: ExecutiveBriefItem?
    @Published private(set) var isOffline = false

    // MARK: - Proposal surfacing on home action card

    /// Top-of-stack proposal rendered on the Home action card. Nil when no action is awaiting approval.
    @Published var pendingProposal: AIProposalCard? = nil
    /// True while the approved proposal is being executed against the DB.
    @Published private(set) var isExecutingProposal = false
    /// Last executed/rejected proposal. UI keeps it briefly so the user can read the confirmation + undo.
    @Published var lastCompletedProposal: AIProposalCard? = nil
    /// Error surfaced while executing a proposal.
    @Published var proposalExecutionError: String?
    /// Resolved assignee for the pending proposal (name, avatar, email). Nil when no `person` param or lookup failed.
    /// UI renders a real avatar instead of the raw email/name string on the card.
    @Published var pendingProposalAssignee: User?
    /// Transient placeholder shown in the floating composer after the user taps **Tweak**. Cleared on first key press.
    /// Makes it obvious what the composer is for ("Tell me what to change…") vs a cold "Ask AI".
    @Published var composerTweakHint: String?

    /// Maps proposal card field labels to their underlying command parameter keys. Single source of truth so
    /// inline edits (tap a field → overwrite value) update both the visible field and the command that will execute.
    private static let fieldLabelToParamKey: [String: String] = [
        "Title": "title",
        "Project": "project",
        "Address": "projectAddress",
        "Location": "unit/location",
        "Assign to": "person",
        "Due": "dueDate",
        "Priority": "priority",
        "Description": "description",
        "Name": "name",
        "Type": "type",
        "Note": "text"
    ]

    /// Jarvis-style contextual action card engine.
    let actionEngine: ActionCardEngine

    /// Plan wizard **Who / What / Where**: bottom bar uses **Search** and mirrors hits on the action card.
    @Published var planWizardSearchQueryBarActive = false {
        didSet {
            actionEngine.setPlanWizardSearchStepsActive(planWizardSearchQueryBarActive)
        }
    }

    /// While Step **What** is active, narrows strip search results to the selected object category + action.
    @Published var planWhatGlobalSearchFilter: PlanWhatGlobalSearchFilter? {
        didSet {
            applyPlanWizardSearchCardFiltered()
        }
    }

    private var lastPlanWizardSearchQuery: String = ""
    private var lastPlanWizardSearchResults = SearchService.Results()

    func syncPlanWizardSearchCard(query: String, results: SearchService.Results) {
        guard planWizardSearchQueryBarActive else { return }
        lastPlanWizardSearchQuery = query
        lastPlanWizardSearchResults = results
        applyPlanWizardSearchCardFiltered()
    }

    /// Re-applies category filtering after `planWhatGlobalSearchFilter` changes (same query/results snapshot).
    func applyPlanWizardSearchCardFiltered() {
        guard planWizardSearchQueryBarActive else { return }
        let filtered = planWhatGlobalSearchFilter.map { $0.filter(lastPlanWizardSearchResults) } ?? lastPlanWizardSearchResults
        actionEngine.applyPlanWizardSearch(query: lastPlanWizardSearchQuery, results: filtered)
    }

    var displayState: OrbState {
        isOffline ? .offline : state
    }

    /// Open tasks for the home orb strip (same cache as refreshContext).
    var orbOpenTasks: [Obj] { cachedTasks }

    var onExecutiveOpenTask: ((UUID) -> Void)?
    var onTeleportAction: ((TeleportCard.TeleportAction) -> Void)?

    // MARK: - Task deep link / push → Home Plan (not `TasksView`)

    /// Set after `handleDeliveredTaskDeepLink`; `OrbContainerView` expands Plan + timeline to this task and clears.
    @Published var pendingNotificationPlanFocusTaskId: UUID?

    /// Creator “permission request” notification: present `TaskDetailSheet` Who UI without the global task list.
    struct ParticipantPermissionsTaskSheet: Identifiable, Equatable {
        let id: UUID
    }

    @Published var participantPermissionsTaskSheet: ParticipantPermissionsTaskSheet?

    private let user: User
    private let store = Store.shared
    private let aiControl = AIControlService.shared
    private var networkMonitor: NWPathMonitor?
    private let monitorQueue = DispatchQueue(label: "com.fezer.networkMonitor")
    private var tasksObserver: NSObjectProtocol?
    private var aiConfigObserver: NSObjectProtocol?
    private var actionEngineObserver: AnyCancellable?
    private var cancellables = Set<AnyCancellable>()
    private var coalescedTaskRealtimeRefresh: Task<Void, Never>?
    /// Supersedes in-flight `refreshContext` when realtime or overlapping calls stack up.
    private var contextRefreshGeneration: UInt = 0

    private var cachedTasks: [Obj] = []
    private var cachedProjects: [Obj] = []

    init(user: User) {
        self.user = user
        self.actionEngine = ActionCardEngine(userId: user.id)
        applyWelcomeMessage()
        tasksObserver = NotificationCenter.default.addObserver(
            forName: NotificationNames.tasksRealtimeChanged,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.coalescedTaskRealtimeRefresh?.cancel()
                self.coalescedTaskRealtimeRefresh = Task { [weak self] in
                    try? await Task.sleep(nanoseconds: 320_000_000)
                    guard !Task.isCancelled, let self else { return }
                    await self.refreshContext()
                }
            }
        }
        aiConfigObserver = NotificationCenter.default.addObserver(
            forName: NotificationNames.aiGeminiConfigChanged,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                if self.messages.count <= 1 {
                    self.applyWelcomeMessage()
                }
            }
        }
        Task { await refreshContext() }
        startNetworkMonitor()

        // `TaskDetailViewModel` is large and chatty. Broadcasting its full `objectWillChange` into the
        // orb re-rendered `HomeView` + `OrbContainerView` on *every* field update (loads, messages, etc.),
        // which reads as app-wide jank. Only the composer bar height affects orb chrome layout.
        taskChatDetailVM.$taskThreadComposerBarMeasuredHeight
            .dropFirst()
            .sink { [weak self] _ in
                guard let self, self.isOrbTaskThreadComposerActive else { return }
                self.objectWillChange.send()
            }
            .store(in: &cancellables)
    }

    deinit {
        if let tasksObserver {
            NotificationCenter.default.removeObserver(tasksObserver)
        }
        if let aiConfigObserver {
            NotificationCenter.default.removeObserver(aiConfigObserver)
        }
        coalescedTaskRealtimeRefresh?.cancel()
        networkMonitor?.cancel()
    }

    private func startNetworkMonitor() {
        let monitor = NWPathMonitor()
        monitor.pathUpdateHandler = { [weak self] path in
            Task { @MainActor in
                self?.isOffline = path.status != .satisfied
            }
        }
        monitor.start(queue: monitorQueue)
        networkMonitor = monitor
    }

    func clearPendingNotificationPlanFocus() {
        pendingNotificationPlanFocusTaskId = nil
    }

    /// Entry point for `PendingDeepLinkState` / push payload: open the **Plan** action surface on this task (or permissions sheet).
    func handleDeliveredTaskDeepLink(id: UUID, openParticipantPermissions: Bool) async {
        if openParticipantPermissions {
            participantPermissionsTaskSheet = ParticipantPermissionsTaskSheet(id: id)
            return
        }
        await refreshContext()
        guard let raw = try? await store.object(id: id), raw.type == V2ObjectType.task.rawValue else { return }
        if !cachedTasks.contains(where: { $0.id == id }) {
            var merged = cachedTasks
            merged.append(raw)
            cachedTasks = TimeDilatorView.sortPlanTasksChronologically(merged)
        }
        let projects = (try? await store.projects(limit: 30)) ?? cachedProjects
        cachedProjects = projects
        actionEngine.updateContext(tasks: cachedTasks, projects: projects)
        updateSteps(from: cachedTasks)
        if let t = cachedTasks.first(where: { $0.id == id }) {
            actionEngine.presentNotificationFocus(on: t)
        }
        pendingNotificationPlanFocusTaskId = id
    }

    func refreshContext() async {
        contextRefreshGeneration &+= 1
        let generation = contextRefreshGeneration

        do {
            let tasks = try await store.visibleTasks(userId: user.id, includeCompleted: false, limit: 25)
            guard generation == contextRefreshGeneration else { return }
            let ordered = TimeDilatorView.sortPlanTasksChronologically(tasks)
            cachedTasks = ordered
            updateSteps(from: ordered)

            await Task.yield()
            guard generation == contextRefreshGeneration else { return }

            let projects = (try? await store.projects(limit: 30)) ?? []
            guard generation == contextRefreshGeneration else { return }
            cachedProjects = projects

            await Task.yield()
            guard generation == contextRefreshGeneration else { return }

            await updateExecutiveBrief(from: ordered)
            guard generation == contextRefreshGeneration else { return }

            actionEngine.updateContext(tasks: ordered, projects: projects)
        } catch {
            guard generation == contextRefreshGeneration else { return }
            executiveBrief = nil
            steps = []
        }
    }

    private func updateExecutiveBrief(from tasks: [Obj]) async {
        guard let task = pickMostActionableTask(from: tasks) else {
            executiveBrief = nil
            return
        }

        let taskEvents = (try? await store.events(objectId: task.id, limit: 80)) ?? []
        let address = resolveTaskAddress(task)

        if let address, !address.isEmpty,
           let encoded = address.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
           let url = URL(string: "maps://?daddr=\(encoded)")
        {
            let subtitle = buildTaskSubtitle(task, address: address)
            executiveBrief = ExecutiveBriefItem(
                icon: task.iconSystemName,
                tint: .orange,
                title: task.name,
                subtitle: subtitle,
                timeNote: briefTimeNote(for: task, events: taskEvents),
                primaryLabel: "Get directions",
                cta: .getDirections(url)
            )
            return
        }

        let subtitle = buildTaskSubtitle(task, address: nil)
        executiveBrief = ExecutiveBriefItem(
            icon: task.iconSystemName,
            tint: .blue,
            title: task.name,
            subtitle: subtitle,
            timeNote: briefTimeNote(for: task, events: taskEvents),
            primaryLabel: "Open task",
            cta: .openTask(task.id)
        )
    }

    private func pickMostActionableTask(from tasks: [Obj]) -> Obj? {
        guard !tasks.isEmpty else { return nil }
        let actives = tasks.filter { $0.taskStatus == .active }
        let pool = actives.isEmpty ? tasks : actives
        let dated = pool.compactMap { t -> (Obj, Date)? in
            guard let d = t.dueDate else { return nil }
            return (t, d)
        }
        if let pair = dated.min(by: { $0.1 < $1.1 }) {
            return pair.0
        }
        let urgent = pool.filter { $0.taskPriority == .urgent || $0.taskPriority == .extreme }
        if let first = urgent.first { return first }
        return pool.first
    }

    private func resolveTaskAddress(_ task: Obj) -> String? {
        if let projLoc = task.projectLocation, !projLoc.isEmpty { return projLoc }

        if let pid = task.projectId,
           let project = cachedProjects.first(where: { $0.id == pid }) {
            let loc = project.meta.string("location")
            if let loc, !loc.isEmpty { return loc }
        }

        return nil
    }

    private func buildTaskSubtitle(_ task: Obj, address: String?) -> String {
        var parts: [String] = []

        if let projectName = task.projectName {
            parts.append(projectName)
        }

        let location = task.locationPath ?? task.locationName
        if let location, !location.isEmpty {
            parts.append(location)
        }

        if let address, !address.isEmpty, task.projectName != nil {
            parts.append(address)
        }

        if parts.isEmpty {
            return task.displayProjectInfo
        }
        return parts.joined(separator: " — ")
    }

    private func briefTimeNote(for task: Obj, events: [Evt]) -> String {
        if let due = task.dueDate {
            return "Due \(Self.orbBriefDueFormatter.string(from: due))"
        }
        return HomePlanTaskStatusBadge.label(task: task, events: events, currentUserId: user.id)
    }

    private static let orbBriefDueFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "MMM d"
        return f
    }()

    private func updateSteps(from tasks: [Obj]) {
        steps = tasks.prefix(5).map { NextStep(id: $0.id, title: $0.name) }
    }

    private func applyWelcomeMessage() {
        let line: String
        if AIConfig.shared.isConfigured {
            line = "Hi — ask about your projects and tasks, or tell me what to do."
        } else {
            line = "Add your Gemini API key in Developer → Environment to enable the assistant."
        }
        messages = [OrbMessage(text: line, isUser: false)]
    }

    func tapOrb() {
        if isChatExpanded {
            collapseChat()
        } else {
            expandChat()
        }
    }

    func sendMessage(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let photos = pendingPhotos
        guard !trimmed.isEmpty || !photos.isEmpty else { return }

        teleportCard = nil
        pendingPhotos = []
        messages.append(OrbMessage(text: trimmed, isUser: true, attachedImages: photos))
        state = .talking

        let shouldExpand = !isChatExpanded
        let priorHistory = chatHistory(from: Array(messages.dropLast()))
        let prompt: String = {
            if !trimmed.isEmpty { return trimmed }
            let count = photos.count
            return count == 1
                ? "The user attached a photo. Reply briefly and ask what they need help with."
                : "The user attached \(count) photos. Reply briefly and ask what they need help with."
        }()

        Task {
            let reply = await aiControl.processPrompt(prompt, history: priorHistory)
            let proposal = Self.extractProposal(from: reply.metadata)
            messages.append(OrbMessage(text: reply.content, isUser: false, proposal: proposal))
            state = .idle

            /// Action proposals take over the home action card — don't also raise a teleport; it reads as noise next to the approve/reject row.
            if let proposal {
                pendingProposal = proposal
                proposalExecutionError = nil
                lastCompletedProposal = nil
                resolveAssigneeIfNeeded(for: proposal)
            } else {
                updateTeleportCardFromReply(reply.content, userPrompt: trimmed)
            }

            await refreshContext()

            if shouldExpand {
                try? await Task.sleep(for: .seconds(0.3))
                expandChat()
            }
        }
    }

    /// Approves the current proposal: executes it, marks the embedded chat message as approved, and swaps to `lastCompletedProposal`.
    func approvePendingProposal() {
        guard var proposal = pendingProposal,
              proposal.isApprovable,
              !isExecutingProposal else { return }
        isExecutingProposal = true
        proposalExecutionError = nil
        proposal = Self.updatingStatus(proposal, to: .executing)
        pendingProposal = proposal
        replaceProposalOnMessage(proposal)

        Task {
            do {
                let result = try await aiControl.executeApprovedProposal(proposal)
                let execVersion = ProposalVersion(
                    kind: .execution,
                    input: nil,
                    snapshot: proposal.command,
                    fields: proposal.fields,
                    executedObjectId: nil,
                    note: "Executed"
                )
                var versions = proposal.versions
                versions.append(execVersion)
                let approved = AIProposalCard(
                    kind: proposal.kind,
                    title: proposal.title,
                    summary: result,
                    pills: proposal.pills,
                    fields: proposal.fields,
                    sourcePrompt: proposal.sourcePrompt,
                    command: proposal.command,
                    approvalLabel: proposal.approvalLabel,
                    status: .approved,
                    inferredFields: proposal.inferredFields,
                    missingRequired: proposal.missingRequired,
                    sideEffects: proposal.sideEffects,
                    versions: versions,
                    executedObjectId: proposal.executedObjectId
                )
                replaceProposalOnMessage(approved)
                lastCompletedProposal = approved
                pendingProposal = nil
                pendingProposalAssignee = nil
                messages.append(OrbMessage(text: result, isUser: false))
                await refreshContext()
            } catch {
                let failed = Self.updatingStatus(proposal, to: .failed)
                pendingProposal = failed
                replaceProposalOnMessage(failed)
                proposalExecutionError = error.localizedDescription
            }
            isExecutingProposal = false
        }
    }

    /// Dismisses the proposal without executing it; adds a `.rejection` version to the audit trail.
    func rejectPendingProposal() {
        guard var proposal = pendingProposal, !isExecutingProposal else { return }
        var versions = proposal.versions
        versions.append(ProposalVersion(kind: .rejection, note: "Rejected"))
        proposal = AIProposalCard(
            kind: proposal.kind,
            title: proposal.title,
            summary: proposal.summary,
            pills: proposal.pills,
            fields: proposal.fields,
            sourcePrompt: proposal.sourcePrompt,
            command: proposal.command,
            approvalLabel: proposal.approvalLabel,
            status: .rejected,
            inferredFields: proposal.inferredFields,
            missingRequired: proposal.missingRequired,
            sideEffects: proposal.sideEffects,
            versions: versions,
            executedObjectId: proposal.executedObjectId
        )
        replaceProposalOnMessage(proposal)
        lastCompletedProposal = proposal
        pendingProposal = nil
        pendingProposalAssignee = nil
    }

    /// User types/speaks a tweak (e.g. "make it urgent"); re-runs the AI and replaces the pending proposal if the new reply carries one.
    func refinePendingProposal(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let basis = pendingProposal else { return }

        messages.append(OrbMessage(text: trimmed, isUser: true))
        state = .talking
        let priorHistory = chatHistory(from: Array(messages.dropLast()))

        Task {
            let reply = await aiControl.processPrompt(trimmed, history: priorHistory)
            let newProposal = Self.extractProposal(from: reply.metadata)
            messages.append(OrbMessage(text: reply.content, isUser: false, proposal: newProposal))
            state = .idle

            if let newProposal {
                var versions = newProposal.versions
                let editVersion = ProposalVersion(
                    kind: .edit,
                    input: trimmed,
                    snapshot: newProposal.command,
                    fields: newProposal.fields,
                    note: "Refined via chat"
                )
                // Carry forward the original input so the audit trail still shows the user's starting point.
                let seeded = basis.versions.filter { $0.kind == .input }
                versions = seeded + versions + [editVersion]
                let merged = AIProposalCard(
                    kind: newProposal.kind,
                    title: newProposal.title,
                    summary: newProposal.summary,
                    pills: newProposal.pills,
                    fields: newProposal.fields,
                    sourcePrompt: basis.sourcePrompt,
                    command: newProposal.command,
                    approvalLabel: newProposal.approvalLabel,
                    status: .pending,
                    inferredFields: newProposal.inferredFields,
                    missingRequired: newProposal.missingRequired,
                    sideEffects: newProposal.sideEffects,
                    versions: versions,
                    executedObjectId: nil
                )
                pendingProposal = merged
                replaceProposalOnMessage(merged)
                resolveAssigneeIfNeeded(for: merged)
            }
        }
    }

    /// User-invoked undo after completion.
    func dismissCompletedProposal() {
        lastCompletedProposal = nil
    }

    // MARK: - Inline field editing

    /// User overrides a single field on the pending proposal (e.g. corrects the assignee, adds a location).
    /// Updates the visible field + the underlying command payload + removes the field from `inferredFields`
    /// (user-confirmed) and `missingRequired` (now has a value). Appends a `.edit` version to the audit trail.
    func editProposalField(label: String, newValue: String?) {
        guard var proposal = pendingProposal, !isExecutingProposal else { return }
        let trimmed = newValue?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

        var fields = proposal.fields
        if let idx = fields.firstIndex(where: { $0.label == label }) {
            fields[idx] = AIProposalField(label: label, value: trimmed)
        } else if !trimmed.isEmpty {
            fields.append(AIProposalField(label: label, value: trimmed))
        }

        var params = proposal.command.parameters
        if let key = Self.fieldLabelToParamKey[label] {
            if trimmed.isEmpty {
                params.removeValue(forKey: key)
            } else {
                params[key] = JSONValue.string(trimmed)
            }
        }
        let newCommand = AICommandPayload(type: proposal.command.type, parameters: params)

        // The user typed the value themselves — they've confirmed it, so it's no longer inferred.
        let inferred = proposal.inferredFields.filter { $0 != label }
        // If they filled in a previously-missing required field, clear it. If they blanked a required field,
        // add it back so approve stays blocked.
        var missing = proposal.missingRequired
        if trimmed.isEmpty, Self.isRequired(label: label, kind: proposal.kind), !missing.contains(label) {
            missing.append(label)
        } else if !trimmed.isEmpty {
            missing.removeAll { $0 == label }
        }

        var versions = proposal.versions
        versions.append(ProposalVersion(
            kind: .edit,
            input: trimmed.isEmpty ? nil : trimmed,
            snapshot: newCommand,
            fields: fields,
            note: "Edited \(label)"
        ))

        proposal = AIProposalCard(
            kind: proposal.kind,
            title: label == "Title" && !trimmed.isEmpty ? trimmed : proposal.title,
            summary: proposal.summary,
            pills: proposal.pills,
            fields: fields,
            sourcePrompt: proposal.sourcePrompt,
            command: newCommand,
            approvalLabel: proposal.approvalLabel,
            status: .pending,
            inferredFields: inferred,
            missingRequired: missing,
            sideEffects: proposal.sideEffects,
            versions: versions,
            executedObjectId: proposal.executedObjectId
        )
        pendingProposal = proposal
        replaceProposalOnMessage(proposal)

        // Re-resolve the assignee when the user changes it by hand.
        if label == "Assign to" {
            resolveAssigneeIfNeeded(for: proposal)
        }
    }

    /// Call when the user taps **Tweak**. Sets an obvious placeholder so they know to start typing.
    func beginTweakingProposal() {
        composerTweakHint = "Tell me what to change…"
    }

    /// Clear the tweak hint the moment the user types anything (or cancels).
    func clearComposerTweakHint() {
        composerTweakHint = nil
    }

    // MARK: - Assignee resolution

    private func resolveAssigneeIfNeeded(for proposal: AIProposalCard) {
        let trimmed = (proposal.command.parameters.string("person") ?? "")
            .trimmingCharacters(in: CharacterSet.whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            pendingProposalAssignee = nil
            return
        }
        let needle = trimmed
        Task { [weak self] in
            let match = await Self.lookupPerson(query: needle)
            await MainActor.run {
                guard let self else { return }
                // Drop the result if the proposal has moved on (user approved/rejected mid-lookup, or person changed).
                guard let current = self.pendingProposal,
                      (current.command.parameters.string("person") ?? "")
                        .trimmingCharacters(in: CharacterSet.whitespacesAndNewlines) == needle
                else { return }
                self.pendingProposalAssignee = match
            }
        }
    }

    private static func lookupPerson(query: String) async -> User? {
        // Email is the strongest signal; check email first.
        if query.contains("@") {
            if let u = try? await Store.shared.lookupUserByEmail(query) { return u }
        }
        let results = await Store.shared.searchPeople(query: query, limit: 5)
        if results.isEmpty { return nil }
        let lower = query.lowercased()
        // Prefer exact name / email match, else first result.
        if let exact = results.first(where: {
            $0.email.lowercased() == lower
                || $0.displayName.lowercased() == lower
                || ($0.firstName?.lowercased() == lower)
                || ($0.lastName?.lowercased() == lower)
        }) { return exact }
        return results.first
    }

    private static func isRequired(label: String, kind: String) -> Bool {
        switch kind {
        case "createTask", "createProject", "createCompany":
            return label == "Title" || label == "Name"
        case "createNote":
            return label == "Note"
        default:
            return false
        }
    }

    private func replaceProposalOnMessage(_ proposal: AIProposalCard) {
        guard let idx = messages.lastIndex(where: { $0.proposal != nil && $0.proposal?.sourcePrompt == proposal.sourcePrompt }) else { return }
        let existing = messages[idx]
        messages[idx] = OrbMessage(
            id: existing.id,
            text: proposal.status == .approved ? proposal.summary : existing.text,
            isUser: existing.isUser,
            attachedImages: existing.attachedImages,
            attachedFileName: existing.attachedFileName,
            proposal: proposal
        )
    }

    private static func extractProposal(from metadata: [String: Any]) -> AIProposalCard? {
        guard let raw = metadata["proposal"] else { return nil }
        do {
            let data = try JSONSerialization.data(withJSONObject: raw, options: [])
            return try JSONDecoder().decode(AIProposalCard.self, from: data)
        } catch {
            return nil
        }
    }

    private static func updatingStatus(_ proposal: AIProposalCard, to status: AIProposalCard.Status) -> AIProposalCard {
        AIProposalCard(
            kind: proposal.kind,
            title: proposal.title,
            summary: proposal.summary,
            pills: proposal.pills,
            fields: proposal.fields,
            sourcePrompt: proposal.sourcePrompt,
            command: proposal.command,
            approvalLabel: proposal.approvalLabel,
            status: status,
            inferredFields: proposal.inferredFields,
            missingRequired: proposal.missingRequired,
            sideEffects: proposal.sideEffects,
            versions: proposal.versions,
            executedObjectId: proposal.executedObjectId
        )
    }

    /// Stage a photo in the input bar (max `maxPendingPhotos`). Replaces the old immediate-send behaviour.
    func stagePendingPhoto(_ image: UIImage) {
        guard pendingPhotos.count < maxPendingPhotos else { return }
        pendingPhotos.append(image)
    }

    func removePendingPhoto(at index: Int) {
        guard pendingPhotos.indices.contains(index) else { return }
        pendingPhotos.remove(at: index)
    }

    func addDocumentAttachment(displayName: String, url: URL) {
        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }

        let name = displayName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? url.lastPathComponent
            : displayName

        teleportCard = nil
        messages.append(OrbMessage(text: name, isUser: true, attachedFileName: name))
        state = .talking
        let shouldExpand = !isChatExpanded
        let priorHistory = chatHistory(from: Array(messages.dropLast()))

        Task {
            let reply = await aiControl.processPrompt(
                "The user attached a file named \"\(name)\". Reply briefly and ask what they want done with it.",
                history: priorHistory
            )
            messages.append(OrbMessage(text: reply.content, isUser: false))
            state = .idle
            if shouldExpand {
                try? await Task.sleep(for: .seconds(0.3))
                expandChat()
            }
        }
    }

    func expandChat() {
        isChatExpanded = true
        state = .waiting
    }

    func collapseChat() {
        isChatExpanded = false
        state = .idle
    }

    /// Bump presentation tick; `OrbContainerView` expands the sheet, **Chat** segment, and assistant pane.
    func requestAssistantOrbPanel() {
        sheetChatPane = .assistant
        assistantPresentationTick &+= 1
    }

    func handleExecutiveCTA(_ item: ExecutiveBriefItem) {
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        switch item.cta {
        case .getDirections(let url):
            UIApplication.shared.open(url, options: [:], completionHandler: nil)
        case .openTask(let taskId):
            onExecutiveOpenTask?(taskId)
        }
    }

    func handleTeleportAction(_ card: TeleportCard) {
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        switch card.action {
        case .openTask(let taskId):
            onExecutiveOpenTask?(taskId)
        case .getDirections(let address):
            if let encoded = address.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
               let url = URL(string: "maps://?daddr=\(encoded)") {
                UIApplication.shared.open(url, options: [:], completionHandler: nil)
            }
        case .openProject(let projectId):
            onTeleportAction?(.openProject(projectId))
        case .viewTools:
            onTeleportAction?(.viewTools)
        case .none:
            break
        }
    }

    func toggleStep(_ id: UUID) {
        if completedStepIDs.contains(id) {
            completedStepIDs.remove(id)
        } else {
            completedStepIDs.insert(id)
        }
    }

    // MARK: - Dynamic Teleport Card

    private func updateTeleportCardFromReply(_ reply: String, userPrompt: String) {
        let lower = reply.lowercased()
        let promptLower = userPrompt.lowercased()

        if let matchedTask = findMentionedTask(in: reply) {
            if let address = resolveTaskAddress(matchedTask), !address.isEmpty {
                teleportCard = TeleportCard(
                    icon: "location.fill",
                    title: "Get directions",
                    subtitle: address,
                    action: .getDirections(address)
                )
            } else {
                teleportCard = TeleportCard(
                    icon: "arrow.right.circle.fill",
                    title: "Open \(matchedTask.name)",
                    subtitle: matchedTask.displayProjectInfo,
                    action: .openTask(matchedTask.id)
                )
            }
            return
        }

        if let matchedProject = findMentionedProject(in: reply) {
            let address = matchedProject.displayLocation
            if address != "No location specified" {
                teleportCard = TeleportCard(
                    icon: "location.fill",
                    title: "Get directions",
                    subtitle: "\(matchedProject.name) — \(address)",
                    action: .getDirections(address)
                )
            } else {
                teleportCard = TeleportCard(
                    icon: "building.2.fill",
                    title: matchedProject.name,
                    subtitle: "Open project",
                    action: .openProject(matchedProject.id)
                )
            }
            return
        }

        if lower.contains("tool") || promptLower.contains("tool") || promptLower.contains("inventory") {
            teleportCard = TeleportCard(
                icon: "wrench.and.screwdriver",
                title: "View inventory",
                subtitle: "Open your tools and supplies",
                action: .viewTools
            )
            return
        }

        teleportCard = nil
    }

    private func findMentionedTask(in text: String) -> Obj? {
        let lower = text.lowercased()
        for task in cachedTasks {
            let taskName = task.name.lowercased()
            if taskName.count >= 4 && lower.contains(taskName) {
                return task
            }
        }
        return nil
    }

    private func findMentionedProject(in text: String) -> Obj? {
        let lower = text.lowercased()
        for project in cachedProjects {
            let projName = project.name.lowercased()
            if projName.count >= 3 && lower.contains(projName) {
                return project
            }
        }
        return nil
    }

    // MARK: - Chat History

    private func chatHistory(from orbMessages: [OrbMessage]) -> [ChatMessage] {
        var out: [ChatMessage] = []
        for m in orbMessages {
            let text: String
            if !m.attachedImages.isEmpty {
                let label = m.attachedImages.count > 1 ? "[\(m.attachedImages.count) images attached]" : "[Image attached]"
                text = m.text.isEmpty ? label : m.text
            } else if m.attachedFileName != nil {
                text = m.text.isEmpty ? "[File attached]" : m.text
            } else {
                text = m.text
            }
            guard !text.isEmpty else { continue }
            let senderType: ChatMessage.SenderType = m.isUser ? .user : .assistant
            out.append(
                ChatMessage(
                    id: m.id,
                    chatId: Self.orbSyntheticChatId,
                    senderId: m.isUser ? user.id : nil,
                    senderType: senderType,
                    content: text,
                    createdAt: Date(),
                    metadata: [:]
                )
            )
        }
        return out
    }
}

// MARK: - NextStep

struct NextStep: Identifiable, Equatable {
    let id: UUID
    let title: String

    init(id: UUID = UUID(), title: String) {
        self.id = id
        self.title = title
    }
}
