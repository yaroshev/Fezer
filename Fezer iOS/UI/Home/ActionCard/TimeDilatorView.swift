import SwiftUI
import UIKit

// MARK: - Zoom → tick scale

/// Finest step is 15 minutes; zooming out yields hour → day → week → month → year ticks.
private enum TimeGranularity: Int, CaseIterable, Equatable {
    case fifteenMinutes
    case hour
    case day
    case week
    case month
    case year

    static func from(zoom: CGFloat) -> Self {
        let z = max(0, min(1, zoom))
        let idx = min(allCases.count - 1, Int(z * CGFloat(allCases.count)))
        return allCases[idx]
    }

    /// How much time spans the full width of the spine.
    var visibleDuration: TimeInterval {
        switch self {
        case .fifteenMinutes: return 3 * 3600
        case .hour: return 48 * 3600
        case .day: return 21 * 24 * 3600
        case .week: return 84 * 24 * 3600
        case .month: return 730 * 24 * 3600
        case .year: return 20 * 365.25 * 24 * 3600
        }
    }

}

// MARK: - Anchor

private struct Anchor: Identifiable {
    let id: String
    let label: String?
    let headline: String
    let detail: String
    let eventDate: Date
}

private struct TimeDilatorTrackWidthKey: PreferenceKey {
    static var defaultValue: CGFloat = 360
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}

// MARK: - View

struct TimeDilatorView: View {
    @ObservedObject var planTimeline: OrbPlanTimelineContext
    var embedded: Bool = false
    /// When embedded, replaces the demo timeline readout with a live task ticker from `Store` (via orb).
    var orbTasks: [Obj] = []
    var onStartTask: ((UUID) -> Void)? = nil
    /// Long-press the orb **Start** control (task row) to open **Plan** for that task without starting a session.
    var onLongPressStartForPlanning: ((UUID) -> Void)? = nil
    /// Long-press **Start** on an empty slot — same as plan-focused slot create (spine / empty **Start**).
    var onLongPressEmptyStartForPlanning: (() -> Void)? = nil
    /// Ends the active timed session from the ticker’s red **Stop** control.
    var onStopWorkSession: ((UUID) -> Void)? = nil
    /// Tap info area — same overlay as `onStartTask` unless you override (e.g. list vs detail).
    var onOpenTaskDetails: ((UUID) -> Void)? = nil
    /// When the slot is empty (Nothing scheduled), the plus control runs the parent’s empty-slot action (orb: same as spine long-press → Plan create).
    var onStartEmptySlot: (() -> Void)? = nil
    /// When `embedded` and `false`, the timeline spine + zoom row stay hidden (e.g. expanded / uncollapsed orb sheet — task row + scanner only).
    var showEmbeddedTimelineSpine: Bool = true
    /// `0` = full size; `1` = minimized — spine + readout scale down in place (orb expand).
    var orbExpansionMinimize: CGFloat = 0
    /// Only the zoom slider fades while expanding; spine + ticker stay visible.
    var sliderVisibilityOpacity: CGFloat = 1
    /// Long-press on the spine while the orb sheet is collapsed (full timeline row) expands the sheet; parent should set `pendingSpineFocusDate` and open the sheet.
    var onLongPressSpineExpandFromCollapsed: ((Date) -> Void)? = nil
    /// Parent sets a snapped grid date after expansion is requested; consumed to align scroll + slot focus once state updates.
    var pendingSpineFocusDate: Binding<Date?> = .constant(nil)
    /// Plan empty-slot **Create** carousels: fade out task card + scanner so only spine (+ slider) stay in the strip.
    var hideReadoutForPlanCreate: Bool = false
    /// `ActionPlanScreen` already paints the focused task as a hero pager. Hide the duplicate ticker info card
    /// (task title + drag-rolodex) but keep the trailing Start / Stop primary control.
    var hideTickerInfoCard: Bool = false
    /// Hide the **15m → year** zoom slider row entirely. Power users can still pinch on the spine to zoom.
    var hideZoomSlider: Bool = false
    /// When true, embedded strips stretch so the spine sits at the bottom of the available card.
    /// Action Plan uses a compact strip instead so ticker, spine, and scale stay together.
    var pinEmbeddedSpineToBottom: Bool = true
    /// Action Plan keeps the actual time spine visible while the in-card Plan flow is active.
    var keepSpineVisibleDuringPlanCreateNav: Bool = false
    /// Full-height slot list (orb Plan strip): scroll all tasks in the current spine period; hides Start / scanner column.
    var showsExpandedSlotTaskList: Bool = false
    /// Work-session / timeline events keyed by task id. Used with ``HomePlanTaskStatusBadge`` for Ready vs Active
    /// in the slot list; pass empty to infer from local session + DB status only.
    var orbTaskEventsByTaskId: [UUID: [Evt]] = [:]
    /// Top inset for list content so rows stay below the mini orb drawn above this strip.
    var slotListTopInsetBelowMiniOrb: CGFloat = 0
    /// List row tap → focus this task in the expanded Plan pane (parent collapses the list).
    var onSlotListSelectTask: ((UUID) -> Void)? = nil
    /// Ticker info tap → expand slot list (orb only, when parent enables).
    var onTickerInfoTapOpenSlotList: (() -> Void)? = nil
    /// Shared ticker index for bidirectional sync with `PlanTaskDetailPager`.
    var selectedTickerIndex: Binding<Int> = .constant(0)
    /// Strip “No tasks” / “Nothing scheduled”: swipe up/down jumps to next/previous scheduled moment (or one spine grid step).
    var onSwipeAdjacentSchedule: ((Bool) -> Void)? = nil
    /// When the spine sets `selectedTickerIndex` (scrub / tap), parent skips rolling the spine back to that task’s start.
    var suppressPlanSpineRollForNextTickerChange: Binding<Bool>? = nil
    /// Viewer id for the embedded task ticker (work session Start / Stop).
    var currentUserId: UUID? = nil

    @EnvironmentObject private var taskWorkSession: TaskWorkSessionStore
    @EnvironmentObject private var scanCoordinator: ScanDeepLinkCoordinator
    @EnvironmentObject private var planCreateSpineNav: PlanCreateSpineNavBridge
    @GestureState private var dragTranslationX: CGFloat = 0

    @State private var lastHapticTickId: UInt64 = 0
    @State private var trackContentWidth: CGFloat = 360
    /// Snapshot of `zoom` at pinch start so magnification maps to absolute scale (not cumulative drift).
    @State private var pinchZoomAtStart: CGFloat?
    @State private var suppressSpineTapAfterLongPress = false
    @State private var spinePointerX: CGFloat?

    private var granularity: TimeGranularity { .from(zoom: planTimeline.zoom) }

    /// Smoothly interpolates how much time fits across the track while the slider moves within a band; discrete tick *kind* still follows `granularity`.
    private var smoothVisibleDuration: TimeInterval {
        let n = TimeGranularity.allCases.count
        let zi = max(0, min(1, planTimeline.zoom))
        let scaled = zi * CGFloat(n)
        let idx = min(n - 1, Int(floor(scaled)))
        let frac = Double(scaled - CGFloat(idx))
        let dur0 = TimeGranularity.allCases[idx].visibleDuration
        guard idx < n - 1 else { return dur0 }
        let dur1 = TimeGranularity.allCases[idx + 1].visibleDuration
        return dur0 + (dur1 - dur0) * frac
    }

    private let tint = Color(hex: "1D9E75")
    private let deep = Color(hex: "085041")

    private var hPad: CGFloat { embedded ? 2 : 20 }

    /// The Action Plan pinned strip is not an expandable sheet; keep its spine/slider dense.
    private var compactEmbeddedTimeline: Bool {
        embedded && showEmbeddedTimelineSpine && !pinEmbeddedSpineToBottom
    }

    /// Plan create flow: bottom strip shows Back / Next only (timeline spine hidden; sheet has pickers).
    private var showPlanCreateSpineNav: Bool {
        embedded && hideReadoutForPlanCreate && planCreateSpineNav.isActive
    }

    /// `0` in the collapsed orb strip (full-size chrome); `1` when chat is expanded (compact layout to avoid clipping).
    private var orbExpansionT: CGFloat {
        guard embedded else { return 0 }
        return max(0, min(1, orbExpansionMinimize))
    }

    /// Expanded chat: alternate timeline row (spine + NOW, slider without 15m/year labels).
    private var expandedStripTimeline: Bool {
        embedded && orbExpansionT > 0.12
    }

    private var orbTickerIndexClamped: Int {
        let tasks = tickerTasksForCard
        guard !tasks.isEmpty else { return 0 }
        return min(max(0, selectedTickerIndex.wrappedValue), tasks.count - 1)
    }

    private var orbTickerCurrentTask: Obj? {
        let tasks = tickerTasksForCard
        guard !tasks.isEmpty else { return nil }
        return tasks[orbTickerIndexClamped]
    }

    /// Ruler content above the baseline (ticks + playhead stem); fixed across zoom bands.
    private var spineRulerBodyHeight: CGFloat {
        embedded ? (compactEmbeddedTimeline ? 44 : 58) : 88
    }

    /// Space under the horizontal line (playhead; time readout sits above the spine).
    private var spineNowTextBelow: CGFloat {
        embedded ? (compactEmbeddedTimeline ? 0 : 4) : 6
    }
    private var spineTrackHeight: CGFloat { spineRulerBodyHeight + spineNowTextBelow }

    /// Context strip sits tight under the canvas (spacing handled mostly by negative padding on the label).
    private var spineContextRowSpacing: CGFloat { 0 }

    private let snapBackThreshold: TimeInterval = 90

    /// When `false`, the embedded strip sizes to the readout (task row / slot list) instead of stretching with empty space below.
    private var embeddedFillsAvailableVerticalSpace: Bool {
        showsExpandedSlotTaskList || (pinEmbeddedSpineToBottom && (showEmbeddedTimelineSpine || hideReadoutForPlanCreate))
    }

    private func isScrolledAway(effectiveCenterOffset: TimeInterval) -> Bool {
        abs(effectiveCenterOffset) > snapBackThreshold
    }

    private var sliderRowBottomPaddingEmbedded: CGFloat {
        if compactEmbeddedTimeline { return 2 }
        if showPlanCreateSpineNav { return 6 }
        return expandedStripTimeline ? 12 : 12
    }

