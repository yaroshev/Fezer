import Foundation

// MARK: - ActionCard (what Jarvis decided to show)

enum ActionCard: Equatable {
    case getDirections(projectName: String, address: String)
    case reviewTasks(count: Int, projectName: String?)
    case checkEquipment(projectName: String?)
    case focusTask(
        taskName: String, taskId: UUID,
        projectName: String?, location: String?, address: String?,
        priority: FezerTaskPriority
    )
    case nextTask(taskName: String, taskId: UUID?, count: Int)
    case dayPreview(taskCount: Int)
    case allClear
    /// Plan wizard **Who / What / Where** — mirrors global search results under the strip.
    case planWizardSearch(query: String, summaryLine: String)

    // MARK: - Display properties

    var icon: String {
        switch self {
        case .getDirections:  return "location.fill"
        case .reviewTasks:    return "list.clipboard.fill"
        case .checkEquipment: return "wrench.and.screwdriver.fill"
        case .focusTask(_, _, _, _, _, let p):
            return (p == .extreme || p == .urgent) ? "bolt.fill" : "scope"
        case .nextTask:       return "arrow.right.circle.fill"
        case .dayPreview:     return "moon.stars.fill"
        case .allClear:       return "checkmark.seal.fill"
        case .planWizardSearch: return "magnifyingglass"
        }
    }

    var tint: String {
        switch self {
        case .getDirections:  return "orange"
        case .reviewTasks:    return "blue"
        case .checkEquipment: return "purple"
        case .focusTask(_, _, _, _, _, let p):
            return (p == .extreme || p == .urgent) ? "orange" : "blue"
        case .nextTask:       return "blue"
        case .dayPreview:     return "purple"
        case .allClear:       return "green"
        case .planWizardSearch: return "teal"
        }
    }

    var headline: String {
        switch self {
        case .planWizardSearch(let q, _):
            let t = q.trimmingCharacters(in: .whitespacesAndNewlines)
            return t.isEmpty ? "Search" : "Search · \(t)"
        case .getDirections(let name, _):
            return "Head to \(name)"
        case .reviewTasks(let count, _):
            return "\(count) task\(count == 1 ? "" : "s") today"
        case .checkEquipment:
            return "Check your gear"
        case .focusTask(let name, _, _, _, _, _):
            return name
        case .nextTask(let name, _, _):
            return name
        case .dayPreview(let count):
            return count > 0 ? "\(count) task\(count == 1 ? "" : "s") tomorrow" : "No tasks tomorrow"
        case .allClear:
            return "You're all clear"
        }
    }

    var body: String {
        switch self {
        case .getDirections(_, let address):
            return address
        case .reviewTasks(_, let name):
            return name != nil ? "Review what's on deck at \(name!)" : "Review your tasks for the day"
        case .checkEquipment(let name):
            return name != nil ? "Review tools & supplies at \(name!)" : "Make sure you have what you need"
        case .focusTask(_, _, let proj, let loc, _, _):
            var parts: [String] = []
            if let proj { parts.append(proj) }
            if let loc { parts.append(loc) }
            return parts.isEmpty ? "Open task" : parts.joined(separator: " · ")
        case .nextTask(_, _, let count):
            return count > 1 ? "+\(count - 1) more" : "Your next task"
        case .dayPreview:
            return "Preview what's ahead"
        case .allClear:
            return "No open tasks. Enjoy the downtime."
        case .planWizardSearch(_, let summary):
            return summary
        }
    }

    var tag: String? {
        switch self {
        case .planWizardSearch: return "Action Plan"
        default: return nil
        }
    }

    var primaryLabel: String {
        switch self {
        case .getDirections:  return "Get directions"
        case .reviewTasks:    return "View tasks"
        case .checkEquipment: return "View inventory"
        case .focusTask:      return "Open task"
        case .nextTask:       return "Open task"
        case .dayPreview:     return "View tasks"
        case .allClear:       return ""
        case .planWizardSearch: return ""
        }
    }

    /// The underlying actionable UUID, if any.
    var taskId: UUID? {
        switch self {
        case .focusTask(_, let id, _, _, _, _): return id
        case .nextTask(_, let id, _): return id
        default: return nil
        }
    }

    var address: String? {
        switch self {
        case .getDirections(_, let a): return a
        case .focusTask(_, _, _, _, let a, _): return a
        default: return nil
        }
    }
}

// MARK: - Engine

@MainActor
final class ActionCardEngine: ObservableObject {
    @Published private(set) var card: ActionCard = .allClear

    private let store = Store.shared
    private let userId: UUID

    private var timer: Timer?

    private(set) var tasks: [Obj] = []
    private(set) var projects: [Obj] = []

    init(userId: UUID) {
        self.userId = userId
        startMinuteTimer()
        Task { await resolve() }
    }

    deinit { timer?.invalidate() }

    // MARK: - External triggers

    func refresh() async { await resolve() }

    /// Applies tasks/projects from `OrbViewModel` without spawning another `Task` or hitting the store.
    func updateContext(tasks: [Obj], projects: [Obj]) {
        self.tasks = tasks
        self.projects = projects
        guard !planWizardSearchStepsActive else { return }
        applyResolvedCard()
    }

    /// While plan **Who → What → Where** is active, the strip search bar drives this card instead of time-of-day rules.
    private(set) var planWizardSearchStepsActive = false

    func setPlanWizardSearchStepsActive(_ active: Bool) {
        planWizardSearchStepsActive = active
        if !active {
            Task { await resolve() }
        }
    }

