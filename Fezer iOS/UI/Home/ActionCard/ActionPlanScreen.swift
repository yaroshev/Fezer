import SwiftUI

/// Home **Action** surface — the operator's *what now / what next* cockpit.
///
/// Reads top-to-bottom as one coherent column under the home top chrome and above the
/// floating query bar:
///
/// 1. **Now** — `ActionCardEngine` decision (commute, focus, equipment, day preview…),
///    rendered as a single decisive hero card with one primary CTA.
/// 2. **Focus** — `PlanTaskDetailPager` (or the plan-create wizard / empty-slot swipe
///    surface, depending on the timeline). Wrapped in a tinted card so it reads as the
///    centerpiece — the thing you're acting on.
/// 3. **On Deck** — chronological list of *today's* scheduled tasks, then **Later** for
///    future days, then **No time set** for active/upcoming work without a schedule.
/// 4. **Timeline strip** — pinned `TimeDilatorView` at the bottom: task card rolodex
///    next to **Start/Stop** (no zoom slider). Spine, NOW snapback, and slot controls.
///    Tap to focus a slot, long-press to plan.
///
/// Same components the rest of Home uses; this surface only changes how they're composed.
struct ActionPlanScreen: View {
    @ObservedObject var orbViewModel: OrbViewModel
    @ObservedObject var actionEngine: ActionCardEngine
    /// Used by the pinned `TimeDilatorView` for ticker work-session controls.
    let user: User

    /// Hero CTA + ticker Start: routes through `HomeView`'s start/swap confirmation sheets.
    var onActivateTask: (UUID) -> Void
    /// Ticker Stop: routes through `HomeView`'s end-session sheet.
    var onStopWorkSession: (UUID) -> Void
    /// Generic "open task detail" fallback (e.g. structured row tap → task sheet).
    var onOpenTask: (UUID) -> Void
    /// "Review tasks" hero fallback when no specific task is targeted.
    var onOpenTasks: () -> Void
    /// "Check equipment" hero fallback.
    var onOpenInventory: () -> Void
    /// "Get directions" hero fallback (Apple Maps deep link composed by `HomeView`).
    var onGetDirections: (String) -> Void

    /// Top inset cleared for the home top chrome (switcher + leading clipboard pill + trailing score).
    var topChromeInset: CGFloat = 56
    /// Bottom inset cleared for the floating query bar / FAB row.
    var bottomChromeInset: CGFloat = 0
    /// Mirror of the orb's `planLoadsActive`: `false` when home isn't the active tab so plan pages don't load.
    var isActive: Bool = true

    @StateObject private var planTimelineContext = OrbPlanTimelineContext()
    @StateObject private var planCreateSpineNav = PlanCreateSpineNavBridge()
    @State private var selectedTickerIndex: Int = 0
    @State private var planCreateScheduleSeed: Date?
    @State private var pendingSpineFocusDate: Date?

    @Environment(\.colorScheme) private var colorScheme

    private enum Layout {
        static let horizontalInset: CGFloat = 16
        static let contentSpacing: CGFloat = 18
        static let sectionLabelInset: CGFloat = 4
        static let topChromeGap: CGFloat = 12
        static let bottomContentGap: CGFloat = 12
        static let timelineTopGap: CGFloat = 8
        static let focusHeight: CGFloat = 360
        static let focusCreateHeight: CGFloat = 470
        static let focusNoReadoutExtra: CGFloat = 64
    }

    // MARK: - Derived state

    private var allTasks: [Obj] { orbViewModel.orbOpenTasks }
    private var now: Date { Date() }

    /// Tasks for the focused spine slot. Empty when nothing is scheduled in the current zoom band.
    private var pagerTasks: [Obj] {
        TimeDilatorView.filteredTasksForSlot(
            allTasks: allTasks,
            focusedSlotStart: planTimelineContext.focusedSlotStart,
            zoom: planTimelineContext.zoom
        )
    }

    /// Slot focused with no tasks → swap the focus surface to the **Create plan** wizard.
    private var planCreateActive: Bool {
        planTimelineContext.focusedSlotStart != nil
            && (!planTimelineContext.focusedSlotHasTasks || planCreateSpineNav.isActive)
    }

    private var datedTasks: [(task: Obj, when: Date)] {
        allTasks.compactMap { task in
            guard let when = task.startDate ?? task.dueDate else { return nil }
            return (task, when)
        }.sorted { $0.when < $1.when }
    }

