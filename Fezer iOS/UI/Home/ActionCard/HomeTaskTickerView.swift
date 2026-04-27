import SwiftUI

/// One task card at a time with vertical slide transitions; swipe up/down to change cards.
/// Index wraps infinitely (last → first, first → last) when there are multiple tasks.
/// Tap the info area to open task details (slide-in overlay); Start is a separate control.
struct HomeTaskTickerView: View {
    let tasks: [Obj]
    /// Shared index binding — syncs with `PlanTaskDetailPager` for bidirectional paging.
    @Binding var index: Int
    /// Matches `TimeDilatorView` scanner control (`scanButtonSquare`).
    var cardHeight: CGFloat = 68
    /// Primary action on the trailing control (e.g. focus / quick start).
    var onStart: (UUID) -> Void
    /// Long-press **Start** on a task — open Plan for that task (no work session).
    var onLongPressStartForPlanning: ((UUID) -> Void)? = nil
    /// Long-press **Start** when the slot is empty — open plan create for the focused slot.
    var onLongPressEmptyStartForPlanning: (() -> Void)? = nil
    /// Ends the timed work session for this task (orb strip).
    var onStopSession: ((UUID) -> Void)? = nil
    /// Tap on title/subtitle opens full task details (`TasksViewPresenter` / slide from trailing).
    var onOpenDetails: (UUID) -> Void
    /// When set (orb Plan strip expanded with readable ticker), info tap opens the slot task list instead of details.
    var onInfoTapOpenSlotList: (() -> Void)? = nil
    /// Primary control on the “Nothing scheduled” card (orb: open Plan create for the focused slot, same as spine long-press).
    var onStartEmptySlot: (() -> Void)? = nil
    /// When there’s nothing to page vertically (`tasks` empty), swipe up/down — `true` = next event, `false` = previous.
    var onSwipeAdjacentSchedule: ((Bool) -> Void)? = nil
    /// Viewer id for work-session state on the ticker (Start / Stop).
    var currentUserId: UUID? = nil
    /// When `false`, Start / Stop render outside the card (e.g. in the orb strip).
    var inlinePrimaryControls: Bool = true

    /// Internal render index — drives the displayed card with correct transition direction.
    @State private var renderIndex: Int = 0
    @State private var swipeAxis: SwipeAxis = .forwardNext
    /// `true` when `index` changes from the Plan **pager** (horizontal); `false` for vertical swipes on the strip (natural rolodex).
    @State private var usePagerAlignedTransition = false
    @State private var suppressInfoTapUntil: Date = .distantPast
    @GestureState private var isVerticalSwipeActive = false
    @State private var suppressNextPrimaryStartTap = false

    private enum SwipeAxis {
        /// Swipe up → next card (new from bottom, current exits upward).
        case forwardNext
        /// Swipe down → previous card (new from top, current exits downward).
        case backwardPrev
    }

    private let tint = Color(hex: "1D9E75")
    private let deep = Color(hex: "085041")

    @EnvironmentObject private var workSession: TaskWorkSessionStore
    @Environment(\.colorScheme) private var colorScheme

    /// Minimum vertical travel to commit a page change (short drags ignored so the orb sheet can still expand).
    private let swipeCommitThreshold: CGFloat = 40
    /// Recognize intent to swipe early so a quick flick doesn't resolve as a tap.
    private let swipeRecognitionDistance: CGFloat = 10
    /// Once the finger has clearly started moving vertically, suppress tap-open briefly.
    private let tapSuppressionDistance: CGFloat = 12
    private let tapSuppressionCooldown: TimeInterval = 0.22

    private var compactChrome: Bool { cardHeight <= 56 }
    private var verticalPadding: CGFloat { compactChrome ? 4 : 6 }
    private var startButtonSize: CGFloat { compactChrome ? 34 : 40 }

    /// Short horizontal “ridges” near the trailing edge hint at vertical paging (drum roll / jump slot).
    private var showDrumRollRidges: Bool {
        if tasks.count > 1 { return true }
        if tasks.isEmpty, onSwipeAdjacentSchedule != nil { return true }
        return false
    }