    private func effectiveCenterOffset(trackWidth: CGFloat, visibleDuration: TimeInterval, referenceNow: Date) -> TimeInterval {
        let pps = trackWidth / visibleDuration
        let dragTime = -Double(dragTranslationX) / pps
        return planTimeline.contentScrollOffset(at: referenceNow) + dragTime
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: tickCadence)) { timeline in
            let now = timeline.date
            let durNE = smoothVisibleDuration
            let effNE = effectiveCenterOffset(trackWidth: trackContentWidth, visibleDuration: durNE, referenceNow: now)
            let showSnapBackStandalone = isScrolledAway(effectiveCenterOffset: effNE)
            Group {
                if embedded {
                    /// `Spacer` is not hit-testable; without a shaped container, touches in the gap between the ticker and the
                    /// spine fall through to `PlanTaskDetailPager`’s horizontal `ScrollView` and steal horizontal pans.
                    VStack(spacing: 0) {
                        if !hideReadoutForPlanCreate {
                            if showsExpandedSlotTaskList {
                                slotTaskListSection(referenceNow: now)
                                    .transition(.opacity.combined(with: .move(edge: .top)))
                            } else {
                                readoutSection(referenceNow: now)
                                    .transition(.opacity.combined(with: .move(edge: .top)))
                            }
                            /// Pin spine + zoom to the **bottom** of the orb strip so the slider sits on the card, not floating under the task row.
                            if showEmbeddedTimelineSpine, pinEmbeddedSpineToBottom {
                                Spacer(minLength: 0)
                            }
                        }
                        /// Only plan-create (readout hidden) needs flexible spacers to vertically center spine + slider in the strip.
                        /// A spacer here whenever the sheet is expanded would push the timeline away from the task row.
                        if showEmbeddedTimelineSpine, pinEmbeddedSpineToBottom && expandedStripTimeline && hideReadoutForPlanCreate {
                            Spacer(minLength: 0)
                        }
                        if showEmbeddedTimelineSpine {
                            embeddedSpineAndSlider(referenceNow: now)
                        }
                        if showEmbeddedTimelineSpine, pinEmbeddedSpineToBottom && expandedStripTimeline && hideReadoutForPlanCreate {
                            Spacer(minLength: 0)
                        }
                    }
                    .animation(.spring(response: 0.42, dampingFraction: 0.88), value: hideReadoutForPlanCreate)
                    .frame(maxWidth: .infinity, maxHeight: embeddedFillsAvailableVerticalSpace ? .infinity : nil, alignment: .top)
                    .contentShape(Rectangle())
                } else {
                    VStack(spacing: 0) {
                        readoutSection(referenceNow: now)
                        spineArea(referenceNow: now, trackWidth: trackContentWidth)
                        sliderRow(trackWidth: trackContentWidth, showSnapBack: showSnapBackStandalone)
                    }
                }
            }
            .background {
                GeometryReader { geo in
                    Color.clear.preference(
                        key: TimeDilatorTrackWidthKey.self,
                        value: max(geo.size.width - 2 * hPad, 1)
                    )
                }
            }
            .onPreferenceChange(TimeDilatorTrackWidthKey.self) { trackContentWidth = $0 }
        }
        .frame(maxHeight: embedded && embeddedFillsAvailableVerticalSpace ? .infinity : nil)
        .background {
            if !embedded {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(Color(.secondarySystemGroupedBackground))
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: embedded ? 0 : 20, style: .continuous))
        .overlay {
            if !embedded {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(Color.primary.opacity(0.06), lineWidth: 0.5)
            }
        }
        .shadow(
            color: .black.opacity(embedded ? 0 : 0.06),
            radius: embedded ? 0 : 12,
            y: embedded ? 0 : 3
        )
        .onChange(of: granularity) { _, _ in
            lastHapticTickId = 0
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        }
        .onChange(of: pendingSpineFocusDate.wrappedValue) { _, new in
            guard let new else { return }
            let ref = Date()
            applySpineFocus(snapped: new, referenceNow: ref, playHaptic: false)
            pendingSpineFocusDate.wrappedValue = nil
        }
        .onChange(of: planTimeline.focusedSlotStart?.timeIntervalSince1970 ?? 0) { _, _ in
            syncFocusedSlotHasTasks()
        }
        .onChange(of: orbTasks.map(\.id.uuidString).joined(separator: ",")) { _, _ in
            syncFocusedSlotHasTasks()
        }
        .onAppear {
            syncFocusedSlotHasTasks()
        }
    }

    private func syncFocusedSlotHasTasks() {
        planTimeline.focusedSlotHasTasks = planTimeline.focusedSlotStart != nil && !tickerTasksForCard.isEmpty
    }

    @ViewBuilder
    private func embeddedSpineAndSlider(referenceNow: Date) -> some View {
        let dur = smoothVisibleDuration
        let effFull = effectiveCenterOffset(trackWidth: trackContentWidth, visibleDuration: dur, referenceNow: referenceNow)
        let scrolledAwayFromNow = isScrolledAway(effectiveCenterOffset: effFull)
        /// Show snap-back whenever the actual spine is visible and the viewport is off the live Now tick.
        let showSnapBack = scrolledAwayFromNow && (!showPlanCreateSpineNav || keepSpineVisibleDuringPlanCreateNav)

        let spineSliderSpacing: CGFloat = compactEmbeddedTimeline ? 2 : (showPlanCreateSpineNav ? 8 : 9)
        let expandedVSpacing: CGFloat = showPlanCreateSpineNav ? 6 : 4
        /// Single layout path: full-width spine + zoom row in every mode (expanded chat used to swap in a
        /// narrower spine + beside-NOW row, which changed the strip width vs the collapsed orb).
        let stackSpacing: CGFloat = showPlanCreateSpineNav
            ? spineSliderSpacing
            : (expandedStripTimeline ? expandedVSpacing : spineSliderSpacing)

        VStack(spacing: stackSpacing) {
            embeddedSpineSlot(referenceNow: referenceNow, trackWidth: trackContentWidth)
            if hideZoomSlider {
                if showSnapBack {
                    HStack(spacing: 0) {
                        Spacer(minLength: 0)
                        snapBackNowButton()
                    }
                    .padding(.horizontal, hPad)
                    .padding(.bottom, embedded ? sliderRowBottomPaddingEmbedded : 6)
                }
            } else {
                sliderRow(
                    trackWidth: trackContentWidth,
                    hideZoomEndLabels: expandedStripTimeline,
                    showSnapBackInSliderRow: true,
                    showSnapBack: showSnapBack
                )
            }
        }
    }

    private var tickCadence: TimeInterval {
        switch granularity {
        case .fifteenMinutes: return 1
        default: return 60
        }
    }

    // MARK: - Spine (linear ruler)

    @ViewBuilder
    private func embeddedSpineSlot(
        referenceNow: Date,
        trackWidth w: CGFloat,
        applyHorizontalPadding: Bool = true,
        useFlexibleMaxWidth: Bool = true,
        embeddedTopPadding: CGFloat? = nil
    ) -> some View {
        if showPlanCreateSpineNav && !keepSpineVisibleDuringPlanCreateNav {
            /// Plan create uses date pickers in the sheet — hide the scrubbable spine in the bottom strip (Back / Next only).
            planCreateSpineNavigationRowCompact(applyHorizontalPadding: applyHorizontalPadding)
                .frame(maxWidth: useFlexibleMaxWidth ? .infinity : nil, alignment: .center)
                .animation(.easeInOut(duration: 0.22), value: planCreateSpineNav.isReviewStep)
                .animation(.easeInOut(duration: 0.22), value: planCreateSpineNav.canAdvance)
        } else {
            spineArea(
                referenceNow: referenceNow,
                trackWidth: w,
                applyHorizontalPadding: applyHorizontalPadding,
                useFlexibleMaxWidth: useFlexibleMaxWidth,
                embeddedTopPadding: embeddedTopPadding
            )
        }
    }

    private func planCreateBackCircleButton(btn: CGFloat) -> some View {
        Group {
            if planCreateSpineNav.showBackButton {
                Button {
                    planCreateSpineNav.back()
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: btn, height: btn)
                        .background {
                            Circle()
                                .fill(.ultraThinMaterial)
                        }
                        .overlay {
                            Circle()
                                .strokeBorder(Color.primary.opacity(0.1), lineWidth: 1)
                        }
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Back")
            } else {
                Color.clear.frame(width: btn, height: btn)
            }
        }
    }

    private func planCreatePrimaryTrailingButton(btn: CGFloat) -> some View {
        Group {
            if planCreateSpineNav.isReviewStep {
                Button {
                    planCreateSpineNav.primary()
                } label: {
                    Text("Create")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(minWidth: 120)
                        .padding(.vertical, 13)
                        .background(
                            LinearGradient(colors: [tint, deep], startPoint: .topLeading, endPoint: .bottomTrailing),
                            in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                        )
                        .overlay {
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(Color.white.opacity(0.22), lineWidth: 1)
                        }
                }
                .buttonStyle(.plain)
            } else {
                Button {
                    planCreateSpineNav.primary()
                } label: {
                    Image(systemName: "checkmark")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(planCreateSpineNav.canAdvance ? Color.white : Color(.tertiaryLabel))
                        .frame(width: btn, height: btn)
                        .background {
                            if planCreateSpineNav.canAdvance {
                                Circle()
                                    .fill(
                                        LinearGradient(colors: [tint, deep], startPoint: .topLeading, endPoint: .bottomTrailing)
                                    )
                                    .overlay {
                                        Circle()
                                            .strokeBorder(Color.white.opacity(0.22), lineWidth: 1)
                                    }
                            } else {
                                Circle()
                                    .fill(Color(.tertiarySystemFill))
                            }
                        }
                }
                .buttonStyle(.plain)
                .disabled(!planCreateSpineNav.canAdvance)
                .accessibilityLabel("Next")
            }
        }
    }

    /// Back / Next row (non-schedule wizard steps). Vertical placement in the orb strip is balanced by `Spacer`s in `body` when the readout is hidden.
    private func planCreateSpineNavigationRowCompact(applyHorizontalPadding: Bool) -> some View {
        let btn: CGFloat = 44
        return HStack(alignment: .center, spacing: 12) {
            planCreateBackCircleButton(btn: btn)

            Spacer(minLength: 0)

            planCreatePrimaryTrailingButton(btn: btn)
        }
        .frame(minHeight: btn)
        .padding(.horizontal, applyHorizontalPadding ? hPad : 0)
        .padding(.vertical, 4)
    }

    private func spineArea(
        referenceNow: Date,
        trackWidth w: CGFloat,
        applyHorizontalPadding: Bool = true,
        useFlexibleMaxWidth: Bool = true,
        embeddedTopPadding: CGFloat? = nil,
        hideSpineBottomContext: Bool = false
    ) -> some View {
        let g = granularity
        let dur = smoothVisibleDuration
        let baselineY = spineRulerBodyHeight - 8
        let pps = w / dur
        let dragTime = -Double(dragTranslationX) / pps
        let topPad = embeddedTopPadding ?? (embedded ? (compactEmbeddedTimeline ? 0 : 4) : 18)
        let centerTime = referenceNow.addingTimeInterval(planTimeline.contentScrollOffset(at: referenceNow) + dragTime)
        let (contextBucket, spineContext) = Self.spineBottomContextDisplay(centerTime: centerTime, g: g)
        let isCenterOnLiveNow = Self.sameGridSlot(centerTime, referenceNow, g: g, calendar: .current)

        let spineColumn = VStack(alignment: .center, spacing: spineContextRowSpacing) {
            /// Single `Canvas` so recentering animates as one physical horizontal slide (no per-tick view churn / cross-fade).
            SpineRulerCanvasView(
                scrollOffset: planTimeline.contentScrollOffset(at: referenceNow),
                dragTime: dragTime,
                width: w,
                baselineY: baselineY,
                visibleDuration: dur,
                g: g,
                referenceNow: referenceNow,
                spineTrackHeight: spineTrackHeight,
                tint: tint,
                deep: deep
            )
            .frame(height: spineTrackHeight)
            .frame(maxWidth: .infinity, alignment: .top)
            .animation(nil, value: dragTranslationX)
            .clipped()

            if !hideSpineBottomContext, let spineContext {
                Text(spineContext)
                    .id(contextBucket)
                    .font(.system(size: embedded ? 10 : 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(isCenterOnLiveNow ? tint : Color.primary.opacity(0.92))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .frame(maxWidth: .infinity)
                    .padding(.top, embedded ? -6 : -8)
                    .transaction { $0.animation = nil }
            }
        }
        .contentShape(Rectangle())

        let primarySpine = spinePrimaryDrag(visibleDuration: dur, trackWidth: w, referenceNow: referenceNow)
        let longPress = spineLongPressExpand(visibleDuration: dur, trackWidth: w, referenceNow: referenceNow)
        let pinch = spinePinchGesture()

        func hapticsOnDragTranslation(_ newX: CGFloat) {
            guard newX != 0 else { return }
            let pps = w / dur
            let dragT = -Double(newX) / pps
            let eff = planTimeline.contentScrollOffset(at: referenceNow) + dragT
            let ctr = referenceNow.addingTimeInterval(eff)
            let tickId = Self.hapticTickId(center: ctr, g: g)
            if tickId != lastHapticTickId {
                lastHapticTickId = tickId
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                syncTickerIndexToViewport(centerTime: ctr, referenceNow: referenceNow)
            }
        }

        return Group {
            if embedded {
                spineColumn
                    /// Win over `PlanTaskDetailPager`’s horizontal `ScrollView` when the scrub starts on the spine.
                    .highPriorityGesture(primarySpine)
                    .simultaneousGestureIf(orbExpansionT < 0.12, longPress)
                    .simultaneousGesture(pinch)
                    .onChange(of: dragTranslationX) { _, newX in hapticsOnDragTranslation(newX) }
            } else {
                spineColumn
                    .simultaneousGesture(primarySpine)
                    .simultaneousGestureIf(orbExpansionT < 0.12, longPress)
                    .simultaneousGesture(pinch)
                    .onChange(of: dragTranslationX) { _, newX in hapticsOnDragTranslation(newX) }
            }
        }
        .frame(width: w, alignment: .top)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: useFlexibleMaxWidth ? .infinity : nil)
        .padding(.horizontal, applyHorizontalPadding ? hPad : 0)
        .padding(.top, topPad)
        .padding(.bottom, embedded ? 0 : 4)
    }

    private static func hapticTickId(center: Date, g: TimeGranularity) -> UInt64 {
        let cal = Calendar.current
        switch g {
        case .fifteenMinutes:
            let t = Int(center.timeIntervalSince1970 / 900.0)
            return UInt64(bitPattern: Int64(t))
        case .hour:
            let c = cal.dateComponents([.year, .month, .day, .hour], from: center)
            return UInt64(c.year ?? 0) << 40 | UInt64(c.month ?? 0) << 32 | UInt64(c.day ?? 0) << 16 | UInt64(c.hour ?? 0)
        case .day:
            let c = cal.dateComponents([.year, .month, .day], from: center)
            return UInt64(c.year ?? 0) << 16 | UInt64(c.month ?? 0) << 8 | UInt64(c.day ?? 0)
        case .week:
            let week = cal.component(.weekOfYear, from: center)
            let y = cal.component(.yearForWeekOfYear, from: center)
            return UInt64(y) << 8 | UInt64(week)
        case .month:
            let c = cal.dateComponents([.year, .month], from: center)
            return UInt64(c.year ?? 0) << 8 | UInt64(c.month ?? 0)
        case .year:
            let y = cal.component(.year, from: center)
            return UInt64(y)
        }
    }

    /// Single `DragGesture` for tick tap + horizontal pan. Two separate drags on the spine fought each other
    /// and, with a parent sheet expand drag, horizontal pans often never reached the ruler.
    /// Use `simultaneousGesture` (not `gesture`) so this isn’t exclusive with long-press — exclusivity
    /// was starving the drag after layout changes (e.g. NOW / snap-back).
    private func spinePrimaryDrag(visibleDuration: TimeInterval, trackWidth w: CGFloat, referenceNow: Date) -> some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .local)
            .updating($dragTranslationX) { value, state, _ in
                spinePointerX = value.location.x
                let tw = value.translation.width
                let adx = abs(tw)
                let ady = abs(value.translation.height)
                if embedded {
                    /// Orb strip sits above `PlanTaskDetailPager`’s horizontal `UIScrollView`. That scroll view often absorbs
                    /// the first ~10–30pt of movement; our old gate (`max(dx,dy) >= 10` before any scrub) meant `@GestureState`
                    /// never became non-zero. SwiftUI `highPriorityGesture` also does not beat UIKit’s pan recognizer.
                    /// Strategy: arm scrub as soon as movement is clearly horizontal-dominant (no 10pt minimum).
                    if adx < 2, ady < 2 {
                        state = 0
                        return
                    }
                    state = adx >= ady ? tw : 0
                } else {
                    let d = max(adx, ady)
                    let angle = atan2(Double(ady), Double(adx))
                    state = (d >= 10 && angle <= .pi / 4 + 0.15) ? tw : 0
                }
            }
            .onEnded { value in
                spinePointerX = value.location.x
                let dx = abs(value.translation.width)
                let dy = abs(value.translation.height)
                if dx < 12, dy < 12 {
                    if suppressSpineTapAfterLongPress {
                        suppressSpineTapAfterLongPress = false
                        return
                    }
                    spineTapSnap(locationX: value.location.x, referenceNow: referenceNow, trackWidth: w, visibleDuration: visibleDuration)
                    return
                }
                if embedded {
                    /// Match relaxed `updating`: reject clearly vertical endings (sheet drag) without the old strict angle.
                    guard dx >= dy * 0.72 else { return }
                } else {
                    let angle = atan2(Double(dy), Double(dx))
                    guard angle <= .pi / 4 + 0.15 else { return }
                }
                let momentum = (value.predictedEndTranslation.width - value.translation.width) * 0.28
                let pps = w / visibleDuration
                let delta = -(Double(value.translation.width + momentum)) / pps
                var t = Transaction()
                t.disablesAnimations = true
                withTransaction(t) {
                    let base = planTimeline.contentScrollOffset(at: referenceNow)
                    let newScroll = base + delta
                    planTimeline.scrollOffset = newScroll
                    planTimeline.pinnedCenterDate = referenceNow.addingTimeInterval(newScroll)
                }
                lastHapticTickId = 0
                if let pin = planTimeline.pinnedCenterDate {
                    syncTickerIndexToViewport(centerTime: pin, referenceNow: referenceNow)
                }
            }
    }

    /// Pinch out (spread) → finer ticks / shorter visible span (lower `zoom`); pinch in → coarser (higher `zoom`).
    private func spinePinchGesture() -> some Gesture {
        MagnificationGesture()
            .onChanged { magnification in
                if pinchZoomAtStart == nil {
                    pinchZoomAtStart = planTimeline.zoom
                }
                guard let z0 = pinchZoomAtStart else { return }
                let adjusted = z0 + (1 - magnification) * 0.38
                planTimeline.zoom = max(0, min(1, adjusted))
            }
            .onEnded { _ in
                pinchZoomAtStart = nil
                lastHapticTickId = 0
            }
    }

    /// `Canvas` does not interpolate `@State` during `withAnimation`; conforming to `Animatable` forces per-frame
    /// `scrollOffset` interpolation so the NOW rollback (and tick snap) read as a physical slide.
    private struct SpineRulerCanvasView: View, Animatable {
        var scrollOffset: TimeInterval
        var dragTime: TimeInterval
        var width: CGFloat
        var baselineY: CGFloat
        var visibleDuration: TimeInterval
        var g: TimeGranularity
        var referenceNow: Date
        var spineTrackHeight: CGFloat
        var tint: Color
        var deep: Color

        var animatableData: CGFloat {
            get { CGFloat(scrollOffset) }
            set { scrollOffset = TimeInterval(newValue) }
        }

        var body: some View {
            let cal = Calendar.current
            let eff = scrollOffset + dragTime
            let centerTime = referenceNow.addingTimeInterval(eff)
            let leftEdge = centerTime.addingTimeInterval(-visibleDuration / 2)
            let w = width
            let ticks = TimeDilatorView.enumerateTicks(from: leftEdge, width: w, visibleDuration: visibleDuration, g: g)
            let nowX = TimeDilatorView.timeToX(referenceNow, leftEdge: leftEdge, width: w, visibleDuration: visibleDuration)
            let showLabel = TimeDilatorView.tickLabelVisibility(
                ticks: ticks,
                g: g,
                leftEdge: leftEdge,
                width: w,
                visibleDuration: visibleDuration,
                nowX: nowX,
                anchorXs: [],
                calendar: cal
            )
            let majorH: CGFloat = 9
            let minorH: CGFloat = 5
            let labelY = baselineY - majorH - 11
            let timeY = baselineY - 20
            let centerX = w * 0.5
            let nowInSpineView = nowX >= -56 && nowX <= w + 56
            let nowAlignedWithCenter = nowInSpineView && abs(nowX - centerX) < 12
            let secondaryLabelSize: CGFloat = g == .day ? 9 : 8

            return Canvas { context, _ in
                var base = Path()
                base.move(to: CGPoint(x: 0, y: baselineY))
                base.addLine(to: CGPoint(x: w, y: baselineY))
                context.stroke(base, with: .color(Color.primary.opacity(0.14)), lineWidth: 1)

                for (tick, labelOn) in zip(ticks, showLabel) {
                    let x = TimeDilatorView.timeToX(tick.date, leftEdge: leftEdge, width: w, visibleDuration: visibleDuration)
                    let h = tick.isMajor ? majorH : minorH
                    let baseOpacity = tick.isMajor ? 0.32 : 0.16
                    let opacity = baseOpacity
                    let lineW: CGFloat = {
                        if g == .day, !tick.isMajor { return 1.35 }
                        return 1
                    }()
                    var tickPath = Path()
                    tickPath.move(to: CGPoint(x: x, y: baselineY))
                    tickPath.addLine(to: CGPoint(x: x, y: baselineY - h))
                    context.stroke(tickPath, with: .color(Color.primary.opacity(opacity)), lineWidth: lineW)

                    if labelOn, let label = tick.label {
                        let primary = tick.labelTier == .primary
                        let fontSize: CGFloat = primary ? 10 : secondaryLabelSize
                        let text = Text(label)
                            .font(.system(size: fontSize, weight: primary ? .bold : .medium, design: .rounded))
                            .foregroundColor(primary ? Color(.secondaryLabel) : Color(.tertiaryLabel))
                            .monospacedDigit()
                        context.draw(text, at: CGPoint(x: x, y: labelY), anchor: .center)
                    }
                }

                /// “Now” first so the center ▼ can paint on top when it aligns with the dot; then match dot fill + ring.
                if nowInSpineView {
                    let readoutText = Text("Now")
                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                        .foregroundColor(tint)
                    context.draw(readoutText, at: CGPoint(x: nowX, y: timeY), anchor: .center)

                    let dot = CGRect(x: nowX - 3.5, y: baselineY - 3.5, width: 7, height: 7)
                    context.fill(Path(ellipseIn: dot), with: .color(deep))
                    context.stroke(Path(ellipseIn: dot), with: .color(Color(.secondarySystemGroupedBackground)), lineWidth: 1.5)
                }

                /// Center readout anchor — small ▼; light ring when stacked on the Now dot (same as dot outline).
                let triHalfW: CGFloat = 5
                let triH: CGFloat = 7
                var centerPointer = Path()
                centerPointer.move(to: CGPoint(x: centerX, y: baselineY))
                centerPointer.addLine(to: CGPoint(x: centerX - triHalfW, y: baselineY - triH))
                centerPointer.addLine(to: CGPoint(x: centerX + triHalfW, y: baselineY - triH))
                centerPointer.closeSubpath()
                context.fill(centerPointer, with: .color(deep))
                if nowAlignedWithCenter {
                    context.stroke(centerPointer, with: .color(Color(.secondarySystemGroupedBackground)), lineWidth: 1.5)
                }
            }
            .frame(width: w, height: spineTrackHeight)
        }
    }

    /// Minimum horizontal gap each label class needs so glyphs don’t collide; tightens automatically when `pixelsPerStep` shrinks.
    private static func labelSpacingMargins(
        g: TimeGranularity,
        pixelsPerStep: CGFloat,
        width: CGFloat
    ) -> (primary: CGFloat, secondary: CGFloat, hideSecondary: Bool) {
        let p = max(pixelsPerStep, 1)
        let w = max(width, 1)
        switch g {
        case .fifteenMinutes:
            return (
                primary: max(68, min(100, p * 1.22)),
                secondary: max(20, min(52, p * 0.88)),
                hideSecondary: p < 19
            )
        case .hour:
            return (
                primary: max(56, min(108, p * 1.18)),
                secondary: max(22, min(60, p * 0.92)),
                hideSecondary: p < 25
            )
        case .day:
            return (
                primary: max(42, min(80, p * 0.98)),
                secondary: max(17, min(50, p * 0.76)),
                hideSecondary: p < 13
            )
        case .week:
            return (
                primary: max(46, min(90, p * 1.08)),
                secondary: max(24, min(56, p * 0.88)),
                hideSecondary: p < 20
            )
        case .month:
            return (
                primary: max(48, min(92, p * 1.05)),
                secondary: max(26, min(58, p * 0.9)),
                hideSecondary: p < 22
            )
        case .year:
            return (
                primary: max(36, min(72, w / 8.5)),
                secondary: 0,
                hideSecondary: true
            )
        }
    }

    /// When the grid is dense, drop “emphasis” primaries so spacing rules merge tiers predictably (world‑aligned hours / days).
    private static func allowsPrimaryLabel(
        tick: RulerTick,
        g: TimeGranularity,
        pixelsPerStep: CGFloat,
        calendar: Calendar
    ) -> Bool {
        guard tick.labelTier == .primary, tick.label != nil else { return true }
        let p = pixelsPerStep
        switch g {
        case .hour:
            let h = calendar.component(.hour, from: tick.date)
            if p < 17 { return h % 12 == 0 }
            if p < 26 { return h % 12 == 0 }
            if p < 36 { return h % 6 == 0 }
            return h % 6 == 0
        case .fifteenMinutes:
            let m = calendar.component(.minute, from: tick.date)
            guard m == 0 else { return true }
            let h = calendar.component(.hour, from: tick.date)
            if p < 15 { return h % 12 == 0 }
            if p < 23 { return h % 6 == 0 }
            return true
        default:
            return true
        }
    }

    private static func labelStrideAllowed(for g: TimeGranularity) -> [Int] {
        switch g {
        case .fifteenMinutes: return [1, 2, 3, 4, 6, 8]
        case .hour: return [1, 2, 3, 4, 6, 8, 12]
        case .day: return [1, 2, 3, 4, 7]
        case .week: return [1, 2, 3, 4]
        case .month: return [1, 2, 3, 4, 6]
        case .year: return [1, 2, 5]
        }
    }

    /// Grid stride for secondaries: merges the legacy spacing target with a **minimum physical gap** so labels don’t bunch when zoomed out.
    private static func mergedSecondaryStride(
        for g: TimeGranularity,
        width: CGFloat,
        visibleDuration: TimeInterval,
        pixelsPerStep: CGFloat,
        secondaryMinGap: CGFloat
    ) -> Int {
        let allowed = labelStrideAllowed(for: g)
        let spacing = pixelsPerGridStep(width: width, visibleDuration: visibleDuration, g: g)
        let desired: CGFloat
        switch g {
        case .fifteenMinutes: desired = 26
        case .hour: desired = 46
        case .day: desired = 26
        case .week: desired = 52
        case .month: desired = 46
        case .year: desired = 64
        }
        let raw = max(1, Int(ceil(desired / max(spacing, 1))))
        let physical = max(1, Int(ceil(secondaryMinGap / max(pixelsPerStep, 1))))
        let target = max(raw, physical)
        return allowed.first(where: { $0 >= target }) ?? (allowed.last ?? 1)
    }

    /// Labels move with tick geometry (`timeToX`). Uses density‑aware gaps + world‑aligned strides so scrubbing stays predictable.
    private static func tickLabelVisibility(
        ticks: [RulerTick],
        g: TimeGranularity,
        leftEdge: Date,
        width: CGFloat,
        visibleDuration: TimeInterval,
        nowX: CGFloat,
        anchorXs: [CGFloat],
        calendar: Calendar
    ) -> [Bool] {
        let pixelsPerStep = pixelsPerGridStep(width: width, visibleDuration: visibleDuration, g: g)
        let margins = labelSpacingMargins(g: g, pixelsPerStep: pixelsPerStep, width: width)
        let primaryMinSpacing = margins.primary
        let secondaryMinSpacing = margins.secondary
        let hideSecondary = margins.hideSecondary

        let nowClearance: CGFloat = 64
        let anchorClearance: CGFloat = 48
        let secondaryStride = mergedSecondaryStride(
            for: g,
            width: width,
            visibleDuration: visibleDuration,
            pixelsPerStep: pixelsPerStep,
            secondaryMinGap: secondaryMinSpacing
        )
        var out = Array(repeating: false, count: ticks.count)
        var shownPrimaryXs: [CGFloat] = []

        func isBlocked(_ x: CGFloat) -> Bool {
            abs(x - nowX) < nowClearance || anchorXs.contains(where: { abs($0 - x) < anchorClearance })
        }

        let primaryNearGap = max(primaryMinSpacing, secondaryMinSpacing) * 0.95

        let primaryOrder = ticks.indices
            .filter { ticks[$0].labelTier == .primary && ticks[$0].label != nil }
            .sorted {
                timeToX(ticks[$0].date, leftEdge: leftEdge, width: width, visibleDuration: visibleDuration)
                    < timeToX(ticks[$1].date, leftEdge: leftEdge, width: width, visibleDuration: visibleDuration)
            }

        var demotedPrimary = Set<Int>()
        for idx in primaryOrder {
            let tick = ticks[idx]
            let x = timeToX(tick.date, leftEdge: leftEdge, width: width, visibleDuration: visibleDuration)
            guard x >= -60, x <= width + 60, !isBlocked(x) else { continue }
            guard allowsPrimaryLabel(tick: tick, g: g, pixelsPerStep: pixelsPerStep, calendar: calendar) else {
                demotedPrimary.insert(idx)
                continue
            }
            guard shownPrimaryXs.last.map({ x - $0 >= primaryMinSpacing }) ?? true else {
                demotedPrimary.insert(idx)
                continue
            }
            out[idx] = true
            shownPrimaryXs.append(x)
        }

        guard !hideSecondary else { return out }

        var lastShownSecondaryX: CGFloat?
        let secondaryOrder = ticks.indices
            .filter { idx in
                guard ticks[idx].label != nil else { return false }
                if demotedPrimary.contains(idx) { return true }
                return ticks[idx].labelTier == .secondary
            }
            .sorted {
                timeToX(ticks[$0].date, leftEdge: leftEdge, width: width, visibleDuration: visibleDuration)
                    < timeToX(ticks[$1].date, leftEdge: leftEdge, width: width, visibleDuration: visibleDuration)
            }

        for idx in secondaryOrder {
            let tick = ticks[idx]
            let x = timeToX(tick.date, leftEdge: leftEdge, width: width, visibleDuration: visibleDuration)
            guard x >= -40, x <= width + 40, !isBlocked(x) else { continue }
            let slot = gridSlot(for: tick.date, g: g, calendar: calendar)
            guard secondaryStride <= 1 || slot % secondaryStride == 0 else { continue }
            if let lx = lastShownSecondaryX, x - lx < secondaryMinSpacing { continue }
            let nearPrimary = ticks.indices.contains { i in
                ticks[i].labelTier == .primary && out[i]
                    && abs(timeToX(ticks[i].date, leftEdge: leftEdge, width: width, visibleDuration: visibleDuration) - x) < primaryNearGap
            }
            if nearPrimary { continue }
            out[idx] = true
            lastShownSecondaryX = x
        }
        return out
    }

    private enum TickLabelTier {
        case primary
        case secondary
    }

    private struct RulerTick: Identifiable {
        let id: String
        let date: Date
        let label: String?
        let labelTier: TickLabelTier
        let isMajor: Bool
    }

    private static func enumerateTicks(
        from leftEdge: Date,
        width: CGFloat,
        visibleDuration: TimeInterval,
        g: TimeGranularity
    ) -> [RulerTick] {
        let cal = Calendar.current
        /// When the window spans multiple calendar days, hour labels need a date prefix or they all read "12:00 am".
        let longHourSpan = visibleDuration > 54 * 3600 && (g == .hour || g == .fifteenMinutes)
        let right = leftEdge.addingTimeInterval(visibleDuration)
        var out: [RulerTick] = []
        var d = Self.alignStart(leftEdge, g: g, calendar: cal)
        if d < leftEdge {
            d = Self.stepForward(d, g: g, calendar: cal) ?? d
        }
        var safety = 0
        while d <= right && safety < 500 {
            safety += 1
            let labelSpec = Self.tickLabel(date: d, g: g, calendar: cal, longHourSpan: longHourSpan)
            let major = Self.isMajorTick(date: d, g: g, calendar: cal)
            out.append(RulerTick(
                id: "\(d.timeIntervalSince1970)-\(g.rawValue)",
                date: d,
                label: labelSpec.text,
                labelTier: labelSpec.tier,
                isMajor: major
            ))
            guard let next = Self.stepForward(d, g: g, calendar: cal) else { break }
            d = next
        }
        return out
    }

    private static func alignStart(_ left: Date, g: TimeGranularity, calendar: Calendar) -> Date {
        switch g {
        case .fifteenMinutes:
            let c = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: left)
            var m = c.minute ?? 0
            m = (m / 15) * 15
            var cc = DateComponents()
            cc.year = c.year; cc.month = c.month; cc.day = c.day
            cc.hour = c.hour; cc.minute = m; cc.second = 0
            return calendar.date(from: cc) ?? left
        case .hour:
            let c = calendar.dateComponents([.year, .month, .day, .hour], from: left)
            var cc = DateComponents()
            cc.year = c.year; cc.month = c.month; cc.day = c.day; cc.hour = c.hour; cc.minute = 0; cc.second = 0
            return calendar.date(from: cc) ?? left
        case .day:
            return calendar.startOfDay(for: left)
        case .week:
            let comps = calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: left)
            return calendar.date(from: comps) ?? left
        case .month:
            let c = calendar.dateComponents([.year, .month], from: left)
            return calendar.date(from: c) ?? left
        case .year:
            let y = calendar.component(.year, from: left)
            var cc = DateComponents(); cc.year = y; cc.month = 1; cc.day = 1
            return calendar.date(from: cc) ?? left
        }
    }

    private static func stepForward(_ d: Date, g: TimeGranularity, calendar: Calendar) -> Date? {
        switch g {
        case .fifteenMinutes:
            return calendar.date(byAdding: .minute, value: 15, to: d)
        case .hour:
            return calendar.date(byAdding: .hour, value: 1, to: d)
        case .day:
            return calendar.date(byAdding: .day, value: 1, to: d)
        case .week:
            return calendar.date(byAdding: .weekOfYear, value: 1, to: d)
        case .month:
            return calendar.date(byAdding: .month, value: 1, to: d)
        case .year:
            return calendar.date(byAdding: .year, value: 1, to: d)
        }
    }

    private static func isMajorTick(date: Date, g: TimeGranularity, calendar: Calendar) -> Bool {
        switch g {
        case .fifteenMinutes:
            return calendar.component(.minute, from: date) == 0
        case .hour:
            return calendar.component(.hour, from: date) == 0
        case .day:
            return isStartOfWeek(date, calendar: calendar)
        case .week:
            return startsNewMonth(date, calendar: calendar)
        case .month:
            return calendar.component(.month, from: date) == 1
        case .year:
            return true
        }
    }

    private struct TickLabelSpec {
        let text: String?
        let tier: TickLabelTier
    }

    /// Stable identity for the bottom strip so updates are **discrete** (no cross-fade morphing between unrelated strings).
    private enum SpineContextBucket: Hashable {
        case calendarDay(year: Int, month: Int, day: Int)
        /// Bottom line includes time — must track hour/minute so `.id` updates while scrubbing.
        case dateAndTime(year: Int, month: Int, day: Int, hour: Int, minute: Int)
        case weekScope(yearForWeekOfYear: Int, week: Int)
        case weekAndTime(yearForWeekOfYear: Int, week: Int, hour: Int, minute: Int)
        case monthInYear(year: Int, month: Int)
        case year(Int)
    }

    private static func weekOfCaption(for date: Date, calendar: Calendar = .current) -> String {
        guard let interval = calendar.dateInterval(of: .weekOfYear, for: date) else {
            return date.formatted(.dateTime.month(.wide).year().locale(.current))
        }
        let start = interval.start
        let startStr = start.formatted(.dateTime.month(.abbreviated).day().year().locale(.current))
        return "Week of \(startStr)"
    }

    /// Date + time at viewport center (localized) — bottom strip while scrubbing.
    private static func spineBottomStripDateAndTime(_ centerTime: Date) -> String {
        centerTime.formatted(
            .dateTime
                .weekday(.abbreviated)
                .month(.abbreviated)
                .day()
                .year()
                .hour(.defaultDigits(amPM: .abbreviated))
                .minute()
                .locale(.current)
        )
    }

    private static func spineBottomStripTimeOnly(_ centerTime: Date) -> String {
        centerTime.formatted(
            .dateTime
                .hour(.defaultDigits(amPM: .abbreviated))
                .minute()
                .locale(.current)
        )
    }

    /// Bottom context: always describes **viewport center** (tape index) — matches the center reticle.
    private static func spineBottomContextDisplay(centerTime: Date, g: TimeGranularity, calendar: Calendar = .current) -> (SpineContextBucket, String?) {
        switch g {
        case .fifteenMinutes, .hour:
            let c = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: centerTime)
            let y = c.year ?? 0
            let m = c.month ?? 0
            let d = c.day ?? 0
            let hh = c.hour ?? 0
            let mm = c.minute ?? 0
            let bucket = SpineContextBucket.dateAndTime(year: y, month: m, day: d, hour: hh, minute: mm)
            let text = spineBottomStripDateAndTime(centerTime)
            return (bucket, text)
        case .day:
            let c = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: centerTime)
            let y = c.year ?? 0
            let mo = c.month ?? 0
            let d = c.day ?? 0
            let hh = c.hour ?? 0
            let mm = c.minute ?? 0
            let bucket = SpineContextBucket.dateAndTime(year: y, month: mo, day: d, hour: hh, minute: mm)
            let text = spineBottomStripDateAndTime(centerTime)
            return (bucket, text)
        case .week:
            let yw = calendar.component(.yearForWeekOfYear, from: centerTime)
            let wk = calendar.component(.weekOfYear, from: centerTime)
            let c = calendar.dateComponents([.hour, .minute], from: centerTime)
            let hh = c.hour ?? 0
            let mm = c.minute ?? 0
            let bucket = SpineContextBucket.weekAndTime(yearForWeekOfYear: yw, week: wk, hour: hh, minute: mm)
            let text = "\(weekOfCaption(for: centerTime, calendar: calendar)) · \(spineBottomStripTimeOnly(centerTime))"
            return (bucket, text)
        case .month:
            let c = calendar.dateComponents([.year, .month], from: centerTime)
            let y = c.year ?? 0
            let m = c.month ?? 0
            let bucket = SpineContextBucket.monthInYear(year: y, month: m)
            let text = centerTime.formatted(.dateTime.month(.wide).year().locale(.current))
            return (bucket, text)
        case .year:
            let y = calendar.component(.year, from: centerTime)
            let text = yearLabel(centerTime)
            return (SpineContextBucket.year(y), text)
        }
    }

    private static func tickLabel(date: Date, g: TimeGranularity, calendar: Calendar, longHourSpan: Bool) -> TickLabelSpec {
        switch g {
        case .fifteenMinutes:
            let minute = calendar.component(.minute, from: date)
            if minute == 0 {
                let text = longHourSpan ? "\(monthDayLabel(date)) · \(fullHourLabel(date))" : fullHourLabel(date)
                return .init(text: text, tier: .primary)
            }
            return .init(text: nil, tier: .secondary)
        case .hour:
            let h = calendar.component(.hour, from: date)
            let tier: TickLabelTier = (h % 6 == 0) ? .primary : .secondary
            let text = longHourSpan ? "\(monthDayLabel(date)) · \(fullHourLabel(date))" : fullHourLabel(date)
            return .init(text: text, tier: tier)
        case .day:
            return .init(
                text: weekdayCommaDayLabel(date),
                tier: isStartOfWeek(date, calendar: calendar) ? .primary : .secondary
            )
        case .week:
            if startsNewMonth(date, calendar: calendar) {
                return .init(text: monthLabel(date), tier: .primary)
            }
            return .init(text: monthDayLabel(date), tier: .secondary)
        case .month:
            if calendar.component(.month, from: date) == 1 {
                return .init(text: yearLabel(date), tier: .primary)
            }
            return .init(text: shortMonthLabel(date), tier: .secondary)
        case .year:
            return .init(text: yearLabel(date), tier: .primary)
        }
    }

    /// Pixels per one grid step at the current zoom — derived from `width` and `visibleDuration` only so label stride does not flip when tick count changes during scroll.
    private static func pixelsPerGridStep(width: CGFloat, visibleDuration: TimeInterval, g: TimeGranularity) -> CGFloat {
        let step = gridStepSeconds(g: g)
        guard visibleDuration > 0, step > 0 else { return width }
        let steps = visibleDuration / step
        return width / CGFloat(max(steps, 1))
    }

    private static func gridStepSeconds(g: TimeGranularity) -> TimeInterval {
        switch g {
        case .fifteenMinutes: return 15 * 60
        case .hour: return 3600
        case .day: return 24 * 3600
        case .week: return 7 * 24 * 3600
        case .month: return 30 * 24 * 3600
        case .year: return 365 * 24 * 3600
        }
    }

    /// Legacy stride helper (kept for any call sites); prefer `mergedSecondaryStride` where density matters.
    private static func labelStride(
        for g: TimeGranularity,
        width: CGFloat,
        visibleDuration: TimeInterval
    ) -> Int {
        let p = pixelsPerGridStep(width: width, visibleDuration: visibleDuration, g: g)
        let m = labelSpacingMargins(g: g, pixelsPerStep: p, width: width)
        return mergedSecondaryStride(
            for: g,
            width: width,
            visibleDuration: visibleDuration,
            pixelsPerStep: p,
            secondaryMinGap: m.secondary
        )
    }

    /// Stable per–time-grid slot so label show/hide does not depend on how many ticks are in the current array.
    private static func gridSlot(for date: Date, g: TimeGranularity, calendar: Calendar) -> Int {
        switch g {
        case .fifteenMinutes:
            return Int(floor(date.timeIntervalSince1970 / (15 * 60)))
        case .hour:
            return Int(floor(date.timeIntervalSince1970 / 3600))
        case .day:
            let c = calendar.dateComponents([.year, .month, .day], from: date)
            return (c.year ?? 0) * 10_000 + (c.month ?? 0) * 100 + (c.day ?? 0)
        case .week:
            let y = calendar.component(.yearForWeekOfYear, from: date)
            let w = calendar.component(.weekOfYear, from: date)
            return y * 100 + w
        case .month:
            let c = calendar.dateComponents([.year, .month], from: date)
            return (c.year ?? 0) * 12 + (c.month ?? 0)
        case .year:
            return calendar.component(.year, from: date)
        }
    }

    private static func isStartOfWeek(_ date: Date, calendar: Calendar) -> Bool {
        let weekday = calendar.component(.weekday, from: date)
        return weekday == calendar.firstWeekday
    }

    private static func startsNewMonth(_ date: Date, calendar: Calendar) -> Bool {
        guard let previousWeek = calendar.date(byAdding: .weekOfYear, value: -1, to: date) else { return false }
        return calendar.component(.month, from: previousWeek) != calendar.component(.month, from: date)
            || calendar.component(.year, from: previousWeek) != calendar.component(.year, from: date)
    }

    private static func fullHourLabel(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = .current
        formatter.dateFormat = "h:mm a"
        return formatter.string(from: date).lowercased()
    }

    /// e.g. "Wed, 17" — replaces week-of-year ticks for clearer day context (full date lives in the bottom strip).
    private static func weekdayCommaDayLabel(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = .current
        formatter.setLocalizedDateFormatFromTemplate("EEE, d")
        return formatter.string(from: date)
    }

    private static func monthDayLabel(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = .current
        formatter.setLocalizedDateFormatFromTemplate("MMMd")
        return formatter.string(from: date)
    }

    private static func monthLabel(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = .current
        formatter.setLocalizedDateFormatFromTemplate("MMM")
        return formatter.string(from: date)
    }

    private static func shortMonthLabel(_ date: Date) -> String {
        monthLabel(date)
    }

    private static func yearLabel(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = .current
        formatter.setLocalizedDateFormatFromTemplate("yyyy")
        return formatter.string(from: date)
    }

    private static func timeToX(_ t: Date, leftEdge: Date, width: CGFloat, visibleDuration: TimeInterval) -> CGFloat {
        let ti = t.timeIntervalSince(leftEdge)
        return CGFloat(ti / visibleDuration) * width
    }

    private static func compactTimeString(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = .current
        f.dateStyle = .none
        f.timeStyle = .short
        return f.string(from: date)
    }

    /// Single-line caption for the task card when a spine slot is selected (aligned with ruler granularity).
    private static func formatSelectedMomentCaption(
        start: Date,
        end: Date,
        g: TimeGranularity,
        now: Date,
        calendar: Calendar
    ) -> String {
        let span = formatSlotSpanLabel(start: start, end: end, g: g, calendar: calendar)
        let rel = slotTemporalRelation(start: start, end: end, now: now)
        return "\(span) · \(rel)"
    }

    private static func slotTemporalRelation(start: Date, end: Date, now: Date) -> String {
        if end <= now { return "Past" }
        if start >= now { return "Upcoming" }
        return "Now"
    }

    private static func formatSlotSpanLabel(start: Date, end _: Date, g: TimeGranularity, calendar: Calendar) -> String {
        switch g {
        case .fifteenMinutes:
            return "\(compactTimeString(start)) · 15 min"
        case .hour:
            return "\(compactTimeString(start)) · 1 hr"
        case .day:
            return start.formatted(
                .dateTime.weekday(.abbreviated).month(.abbreviated).day().year().locale(.current)
            )
        case .week:
            return weekOfCaption(for: start, calendar: calendar)
        case .month:
            let f = DateFormatter()
            f.locale = .current
            f.setLocalizedDateFormatFromTemplate("MMMMyyyy")
            return f.string(from: start)
        case .year:
            return yearLabel(start)
        }
    }

    private func selectedMomentCaption(referenceNow: Date) -> String? {
        let range: (start: Date, end: Date)?
        if let start = planTimeline.focusedSlotStart {
            let end = Self.slotIntervalEnd(from: start, g: granularity, calendar: .current)
            range = (start, end)
        } else if tickerTasksForCard.isEmpty {
            // Live “now” with no tick focus (e.g. after Return to now): same rail as an empty future slot.
            let anchor = planTimeline.pinnedCenterDate
                ?? referenceNow.addingTimeInterval(planTimeline.contentScrollOffset(at: referenceNow))
            let start = Self.snapToNearestGridDate(anchor, g: granularity, calendar: .current)
            let end = Self.slotIntervalEnd(from: start, g: granularity, calendar: .current)
            range = (start, end)
        } else {
            range = nil
        }
        guard let range else { return nil }
        return Self.formatSelectedMomentCaption(
            start: range.start,
            end: range.end,
            g: granularity,
            now: referenceNow,
            calendar: .current
        )
    }

    /// Primary label above the playhead — same semantic band as ruler ticks for `g`.
    private static func nowReadoutString(for date: Date, g: TimeGranularity, calendar: Calendar = .current) -> String {
        switch g {
        case .fifteenMinutes:
            return compactTimeString(date)
        case .hour:
            return compactTimeString(date)
        case .day:
            return date.formatted(
                .dateTime.weekday(.abbreviated).month(.abbreviated).day().year().locale(.current)
            )
        case .week:
            return weekOfCaption(for: date, calendar: calendar)
        case .month:
            let f = DateFormatter()
            f.locale = .current
            f.setLocalizedDateFormatFromTemplate("MMMMyyyy")
            return f.string(from: date)
        case .year:
            return yearLabel(date)
        }
    }

    // MARK: - Readout (+ scanner only in standalone `TimeDilatorView`)

    private func readoutSection(referenceNow: Date) -> some View {
        HStack(alignment: .center, spacing: 10) {
            if embedded {
                if !hideTickerInfoCard {
                    HomeTaskTickerView(
                        tasks: tickerTasksForCard,
                        index: selectedTickerIndex,
                        cardHeight: scanButtonSquare,
                        onStart: { id in onStartTask?(id) },
                        onLongPressStartForPlanning: onLongPressStartForPlanning,
                        onLongPressEmptyStartForPlanning: onLongPressEmptyStartForPlanning,
                        onStopSession: onStopWorkSession,
                        onOpenDetails: { id in
                            if let onOpenTaskDetails { onOpenTaskDetails(id) }
                            else { onStartTask?(id) }
                        },
                        onInfoTapOpenSlotList: onTickerInfoTapOpenSlotList,
                        onStartEmptySlot: onStartEmptySlot,
                        onSwipeAdjacentSchedule: onSwipeAdjacentSchedule,
                        currentUserId: currentUserId,
                        inlinePrimaryControls: false
                    )
                    .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
                    .layoutPriority(0)
                } else {
                    Spacer(minLength: 0)
                }
                HomeTaskTickerPrimaryControls(
                    squareSize: scanButtonSquare,
                    task: orbTickerCurrentTask,
                    onStart: { id in onStartTask?(id) },
                    onLongPressStartForPlanning: onLongPressStartForPlanning,
                    onLongPressEmptyStartForPlanning: onLongPressEmptyStartForPlanning,
                    onStopSession: onStopWorkSession,
                    onStartEmptySlot: onStartEmptySlot,
                    currentUserId: currentUserId
                )
                .layoutPriority(1)
            } else {
                readoutTextCard
                scanButton
            }
        }
        .padding(.horizontal, hPad)
        .padding(.top, embedded ? (showEmbeddedTimelineSpine ? (compactEmbeddedTimeline ? 4 : 10) : 8) : 12)
        /// Expanded strip without spine: match vertical inset above and below task row + Start (see `OrbContainerView` strip padding).
        .padding(.bottom, embedded && !showEmbeddedTimelineSpine ? 8 : 0)
    }

    /// Scrollable list of every task in the focused spine slot (same filter as the ticker), for full-strip mode (Start hidden).
    private func slotTaskListSection(referenceNow: Date) -> some View {
        let tasks = tickerTasksForCard
        let groups = slotTasksGrouped(tasks)
        return VStack(alignment: .leading, spacing: 0) {
            if let caption = selectedMomentCaption(referenceNow: referenceNow) {
                Text(caption)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.tertiary)
                    .tracking(0.4)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.leading, hPad)
                    .padding(.trailing, hPad + 52)
                    .padding(.top, 8)
                    .padding(.bottom, 4)
            }
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    if tasks.isEmpty {
                        Text("No tasks in this period")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                    } else {
                        ForEach(groups) { group in
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                Image(systemName: group.headerIcon)
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(group.headerColor)
                                Text(group.label)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.primary)
                                Spacer(minLength: 0)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .fill(Color(.tertiarySystemFill))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .strokeBorder(Color.primary.opacity(0.06), lineWidth: 0.5)
                            )
                            .padding(.top, 12)
                            .padding(.bottom, 2)

                            VStack(alignment: .leading, spacing: 7) {
                            ForEach(group.tasks) { task in
                                Button {
                                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                                    if let pick = onSlotListSelectTask {
                                        pick(task.id)
                                    } else {
                                        onOpenTaskDetails?(task.id)
                                    }
                                } label: {
                                    HStack(alignment: .center, spacing: 10) {
                                        slotListRowLeading(
                                            inSession: slotListInSessionWork(task: task)
                                        )
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(task.name)
                                                .font(.system(size: 14, weight: .semibold))
                                                .foregroundStyle(.primary)
                                                .multilineTextAlignment(.leading)
                                            if !orbListTaskSubtitle(task).isEmpty {
                                                Text(orbListTaskSubtitle(task))
                                                    .font(.system(size: 11))
                                                    .foregroundStyle(.secondary)
                                                    .lineLimit(2)
                                            }
                                        }
                                        Spacer(minLength: 8)
                                        Image(systemName: "chevron.right")
                                            .font(.system(size: 12, weight: .semibold))
                                            .foregroundStyle(.quaternary)
                                    }
                                    .padding(.horizontal, 13)
                                    .padding(.vertical, 11)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .fill(Color(.secondarySystemGroupedBackground))
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .strokeBorder(Color.primary.opacity(0.04), lineWidth: 0.5)
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                            }
                        }
                    }
                }
                .padding(.top, slotListTopInsetBelowMiniOrb)
                .padding(.horizontal, hPad)
                .padding(.bottom, 8)
            }
        }
        .animation(
            .easeOut(duration: 0.2),
            value: tasks.map { "\($0.id.uuidString)-\(taskPlanPresentationKey($0))" }.joined()
        )
    }

    private func taskPlanPresentationKey(_ task: Obj) -> String {
        let p = HomePlanTaskStatusBadge.presentation(
            task: task,
            events: orbTaskEventsByTaskId[task.id] ?? [],
            currentUserId: currentUserId
        )
        return p.label
    }

    private func slotListInSessionWork(task: Obj) -> Bool {
        let label = HomePlanTaskStatusBadge.presentation(
            task: task,
            events: orbTaskEventsByTaskId[task.id] ?? [],
            currentUserId: currentUserId
        ).label
        return label == "Active"
    }

    private struct PlanSlotListGroup: Identifiable {
        let id: String
        let label: String
        let headerIcon: String
        let headerColor: Color
        let tasks: [Obj]
    }

    private func slotTaskListSectionSortKey(_ label: String) -> Int {
        switch label {
        case "Active": return 0
        case "Ready": return 1
        case "Paused": return 2
        case "Waiting for review": return 3
        case "Done": return 4
        case "Cancelled": return 5
        default: return 99
        }
    }

    private func slotTasksGrouped(_ tasks: [Obj]) -> [PlanSlotListGroup] {
        var buckets: [String: [Obj]] = [:]
        for task in tasks {
            let label = HomePlanTaskStatusBadge.presentation(
                task: task,
                events: orbTaskEventsByTaskId[task.id] ?? [],
                currentUserId: currentUserId
            ).label
            buckets[label, default: []].append(task)
        }
        let order = buckets.keys.sorted { a, b in
            let ka = slotTaskListSectionSortKey(a)
            let kb = slotTaskListSectionSortKey(b)
            if ka != kb { return ka < kb }
            return a < b
        }
        return order.map { key in
            let sorted = (buckets[key] ?? []).sorted(by: Self.chronologicalPairCompare)
            let any = sorted[0]
            let p = HomePlanTaskStatusBadge.presentation(
                task: any,
                events: orbTaskEventsByTaskId[any.id] ?? [],
                currentUserId: currentUserId
            )
            return PlanSlotListGroup(
                id: key,
                label: key,
                headerIcon: p.icon,
                headerColor: p.color,
                tasks: sorted
            )
        }
    }

    private func slotListRowLeading(inSession: Bool) -> some View {
        Circle()
            .fill(inSession ? tint : Color.clear)
            .frame(width: 7, height: 7)
            .accessibilityHidden(true)
    }

    private func orbListTaskSubtitle(_ task: Obj) -> String {
        var parts: [String] = []
        if let p = task.projectName, !p.isEmpty { parts.append(p) }
        if let loc = task.locationPath ?? task.locationName, !loc.isEmpty {
            parts.append(loc)
        }
        if !parts.isEmpty { return parts.joined(separator: " · ") }
        if let pl = task.projectLocation?.trimmedIfNotEmpty { return pl }
        return ""
    }

    private var readoutTextCard: some View {
        let pad: CGFloat = embedded ? 10 : 14
        return VStack(alignment: .leading, spacing: 3) {
            if let anchor = selectedAnchor {
                Text(readoutTimeLabel(anchor))
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(Color(.tertiaryLabel))
                    .tracking(0.7)
                    .textCase(.uppercase)
                    .contentTransition(.opacity)

                Text(anchor.headline)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                    .contentTransition(.opacity)

                Text(anchor.detail)
                    .font(.system(size: 11))
                    .foregroundColor(Color(.tertiaryLabel))
                    .contentTransition(.opacity)
            } else {
                Text("LIVE TIMELINE")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(Color(.tertiaryLabel))
                    .tracking(0.7)

                Text(emptyTimelineHeadline)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(2)

                Text(emptyTimelineDetail)
                    .font(.system(size: 11))
                    .foregroundColor(Color(.tertiaryLabel))
            }
        }
        .animation(.easeOut(duration: 0.22), value: selectedAnchor?.id)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(pad)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color(.tertiarySystemGroupedBackground))
        )
    }

    /// Embedded task row + Start tile + scanner: fixed full height; expansion no longer shrinks this row (ticker + primary controls stay full chrome).
    private var scanButtonSquare: CGFloat {
        guard embedded else { return 76 }
        return compactEmbeddedTimeline ? 58 : 68
    }

    private var scanButton: some View {
        Button {
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            scanCoordinator.presentScanner(withCode: "")
        } label: {
            VStack(spacing: 5) {
                Image(systemName: "barcode.viewfinder")
                    .font(.system(size: embedded ? 22 : 24, weight: .bold))
                    .symbolRenderingMode(.hierarchical)
                Text("Scanner")
                    .font(.system(size: embedded ? 10 : 11, weight: .semibold))
                    .multilineTextAlignment(.center)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .foregroundStyle(.white)
            .frame(width: scanButtonSquare, height: scanButtonSquare)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [tint, deep],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Color.white.opacity(0.22), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Open scanner")
    }

    // MARK: - Slider

    /// Icon-only circle — used in the slider row (uncollapsed strip) and beside the spine (expanded chat strip).
    private func snapBackNowCircleButton() -> some View {
        Button {
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            withAnimation(.spring(response: 0.62, dampingFraction: 0.76)) {
                planTimeline.scrollOffset = 0
                planTimeline.focusedSlotStart = nil
                planTimeline.pinnedCenterDate = nil
            }
        } label: {
            Image(systemName: "location.fill")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 34, height: 34)
                .background(Circle().fill(tint.opacity(0.92)))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Return to now")
    }

    private func snapBackNowButton() -> some View {
        snapBackNowCircleButton()
            .transition(.identity)
    }

    private func sliderRow(
        trackWidth: CGFloat,
        hideZoomEndLabels: Bool = false,
        showSnapBackInSliderRow: Bool = true,
        showSnapBack: Bool
    ) -> some View {
        return HStack(spacing: 10) {
            if !hideZoomEndLabels {
                Text("15m")
                    .font(.system(size: 11))
                    .foregroundColor(Color(.tertiaryLabel))
            }

            Group {
                if embedded {
                    OrbTimelineZoomSlider(value: Binding(
                        get: { planTimeline.zoom },
                        set: { planTimeline.zoom = $0 }
                    ))
                } else {
                    Slider(value: $planTimeline.zoom, in: 0...1, step: 0.01)
                        .tint(Color.primary.opacity(0.25))
                }
            }
            .opacity(embedded ? sliderVisibilityOpacity : 1)

            if !hideZoomEndLabels {
                Text("year")
                    .font(.system(size: 11))
                    .foregroundColor(Color(.tertiaryLabel))
            }

            if showSnapBackInSliderRow && showSnapBack {
                snapBackNowButton()
            }
        }
        .padding(.horizontal, hPad)
        .padding(.top, embedded ? (compactEmbeddedTimeline ? 0 : 6) : 4)
        // Embedded: extra room — UISlider thumb draws below the layout baseline and the orb card’s
        // bottom corner clips if this inset is too small. Plan-create nav uses a tighter strip.
        .padding(.bottom, embedded ? sliderRowBottomPaddingEmbedded : 6)
    }

    // MARK: - Spine tick tap → center + slot focus

    private func spineLongPressExpand(visibleDuration: TimeInterval, trackWidth w: CGFloat, referenceNow: Date) -> some Gesture {
        LongPressGesture(minimumDuration: 0.45, maximumDistance: 28)
            .onEnded { _ in
                guard embedded else { return }
                guard orbExpansionT < 0.12 else { return }
                guard let onExpand = onLongPressSpineExpandFromCollapsed else { return }
                let x = spinePointerX ?? (w * 0.5)
                suppressSpineTapAfterLongPress = true
                let snapped = snappedAnchorDate(locationX: x, referenceNow: referenceNow, trackWidth: w, visibleDuration: visibleDuration)
                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                onExpand(snapped)
            }
    }

    private func snappedAnchorDate(locationX: CGFloat, referenceNow: Date, trackWidth w: CGFloat, visibleDuration: TimeInterval) -> Date {
        let x = max(0, min(w, locationX))
        let dur = visibleDuration
        let pps = w / dur
        let dragTime = -Double(dragTranslationX) / pps
        let eff = planTimeline.contentScrollOffset(at: referenceNow) + dragTime
        let centerTime = referenceNow.addingTimeInterval(eff)
        let leftEdge = centerTime.addingTimeInterval(-dur / 2)
        let tapTime = leftEdge.addingTimeInterval(Double(x / w) * dur)
        let g = granularity
        let cal = Calendar.current
        return Self.snapToNearestGridDate(tapTime, g: g, calendar: cal)
    }

    private func applySpineFocus(snapped: Date, referenceNow: Date, playHaptic: Bool) {
        planTimeline.focusedSlotStart = snapped
        planTimeline.pinnedCenterDate = snapped
        let newOffset = snapped.timeIntervalSince(referenceNow)
        withAnimation(.interactiveSpring(response: 0.38, dampingFraction: 0.86)) {
            planTimeline.scrollOffset = newOffset
        }
        if playHaptic {
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        }
        syncTickerIndexToViewport(centerTime: snapped, referenceNow: referenceNow)
    }

    /// Keeps the plan info card aligned with the viewport center while scrubbing or after tap.
    private func syncTickerIndexToViewport(centerTime: Date, referenceNow: Date) {
        guard embedded else { return }
        let g = granularity
        let snapped = Self.snapToNearestGridDate(centerTime, g: g, calendar: .current)
        planTimeline.focusedSlotStart = snapped

        let filtered = Self.filteredTasksForSlot(
            allTasks: orbTasks,
            focusedSlotStart: snapped,
            zoom: planTimeline.zoom
        )
        let idx: Int
        if filtered.isEmpty {
            idx = 0
        } else {
            idx = Self.bestTaskIndexMatchingViewport(tasks: filtered, centerTime: centerTime)
        }
        let previous = selectedTickerIndex.wrappedValue
        if idx != previous {
            suppressPlanSpineRollForNextTickerChange?.wrappedValue = true
        }
        selectedTickerIndex.wrappedValue = idx
    }

    private static func bestTaskIndexMatchingViewport(tasks: [Obj], centerTime: Date) -> Int {
        guard !tasks.isEmpty else { return 0 }
        return tasks.enumerated().min(by: { a, b in
            Self.scheduleDistanceToViewport(a.element, center: centerTime)
                < Self.scheduleDistanceToViewport(b.element, center: centerTime)
        })?.offset ?? 0
    }

    private static func scheduleDistanceToViewport(_ task: Obj, center: Date) -> TimeInterval {
        let dates = [task.startDate, task.dueDate].compactMap { $0 }
        guard !dates.isEmpty else { return .infinity }
        return dates.map { abs($0.timeIntervalSince(center)) }.min()!
    }

    private func spineTapSnap(locationX: CGFloat, referenceNow: Date, trackWidth w: CGFloat, visibleDuration: TimeInterval) {
        let snapped = snappedAnchorDate(locationX: locationX, referenceNow: referenceNow, trackWidth: w, visibleDuration: visibleDuration)
        applySpineFocus(snapped: snapped, referenceNow: referenceNow, playHaptic: true)
    }

    private var tickerTasksForCard: [Obj] {
        guard let range = focusedSlotDateRange else { return Self.sortPlanTasksChronologically(orbTasks) }
        let filtered = orbTasks.filter { taskTouchesSlot($0, start: range.start, end: range.end) }
        return filtered.isEmpty ? [] : Self.sortPlanTasksChronologically(filtered)
    }

    /// Range for the focused grid slot (nil when user has not tapped a tick).
    private var focusedSlotDateRange: (start: Date, end: Date)? {
        guard let start = planTimeline.focusedSlotStart else { return nil }
        let end = Self.slotIntervalEnd(from: start, g: granularity, calendar: .current)
        return (start, end)
    }

    private func taskTouchesSlot(_ task: Obj, start: Date, end: Date) -> Bool {
        let relevant: [Date] = [task.startDate, task.dueDate, task.completedAt].compactMap { $0 }
        return relevant.contains { $0 >= start && $0 < end }
    }

    private static func slotIntervalEnd(from start: Date, g: TimeGranularity, calendar: Calendar) -> Date {
        switch g {
        case .fifteenMinutes:
            return calendar.date(byAdding: .minute, value: 15, to: start) ?? start.addingTimeInterval(15 * 60)
        case .hour:
            return calendar.date(byAdding: .hour, value: 1, to: start) ?? start.addingTimeInterval(3600)
        case .day:
            return calendar.date(byAdding: .day, value: 1, to: start) ?? start.addingTimeInterval(24 * 3600)
        case .week:
            return calendar.date(byAdding: .weekOfYear, value: 1, to: start) ?? start.addingTimeInterval(7 * 24 * 3600)
        case .month:
            return calendar.date(byAdding: .month, value: 1, to: start) ?? start.addingTimeInterval(30 * 24 * 3600)
        case .year:
            return calendar.date(byAdding: .year, value: 1, to: start) ?? start.addingTimeInterval(365 * 24 * 3600)
        }
    }

    private static func snapToNearestGridDate(_ date: Date, g: TimeGranularity, calendar: Calendar) -> Date {
        switch g {
        case .fifteenMinutes:
            let t = date.timeIntervalSince1970
            let q = 15 * 60.0
            return Date(timeIntervalSince1970: (t / q).rounded() * q)
        case .hour:
            let c = calendar.dateComponents([.year, .month, .day, .hour], from: date)
            var cc = DateComponents()
            cc.year = c.year; cc.month = c.month; cc.day = c.day
            cc.hour = c.hour; cc.minute = 0; cc.second = 0
            let floor = calendar.date(from: cc) ?? date
            let ceil = calendar.date(byAdding: .hour, value: 1, to: floor) ?? floor
            return abs(date.timeIntervalSince(floor)) < abs(date.timeIntervalSince(ceil)) ? floor : ceil
        case .day:
            let dayStart = calendar.startOfDay(for: date)
            let nextStart = calendar.date(byAdding: .day, value: 1, to: dayStart) ?? dayStart.addingTimeInterval(86400)
            return abs(date.timeIntervalSince(dayStart)) < abs(date.timeIntervalSince(nextStart)) ? dayStart : nextStart
        case .week:
            let comps = calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: date)
            let weekStart = calendar.date(from: comps) ?? date
            let next = calendar.date(byAdding: .weekOfYear, value: 1, to: weekStart) ?? weekStart
            return abs(date.timeIntervalSince(weekStart)) < abs(date.timeIntervalSince(next)) ? weekStart : next
        case .month:
            let c = calendar.dateComponents([.year, .month], from: date)
            let floor = calendar.date(from: c) ?? date
            let next = calendar.date(byAdding: .month, value: 1, to: floor) ?? floor
            return abs(date.timeIntervalSince(floor)) < abs(date.timeIntervalSince(next)) ? floor : next
        case .year:
            let y = calendar.component(.year, from: date)
            var cc = DateComponents()
            cc.year = y; cc.month = 1; cc.day = 1
            let floor = calendar.date(from: cc) ?? date
            let next = calendar.date(byAdding: .year, value: 1, to: floor) ?? floor
            return abs(date.timeIntervalSince(floor)) < abs(date.timeIntervalSince(next)) ? floor : next
        }
    }

    private static func sameGridSlot(_ a: Date, _ b: Date, g: TimeGranularity, calendar: Calendar) -> Bool {
        snapToNearestGridDate(a, g: g, calendar: calendar) == snapToNearestGridDate(b, g: g, calendar: calendar)
    }

    // MARK: - Anchors

    private var currentAnchors: [Anchor] {
        orbTasks
            .compactMap(makeAnchor(for:))
            .sorted { $0.eventDate < $1.eventDate }
    }

    private var selectedAnchor: Anchor? {
        let a = currentAnchors
        guard !a.isEmpty else { return nil }
        let now = Date()
        if let closest = a.enumerated().min(by: {
            abs($0.element.eventDate.timeIntervalSince(now)) < abs($1.element.eventDate.timeIntervalSince(now))
        }) {
            return closest.element
        }
        return a[a.count / 2]
    }

    private var emptyTimelineHeadline: String {
        switch granularity {
        case .fifteenMinutes: return "15-minute timeline"
        case .hour: return "Hourly timeline"
        case .day: return "Daily timeline"
        case .week: return "Weekly timeline"
        case .month: return "Monthly timeline"
        case .year: return "Yearly timeline"
        }
    }

    private var emptyTimelineDetail: String {
        if orbTasks.isEmpty {
            return "No scheduled task dates to pin on the spine."
        }
        return "Open tasks will pin here once they have a start or due date."
    }

    private func readoutTimeLabel(_ a: Anchor) -> String {
        let f = DateFormatter()
        f.locale = .current
        f.dateStyle = .none
        f.timeStyle = .short
        return f.string(from: a.eventDate)
    }

    private func makeAnchor(for task: Obj) -> Anchor? {
        guard let schedule = timelineMoment(for: task) else { return nil }
        let detail = [schedule.summary, task.projectName, task.locationPath ?? task.locationName]
            .compactMap { value in
                guard let value, !value.isEmpty else { return nil }
                return value
            }
            .joined(separator: " · ")

        return Anchor(
            id: "\(task.id.uuidString)-\(schedule.kind)",
            label: schedule.label,
            headline: task.name,
            detail: detail.isEmpty ? task.displayProjectInfo : detail,
            eventDate: schedule.date
        )
    }

    private func timelineMoment(for task: Obj) -> (date: Date, kind: String, label: String?, summary: String)? {
        let now = Date()
        if let start = task.startDate, start >= now {
            return (start, "start", "Start", "Starts")
        }
        if let due = task.dueDate {
            return (due, "due", "Due", "Due")
        }
        if let start = task.startDate {
            return (start, "start-past", "Start", "Started")
        }
        return nil
    }
}

