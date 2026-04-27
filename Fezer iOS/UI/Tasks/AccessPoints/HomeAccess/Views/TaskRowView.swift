import SwiftUI
import UIKit

struct TaskRowView: View {
    let task: TaskDetailed
    let user: User
    let onTaskTap: () -> Void
    let onTaskUpdate: () -> Void
    let isTappable: Bool
    let isSharedWithMe: Bool
    let allowsSwipeActions: Bool
    var participantSnapshots: [TaskRowParticipantSnapshot]

    @StateObject private var taskManager = TaskManagerService.shared
    @State private var isUpdating = false
    @Environment(\.colorScheme) private var colorScheme

    init(
        task: TaskDetailed,
        user: User,
        onTaskTap: @escaping () -> Void,
        onTaskUpdate: @escaping () -> Void,
        isTappable: Bool = true,
        isSharedWithMe: Bool = false,
        allowsSwipeActions: Bool = true,
        participantSnapshots: [TaskRowParticipantSnapshot] = []
    ) {
        self.task = task
        self.user = user
        self.onTaskTap = onTaskTap
        self.onTaskUpdate = onTaskUpdate
        self.isTappable = isTappable
        self.isSharedWithMe = isSharedWithMe
        self.allowsSwipeActions = allowsSwipeActions
        self.participantSnapshots = participantSnapshots
    }

    var body: some View {
        Group {
            if allowsSwipeActions {
                rowContent
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        Button {
                            Task {
                                let ok: Bool
                                switch task.status {
                                case .active:
                                    ok = await taskManager.completeTask(task)
                                case .upcoming, .completed:
                                    ok = await taskManager.activateTask(task)
                                default:
                                    ok = await taskManager.completeTask(task)
                                }
                                if ok { onTaskUpdate() }
                            }
                        } label: {
                            switch task.status {
                            case .active:
                                Label("Complete", systemImage: "checkmark.circle")
                            case .upcoming, .completed:
                                Label("Activate", systemImage: "play.circle")
                            default:
                                Label("Complete", systemImage: "checkmark.circle")
                            }
                        }
                        .tint(task.status == .active ? .green : .blue)

                        // Plain destructive styling — `role: .destructive` in swipeActions often fails to run
                        // the action on custom rows (tap is dropped); red tint matches system delete.
                        Button {
                            Task {
                                if await taskManager.deleteTask(task) { onTaskUpdate() }
                            }
                        } label: {
                            Label("Delete", systemImage: "trash")
                        }
                        .tint(.red)
                    }
            } else {
                rowContent
            }
        }
        .disabled(isUpdating)
        .opacity(isUpdating ? 0.5 : 1)
    }

    // MARK: - Flat Row (inventory-style)

    private var rowContent: some View {
        rowInner
    }

    private var isExtreme: Bool {
        task.priority == .extreme && task.status != .completed
    }

    private var rowInner: some View {
        Group {
            if isTappable {
                Button(action: onTaskTap) { rowLabel }
                    .buttonStyle(.plain)
            } else {
                rowLabel
            }
        }
    }

    /// List row label — use `Button` for primary tap when tappable so swipeActions aren’t starved by `onTapGesture`.
    private var rowLabel: some View {
        HStack(spacing: 14) {
            creatorAvatar

            VStack(alignment: .leading, spacing: 4) {
                Text(task.title)
                    .font(.body)
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                HStack(spacing: 5) {
                    Circle()
                        .fill(isExtreme ? Color(.systemRed) : task.priorityDotColor)
                        .frame(width: 7, height: 7)
                    Text(task.priority.displayName)
                        .foregroundStyle(isExtreme ? Color(.systemRed) : task.priorityDotColor)
                        .fontWeight(isExtreme ? .semibold : .regular)
                    if let temporal = task.temporalLabel {
                        Text("·").foregroundStyle(.quaternary)
                        Text(temporal)
                            .foregroundStyle(task.temporalColor)
                    }
                }
                .font(.subheadline)

                if task.pathProgress > 0 {
                    TaskRowPathProgressBar(progress: task.pathProgress, colorScheme: colorScheme)
                }
            }

            Spacer(minLength: 8)

            if participantSnapshots.count > 1 {
                HStack(spacing: 3) {
                    Image(systemName: "person.2")
                        .font(.caption2.weight(.medium))
                    Text("\(participantSnapshots.count)")
                        .font(.caption.weight(.semibold).monospacedDigit())
                }
                .foregroundStyle(Color(.tertiaryLabel))
            }
        }
        .padding(.vertical, 8)
        .contentShape(Rectangle())
    }

    // MARK: - Creator Avatar (circle matches task detail participants)

    private var creatorAvatar: some View {
        let trimmedSnap = creatorSnapshot?.avatarUrl?.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedSelf = user.fullAvatarUrl?.trimmingCharacters(in: .whitespacesAndNewlines)
        let url: String? = {
            if let s = trimmedSnap, !s.isEmpty { return s }
            // `lookupUser` powers row snapshots; if creator is you, prefer session user (always has avatar when set).
            if task.createdBy == user.id, let s = trimmedSelf, !s.isEmpty { return s }
            return nil
        }()
        return AsyncImageView(
            url: url,
            size: 44,
            cornerRadius: 22,
            initials: creatorInitials,
            initialsTextColor: .white,
            initialsFill: AnyShapeStyle(task.priorityDotColor.gradient)
        )
    }

    private var creatorSnapshot: TaskRowParticipantSnapshot? {
        participantSnapshots.first(where: { $0.userId == task.createdBy })
            ?? participantSnapshots.first
    }

    private var creatorInitials: String {
        if let snap = creatorSnapshot { return snap.initials }
        let name = task.creatorFullName ?? "?"
        let parts = name.trimmingCharacters(in: .whitespacesAndNewlines)
            .split(separator: " ").filter { !$0.isEmpty }
        if parts.count >= 2 {
            return String(parts[0].prefix(1) + parts[1].prefix(1)).uppercased()
        }
        if name.count >= 2 { return String(name.prefix(2)).uppercased() }
        return name.isEmpty ? "?" : String(name.prefix(1)).uppercased()
    }
}