    private var todayInterval: DateInterval {
        let cal = Calendar.current
        let start = cal.startOfDay(for: now)
        let end = cal.date(byAdding: .day, value: 1, to: start) ?? start.addingTimeInterval(86_400)
        return DateInterval(start: start, end: end)
    }

    private var todayTasks: [(task: Obj, when: Date)] {
        datedTasks.filter { todayInterval.contains($0.when) }
    }

    private var laterTasks: [(task: Obj, when: Date)] {
        datedTasks.filter { $0.when >= todayInterval.end }
    }

    private var unscheduledActiveTasks: [Obj] {
        allTasks.filter { task in
            (task.startDate == nil && task.dueDate == nil)
                && (task.taskStatus == .active || task.taskStatus == .upcoming)
        }
    }

    private var hasReadout: Bool {
        !todayTasks.isEmpty || !laterTasks.isEmpty || !unscheduledActiveTasks.isEmpty
    }

    /// Plan-create needs more height than the read-only pager. When no readout follows,
    /// let the focus card breathe instead of stretching the timeline or schedule list.
    private var focusHeight: CGFloat {
        let base = planCreateActive ? Layout.focusCreateHeight : Layout.focusHeight
        return base + (hasReadout ? 0 : Layout.focusNoReadoutExtra)
    }