extension TimeDilatorView {
    /// Snaps a moment to the spine grid for the current zoom band (expanded Plan date picker uses this to stay aligned with ticks).
    static func snappedDate(for date: Date, zoom: CGFloat, calendar: Calendar = .current) -> Date {
        let g = TimeGranularity.from(zoom: zoom)
        return snapToNearestGridDate(date, g: g, calendar: calendar)
    }

    /// Filters tasks to those touching the focused spine slot (same logic as `tickerTasksForCard`).
    /// Returns all tasks when no slot is focused.
    static func filteredTasksForSlot(
        allTasks: [Obj],
        focusedSlotStart: Date?,
        zoom: CGFloat
    ) -> [Obj] {
        let filtered: [Obj] = {
            guard let start = focusedSlotStart else { return allTasks }
            let g = TimeGranularity.from(zoom: zoom)
            let end = slotIntervalEnd(from: start, g: g, calendar: .current)
            return allTasks.filter { task in
                let dates: [Date] = [task.startDate, task.dueDate, task.completedAt].compactMap { $0 }
                return dates.contains { $0 >= start && $0 < end }
            }
        }()
        return sortPlanTasksChronologically(filtered)
    }

    /// Plan strip + detail pager: **in-progress (`active`) tasks first**, then earliest expected start;
    /// tasks without a start sort after dated peers (stable by id).
    static func sortPlanTasksChronologically(_ tasks: [Obj]) -> [Obj] {
        let active = tasks.filter { $0.taskStatus == .active }.sorted(by: Self.chronologicalPairCompare)
        let rest = tasks.filter { $0.taskStatus != .active }.sorted(by: Self.chronologicalPairCompare)
        return active + rest
    }