    private var ridgeTrackWidth: CGFloat { compactChrome ? 14 : 16 }
    private var ridgeLineHeight: CGFloat { compactChrome ? 1.5 : 2 }
    private var ridgeSpacing: CGFloat { compactChrome ? 2.5 : 3 }
    private var ridgeCount: Int { compactChrome ? 4 : 5 }

    private var drumRollRidgeGrabber: some View {
        VStack(spacing: ridgeSpacing) {
            ForEach(0..<ridgeCount, id: \.self) { _ in
                ZStack(alignment: .center) {
                    Capsule(style: .continuous)
                        .fill(Color.primary.opacity(colorScheme == .dark ? 0.22 : 0.12))
                    Capsule(style: .continuous)
                        .strokeBorder(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(colorScheme == .dark ? 0.12 : 0.55),
                                    Color.primary.opacity(0.25),
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            ),
                            lineWidth: 0.5
                        )
                }
                .frame(width: ridgeTrackWidth, height: ridgeLineHeight)
            }
        }
        .padding(.leading, 4)
        .padding(.trailing, 2)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var clampedIndex: Int {
        guard !tasks.isEmpty else { return 0 }
        return min(max(0, renderIndex), tasks.count - 1)
    }

    private enum DisplayCard: Equatable {
        case empty
        case tasks
    }

    private var displayCard: DisplayCard {
        tasks.isEmpty ? .empty : .tasks
    }

    /// Rolodex-style vertical roll (no cross-fade). Same geometry as swipe between task cards.
    private var rollForward: AnyTransition {
        .asymmetric(
            insertion: .move(edge: .bottom),
            removal: .move(edge: .top)
        )
    }