// MARK: - Task list path progress (muted blue → green)

private struct TaskRowPathProgressBar: View {
    let progress: Double
    let colorScheme: ColorScheme

    var body: some View {
        GeometryReader { geo in
            let clamped = min(1, max(0, progress))
            let fillWidth = max(0, geo.size.width * clamped)
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color(.tertiarySystemFill))
                    .opacity(0.45)
                    .frame(width: geo.size.width, height: 3)
                Capsule()
                    .fill(Color(UIColor.fezer_paleProgressFill(progress: CGFloat(clamped), isDark: colorScheme == .dark)))
                    .frame(width: fillWidth > 0 ? max(fillWidth, 2.5) : 0, height: 3)
            }
            .frame(width: geo.size.width, height: 3, alignment: .leading)
        }
        .frame(height: 3)
        .animation(.easeInOut(duration: 0.25), value: progress)
    }
}

private extension UIColor {
    /// Soft blue at 0% → soft green at 100%, low chroma so the bar stays secondary to the row.
    static func fezer_paleProgressFill(progress: CGFloat, isDark: Bool) -> UIColor {
        let t = min(1, max(0, progress))
        if isDark {
            let r1: CGFloat = 0.38, g1: CGFloat = 0.52, b1: CGFloat = 0.68
            let r2: CGFloat = 0.40, g2: CGFloat = 0.58, b2: CGFloat = 0.50
            return UIColor(
                red: r1 + (r2 - r1) * t,
                green: g1 + (g2 - g1) * t,
                blue: b1 + (b2 - b1) * t,
                alpha: 0.68
            )
        } else {
            let r1: CGFloat = 0.58, g1: CGFloat = 0.72, b1: CGFloat = 0.88
            let r2: CGFloat = 0.58, g2: CGFloat = 0.80, b2: CGFloat = 0.64
            return UIColor(
                red: r1 + (r2 - r1) * t,
                green: g1 + (g2 - g1) * t,
                blue: b1 + (b2 - b1) * t,
                alpha: 0.72
            )
        }
    }
}

// MARK: - Progress Ring (kept for potential reuse)

struct PathProgressRing: View {
    let progress: Double
    let size: CGFloat
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color(.quaternarySystemFill), lineWidth: 2.5)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(ringColor, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text("\(Int(progress * 100))")
                .font(.system(size: size * 0.32, weight: .bold, design: .rounded))
                .foregroundColor(.secondary)
        }
        .frame(width: size, height: size)
    }

    private var ringColor: Color {
        Color(UIColor.fezer_paleProgressFill(progress: CGFloat(min(1, max(0, progress))), isDark: colorScheme == .dark))
    }
}