    private static func chronologicalPairCompare(_ a: Obj, _ b: Obj) -> Bool {
        switch (a.startDate, b.startDate) {
        case let (x?, y?):
            if x != y { return x < y }
            return a.id.uuidString < b.id.uuidString
        case (_?, nil):
            return true
        case (nil, _?):
            return false
        case (nil, nil):
            return a.id.uuidString < b.id.uuidString
        }
    }

    /// Step the spine grid forward or backward from a reference instant (used when there are no dated tasks to jump to).
    static func adjacentGridAnchor(from center: Date, zoom: CGFloat, forward: Bool, calendar: Calendar = .current) -> Date {
        let g = TimeGranularity.from(zoom: zoom)
        let s = snapToNearestGridDate(center, g: g, calendar: calendar)
        if forward {
            return slotIntervalEnd(from: s, g: g, calendar: calendar)
        }
        let prev: Date
        switch g {
        case .fifteenMinutes:
            prev = calendar.date(byAdding: .minute, value: -15, to: s) ?? s.addingTimeInterval(-15 * 60)
        case .hour:
            prev = calendar.date(byAdding: .hour, value: -1, to: s) ?? s.addingTimeInterval(-3600)
        case .day:
            prev = calendar.date(byAdding: .day, value: -1, to: s) ?? s.addingTimeInterval(-86400)
        case .week:
            prev = calendar.date(byAdding: .weekOfYear, value: -1, to: s) ?? s.addingTimeInterval(-7 * 86400)
        case .month:
            prev = calendar.date(byAdding: .month, value: -1, to: s) ?? s.addingTimeInterval(-30 * 86400)
        case .year:
            prev = calendar.date(byAdding: .year, value: -1, to: s) ?? s.addingTimeInterval(-365 * 86400)
        }
        return snapToNearestGridDate(prev, g: g, calendar: calendar)
    }
}

