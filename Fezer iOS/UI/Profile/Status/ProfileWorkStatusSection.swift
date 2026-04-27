import SwiftUI

// ============================================================================
// PROFILE WORK STATUS SECTION
// ============================================================================
//
// Renders, lens-permitting:
//   1. State pill — On task / Idle / Up next / Off the clock
//   2. Now — current task + live session timer (self only — local timer)
//   3. Next up — the immediately upcoming task in the pipeline
//
// Lens flags consumed:
//   - workStatusVisibility       — section gate
//   - showsLiveWorkSession       — bind the local TaskWorkSessionStore
//   - showsAssignedTaskQueue     — render the task pipeline
// ============================================================================

struct ProfileWorkStatusSection: View {
    @ObservedObject var viewModel: ProfileStatusViewModel
    let lens: UserLens
    let subjectDisplayName: String

    @ObservedObject private var workSession = TaskWorkSessionStore.shared
    @ObservedObject private var auth = AuthManager.shared

    var body: some View {
        if lens.isVisible(.workStatus) {
            ProfileSection(title: "Status", icon: "scope") {
                VStack(spacing: 0) {
                    statePill
                    if currentTask != nil || nextTask != nil {
                        Divider().padding(.leading, 18)
                    }
                    if let now = currentTask {
                        taskRow(label: nowLabel, task: now, accentColor: nowAccentColor)
                    }
                    if currentTask != nil, nextTask != nil {
                        Divider().padding(.leading, 54)
                    }
                    if let next = nextTask, next.id != currentTask?.id {
                        taskRow(label: "Next up", task: next, accentColor: .secondary)
                    }
                }
            }
        }
    }

    // MARK: - State derivation

    private var liveSessionTask: Obj? {
        guard lens.showsLiveWorkSession,
              let activeTaskId = workSession.activeTaskId,
              let me = auth.currentUser?.id,
              workSession.isLocalWorkSessionActive(for: activeTaskId, currentUserId: me)
        else { return nil }
        return viewModel.pipeline.first(where: { $0.id == activeTaskId })
    }

    /// Highest-priority server-side active task (independent of local timer).
    /// Falls back to the live-session task only when the pipeline doesn't surface it.
    private var currentTask: Obj? {
        if let live = liveSessionTask { return live }
        return viewModel.pipeline.first(where: { $0.taskStatus == .active })
    }

    private var nextTask: Obj? {
        let queue = viewModel.pipeline
        guard let current = currentTask else {
            return queue.first
        }
        return queue.first(where: { $0.id != current.id })
    }

    private var nowLabel: String {
        liveSessionTask != nil ? "On task" : "Now"
    }

    private var nowAccentColor: Color {
        liveSessionTask != nil ? .green : .blue
    }

    // MARK: - State pill

    private enum WorkState {
        case onTask(Date)        // local timer, started at
        case activeServerSide    // task status `.active`, no live timer
        case queued              // upcoming work, idle right now
        case clear               // no assigned work in scope
    }

    private var workState: WorkState {
        if let live = liveSessionTask, let started = workSession.sessionStartedAt {
            _ = live
            return .onTask(started)
        }
        if currentTask != nil {
            return .activeServerSide
        }
        if !viewModel.pipeline.isEmpty {
            return .queued
        }
        return .clear
    }

    private var statePill: some View {
        HStack(alignment: .center, spacing: 12) {
            switch workState {
            case .onTask(let started):
                stateGlyph(systemName: "play.circle.fill", color: .green)
                VStack(alignment: .leading, spacing: 2) {
                    Text("On task")
                        .font(.subheadline.weight(.semibold))
                    TimelineView(.periodic(from: .now, by: 1)) { ctx in
                        Text(Self.formatElapsed(from: started, to: ctx.date))
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }
            case .activeServerSide:
                stateGlyph(systemName: "circle.dotted", color: .blue)
                VStack(alignment: .leading, spacing: 2) {
                    Text(lens.isSelf ? "Active" : "Working")
                        .font(.subheadline.weight(.semibold))
                    Text(lens.isSelf
                         ? "You have a task in progress."
                         : "\(subjectDisplayName) has a task in progress.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            case .queued:
                stateGlyph(systemName: "hourglass", color: .orange)
                VStack(alignment: .leading, spacing: 2) {
                    Text(lens.isSelf ? "Idle" : "On standby")
                        .font(.subheadline.weight(.semibold))
                    Text("\(viewModel.pipeline.count) task\(viewModel.pipeline.count == 1 ? "" : "s") queued")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            case .clear:
                stateGlyph(systemName: "checkmark.seal.fill", color: .gray)
                VStack(alignment: .leading, spacing: 2) {
                    Text(lens.isSelf ? "Off the clock" : "No work in scope")
                        .font(.subheadline.weight(.semibold))
                    Text(lens.isSelf
                         ? "No assigned work right now."
                         : (lens.employmentScopeOrgId != nil
                            ? "Nothing assigned in this org."
                            : "Nothing visible to you."))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 0)
            if viewModel.isLoading {
                ProgressView().controlSize(.small)
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
    }

    private func stateGlyph(systemName: String, color: Color) -> some View {
        Image(systemName: systemName)
            .font(.system(size: 22, weight: .semibold))
            .foregroundStyle(color)
            .frame(width: 28, alignment: .center)
    }

    // MARK: - Task rows

    private func taskRow(label: String, task: Obj, accentColor: Color) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: "scope")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(accentColor)
                .frame(width: 22, alignment: .center)
                .padding(.top, 2)

            VStack(alignment: .leading, spacing: 4) {
                Text(label.uppercased())
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.secondary)
                    .tracking(0.6)
                Text(task.name)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(2)
                if let subtitle = subtitle(for: task) {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
        .contentShape(Rectangle())
    }

    private func subtitle(for task: Obj) -> String? {
        var bits: [String] = []
        if let project = task.projectName, !project.isEmpty {
            bits.append(project)
        }
        if let due = task.dueDate {
            bits.append("Due \(Self.dueFormatter.string(from: due))")
        }
        return bits.isEmpty ? nil : bits.joined(separator: " · ")
    }

    // MARK: - Formatters

    private static let dueFormatter: DateFormatter = {
        let df = DateFormatter()
        df.dateStyle = .medium
        df.timeStyle = .none
        return df
    }()

    private static func formatElapsed(from start: Date, to now: Date) -> String {
        let interval = max(0, now.timeIntervalSince(start))
        let h = Int(interval) / 3600
        let m = (Int(interval) % 3600) / 60
        let s = Int(interval) % 60
        if h > 0 { return String(format: "%d:%02d:%02d", h, m, s) }
        return String(format: "%02d:%02d", m, s)
    }
}