    // MARK: - Body

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: Layout.contentSpacing) {
                nowHeroCard
                focusBlock
                    .frame(height: focusHeight)
                    .animation(.spring(response: 0.42, dampingFraction: 0.88), value: planCreateActive)
                if hasReadout {
                    scheduleReadout
                }
            }
            .padding(.horizontal, Layout.horizontalInset)
            .padding(.top, topChromeInset + Layout.topChromeGap)
            .padding(.bottom, Layout.bottomContentGap)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Color(.systemGroupedBackground).ignoresSafeArea())
        .safeAreaInset(edge: .bottom, spacing: 0) {
            timelineDock
        }
        .environmentObject(planCreateSpineNav)
    }

    // MARK: - NOW hero

    @ViewBuilder
    private var nowHeroCard: some View {
        let card = actionEngine.card
        let tint = ActionPlanScreen.tintColor(for: card.tint)
        let canTap = !card.primaryLabel.isEmpty

        VStack(alignment: .leading, spacing: 10) {
            sectionLabel(card.tag?.uppercased() ?? nowLabel.uppercased(), tint: tint)
            Button {
                if canTap {
                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                    handleCardPrimary(card)
                }
            } label: {
                HStack(alignment: .center, spacing: 12) {
                    iconTile(systemName: card.icon, tint: tint)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(card.headline)
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(.primary)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                        if !card.body.isEmpty {
                            Text(card.body)
                                .font(.system(size: 13))
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                        }
                    }
                    .layoutPriority(1)
                    Spacer(minLength: 8)
                    if canTap {
                        ctaPill(label: card.primaryLabel, tint: tint)
                    }
                }
                .padding(14)
                .background(heroBackground)
            }
            .buttonStyle(.plain)
            .disabled(!canTap)
        }
    }

    private var heroBackground: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(Color.primary.opacity(colorScheme == .dark ? 0.08 : 0.06), lineWidth: 1)
        }
    }

    private func iconTile(systemName: String, tint: Color) -> some View {
        Image(systemName: systemName)
            .font(.system(size: 17, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: 42, height: 42)
            .background(tint, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
    }

    private func ctaPill(label: String, tint: Color) -> some View {
        HStack(spacing: 5) {
            Text(label)
                .font(.system(size: 12, weight: .semibold))
                .lineLimit(1)
            Image(systemName: "arrow.right")
                .font(.system(size: 11, weight: .bold))
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 11)
        .padding(.vertical, 8)
        .background(tint, in: Capsule())
    }

    private var nowLabel: String {
        let f = DateFormatter()
        f.dateFormat = "EEE · h:mm a"
        return "Now · \(f.string(from: now))"
    }

    // MARK: - Focus block (pager / wizard / empty)

    @ViewBuilder
    private var focusBlock: some View {
        VStack(alignment: .leading, spacing: 10) {
            focusSectionLabel
            ZStack(alignment: .top) {
                focusBackground
                Group {
                    if planCreateActive {
                        OrbExpandedPlanEmptySlotView(
                            planTimeline: planTimelineContext,
                            scheduleSeedFromSpine: $planCreateScheduleSeed,
                            onDismissPlanSheet: {
                                planCreateScheduleSeed = nil
                                planCreateSpineNav.deactivate()
                                withAnimation(.spring(response: 0.36, dampingFraction: 0.86)) {
                                    planTimelineContext.focusedSlotStart = nil
                                    planTimelineContext.pinnedCenterDate = nil
                                }
                            },
                            onPlanWizardSearchStepsChanged: { _ in },
                            orbViewModel: orbViewModel,
                            orbIntentTranscript: ""
                        )
                        .padding(.horizontal, 12)
                        .transition(.opacity)
                    } else if !pagerTasks.isEmpty {
                        PlanTaskDetailPager(
                            tasks: pagerTasks,
                            selectedIndex: $selectedTickerIndex,
                            planLoadsActive: isActive,
                            onOpenTaskAssistant: { orbViewModel.requestAssistantOrbPanel() }
                        )
                        .padding(.horizontal, 12)
                        .transition(.opacity)
                    } else {
                        ZStack {
                            focusEmptyHint
                            PlanEmptyScheduleSwipeSurface(
                                onSwipeNext: { navigateAdjacentScheduledEvent(next: true) },
                                onSwipePrevious: { navigateAdjacentScheduledEvent(next: false) }
                            )
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel("Plan schedule")
                            .accessibilityHint("Swipe up or down to go to the next or previous scheduled time.")
                        }
                    }
                }
                .padding(.vertical, 6)
            }
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .animation(.spring(response: 0.45, dampingFraction: 0.88), value: planCreateActive)
            .animation(.spring(response: 0.42, dampingFraction: 0.88), value: pagerTasks.map(\.id))
        }
    }

    private var focusSectionLabel: some View {
        sectionLabel(focusSectionTitle.uppercased(), tint: focusSectionTint)
    }

    private var focusSectionTitle: String {
        if planCreateActive { return "New plan" }
        if pagerTasks.count > 1 { return "Focus · \(selectedTickerIndex + 1)/\(pagerTasks.count)" }
        return "Focus"
    }

    private var focusSectionTint: Color {
        planCreateActive ? .teal : .secondary
    }

    private var focusBackground: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Color.primary.opacity(colorScheme == .dark ? 0.05 : 0.06), lineWidth: 1)
        }
        .shadow(color: .black.opacity(colorScheme == .dark ? 0.12 : 0.03), radius: 8, y: 2)
    }

    private var focusEmptyHint: some View {
        VStack(spacing: 10) {
            Image(systemName: "calendar.badge.clock")
                .font(.system(size: 30, weight: .semibold))
                .foregroundStyle(.tertiary)
            Text("Nothing scheduled here")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.secondary)
            Text("Long-press the timeline to plan, or swipe to jump to the next scheduled moment.")
                .font(.system(size: 12))
                .foregroundStyle(.tertiary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 28)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        .allowsHitTesting(false)
    }

    // MARK: - Timeline strip (pinned)

    private var timelineDock: some View {
        VStack(spacing: 0) {
            timelineStrip
                .padding(.top, Layout.timelineTopGap)
        }
        .padding(.horizontal, Layout.horizontalInset)
        .padding(.bottom, max(bottomChromeInset, 6))
        .background(timelineStripBackground)
    }

    @ViewBuilder
    private var timelineStrip: some View {
        TimeDilatorView(
            planTimeline: planTimelineContext,
            embedded: true,
            orbTasks: allTasks,
            onStartTask: { id in onActivateTask(id) },
            onLongPressStartForPlanning: { id in focusPlanOnTask(id: id) },
            onLongPressEmptyStartForPlanning: { startPlanCreateAtAnchor() },
            onStopWorkSession: { id in onStopWorkSession(id) },
            onOpenTaskDetails: { id in focusPlanOnTask(id: id) },
            onStartEmptySlot: { startPlanCreateAtAnchor() },
            showEmbeddedTimelineSpine: true,
            orbExpansionMinimize: 0,
            sliderVisibilityOpacity: 1,
            onLongPressSpineExpandFromCollapsed: { date in
                startPlanCreate(at: date)
            },
            pendingSpineFocusDate: $pendingSpineFocusDate,
            hideReadoutForPlanCreate: planCreateActive,
            hideTickerInfoCard: false,
            hideZoomSlider: false,
            pinEmbeddedSpineToBottom: false,
            keepSpineVisibleDuringPlanCreateNav: true,
            showsExpandedSlotTaskList: false,
            slotListTopInsetBelowMiniOrb: 0,
            onSlotListSelectTask: { id in focusPlanOnTask(id: id) },
            onTickerInfoTapOpenSlotList: nil,
            selectedTickerIndex: $selectedTickerIndex,
            onSwipeAdjacentSchedule: { next in navigateAdjacentScheduledEvent(next: next) },
            suppressPlanSpineRollForNextTickerChange: nil,
            currentUserId: user.id
        )
    }

    private var timelineStripBackground: some View {
        Color(.systemGroupedBackground)
            .overlay(alignment: .top) {
                Rectangle()
                    .fill(Color.primary.opacity(colorScheme == .dark ? 0.10 : 0.07))
                    .frame(height: 1)
            }
    }

    // MARK: - Schedule readout (Today / Later / No time set)

    @ViewBuilder
    private var scheduleReadout: some View {
        VStack(alignment: .leading, spacing: 18) {
            if !todayTasks.isEmpty {
                readoutSection(
                    title: "On deck today",
                    count: todayTasks.count,
                    rows: todayTasks.map { ($0.task, $0.when, RowStyle.today) }
                )
            }
            if !laterTasks.isEmpty {
                readoutSection(
                    title: "Later",
                    count: laterTasks.count,
                    rows: laterTasks.map { ($0.task, $0.when, RowStyle.later) }
                )
            }
            if !unscheduledActiveTasks.isEmpty {
                readoutSection(
                    title: "No time set",
                    count: unscheduledActiveTasks.count,
                    rows: unscheduledActiveTasks.map { ($0, nil as Date?, RowStyle.unscheduled) }
                )
            }
        }
    }

    private func readoutSection(
        title: String,
        count: Int,
        rows: [(Obj, Date?, RowStyle)]
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            sectionLabel(title.uppercased(), trailing: "\(count)")
            VStack(spacing: 6) {
                ForEach(rows, id: \.0.id) { task, when, style in
                    taskRow(task, time: when, style: style)
                }
            }
        }
    }

    // MARK: - Section primitives

    @ViewBuilder
    private func sectionLabel(_ title: String, tint: Color = .secondary, trailing: String? = nil) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(title)
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(tint)
                .tracking(0.7)
            Spacer(minLength: 0)
            if let trailing {
                Text(trailing)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.tertiary)
                    .monospacedDigit()
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(Color(.tertiarySystemFill), in: Capsule())
            }
        }
        .padding(.horizontal, Layout.sectionLabelInset)
    }

    // MARK: - Task row

    private enum RowStyle {
        case today, later, unscheduled
    }

    private func taskRow(_ task: Obj, time: Date?, style: RowStyle) -> some View {
        let priority = task.taskPriority
        let priorityTint = ActionPlanScreen.tintColor(for: priority.color)
        let isFocused = pagerTasks.indices.contains(selectedTickerIndex)
            && pagerTasks[selectedTickerIndex].id == task.id

        return Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            focusPlanOnTask(id: task.id)
        } label: {
            HStack(alignment: .top, spacing: 12) {
                if style != .unscheduled {
                    timeColumn(time: time, style: style)
                }
                priorityRail(tint: priorityTint, focused: isFocused)
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(task.name)
                            .font(.system(size: 15, weight: isFocused ? .semibold : .medium))
                            .foregroundStyle(.primary)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                        Spacer(minLength: 4)
                        if priority == .extreme || priority == .urgent || priority == .high {
                            priorityPill(priority, tint: priorityTint)
                        }
                    }
                    if let meta = compactMeta(for: task) {
                        Text(meta)
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.tertiary)
                    .padding(.top, 4)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 11)
            .background(rowBackground(focused: isFocused))
        }
        .buttonStyle(.plain)
    }

    private func rowBackground(focused: Bool) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(
                    focused
                        ? Color.accentColor.opacity(0.55)
                        : Color.primary.opacity(colorScheme == .dark ? 0.05 : 0.06),
                    lineWidth: focused ? 1.5 : 1
                )
        }
    }

    private func priorityRail(tint: Color, focused: Bool) -> some View {
        RoundedRectangle(cornerRadius: 2.5, style: .continuous)
            .fill(tint)
            .frame(width: focused ? 4 : 3)
            .frame(maxHeight: .infinity)
            .opacity(focused ? 1 : 0.65)
    }

    @ViewBuilder
    private func timeColumn(time: Date?, style: RowStyle) -> some View {
        let color: Color = time.map { timeTint(for: $0) } ?? .secondary
        VStack(alignment: .leading, spacing: 2) {
            if let time {
                switch style {
                case .today:
                    Text(timeOfDay(time))
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(color)
                    if let badge = relativeTimeBadge(time) {
                        Text(badge)
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(color)
                            .tracking(0.4)
                    }
                case .later:
                    Text(shortDate(time))
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(color)
                        .tracking(0.3)
                    Text(timeOfDay(time))
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(color)
                case .unscheduled:
                    EmptyView()
                }
            }
        }
        .frame(width: 56, alignment: .leading)
    }

    private func priorityPill(_ priority: FezerTaskPriority, tint: Color) -> some View {
        HStack(spacing: 3) {
            Image(systemName: priority == .high ? "flag.fill" : "bolt.fill")
                .font(.system(size: 8, weight: .bold))
            Text(priority.displayName)
                .font(.system(size: 10, weight: .bold))
        }
        .foregroundStyle(tint)
        .padding(.horizontal, 7)
        .padding(.vertical, 3)
        .background(tint.opacity(0.14), in: Capsule())
    }

    // MARK: - Formatting helpers

    private func timeOfDay(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "h:mm a"
        return f.string(from: date)
    }

    private func shortDate(_ date: Date) -> String {
        let f = DateFormatter()
        let cal = Calendar.current
        if cal.isDate(date, equalTo: now, toGranularity: .year) {
            f.dateFormat = "EEE MMM d"
        } else {
            f.dateFormat = "MMM d, yyyy"
        }
        return f.string(from: date)
    }

    private func relativeTimeBadge(_ date: Date) -> String? {
        let delta = date.timeIntervalSince(now)
        if delta < -60 { return "OVERDUE" }
        if delta < 60 { return "NOW" }
        if delta <= 60 * 60 { return "SOON" }
        return nil
    }

    private func compactMeta(for task: Obj) -> String? {
        let pieces: [String] = [
            task.projectName,
            task.locationName ?? task.locationPath
        ]
        .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
        .filter { !$0.isEmpty }
        return pieces.isEmpty ? nil : pieces.joined(separator: " · ")
    }

    private func timeTint(for date: Date) -> Color {
        if date < now.addingTimeInterval(-60) { return .red }
        let soon = now.addingTimeInterval(60 * 60)
        if date <= soon { return .orange }
        return .secondary
    }

    fileprivate static func tintColor(for name: String) -> Color {
        switch name {
        case "orange": return .orange
        case "green":  return .green
        case "blue":   return .blue
        case "purple": return .purple
        case "red":    return .red
        case "indigo": return .indigo
        case "teal":   return .teal
        default:       return .blue
        }
    }

    // MARK: - Plan focus / navigation

    /// Snap spine + pager onto this task's slot. Same shape as `OrbContainerView.focusPlanOnDatedTask`.
    private func focusPlanOnTask(id: UUID) {
        guard let task = allTasks.first(where: { $0.id == id }) else {
            onOpenTask(id)
            return
        }
        let ref = Date()
        let eventDate = task.startDate ?? task.dueDate ?? ref
        focusPlanOnDatedTask(task, eventDate: eventDate, referenceNow: ref)
    }

    private func focusPlanOnDatedTask(_ task: Obj, eventDate: Date, referenceNow: Date) {
        let z = planTimelineContext.zoom
        let snapped = TimeDilatorView.snappedDate(for: eventDate, zoom: z)
        withAnimation(.interactiveSpring(response: 0.38, dampingFraction: 0.86)) {
            planTimelineContext.focusedSlotStart = snapped
            planTimelineContext.pinnedCenterDate = snapped
            planTimelineContext.scrollOffset = snapped.timeIntervalSince(referenceNow)
        }
        let filtered = TimeDilatorView.filteredTasksForSlot(
            allTasks: allTasks,
            focusedSlotStart: snapped,
            zoom: z
        )
        selectedTickerIndex = filtered.firstIndex(where: { $0.id == task.id }) ?? 0
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    /// Mirrors `OrbContainerView.navigateAdjacentScheduledEvent` — used by `PlanEmptyScheduleSwipeSurface`.
    private func navigateAdjacentScheduledEvent(next: Bool) {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        let ref = Date()
        let z = planTimelineContext.zoom
        let timed: [(Obj, Date)] = allTasks.compactMap { o in
            guard let d = o.startDate ?? o.dueDate else { return nil }
            return (o, d)
        }.sorted { $0.1 < $1.1 }

        let anchor =
            planTimelineContext.pinnedCenterDate
            ?? planTimelineContext.focusedSlotStart
            ?? ref.addingTimeInterval(planTimelineContext.scrollOffset)

        if timed.isEmpty {
            let nextCenter = TimeDilatorView.adjacentGridAnchor(from: anchor, zoom: z, forward: next)
            withAnimation(.interactiveSpring(response: 0.38, dampingFraction: 0.86)) {
                planTimelineContext.focusedSlotStart = nextCenter
                planTimelineContext.pinnedCenterDate = nextCenter
                planTimelineContext.scrollOffset = nextCenter.timeIntervalSince(ref)
            }
            selectedTickerIndex = 0
            return
        }

        let epsilon: TimeInterval = 0.25
        if next {
            if let pair = timed.first(where: { $0.1 > anchor + epsilon }) {
                focusPlanOnDatedTask(pair.0, eventDate: pair.1, referenceNow: ref)
            } else if let pair = timed.first {
                focusPlanOnDatedTask(pair.0, eventDate: pair.1, referenceNow: ref)
            }
        } else {
            if let pair = timed.last(where: { $0.1 < anchor - epsilon }) {
                focusPlanOnDatedTask(pair.0, eventDate: pair.1, referenceNow: ref)
            } else if let pair = timed.last {
                focusPlanOnDatedTask(pair.0, eventDate: pair.1, referenceNow: ref)
            }
        }
    }

    /// Snap the spine to `date` and seed the create-plan wizard.
    private func startPlanCreate(at date: Date) {
        let z = planTimelineContext.zoom
        let snapped = TimeDilatorView.snappedDate(for: date, zoom: z)
        let ref = Date()
        withAnimation(.interactiveSpring(response: 0.36, dampingFraction: 0.86)) {
            planTimelineContext.focusedSlotStart = snapped
            planTimelineContext.pinnedCenterDate = snapped
            planTimelineContext.scrollOffset = snapped.timeIntervalSince(ref)
        }
        planCreateScheduleSeed = snapped
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }

    private func startPlanCreateAtAnchor() {
        let ref = Date()
        let anchor =
            planTimelineContext.pinnedCenterDate
            ?? planTimelineContext.focusedSlotStart
            ?? ref.addingTimeInterval(planTimelineContext.scrollOffset)
        startPlanCreate(at: anchor)
    }

    // MARK: - Hero CTA dispatch

    private func handleCardPrimary(_ card: ActionCard) {
        switch card {
        case .getDirections(_, let address):
            onGetDirections(address)
        case .reviewTasks, .dayPreview:
            onOpenTasks()
        case .checkEquipment:
            onOpenInventory()
        case .focusTask(_, let id, _, _, _, _):
            focusPlanOnTask(id: id)
        case .nextTask(_, let id, _):
            if let id { focusPlanOnTask(id: id) } else { onOpenTasks() }
        case .allClear, .planWizardSearch:
            break
        }
    }
}

// MARK: - Preview

#Preview("Action plan") {
    let user = User(
        id: UUID(),
        email: "user@example.com",
        firstName: "John",
        lastName: "Doe",
        role: .user
    )
    let vm = OrbViewModel(user: user)
    return ActionPlanScreen(
        orbViewModel: vm,
        actionEngine: vm.actionEngine,
        user: user,
        onActivateTask: { _ in },
        onStopWorkSession: { _ in },
        onOpenTask: { _ in },
        onOpenTasks: {},
        onOpenInventory: {},
        onGetDirections: { _ in },
        topChromeInset: 56,
        bottomChromeInset: 80
    )
    .background(Color(.systemGroupedBackground))
    .environmentObject(TaskWorkSessionStore.shared)
    .environmentObject(ScanDeepLinkCoordinator())
}