private extension View {
    /// Attaches `gesture` only when `condition` is true — avoids registering unused recognizers that still affect hit-testing / exclusivity.
    @ViewBuilder
    func simultaneousGestureIf<G: Gesture>(_ condition: Bool, _ gesture: G) -> some View {
        if condition {
            self.simultaneousGesture(gesture)
        } else {
            self
        }
    }
}

// MARK: - Embedded zoom (UIKit)

/// SwiftUI `Slider` competes with other gestures in the orb strip; `UISlider` gets reliable horizontal drags.
private struct OrbTimelineZoomSlider: UIViewRepresentable {
    @Binding var value: CGFloat

    func makeCoordinator() -> Coordinator {
        Coordinator(binding: $value)
    }

    func makeUIView(context: Context) -> UISlider {
        let s = UISlider()
        s.minimumValue = 0
        s.maximumValue = 1
        s.isContinuous = true
        s.addTarget(context.coordinator, action: #selector(Coordinator.valueChanged), for: .valueChanged)
        return s
    }

    func updateUIView(_ uiView: UISlider, context: Context) {
        context.coordinator.binding = $value
        let v = Float(value)
        if abs(uiView.value - v) > 0.002 {
            uiView.value = v
        }
        uiView.minimumTrackTintColor = UIColor.label.withAlphaComponent(0.25)
        uiView.maximumTrackTintColor = UIColor.tertiaryLabel
    }

    final class Coordinator: NSObject {
        var binding: Binding<CGFloat>
        init(binding: Binding<CGFloat>) { self.binding = binding }

        @objc func valueChanged(_ sender: UISlider) {
            binding.wrappedValue = CGFloat(sender.value)
        }
    }
}

// MARK: - Preview

#Preview("Standalone") {
    struct Host: View {
        @StateObject private var plan = OrbPlanTimelineContext()
        var body: some View {
            TimeDilatorView(planTimeline: plan)
                .padding(.horizontal, 20)
                .frame(maxHeight: .infinity)
                .background(Color(.systemGroupedBackground))
                .environmentObject(TaskWorkSessionStore.shared)
                .environmentObject(ScanDeepLinkCoordinator())
                .environmentObject(PlanCreateSpineNavBridge())
        }
    }
    return Host()
}

#Preview("Embedded") {
    struct Host: View {
        @StateObject private var plan = OrbPlanTimelineContext()
        var body: some View {
            TimeDilatorView(planTimeline: plan, embedded: true)
                .padding(.horizontal, 18)
                .padding(.vertical, 12)
                .background(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .fill(Color(.secondarySystemGroupedBackground))
                )
                .padding(.horizontal, 20)
                .frame(maxHeight: .infinity)
                .background(Color(.systemGroupedBackground))
                .environmentObject(TaskWorkSessionStore.shared)
                .environmentObject(ScanDeepLinkCoordinator())
                .environmentObject(PlanCreateSpineNavBridge())
        }
    }
    return Host()
}