    private var rollBackward: AnyTransition {
        .asymmetric(
            insertion: .move(edge: .top),
            removal: .move(edge: .bottom)
        )
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            switch displayCard {
            case .empty:
                emptyScheduleCard
                    .transition(rollForward)
            case .tasks:
                rotatingCard
                    .transition(rollForward)
            }
        }
        .clipped()
        .frame(height: cardHeight)
        /// `minWidth: 0` allows the task title to compress on narrow phones so the external **Start** column stays fully visible.
        .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
        .animation(.spring(response: 0.48, dampingFraction: 0.86), value: displayCard)
        .animation(.spring(response: 0.48, dampingFraction: 0.86), value: tasks.map(\.id))
    }

    private var rotatingCard: some View {
        ZStack(alignment: .topLeading) {
            taskCard(for: tasks[clampedIndex])
                .id(tasks[clampedIndex].id)
                .transition(cardTransition)
        }
        .clipped()
        .accessibilityScrollAction { edge in
            guard tasks.count > 1 else { return }
            switch edge {
            case .top: goNext()
            case .bottom: goPrevious()
            case .leading, .trailing: break
            @unknown default: break
            }
        }
        .onAppear { renderIndex = index }
        .onChange(of: tasks.map(\.id)) { _, ids in
            if renderIndex >= ids.count {
                renderIndex = max(0, ids.count - 1)
                index = renderIndex
            }
        }
        .onChange(of: index) { _, new in
            guard new != renderIndex else { return }
            usePagerAlignedTransition = true
            swipeAxis = new > renderIndex ? .forwardNext : .backwardPrev
            withAnimation(.spring(response: 0.48, dampingFraction: 0.86)) {
                renderIndex = new
            }
        }
    }

    /// Pager: inverted rolodex so horizontal plan swipe matches the detail. Vertical strip swipe: classic bottom-in / top-out.
    private var cardTransition: AnyTransition {
        let pager = usePagerAlignedTransition
        switch swipeAxis {
        case .forwardNext: return pager ? rollBackward : rollForward
        case .backwardPrev: return pager ? rollForward : rollBackward
        }
    }

    private var verticalSwipeGesture: some Gesture {
        DragGesture(minimumDistance: swipeRecognitionDistance, coordinateSpace: .local)
            .updating($isVerticalSwipeActive) { value, state, _ in
                let dx = abs(value.translation.width)
                let dy = abs(value.translation.height)
                state = dy >= dx && dy >= tapSuppressionDistance
            }
            .onEnded { value in
                guard tasks.count > 1 else { return }
                let dx = abs(value.translation.width)
                let dy = value.translation.height
                let predictedDY = value.predictedEndTranslation.height
                let dominantDY = abs(predictedDY) > abs(dy) ? predictedDY : dy

                if abs(dy) >= tapSuppressionDistance || abs(predictedDY) >= tapSuppressionDistance {
                    suppressInfoTapUntil = Date().addingTimeInterval(tapSuppressionCooldown)
                }

                guard abs(dominantDY) >= abs(dx), abs(dominantDY) >= swipeCommitThreshold else { return }
                if dominantDY < 0 {
                    goNext()
                } else {
                    goPrevious()
                }
            }
    }

    private var shouldSuppressInfoTap: Bool {
        isVerticalSwipeActive || Date() < suppressInfoTapUntil
    }

    private func goNext() {
        guard tasks.count > 1 else { return }
        let next = clampedIndex >= tasks.count - 1 ? 0 : clampedIndex + 1
        usePagerAlignedTransition = false
        swipeAxis = .forwardNext
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        withAnimation(.spring(response: 0.48, dampingFraction: 0.86)) {
            renderIndex = next
            index = next
        }
    }

    private func goPrevious() {
        guard tasks.count > 1 else { return }
        let prev = clampedIndex <= 0 ? tasks.count - 1 : clampedIndex - 1
        usePagerAlignedTransition = false
        swipeAxis = .backwardPrev
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        withAnimation(.spring(response: 0.48, dampingFraction: 0.86)) {
            renderIndex = prev
            index = prev
        }
    }

    /// No tasks in the current spine context — same chrome as a task row, with optional Start for the focused slot.
    private var emptyScheduleCard: some View {
        HStack(alignment: .center, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Nothing scheduled")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                    .multilineTextAlignment(.leading)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)

            if showDrumRollRidges {
                drumRollRidgeGrabber
            }

            if inlinePrimaryControls {
                Button {
                    if suppressNextPrimaryStartTap {
                        suppressNextPrimaryStartTap = false
                        return
                    }
                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                    onStartEmptySlot?()
                } label: {
                    Text("Start")
                        .font(.system(size: compactChrome ? 10 : 11, weight: .semibold))
                        .foregroundStyle(.white)
                        .minimumScaleFactor(0.75)
                        .lineLimit(1)
                        .frame(width: startButtonSize, height: startButtonSize)
                        .background(
                            LinearGradient(
                                colors: [tint, deep],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            in: Circle()
                        )
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Start")
                .accessibilityHint("Plan or add work for this time slot")
                .opacity(onStartEmptySlot == nil ? 0.45 : 1)
                .disabled(onStartEmptySlot == nil)
                .onLongPressGesture(minimumDuration: 0.5) {
                    guard onLongPressEmptyStartForPlanning != nil, onStartEmptySlot != nil else { return }
                    suppressNextPrimaryStartTap = true
                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                    onLongPressEmptyStartForPlanning?()
                }
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, verticalPadding)
        .frame(maxHeight: .infinity)
        .background(cardChrome)
        .highPriorityGesture(emptyScheduleNavigateGesture)
    }

    /// Vertical swipe when the strip shows an empty state but the parent can jump to another schedule moment.
    private var emptyScheduleNavigateGesture: some Gesture {
        DragGesture(minimumDistance: swipeRecognitionDistance, coordinateSpace: .local)
            .onEnded { value in
                guard onSwipeAdjacentSchedule != nil else { return }
                let dx = abs(value.translation.width)
                let dy = value.translation.height
                let predictedDY = value.predictedEndTranslation.height
                let dominantDY = abs(predictedDY) > abs(dy) ? predictedDY : dy
                guard abs(dominantDY) >= abs(dx), abs(dominantDY) >= swipeCommitThreshold else { return }
                if dominantDY < 0 {
                    onSwipeAdjacentSchedule?(true)
                } else {
                    onSwipeAdjacentSchedule?(false)
                }
            }
    }

    private func taskCard(for task: Obj) -> some View {
        HStack(alignment: .center, spacing: 8) {
            Button {
                guard !shouldSuppressInfoTap else { return }
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                if let openSlotList = onInfoTapOpenSlotList {
                    openSlotList()
                } else {
                    onOpenDetails(task.id)
                }
            } label: {
                VStack(alignment: .leading, spacing: compactChrome ? 2 : 3) {
                    Text(task.name)
                        .font(.system(size: compactChrome ? 12 : 13, weight: .semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(compactChrome ? 1 : 2)
                        .minimumScaleFactor(0.85)
                        .multilineTextAlignment(.leading)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(accessibilitySummary(for: task))
            .accessibilityHint("Opens task details")

            if workSession.isLocalWorkSessionActive(for: task.id, currentUserId: currentUserId),
               let start = workSession.sessionStartedAt {
                sessionTimerOnCard(from: start)
                    .padding(.trailing, showDrumRollRidges ? 4 : 0)
            }

            if showDrumRollRidges {
                drumRollRidgeGrabber
            }

            if inlinePrimaryControls {
                if workSession.isLocalWorkSessionActive(for: task.id, currentUserId: currentUserId) {
                    Button {
                        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                        onStopSession?(task.id)
                    } label: {
                        Text("Stop")
                            .font(.system(size: compactChrome ? 10 : 11, weight: .semibold))
                            .foregroundStyle(.white)
                            .minimumScaleFactor(0.75)
                            .lineLimit(1)
                            .frame(width: startButtonSize, height: startButtonSize)
                            .background(Color.red, in: Circle())
                            .overlay(
                                Circle()
                                    .stroke(Color.white.opacity(0.22), lineWidth: 1)
                            )
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Stop session")
                } else {
                    Button {
                        if suppressNextPrimaryStartTap {
                            suppressNextPrimaryStartTap = false
                            return
                        }
                        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                        onStart(task.id)
                    } label: {
                        Text("Start")
                            .font(.system(size: compactChrome ? 10 : 11, weight: .semibold))
                            .foregroundStyle(.white)
                            .minimumScaleFactor(0.75)
                            .lineLimit(1)
                            .frame(width: startButtonSize, height: startButtonSize)
                            .background(
                                LinearGradient(
                                    colors: [tint, deep],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                in: Circle()
                            )
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Start")
                    .accessibilityHint("Describe the work and add a photo to start")
                    .onLongPressGesture(minimumDuration: 0.5) {
                        guard let plan = onLongPressStartForPlanning else { return }
                        suppressNextPrimaryStartTap = true
                        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                        plan(task.id)
                    }
                }
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, verticalPadding)
        .frame(maxHeight: .infinity)
        .background(cardChrome)
        .highPriorityGesture(verticalSwipeGesture)
        .id("\(task.id.uuidString)-\(workSession.activeTaskId?.uuidString ?? "nil")-\(workSession.sessionStartedAt?.timeIntervalSince1970 ?? -1)-\(workSession.activeSessionUserId?.uuidString ?? "nil")")
    }

    private var cardChrome: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color.primary.opacity(colorScheme == .dark ? 0.16 : 0.10), lineWidth: 1)
        }
        .shadow(color: .black.opacity(colorScheme == .dark ? 0.20 : 0.06), radius: 8, y: 2)
    }

    /// Elapsed time on the info card, just left of the drum-roll handle (embedded orb strip + inline ticker).
    private func sessionTimerOnCard(from start: Date) -> some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            Text(Self.formatTickerElapsed(from: start, to: context.date))
                .font(.system(size: compactChrome ? 11 : 12, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
    }

    private static func formatTickerElapsed(from start: Date, to now: Date) -> String {
        let interval = max(0, now.timeIntervalSince(start))
        let h = Int(interval) / 3600
        let m = (Int(interval) % 3600) / 60
        let s = Int(interval) % 60
        if h > 0 { return String(format: "%d:%02d:%02d", h, m, s) }
        return String(format: "%02d:%02d", m, s)
    }

    private func accessibilitySummary(for task: Obj) -> String {
        task.name
    }
}

// MARK: - External primary controls (orb strip / scanner slot)

/// Matches `TimeDilatorView.scanButton` sizing so Start / Stop sit in the scanner column.
struct HomeTaskTickerPrimaryControls: View {
    var squareSize: CGFloat
    /// `nil` when there is no task for the current spine slot (“Nothing scheduled”).
    var task: Obj?
    var onStart: (UUID) -> Void
    var onLongPressStartForPlanning: ((UUID) -> Void)? = nil
    var onLongPressEmptyStartForPlanning: (() -> Void)? = nil
    var onStopSession: ((UUID) -> Void)?
    var onStartEmptySlot: (() -> Void)?
    var currentUserId: UUID?

    private let tint = Color(hex: "1D9E75")
    private let deep = Color(hex: "085041")

    @EnvironmentObject private var workSession: TaskWorkSessionStore
    @State private var suppressNextPrimaryStartTap = false

    private var labelSize: CGFloat { squareSize <= 56 ? 10 : 11 }
    /// Fills most of the scanner tile; keeps Start as a circle, not a rounded rect.
    private var startActionCircleDiameter: CGFloat {
        max(36, min(squareSize - 10, squareSize * 0.82))
    }

    var body: some View {
        Group {
            if let task {
                taskControl(for: task)
            } else {
                emptyControl
            }
        }
        .frame(width: squareSize, height: squareSize)
    }

    private var emptyControl: some View {
        Button {
            if suppressNextPrimaryStartTap {
                suppressNextPrimaryStartTap = false
                return
            }
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            onStartEmptySlot?()
        } label: {
            ZStack {
                Text("Start")
                    .font(.system(size: labelSize, weight: .semibold))
                    .foregroundStyle(.white)
                    .minimumScaleFactor(0.75)
                    .lineLimit(1)
                    .frame(width: startActionCircleDiameter, height: startActionCircleDiameter)
                    .background(
                        LinearGradient(
                            colors: [tint, deep],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        in: Circle()
                    )
                    .overlay(
                        Circle()
                            .stroke(Color.white.opacity(0.22), lineWidth: 1)
                    )
            }
            .frame(width: squareSize, height: squareSize)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Start")
        .accessibilityHint("Plan or add work for this time slot")
        .opacity(onStartEmptySlot == nil ? 0.45 : 1)
        .disabled(onStartEmptySlot == nil)
        .onLongPressGesture(minimumDuration: 0.5) {
            guard onLongPressEmptyStartForPlanning != nil, onStartEmptySlot != nil else { return }
            suppressNextPrimaryStartTap = true
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            onLongPressEmptyStartForPlanning?()
        }
    }

    private func taskControl(for task: Obj) -> some View {
        Group {
            if workSession.isLocalWorkSessionActive(for: task.id, currentUserId: currentUserId) {
                Button {
                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                    onStopSession?(task.id)
                } label: {
                    ZStack {
                        Text("Stop")
                            .font(.system(size: labelSize, weight: .semibold))
                            .foregroundStyle(.white)
                            .minimumScaleFactor(0.75)
                            .lineLimit(1)
                            .frame(width: startActionCircleDiameter, height: startActionCircleDiameter)
                            .background(Color.red, in: Circle())
                            .overlay(
                                Circle()
                                    .stroke(Color.white.opacity(0.22), lineWidth: 1)
                            )
                    }
                    .frame(width: squareSize, height: squareSize)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Stop session")
            } else {
                Button {
                    if suppressNextPrimaryStartTap {
                        suppressNextPrimaryStartTap = false
                        return
                    }
                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                    onStart(task.id)
                } label: {
                    ZStack {
                        Text("Start")
                            .font(.system(size: labelSize, weight: .semibold))
                            .foregroundStyle(.white)
                            .minimumScaleFactor(0.75)
                            .lineLimit(1)
                            .frame(width: startActionCircleDiameter, height: startActionCircleDiameter)
                            .background(
                                LinearGradient(
                                    colors: [tint, deep],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                in: Circle()
                            )
                            .overlay(
                                Circle()
                                    .stroke(Color.white.opacity(0.22), lineWidth: 1)
                            )
                    }
                    .frame(width: squareSize, height: squareSize)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Start")
                .accessibilityHint("Describe the work and add a photo to start")
                .onLongPressGesture(minimumDuration: 0.5) {
                    guard let plan = onLongPressStartForPlanning else { return }
                    suppressNextPrimaryStartTap = true
                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                    plan(task.id)
                }
            }
        }
        .id("\(task.id.uuidString)-\(workSession.activeTaskId?.uuidString ?? "nil")-\(workSession.sessionStartedAt?.timeIntervalSince1970 ?? -1)-\(workSession.activeSessionUserId?.uuidString ?? "nil")")
    }
}