    /// Pushes a **focus** card for a specific task (e.g. after the user opened a task from a notification). The next `resolve()` tick may replace it.
    func presentNotificationFocus(on task: Obj) {
        card = .focusTask(
            taskName: task.name,
            taskId: task.id,
            projectName: task.projectName,
            location: task.locationName ?? task.locationPath,
            address: taskAddress(task),
            priority: task.taskPriority
        )
    }

    func applyPlanWizardSearch(query: String, results: SearchService.Results) {
        guard planWizardSearchStepsActive else { return }
        let t = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if t.count < 2 {
            card = .planWizardSearch(
                query: "",
                summaryLine: "Type at least 2 characters in the bar — matches also appear in the overlay above."
            )
            return
        }
        if results.isEmpty {
            card = .planWizardSearch(query: t, summaryLine: "No matches — try different words.")
            return
        }
        card = .planWizardSearch(query: t, summaryLine: Self.summarizePlanWizardResults(results))
    }

    private static func summarizePlanWizardResults(_ r: SearchService.Results) -> String {
        var bits: [String] = []
        if !r.people.isEmpty { bits.append("\(r.people.count) people") }
        if !r.companies.isEmpty { bits.append("\(r.companies.count) companies") }
        if !r.projects.isEmpty { bits.append("\(r.projects.count) projects") }
        if !r.tools.isEmpty { bits.append("\(r.tools.count) tools") }
        if !r.supplies.isEmpty { bits.append("\(r.supplies.count) supplies") }
        let head = bits.prefix(4).joined(separator: " · ")
        return "\(r.totalCount) matches — \(head)"
    }

    // MARK: - Observation

    private func startMinuteTimer() {
        timer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in
            Task { @MainActor in await self?.resolve() }
        }
    }

    // MARK: - Resolution (the brain)

    private func resolve() async {
        if planWizardSearchStepsActive {
            return
        }
        if tasks.isEmpty {
            tasks = (try? await store.visibleTasks(userId: userId, includeCompleted: false, limit: 25)) ?? []
        }
        if projects.isEmpty {
            projects = (try? await store.projects(limit: 30)) ?? []
        }
        applyResolvedCard()
    }

    /// Pure main-thread card selection from `tasks` / `projects` (no I/O).
    private func applyResolvedCard() {
        let now = Date()
        let cal = Calendar.current
        let hour = cal.component(.hour, from: now)
        let minute = cal.component(.minute, from: now)
        let t = Double(hour) + Double(minute) / 60.0

        // ── 1. Pre-work commute (5:30–9:00) ─────────────────────────────
        if t >= 5.5 && t <= 9.0 {
            if let (proj, addr) = projectWithAddress() {
                card = .getDirections(projectName: proj.name, address: addr)
                return
            }
        }

        // ── 2. Morning planning window (6:00–11:00) ─────────────────────
        if t >= 6.0 && t <= 11.0, !tasks.isEmpty {
            card = .reviewTasks(count: todayTasks().count, projectName: likelyProject()?.name)
            return
        }

        // ── 3. Focus next commitment / priority task ────────────────────
        if let urgent = mostUrgentTask() {
            card = .focusTask(
                taskName: urgent.name,
                taskId: urgent.id,
                projectName: urgent.projectName,
                location: urgent.locationName ?? urgent.locationPath,
                address: taskAddress(urgent),
                priority: urgent.taskPriority
            )
            return
        }

        // ── 4. Has tasks ────────────────────────────────────────────────
        if let next = tasks.first {
            card = .nextTask(taskName: next.name, taskId: next.id, count: tasks.count)
            return
        }

        // ── 5. Midday: equipment reminder (once morning window passed) ─
        if t > 11.0 && t < 17.0 {
            card = .checkEquipment(projectName: likelyProject()?.name)
            return
        }

        // ── 6. Evening → tomorrow preview ───────────────────────────────
        if t >= 17.0 {
            card = .dayPreview(taskCount: tasks.count)
            return
        }

        // ── 7. Fallback ─────────────────────────────────────────────────
        if !tasks.isEmpty, let next = tasks.first {
            card = .nextTask(taskName: next.name, taskId: next.id, count: tasks.count)
        } else {
            card = .allClear
        }
    }

    // MARK: - Helpers

    private func projectWithAddress() -> (Obj, String)? {
        for p in projects {
            if let a = p.meta.string("location"), !a.isEmpty, a != "No location specified" {
                return (p, a)
            }
        }
        return nil
    }

    private func likelyProject() -> Obj? {
        if let t = mostUrgentTask(), let pid = t.projectId {
            return projects.first { $0.id == pid }
        }
        return projects.first
    }

    private func todayTasks() -> [Obj] {
        let cal = Calendar.current
        let start = cal.startOfDay(for: Date())
        let end = cal.date(byAdding: .day, value: 1, to: start)!
        return tasks.filter { task in
            if let s = task.startDate, s >= start && s < end { return true }
            if let d = task.dueDate, d >= start && d < end { return true }
            return task.taskStatus == .active
        }
    }

    private func mostUrgentTask() -> Obj? {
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
        if let u = pool.first(where: { $0.taskPriority == .extreme || $0.taskPriority == .urgent }) { return u }
        return pool.first
    }

    private func taskAddress(_ task: Obj) -> String? {
        if let a = task.projectLocation, !a.isEmpty { return a }
        if let pid = task.projectId,
           let proj = projects.first(where: { $0.id == pid }),
           let a = proj.meta.string("location"), !a.isEmpty { return a }
        return nil
    }
}
