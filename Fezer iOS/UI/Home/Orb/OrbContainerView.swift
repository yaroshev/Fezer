import SwiftUI
import UIKit

/// Segments for the home top **Plan | Now | Map** control (`OrbContainerView` + `HomeView`).
enum HomeSurfaceSegment: String, CaseIterable, Hashable {
    /// `ActionPlanScreen` — focused task hero + Up Next / Today / Later.
    case plan = "Plan"
    /// Raw orb + voice capture (no plan sheet). Same “tap to speak” surface as the large orb.
    case now = "Now"
    /// `MapScreen` — full-screen locations map.
    case map = "Map"
}

/// When plan **Create** carousels show, the bottom strip hides the task row + scanner; give the expanded plan pane more height.
private enum OrbPlanCreateCarouselLayout {
    static let stripReserveReduction: CGFloat = 90
    /// Collapsed orb sheet: task row + scanner only (no spine / zoom slider).
    static let baseCollapsedStripReserve: CGFloat = 108
    /// Collapsed orb card height: drag handle + `TimeDilator` readout + strip padding (intent pills float above the card, not inside it).
    static let compactCollapsedOrbCardHeight: CGFloat = 116
    /// Expanded (uncollapsed) sheet **Plan** strip: task row + scanner only — no timeline spine; shorter reserve.
    static let sheetExpandedNoSpineStripReserve: CGFloat = 104
    /// Tighter bottom strip during plan creation (timeline + zoom + compact nav).
    static let planCreateCollapsedStripReserve: CGFloat = 64
    /// Minimal bar height when the user collapses the bottom strip.
    static let userCollapsedStripReserve: CGFloat = 28
}

/// Matches `planExpandedBottomStripHandleRow` + pill; list content starts below the strip handle, clear of the mini orb.
private enum OrbStripPlanHandleLayout {
    static let stackHeight: CGFloat = 8 + 5 + 0
}

struct OrbContainerView: View {
    @Environment(\.colorScheme) private var colorScheme
    @EnvironmentObject private var homeMapKitBridge: HomeMapKitBridge
    @EnvironmentObject private var scratchpadStore: ScratchpadStore

    @ObservedObject var viewModel: OrbViewModel
    var user: User
    var onShowMap: () -> Void
    var onOpenTask: ((UUID) -> Void)? = nil
    /// Opens the **Start session** flow (describe + photo). Tap-for-details uses `onOpenTask`.
    var onActivateTask: ((UUID) -> Void)? = nil
    /// Ends the timed session from the action card **Stop** control.
    var onStopWorkSession: ((UUID) -> Void)? = nil
    var onOpenTasks: (() -> Void)? = nil
    var onOpenInventory: (() -> Void)? = nil
    /// When set, shows **My Score** above the orb (top-trailing).
    var scorePoints: Int? = nil
    /// Full progression snapshot powering the **Level + ring** score pill on Home top-trailing.
    /// When nil the pill renders a synthesized snapshot from `scorePoints` (level only, no ring).
    var scoreSnapshot: GamificationSnapshot? = nil
    var onScoreTap: (() -> Void)? = nil
    /// When non-`nil`, shows **Plan | Now | Map** next to the score pill. Parent binds
    /// `HomeView`’s `homeContentSurface` (or equivalent) and syncs `showLocationsMap` when `map` is selected.
    var homeContentSurface: Binding<HomeSurfaceSegment>? = nil
    /// Map/list mode when the map surface is active; drives the trailing circle (same slot as score on Home).
    var homeMapListMode: Binding<HomeMapDisplayMode>? = nil
    /// When the embedded map is loading pins, show a spinner to the left of the Now/Map switcher.
    var mapPinsLoading: Bool = false
    /// When map is full-screen under the top + bottom chrome, hide orb and card but keep the switcher row.
    var mapExpandedUnderChrome: Bool = false
    /// Local clipboard surface: leading **note** pill on Home; circular **back** while open (same slot).
    var showClipboardSurface: Binding<Bool>? = nil
    /// Tapping the **person** control (left of the page switcher) opens note sharing. Only used when a synced page is active (`activePageRemoteId`).
    var onOpenScratchpadPeople: (() -> Void)? = nil
    /// When set, the people control presents the collaborators roster in a **popover** instead of a parent sheet.
    var showNoteCollaboratorsPopover: Binding<Bool>? = nil
    /// Shown from the popover’s **Add people** – opens the full share flow (parent sets `showNoteShareSheet` etc.).
    var onAddPeopleToSharedNote: (() -> Void)? = nil
    /// Live orb dictation (intent pills / tap-to-talk) mirrored into the home **Ask AI** field. Parent typically ignores empty strings so listen-start does not wipe drafts.
    var onOrbSpeechTranscriptForQueryBar: ((String) -> Void)? = nil
    /// Orb dictation entered **listening** with an intent — parent can force assist mode on the floating query bar.
    var onOrbSpeechDictationBegan: (() -> Void)? = nil
    /// When `false`, plan task detail pages must not hit the network (inactive workspace tab — `TabbedHomeContainerView` keeps off-tab `HomeView`s mounted).
    var isHomeTabActive: Bool = true
    /// Hides the collapsed bottom sheet (task row / plan strip). Intent pills and the orb stay; a thin bottom edge keeps drag-to-expand.
    var hideCollapsedOrbActionCard: Bool = true

    private let homeSurfaceSegmentToolbarHeight: CGFloat = 44

    @State private var expansionProgress: CGFloat = 0
    @State private var dragAnchor: CGFloat = 0
    @State private var isDragging = false
    @State private var expandedSheetSegment: OrbExpandedSegment = .plan
    /// Set when the user long-presses the timeline spine while collapsed; `TimeDilatorView` consumes it to scroll to that date after expansion.
    @State private var pendingSpineFocusDate: Date?
    /// Shared task card index — bidirectional sync between ticker (bottom strip) and detail pager (expanded Plan pane).
    @State private var selectedTickerIndex: Int = 0
    /// Skips `rollPlanSpineToVisibleTaskStart` when `TimeDilatorView` updates the index from spine scrubbing.
    @State private var suppressTickerSpineRoll = false
    /// Coalesces spine alignment when the user flips through ticker cards quickly — stacked springs were fighting and snapping back mid-animation.
    @State private var spineRollAfterTickerTask: Task<Void, Never>?
    /// Same moment as long-press — seeds **Plan → Schedule** start/end so the first step matches the finger position (no race with `focusedSlotStart`).
    @State private var planCreateScheduleSeed: Date?
    @StateObject private var planTimelineContext = OrbPlanTimelineContext()
    @StateObject private var planCreateSpineNav = PlanCreateSpineNavBridge()
    /// User-driven collapse of the bottom strip (long-press to hide, tap bar to restore).
    @State private var bottomStripCollapsed = false
    /// Plan strip: drag handle up → full-card scroll list of tasks in the spine slot; drag handle down → normal strip, then fully collapsed strip.
    @State private var bottomStripSlotListExpanded = false
    @State private var showScratchpadRenameAlert = false
    @State private var scratchpadRenameDraft = ""
    @State private var showScratchpadVersionPopover = false
    @State private var showPagesManagerSheet = false
    @State private var showScratchpadCopiedBubble = false
    @State private var scratchpadCopiedBubbleTask: Task<Void, Never>?
    @StateObject private var speechCapture = HomeOrbSpeechCaptureController()
    @State private var selectedOrbIntent: OrbHomeIntent?
    /// When set from the pages manager sheet, triggers the rename alert for the given page index.
    @State private var pendingRenamePageIndex: Int?
    /// Center Y of the mini orb when expanded — aligned with the peer-mode circle in `OrbExpandedSheetHeader` (capsule + header row).
    private var orbExpandedMiniOrbCenterYFromCardTop: CGFloat {
        10 + 5 + 6 + 22
    }

    /// Scroll padding so slot-list rows sit below the mini orb (orb is drawn in the parent `ZStack`, not inside the strip).
    private var orbStripSlotListScrollTopInset: CGFloat {
        let miniOrbBottom = orbExpandedMiniOrbCenterYFromCardTop + 22 + 8
        return max(12, miniOrbBottom - OrbStripPlanHandleLayout.stackHeight)
    }

    var body: some View {
        GeometryReader { geo in
            let w = nonNegativeFinite(geo.size.width)
            let h = nonNegativeFinite(geo.size.height)
            let p = expansionProgress
            let sp = smoothstep(p)

            let collapsedOrbD = min(min(w * 0.72, 280) * 1.3, w * 0.94) * 0.76
            let expandedOrbD: CGFloat = 44
            let orbD = collapsedOrbD + (expandedOrbD - collapsedOrbD) * sp

            let hasScorePill = scorePoints != nil && onScoreTap != nil
            let hasMapSwitcher = homeContentSurface != nil
            /// Keeps the sheet from growing under the top-trailing score / switcher row.
            let scorePillTopReserve: CGFloat = {
                if !hasScorePill, !hasMapSwitcher { return 0 }
                if hasMapSwitcher { return 58 }
                return 52
            }()

            let defaultCollapsedCardH = OrbPlanCreateCarouselLayout.compactCollapsedOrbCardHeight
            let effectiveCollapsedCardH: CGFloat = (hideCollapsedOrbActionCard && !mapExpandedUnderChrome) ? 0 : defaultCollapsedCardH
            let cardHRaw = effectiveCollapsedCardH + (h - effectiveCollapsedCardH) * sp
            // `h - scorePillTopReserve` can be negative on a short first layout pass; never pass
            // a negative or non-finite height into `.frame(height:)`.
            let cardH = mapExpandedUnderChrome
                ? 0
                : ((hasScorePill || hasMapSwitcher)
                    ? min(cardHRaw, max(0, h - scorePillTopReserve))
                    : cardHRaw)
            let cardHSafe = cardH.isFinite ? max(0, cardH) : 0
            let cardTop = h - cardHSafe

            /// Center Y for the floating intent pill row — in the gap above the action card, not inside the card chrome.
            let floatingIntentPillsCenterY = max(
                scorePillTopReserve + 36,
                cardTop - 16
            )

            // Collapsed: centre the orb+text GROUP between the top chrome and the intent pill row.
            // The label ("What Needs To Be Done?") sits ~70 pt below the orb centre, so we shift the
            // orb upward by half that offset so the visual breathing room is equal above and below.
            let collapsedOrbY: CGFloat = {
                let textTrailingOffset: CGFloat = 78
                if hasScorePill || hasMapSwitcher {
                    let groupCenter = scorePillTopReserve + (floatingIntentPillsCenterY - scorePillTopReserve) * 0.5
                    return groupCenter - textTrailingOffset * 0.5
                }
                return floatingIntentPillsCenterY * 0.5 - textTrailingOffset * 0.5
            }()
            // Trailing/top insets kept similar so the small orb sits tall in the corner;
            // vertically aligned with the Plan/Chat circle button row.
            let expandedOrbTrailing: CGFloat = 10
            let expandedOrbX = w - expandedOrbTrailing - expandedOrbD * 0.5
            let expandedOrbY = cardTop + orbExpandedMiniOrbCenterYFromCardTop

            let orbX = w * 0.5 + (expandedOrbX - w * 0.5) * sp
            let orbY = collapsedOrbY + (expandedOrbY - collapsedOrbY) * sp

            ZStack(alignment: .bottom) {
                if !mapExpandedUnderChrome {
                    cardBody(cardWidth: w, p: p, cardH: cardHSafe, containerH: h)
                        .onChange(of: selectedTickerIndex) { _, _ in
                            syncOrbTaskThreadComposerState()
                            if suppressTickerSpineRoll {
                                suppressTickerSpineRoll = false
                                spineRollAfterTickerTask?.cancel()
                                spineRollAfterTickerTask = nil
                                return
                            }
                            spineRollAfterTickerTask?.cancel()
                            spineRollAfterTickerTask = Task { @MainActor in
                                try? await Task.sleep(nanoseconds: 120_000_000)
                                guard !Task.isCancelled else { return }
                                rollPlanSpineToVisibleTaskStart(taskIndex: selectedTickerIndex)
                            }
                        }
                        .onChange(of: planTimelineContext.focusedSlotStart) { _, _ in
                            syncOrbTaskThreadComposerState()
                        }
                        .onChange(of: planTimelineContext.focusedSlotHasTasks) { _, _ in
                            syncOrbTaskThreadComposerState()
                        }
                        .onChange(of: planTimelineContext.zoom) { _, _ in
                            syncOrbTaskThreadComposerState()
                        }
                        .onReceive(NotificationCenter.default.publisher(for: NotificationNames.tasksRealtimeChanged)) { _ in
                            syncOrbTaskThreadComposerState()
                        }
                }

                // Keep `OrbView` in the hierarchy when the map is full-screen. Conditional removal was
                // tearing down GPU-backed resources while command buffers were still in flight (Metal debug
                // assert: texture destroyed while required by command buffer).
                OrbView(
                    state: resolvedOrbState,
                    diameter: orbD,
                    particleBudgetDiameter: collapsedOrbD,
                    expansionBlend: sp,
                    miniParticleReferenceDiameter: expandedOrbD,
                    audioLevel: speechCapture.audioLevel,
                    onTap: {
                        guard !mapExpandedUnderChrome else { return }
                        if selectedOrbIntent == nil { selectedOrbIntent = .create }
                        speechCapture.toggle()
                    },
                    onLongPress: {
                        guard !mapExpandedUnderChrome else { return }
                        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                        viewModel.requestAssistantOrbPanel()
                    }
                )
                .frame(width: orbD, height: orbD)
                .position(x: orbX, y: orbY)
                .opacity(mapExpandedUnderChrome ? 0 : 1)
                .allowsHitTesting(!mapExpandedUnderChrome)
                .accessibilityHidden(mapExpandedUnderChrome)

                if !mapExpandedUnderChrome, p < 0.5 {
                    VStack(spacing: 4) {
                        Text("What Needs To Be Done?")
                            .font(.title3.weight(.medium))
                            .multilineTextAlignment(.center)
                            .foregroundStyle(.primary)
                        Text("Tap To Speak")
                            .font(.subheadline.weight(.regular))
                            .foregroundStyle(.tertiary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: min(w - 40, 360))
                    .fixedSize(horizontal: false, vertical: true)
                    .position(
                        x: orbX,
                        y: orbY + orbD * 0.5 + 28 + 26
                    )
                    .allowsHitTesting(false)
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("What Needs To Be Done? Tap To Speak")
                }

                if hideCollapsedOrbActionCard, !mapExpandedUnderChrome, p < 0.2 {
                    Color.clear
                        .contentShape(Rectangle())
                        .frame(maxWidth: .infinity)
                        .frame(height: 36)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                        .allowsHitTesting(true)
                        .gesture(expandDrag(travel: h))
                }

                if !mapExpandedUnderChrome, p < 0.5 {
                    orbIntentPillsRow(maxWidth: min(w, 720))
                        .position(x: w * 0.5, y: floatingIntentPillsCenterY)
                        .transition(.opacity.combined(with: .scale(scale: 0.98)))
                        .allowsHitTesting(true)
                }
            }
            .overlay(alignment: .top) {
                if let surfaceBinding = homeContentSurface {
                    let clipBinding = showClipboardSurface
                    VStack(spacing: 4) {
                        if #available(iOS 26.0, *) {
                            GlassEffectContainer(spacing: 6) {
                                mapSurfaceTopChromeHStack(surfaceBinding: surfaceBinding, clipBinding: clipBinding)
                            }
                        } else {
                            mapSurfaceTopChromeHStack(surfaceBinding: surfaceBinding, clipBinding: clipBinding)
                        }
                        if surfaceBinding.wrappedValue == .map, homeMapListMode?.wrappedValue == .map, homeMapKitBridge.isMapRotatedFromNorth {
                            HStack(spacing: 0) {
                                Spacer(minLength: 0)
                                MapCompassButtonRepresentable(mapView: homeMapKitBridge.mapView)
                                    .frame(width: MapCompassButtonRepresentable.sideLength, height: MapCompassButtonRepresentable.sideLength)
                            }
                        }
                    }
                    .padding(.top, 0)
                    .padding(.horizontal, 2)
                    .animation(.easeInOut(duration: 0.24), value: surfaceBinding.wrappedValue)
                    .animation(.easeInOut(duration: 0.28), value: clipBinding?.wrappedValue ?? false)
                    .animation(.easeInOut(duration: 0.2), value: mapPinsLoading)
                } else if let pts = scorePoints, let onTap = onScoreTap {
                    HStack(spacing: 0) {
                        Spacer(minLength: 0)
                        ScorePill(totalPoints: pts, snapshot: scoreSnapshot, onTap: onTap)
                    }
                    .padding(.top, 0)
                    .padding(.horizontal, 2)
                }
            }
            // After score overlay so this layer paints above Now/Map + score chrome and above the orb `Canvas`.
            .overlay {
                if viewModel.isOffline, !mapExpandedUnderChrome {
                    orbNoConnectionPill(orbDiameter: orbD)
                        .position(x: orbX, y: orbY)
                        // `sp` tracks chat expansion — full-size orb (collapsed sheet) = 0; expanded chat / mini orb = 1.
                        .opacity(Double(1 - sp))
                        .allowsHitTesting(false)
                        .accessibilityHidden(sp > 0.85)
                        .transition(.opacity)
                }
            }
            .overlay(alignment: .topTrailing) {
                if showScratchpadCopiedBubble, showClipboardSurface?.wrappedValue == true {
                    scratchpadCopiedBubble()
                        .padding(.top, 50)
                        .padding(.trailing, 12)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
            }
            .animation(.easeInOut(duration: 0.45), value: viewModel.isOffline)
            .animation(.spring(response: 0.28, dampingFraction: 0.9), value: showScratchpadCopiedBubble)
            .animation(.easeInOut(duration: 0.38), value: expansionProgress)
            .frame(width: w, height: h)
            .onAppear {
                expansionProgress = viewModel.isChatExpanded ? 1 : 0
                syncOrbTaskThreadComposerState()
            }
            .onChange(of: viewModel.assistantPresentationTick) { _, _ in
                guard !mapExpandedUnderChrome else { return }
                selectedOrbIntent = nil
                speechCapture.clearSession()
                expandedSheetSegment = .chat
                withAnimation(.spring(response: 0.45, dampingFraction: 0.86)) {
                    expansionProgress = 1
                }
                viewModel.expandChat()
            }
            .onChange(of: viewModel.isChatExpanded) { _, open in
                if open {
                    selectedOrbIntent = nil
                    speechCapture.clearSession()
                }
                syncOrbTaskThreadComposerState()
                guard !isDragging else { return }
                let target: CGFloat = open ? 1 : 0
                guard abs(expansionProgress - target) > 0.03 else { return }
                withAnimation(.spring(response: 0.48, dampingFraction: 0.86)) {
                    expansionProgress = target
                }
            }
            .onChange(of: expandedSheetSegment) { _, _ in
                syncOrbTaskThreadComposerState()
            }
            .onChange(of: viewModel.sheetChatPane) { _, _ in
                syncOrbTaskThreadComposerState()
            }
            .onChange(of: mapExpandedUnderChrome) { wasUnderMap, isUnderMap in
                if isUnderMap {
                    selectedOrbIntent = nil
                    speechCapture.clearSession()
                    // Entering full-screen map: card is hidden; snap expansion off so returning to Home
                    // does not briefly show the expanded “sheet” + action strip over the collapsed card.
                    isDragging = false
                    dragAnchor = 0
                    pendingSpineFocusDate = nil
                    bottomStripSlotListExpanded = false
                    expandedSheetSegment = .plan
                    viewModel.collapseChat()
                    expansionProgress = 0
                } else if wasUnderMap {
                    // Leaving full-screen map: restore the same default sheet state as a cold launch on Home.
                    isDragging = false
                    dragAnchor = 0
                    pendingSpineFocusDate = nil
                    bottomStripSlotListExpanded = false
                    expandedSheetSegment = .plan
                    viewModel.collapseChat()
                    withAnimation(.spring(response: 0.48, dampingFraction: 0.86)) {
                        expansionProgress = 0
                    }
                }
            }
            .onChange(of: viewModel.pendingNotificationPlanFocusTaskId) { _, newId in
                guard let newId else { return }
                openExpandedPlanForSlotListTask(taskId: newId)
                viewModel.clearPendingNotificationPlanFocus()
            }
            .onChange(of: speechCapture.phase) { _, phase in
                if case .idle = phase, speechCapture.transcript.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    selectedOrbIntent = nil
                }
            }
        }
        .environmentObject(planCreateSpineNav)
        .alert("Rename page", isPresented: $showScratchpadRenameAlert) {
            TextField("Page name", text: $scratchpadRenameDraft)
            Button("Save") {
                let targetIndex = pendingRenamePageIndex ?? scratchpadStore.activePageIndex
                if scratchpadStore.pages.indices.contains(targetIndex),
                   scratchpadStore.pages[targetIndex].canEdit {
                    scratchpadStore.setPageTitle(at: targetIndex, title: scratchpadRenameDraft)
                }
                pendingRenamePageIndex = nil
            }
            Button("Cancel", role: .cancel) {
                pendingRenamePageIndex = nil
            }
        } message: {
            Text("This name appears in the header and page list.")
        }
        .onChange(of: speechCapture.phase) { _, phase in
            guard !mapExpandedUnderChrome, selectedOrbIntent != nil else { return }
            if case .listening = phase {
                onOrbSpeechDictationBegan?()
            }
        }
        .onChange(of: speechCapture.transcript) { _, new in
            guard !mapExpandedUnderChrome, selectedOrbIntent != nil else { return }
            onOrbSpeechTranscriptForQueryBar?(new)
        }
    }

    /// Home bottom query row doubles as the task thread composer when the orb shows **Chat → task thread** or **Plan** with a task in the focused slot (message bar + FAB like Messages).
    private var resolvedOrbState: OrbState {
        if viewModel.isOffline { return .offline }
        return speechCapture.orbState ?? viewModel.displayState
    }

    private func orbIntentPillsRow(maxWidth: CGFloat) -> some View {
        // Left fade is narrow so the first pill stays close to the left cut-off.
        // Right fade matches the visual weight of the profile picker on the right.
        let leftFade: CGFloat = 16
        let rightFade: CGFloat = 52
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(Array(OrbHomeIntent.allCases)) { intent in
                    Button {
                        UIImpactFeedbackGenerator(style: .soft).impactOccurred()
                        selectedOrbIntent = intent
                        Task { await speechCapture.beginListeningSession() }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: intent.systemImage)
                                .font(.system(size: 12, weight: .semibold))
                                .imageScale(.small)
                            Text(intent.title)
                                .font(.system(size: 13, weight: .semibold, design: .rounded))
                                .lineLimit(1)
                        }
                        .foregroundStyle(pillForeground(for: intent))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 9)
                        .background(
                            Capsule(style: .continuous)
                                .fill(pillBackground(for: intent))
                        )
                        .overlay(
                            Capsule(style: .continuous)
                                .stroke(pillBorder(for: intent), lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            // Leading padding = leftFade so the first pill is fully opaque at rest;
            // trailing padding = rightFade so the last pill dissolves into the right edge.
            .padding(.leading, leftFade)
            .padding(.trailing, rightFade)
        }
        .frame(maxWidth: maxWidth)
        .mask(
            HStack(spacing: 0) {
                // Left cut-off aligned with the query bar's left edge.
                LinearGradient(
                    colors: [.clear, .black],
                    startPoint: .leading,
                    endPoint: .trailing
                )
                .frame(width: leftFade)
                Rectangle()
                // Right cut-off aligned with the profile picker's right edge.
                LinearGradient(
                    colors: [.black, .clear],
                    startPoint: .leading,
                    endPoint: .trailing
                )
                .frame(width: rightFade)
            }
        )
    }

    private func pillForeground(for intent: OrbHomeIntent) -> Color {
        selectedOrbIntent == intent
            ? (colorScheme == .dark ? .white.opacity(0.98) : Color(red: 0.12, green: 0.15, blue: 0.24))
            : (colorScheme == .dark ? .white.opacity(0.72) : Color(red: 0.22, green: 0.27, blue: 0.38))
    }

    private func pillBackground(for intent: OrbHomeIntent) -> Color {
        if colorScheme == .dark {
            return selectedOrbIntent == intent ? Color.white.opacity(0.12) : Color.white.opacity(0.05)
        }
        return selectedOrbIntent == intent
            ? Color.white.opacity(0.88)
            : Color(red: 0.90, green: 0.93, blue: 0.98)
    }

    private func pillBorder(for intent: OrbHomeIntent) -> Color {
        if colorScheme == .dark {
            return Color.white.opacity(selectedOrbIntent == intent ? 0.14 : 0.08)
        }
        return Color(red: 0.76, green: 0.81, blue: 0.90).opacity(selectedOrbIntent == intent ? 0.9 : 0.6)
    }

    private func syncOrbTaskThreadComposerState() {
        let taskThreadInChat = viewModel.isChatExpanded
            && expandedSheetSegment == .chat
            && viewModel.sheetChatPane == .taskThread

        let active = taskThreadInChat
        viewModel.isOrbTaskThreadComposerActive = active

        guard active else {
            viewModel.orbTaskChatFocusedTask = nil
            viewModel.taskChatDetailVM.clearStagingComposer()
            return
        }

    }

    // MARK: - Offline

    @ViewBuilder
    private func orbNoConnectionPill(orbDiameter: CGFloat) -> some View {
        let compact = orbDiameter < 72
        HStack(spacing: compact ? 5 : 8) {
            Image(systemName: "wifi.slash")
                .font(.system(size: compact ? 13 : 15, weight: .semibold))
                .foregroundStyle(.red)
            Text("Offline mode")
                .font(.system(size: compact ? 13 : 15, weight: .semibold))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .padding(.horizontal, compact ? 12 : 18)
        .padding(.vertical, compact ? 6 : 9)
        .background {
            Capsule(style: .continuous)
                .fill(.ultraThinMaterial)
        }
        .overlay {
            Capsule(style: .continuous)
                .strokeBorder(Color.primary.opacity(colorScheme == .dark ? 0.14 : 0.1), lineWidth: 1)
        }
        .compositingGroup()
        .shadow(color: .black.opacity(colorScheme == .dark ? 0.4 : 0.12), radius: 6, y: 2)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Offline mode")
    }

    // MARK: - Now / Map / Action top bar (switcher + supporting controls)

    private enum HomeTopChromeAnimation {
        /// Snappier than the prior `interactiveSpring(0.32)` so list/map and segment flips feel immediate.
        static let surfaceToggle: Animation = .spring(response: 0.2, dampingFraction: 0.9)
    }

    @ViewBuilder
    private func mapSurfaceTopChromeHStack(
        surfaceBinding: Binding<HomeSurfaceSegment>,
        clipBinding: Binding<Bool>?
    ) -> some View {
        HStack(alignment: .center, spacing: 6) {
            scratchpadLeadingChrome(surfaceBinding: surfaceBinding, clipboardBinding: clipBinding)
            if clipBinding?.wrappedValue == true {
                Spacer(minLength: 0)
                if scratchpadStore.activePageCanEdit {
                    HStack(spacing: 6) {
                        Button {
                            scratchpadRenameDraft = scratchpadStore.activePageTitleForEditing
                            showScratchpadRenameAlert = true
                        } label: {
                            Text(scratchpadStore.activePageDisplayTitle)
                                .font(.headline.weight(.semibold))
                                .foregroundStyle(.primary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Rename page")
                        .accessibilityHint("Opens a dialog to rename this clipboard page")
                        if scratchpadStore.activePageIsSharedViewer {
                            Image(systemName: "person.2.fill")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(.purple)
                        }
                    }
                } else {
                    HStack(spacing: 6) {
                        Text(scratchpadStore.activePageDisplayTitle)
                            .font(.headline.weight(.semibold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                        HStack(spacing: 4) {
                            Image(systemName: "person.2.fill")
                                .font(.system(size: 9, weight: .semibold))
                            Text("View only")
                                .font(.caption2.weight(.semibold))
                        }
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(Color(.tertiarySystemFill)))
                    }
                }
                Spacer(minLength: 0)
            } else {
                Spacer(minLength: 0)
                homeSurfaceSwitcher(surfaceBinding)
                Spacer(minLength: 0)
            }
            scratchpadTrailingChrome(surfaceBinding: surfaceBinding, clipboardBinding: clipBinding)
        }
    }

    /// 40pt circle: spinner while pins load, then map/list toggle.
    @ViewBuilder
    private func mapListOrLoadingCircle(binding: Binding<HomeMapDisplayMode>) -> some View {
        let circleDiameter: CGFloat = 40
        if mapPinsLoading {
            ProgressView()
                .controlSize(.regular)
                .tint(.blue)
                .homeTopChromeLiquidDisk(diameter: circleDiameter)
                .accessibilityLabel("Loading map pins")
        } else {
            mapListCircleButton(binding: binding)
        }
    }

    /// Same 40pt circle geometry as `ScorePill`; toggles map vs list on the locations map.
    @ViewBuilder
    private func mapListCircleButton(binding: Binding<HomeMapDisplayMode>) -> some View {
        let circleDiameter: CGFloat = 40
        let onMap = binding.wrappedValue == .map
        Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            withAnimation(HomeTopChromeAnimation.surfaceToggle) {
                binding.wrappedValue = onMap ? .list : .map
            }
        } label: {
            Image(systemName: onMap ? "list.bullet" : "map")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(.primary)
                .homeTopChromeLiquidDisk(diameter: circleDiameter)
                .contentShape(Circle())
        }
        .buttonStyle(HomeTopChromeInstantButtonStyle())
        .accessibilityLabel(onMap ? "Show list" : "Show map")
    }

    // MARK: - Scratchpad chrome (leading / trailing)

    private let scratchpadChromeCircleSize: CGFloat = 44

    @ViewBuilder
    private func scratchpadLeadingChrome(
        surfaceBinding: Binding<HomeSurfaceSegment>,
        clipboardBinding: Binding<Bool>?
    ) -> some View {
        Group {
            if let clip = clipboardBinding {
                if clip.wrappedValue {
                    scratchpadChromeBackButton {
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                        withAnimation(.easeOut(duration: 0.2)) {
                            clip.wrappedValue = false
                        }
                    }
                } else if surfaceBinding.wrappedValue != .map {
                    ClipboardEntryPill {
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                        withAnimation(.easeOut(duration: 0.2)) {
                            clip.wrappedValue = true
                        }
                    }
                } else if let onInv = onOpenInventory {
                    HomeTopChromeCircleButton(
                        systemImage: "shippingbox.fill",
                        accessibilityLabel: "Inventory",
                        accessibilityHint: "Opens inventory",
                        onTap: {
                            UIImpactFeedbackGenerator(style: .light).impactOccurred()
                            onInv()
                        }
                    )
                } else {
                    Color.clear.frame(width: 40, height: 40)
                }
            }
        }
        .frame(minWidth: scratchpadChromeCircleSize, alignment: .leading)
    }

    @ViewBuilder
    private func scratchpadTrailingChrome(
        surfaceBinding: Binding<HomeSurfaceSegment>,
        clipboardBinding: Binding<Bool>?
    ) -> some View {
        let showPeopleWithPages = (onOpenScratchpadPeople != nil) && (scratchpadStore.activePageRemoteId != nil)
        let showVersionToggle = scratchpadStore.activePageHasAlternateVersion && scratchpadStore.activePageCanEdit
        let trailingControlCount =
            1
            + 1
            + (showPeopleWithPages ? 1 : 0)
            + (showVersionToggle ? 1 : 0)
        let wideClipboardTrailing = (clipboardBinding?.wrappedValue == true) && trailingControlCount > 1
        Group {
            if let clip = clipboardBinding, clip.wrappedValue {
                HStack(alignment: .center, spacing: 8) {
                    if showVersionToggle {
                        scratchpadVersionToggleButton()
                            .transition(.opacity.combined(with: .scale(scale: 0.85)))
                    }
                    scratchpadCopyEntireNoteButton()
                    if let onPeople = onOpenScratchpadPeople, scratchpadStore.activePageRemoteId != nil {
                        scratchpadPeopleButton(onPeople: onPeople)
                    }
                    clipboardPagesOrbMenuButton()
                }
                .animation(.spring(response: 0.3, dampingFraction: 0.85), value: showVersionToggle)
            } else if surfaceBinding.wrappedValue == .map, let listBinding = homeMapListMode {
                mapListOrLoadingCircle(binding: listBinding)
                    .transition(.opacity.combined(with: .scale(scale: 0.92)))
            } else if let pts = scorePoints, let onTap = onScoreTap {
                ScorePill(totalPoints: pts, snapshot: scoreSnapshot, onTap: onTap)
                    .transition(.opacity.combined(with: .scale(scale: 0.92)))
            }
        }
        .frame(
            minWidth: wideClipboardTrailing
                ? (scratchpadChromeCircleSize * CGFloat(trailingControlCount) + 8 * CGFloat(trailingControlCount - 1))
                : scratchpadChromeCircleSize,
            alignment: .trailing
        )
    }

    /// Version-control / revert circle. Shown only when the active page has a stored alternate
    /// (e.g. the pre-Structurise snapshot).
    ///
    /// Tap opens the two available versions for this page; long-press keeps the destructive
    /// "Delete this version" escape hatch.
    @ViewBuilder
    private func scratchpadVersionToggleButton() -> some View {
        // versionIndex 0 = showing structured (current), 1 = showing previous (alternate).
        let showingAlternate = scratchpadStore.activePageVersionIndex == 1
        let currentLabel = showingAlternate ? "previous version" : "structured version"
        let otherLabel   = showingAlternate ? "structured version" : "previous version"
        Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            showScratchpadVersionPopover = true
        } label: {
            Image(systemName: "square.stack.3d.up")
                .font(.system(size: 17, weight: .semibold))
                .foregroundColor(.primary)
                .homeTopChromeLiquidDisk(diameter: scratchpadChromeCircleSize)
                .contentShape(Circle())
        }
        .buttonStyle(HomeTopChromeInstantButtonStyle())
        .accessibilityLabel("Versions")
        .accessibilityHint("Shows available versions for this page. Long press for more options.")
        .popover(isPresented: $showScratchpadVersionPopover) {
            scratchpadVersionPopover()
                .presentationCompactAdaptation(.popover)
        }
        .contextMenu {
            Button(role: .destructive) {
                UINotificationFeedbackGenerator().notificationOccurred(.warning)
                scratchpadStore.discardCurrentVersion()
            } label: {
                Label("Delete \(currentLabel)", systemImage: "trash")
            }
            Button {
                UIImpactFeedbackGenerator(style: .soft).impactOccurred()
                scratchpadStore.toggleVersion()
            } label: {
                Label("Switch to \(otherLabel)", systemImage: showingAlternate ? "arrow.uturn.forward" : "arrow.uturn.backward")
            }
        }
    }

    private func scratchpadVersionPopover() -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                Text("Versions")
                    .font(.headline.weight(.semibold))
                Spacer(minLength: 0)
                Button {
                    showScratchpadVersionPopover = false
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(.secondary)
                        .frame(width: 28, height: 28)
                        .background(Circle().fill(Color(.tertiarySystemFill)))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close versions")
            }
            .padding(.horizontal, 14)
            .padding(.top, 12)
            .padding(.bottom, 8)

            VStack(spacing: 2) {
                scratchpadSingleVersionRow(title: "Structured version", versionIndex: 0)
                scratchpadSingleVersionRow(title: "Previous version", versionIndex: 1)
            }
            .padding(.horizontal, 8)
            .padding(.bottom, 10)
        }
        .frame(width: 260)
        .background(Color(.secondarySystemGroupedBackground))
    }

    private func scratchpadSingleVersionRow(title: String, versionIndex: Int) -> some View {
        let isActive = scratchpadStore.activePageVersionIndex == versionIndex
        return Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            if !isActive {
                scratchpadStore.toggleVersion()
            }
            showScratchpadVersionPopover = false
        } label: {
            HStack(spacing: 10) {
                Image(systemName: versionIndex == 0 ? "square.stack.3d.up" : "clock.arrow.circlepath")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 22)
                Text(title)
                    .font(.subheadline.weight(isActive ? .semibold : .regular))
                    .foregroundStyle(.primary)
                Spacer(minLength: 0)
                if isActive {
                    Image(systemName: "checkmark")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Color.accentColor)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 9)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(isActive ? Color.accentColor.opacity(0.12) : Color.clear)
        )
        .accessibilityLabel(title)
    }

    private func scratchpadCopyEntireNoteButton() -> some View {
        Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            let idx = scratchpadStore.activePageIndex
            guard scratchpadStore.pages.indices.contains(idx) else { return }
            UIPasteboard.general.string = scratchpadStore.pages[idx].plainTextExport(pageNumber: idx + 1)
            showScratchpadCopiedConfirmation()
        } label: {
            Image(systemName: "doc.on.doc")
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(.primary)
                .homeTopChromeLiquidDisk(diameter: scratchpadChromeCircleSize)
                .contentShape(Circle())
        }
        .buttonStyle(HomeTopChromeInstantButtonStyle())
        .accessibilityLabel("Copy entire note")
        .accessibilityHint("Copies this page to the clipboard")
    }

    private func showScratchpadCopiedConfirmation() {
        scratchpadCopiedBubbleTask?.cancel()
        withAnimation(.spring(response: 0.28, dampingFraction: 0.9)) {
            showScratchpadCopiedBubble = true
        }
        scratchpadCopiedBubbleTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_700_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.2)) {
                showScratchpadCopiedBubble = false
            }
        }
    }

    private func scratchpadCopiedBubble() -> some View {
        HStack(spacing: 8) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Color.green)
            Text("Copied")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.primary)
            Button {
                scratchpadCopiedBubbleTask?.cancel()
                withAnimation(.easeOut(duration: 0.18)) {
                    showScratchpadCopiedBubble = false
                }
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.secondary)
                    .frame(width: 20, height: 20)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Dismiss copied message")
        }
        .padding(.leading, 12)
        .padding(.trailing, 8)
        .padding(.vertical, 8)
        .background(Capsule(style: .continuous).fill(.ultraThinMaterial))
        .overlay(
            Capsule(style: .continuous)
                .strokeBorder(Color.primary.opacity(colorScheme == .dark ? 0.16 : 0.1), lineWidth: 1)
        )
        .shadow(color: .black.opacity(colorScheme == .dark ? 0.28 : 0.12), radius: 8, x: 0, y: 4)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Copied")
    }

    @ViewBuilder
    private func scratchpadPeopleButton(onPeople: @escaping () -> Void) -> some View {
        let label = Image(systemName: "person.2.fill")
            .font(.system(size: 17, weight: .semibold))
            .foregroundColor(.primary)
            .homeTopChromeLiquidDisk(diameter: scratchpadChromeCircleSize)
            .contentShape(Circle())
        if let pop = showNoteCollaboratorsPopover {
            Button {
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                onPeople()
            } label: { label }
            .buttonStyle(HomeTopChromeInstantButtonStyle())
            .accessibilityLabel("People on this note")
            .accessibilityHint("Open sharing")
            .popover(isPresented: pop) {
                if let noteId = scratchpadStore.activePageRemoteId {
                    NoteCollaboratorsSheet(
                        noteId: noteId,
                        currentUserId: user.id,
                        isOwner: !scratchpadStore.activePageIsSharedViewer,
                        presentation: .popover,
                        onAddPeople: { onAddPeopleToSharedNote?() }
                    )
                    .presentationCompactAdaptation(.popover)
                } else {
                    Text("This note is not on the server yet.").padding()
                }
            }
        } else {
            Button {
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                onPeople()
            } label: { label }
            .buttonStyle(HomeTopChromeInstantButtonStyle())
            .accessibilityLabel("People on this note")
            .accessibilityHint("Open sharing")
        }
    }

    private func scratchpadChromeBackButton(action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: "chevron.left")
                .font(.system(size: 18, weight: .semibold))
                .foregroundColor(.primary)
                .homeTopChromeLiquidDisk(diameter: scratchpadChromeCircleSize)
                .contentShape(Circle())
        }
        .buttonStyle(HomeTopChromeInstantButtonStyle())
        .accessibilityLabel("Back")
        .accessibilityHint("Closes the clipboard")
    }

    /// Circular control aligned with back button; opens the pages manager sheet.
    private func clipboardPagesOrbMenuButton() -> some View {
        let hasShared = scratchpadStore.pages.contains(where: \.isShared)
        return Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            showPagesManagerSheet = true
        } label: {
            ZStack(alignment: .topTrailing) {
                Image(systemName: "square.stack.fill")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(.primary)
                    .homeTopChromeLiquidDisk(diameter: scratchpadChromeCircleSize)
                    .contentShape(Circle())
                if hasShared {
                    Circle()
                        .fill(Color.purple)
                        .frame(width: 8, height: 8)
                        .offset(x: 2, y: -1)
                }
            }
            .frame(width: scratchpadChromeCircleSize, height: scratchpadChromeCircleSize)
            .contentShape(Circle())
        }
        .buttonStyle(HomeTopChromeInstantButtonStyle())
        .accessibilityLabel("Pages")
        .accessibilityHint("Manage pages — select, rename, or bulk delete")
        .sheet(isPresented: $showPagesManagerSheet) {
            ClipboardPagesManagerSheet(
                store: scratchpadStore,
                onSelectPage: { idx in
                    scratchpadStore.selectPage(at: idx)
                },
                onRenamePage: { idx in
                    pendingRenamePageIndex = idx
                }
            )
            .presentationDetents([.medium, .large])
        }
        .onChange(of: showPagesManagerSheet) { _, showing in
            if !showing, let idx = pendingRenamePageIndex {
                scratchpadStore.selectPage(at: idx)
                scratchpadRenameDraft = scratchpadStore.activePageTitleForEditing
                showScratchpadRenameAlert = true
                pendingRenamePageIndex = nil
            }
        }
    }

    // MARK: - Plan / Now / Map switcher
    /// Uses the system `Picker` + `.segmented` so the control adopts **Liquid Glass** on iOS 18+.
    ///
    /// **Plan** = `ActionPlanScreen`. **Now** = full-height orb + mic (no plan sheet). **Map** = `MapScreen`.
    @ViewBuilder
    private func homeSurfaceSwitcher(_ surface: Binding<HomeSurfaceSegment>) -> some View {
        let pickerWidth: CGFloat = 248
        let selection = Binding<HomeSurfaceSegment>(
            get: { surface.wrappedValue },
            set: { newValue in
                guard newValue != surface.wrappedValue else { return }
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                withAnimation(HomeTopChromeAnimation.surfaceToggle) {
                    surface.wrappedValue = newValue
                }
            }
        )
        Picker("Plan, Now, or Map", selection: selection) {
            ForEach(HomeSurfaceSegment.allCases, id: \.self) { segment in
                Text(segment.rawValue)
                    .font(.system(size: 12, weight: .semibold))
                    .tag(segment)
            }
        }
        .labelsHidden()
        .pickerStyle(.segmented)
        .frame(width: pickerWidth, height: homeSurfaceSegmentToolbarHeight)
    }

    // MARK: - Card

    @ViewBuilder
    private func cardBody(cardWidth: CGFloat, p: CGFloat, cardH: CGFloat, containerH: CGFloat) -> some View {
        let safeCardH = nonNegativeFinite(cardH)
        let separateActionStrip = p > 0.12
        let expandedReveal = smoothstep((p - 0.05) / 0.45)
        let isExpandedLayout = p > 0.5
        let planCreateCarouselMode =
            expandedSheetSegment == .plan
            && isExpandedLayout
            && planTimelineContext.focusedSlotStart != nil
            && (!planTimelineContext.focusedSlotHasTasks || planCreateSpineNav.isActive)
        let slotListFillsCard =
            bottomStripSlotListExpanded
            && expandedSheetSegment == .plan
            && isExpandedLayout
            && !planCreateCarouselMode
            && viewModel.teleportCard == nil
        /// Collapsed + expanded **plan**: reserve space for `TimeDilatorView` in the bottom strip. Expanded **chat**: strip is removed so the pane can use full card width/height.
        let collapsedStripReserve: CGFloat = {
            if slotListFillsCard {
                return safeCardH
            }
            if bottomStripCollapsed && !isExpandedLayout {
                return OrbPlanCreateCarouselLayout.userCollapsedStripReserve
            }
            if planCreateCarouselMode {
                return OrbPlanCreateCarouselLayout.planCreateCollapsedStripReserve
            }
            if isExpandedLayout {
                return OrbPlanCreateCarouselLayout.sheetExpandedNoSpineStripReserve
            }
            return OrbPlanCreateCarouselLayout.baseCollapsedStripReserve
        }()
        /// Expanded **Plan** keeps the bottom strip (task row, swipe-to-expand list, handle). Only **Chat** uses full height by hiding the strip.
        let bottomStripReserve: CGFloat = {
            guard separateActionStrip, isExpandedLayout else { return collapsedStripReserve }
            if expandedSheetSegment == .chat { return 0 }
            return collapsedStripReserve
        }()
        let hideBottomStripForChat = separateActionStrip && isExpandedLayout && expandedSheetSegment == .chat
        let hideBottomStrip = hideBottomStripForChat
        // `max(0, x)` still propagates NaN; any non-finite height breaks SwiftUI layout.
        let expandedSectionHeight = nonNegativeFinite((safeCardH - bottomStripReserve) * expandedReveal)
        /// Collapsed: strip uses intrinsic height (tight task row). While expanding, let it absorb slack under the sheet.
        let stripExpandsToFillCard = expandedReveal > 0.06

        VStack(spacing: 0) {
            expandedContent(p: p, containerH: containerH, cardWidth: nonNegativeFinite(cardWidth))
                .frame(height: expandedSectionHeight, alignment: .top)
                .clipped()
                .opacity(Double(expandedReveal))
                .allowsHitTesting(p > 0.3)
                .layoutPriority(1)

            if !hideBottomStrip {
                collapsedContent(
                    containerH: containerH,
                    expansionProgress: p,
                    planCreateCarouselMode: planCreateCarouselMode,
                    cardWidth: nonNegativeFinite(cardWidth)
                )
                    .accessibilityHint("Opens the full chat")
                    /// Lock strip to card width — collapse/uncollapse must not change horizontal size (default = collapsed).
                    .frame(minWidth: nonNegativeFinite(cardWidth), maxWidth: nonNegativeFinite(cardWidth))
                    .frame(maxHeight: stripExpandsToFillCard ? .infinity : nil, alignment: .top)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .background {
                        if separateActionStrip {
                            ZStack {
                                UnevenRoundedRectangle(
                                    topLeadingRadius: 14,
                                    bottomLeadingRadius: 22,
                                    bottomTrailingRadius: 22,
                                    topTrailingRadius: 14,
                                    style: .continuous
                                )
                                .fill(bottomStripFill(expansionProgress: p))
                                UnevenRoundedRectangle(
                                    topLeadingRadius: 14,
                                    bottomLeadingRadius: 22,
                                    bottomTrailingRadius: 22,
                                    topTrailingRadius: 14,
                                    style: .continuous
                                )
                                .stroke(bottomStripBorderColor(), lineWidth: 1)
                            }
                        }
                    }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .animation(.spring(response: 0.45, dampingFraction: 0.88), value: expandedSheetSegment)
        .animation(.spring(response: 0.42, dampingFraction: 0.88), value: planCreateCarouselMode)
        .animation(.spring(response: 0.38, dampingFraction: 0.82), value: bottomStripCollapsed)
        .animation(.spring(response: 0.42, dampingFraction: 0.88), value: bottomStripSlotListExpanded)
        .frame(height: safeCardH, alignment: .top)
        .background {
            ZStack {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(cardSurfaceBackground(separateActionStrip: separateActionStrip))
                if separateActionStrip {
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .fill(elevatedCardWash.opacity(Double(expandedReveal)))
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay {
            if !separateActionStrip {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(cardSurfaceStroke, lineWidth: 1)
            }
        }
        .shadow(color: .black.opacity(separateActionStrip ? 0.08 : 0.1), radius: 16, y: 4)
        /// Explicit width — min/max can still yield subpixel reflow when the bottom strip mounts/unmounts.
        .frame(width: nonNegativeFinite(cardWidth))
        .onChange(of: expandedSheetSegment) { _, seg in
            if seg != .plan { bottomStripSlotListExpanded = false }
        }
        .onChange(of: viewModel.teleportCard) { _, _ in
            bottomStripSlotListExpanded = false
        }
        /// Full strip task list is only meaningful while the sheet is expanded (`p > 0.5`); if we only clear
        /// `expansionProgress`, the flag could stay on and the list would reappear the next time the card opens.
        .onChange(of: expansionProgress) { _, p in
            if p < 0.5 { bottomStripSlotListExpanded = false }
        }
    }

    /// Lifts the outer card when the assistant is expanded (no stroke — see `overlay` above).
    private var elevatedCardWash: Color {
        colorScheme == .dark ? Color.white.opacity(0.08) : Color.white.opacity(0.42)
    }

    private func cardSurfaceBackground(separateActionStrip: Bool) -> Color {
        if separateActionStrip {
            return Color(.secondarySystemGroupedBackground)
        }
        return Color(.secondarySystemGroupedBackground)
    }

    private var cardSurfaceStroke: Color {
        Color.primary.opacity(colorScheme == .dark ? 0.06 : 0.08)
    }

    /// Nested action strip: brighter than `tertiarySystemGroupedBackground` so the task row reads clearly.
    private func bottomStripFill(expansionProgress _: CGFloat) -> Color {
        Color(.secondarySystemGroupedBackground)
    }

    /// Light mode: matches the former `primary.opacity(0.1)` separator. Dark mode: same as fill so the edge is invisible.
    private func bottomStripBorderColor() -> Color {
        colorScheme == .dark
            ? bottomStripFill(expansionProgress: 0)
            : Color.primary.opacity(0.1)
    }

    // MARK: - Expanded layout

    @ViewBuilder
    private func expandedContent(p: CGFloat, containerH: CGFloat, cardWidth: CGFloat) -> some View {
        let w = nonNegativeFinite(cardWidth)
        let showPlanEmptySlotChrome =
            expandedSheetSegment == .plan
            && planTimelineContext.focusedSlotStart != nil
            && (!planTimelineContext.focusedSlotHasTasks || planCreateSpineNav.isActive)
            && p > 0.5
        VStack(spacing: 0) {
            VStack(spacing: 0) {
                Capsule()
                    .fill(Color.primary.opacity(0.22))
                    .frame(width: 38, height: 5)
                    .padding(.top, 10)
                    .padding(.bottom, 6)
                    .accessibilityLabel("Drag down to close")

                OrbExpandedSheetHeader(
                    segment: $expandedSheetSegment,
                    planCreateFlowActive: showPlanEmptySlotChrome,
                    onExitPlanCreate: {
                        planCreateScheduleSeed = nil
                        snapExpansion(open: false)
                    }
                )
            }
            .contentShape(Rectangle())
            .gesture(collapseDrag(travel: containerH))

            /// Same stroke as `PlanTaskDetailPager.planSectionSeparator` (below the **i** row). Hidden during plan creation so the flow reads as one surface.
            if !showPlanEmptySlotChrome {
                Rectangle()
                    .fill(Color.primary.opacity(colorScheme == .dark ? 0.12 : 0.08))
                    .frame(height: 1)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 12)
            }

            ZStack(alignment: .top) {
                if expandedSheetSegment == .plan {
                    if planTimelineContext.focusedSlotStart != nil
                        && (!planTimelineContext.focusedSlotHasTasks || planCreateSpineNav.isActive) {
                        OrbExpandedPlanEmptySlotView(
                            planTimeline: planTimelineContext,
                            scheduleSeedFromSpine: $planCreateScheduleSeed,
                            onDismissPlanSheet: {
                                planCreateScheduleSeed = nil
                                snapExpansion(open: false)
                            },
                            onPlanWizardSearchStepsChanged: { active in
                                viewModel.planWizardSearchQueryBarActive = active
                            },
                            orbViewModel: viewModel,
                            orbIntentTranscript: speechCapture.transcript
                        )
                        .padding(.horizontal, 12)
                        .padding(.bottom, 8)
                        .transition(.opacity)
                    } else {
                        let pagerTasks = TimeDilatorView.filteredTasksForSlot(
                            allTasks: viewModel.orbOpenTasks,
                            focusedSlotStart: planTimelineContext.focusedSlotStart,
                            zoom: planTimelineContext.zoom
                        )
                        if !pagerTasks.isEmpty {
                            PlanTaskDetailPager(
                                tasks: pagerTasks,
                                selectedIndex: $selectedTickerIndex,
                                planLoadsActive: isHomeTabActive && p > 0.45,
                                onOpenTaskAssistant: {
                                    viewModel.requestAssistantOrbPanel()
                                }
                            )
                            .padding(.horizontal, 12)
                            .transition(.opacity)
                        } else {
                            PlanEmptyScheduleSwipeSurface(
                                onSwipeNext: { navigateAdjacentScheduledEvent(next: true) },
                                onSwipePrevious: { navigateAdjacentScheduledEvent(next: false) }
                            )
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel("Plan schedule")
                            .accessibilityHint("Swipe up or down to go to the next or previous scheduled time.")
                        }
                    }
                }
                if expandedSheetSegment == .chat {
                    expandedChatScroll()
                        .transition(
                            .asymmetric(
                                insertion: .move(edge: .trailing).combined(with: .opacity),
                                removal: .move(edge: .leading).combined(with: .opacity)
                            )
                        )
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .animation(.spring(response: 0.45, dampingFraction: 0.88), value: expandedSheetSegment)
        }
        .frame(width: w)
    }

    @ViewBuilder
    private func expandedChatScroll() -> some View {
        switch viewModel.sheetChatPane {
        case .assistant:
            ScrollViewReader { proxy in
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 8) {
                        ForEach(viewModel.messages) { msg in
                            messageBubble(msg).id(msg.id)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16)
                    .padding(.top, 12)
                    .padding(.bottom, 12)
                }
                .frame(maxWidth: .infinity)
                .onChange(of: viewModel.messages.count) { _, _ in
                    if let last = viewModel.messages.last {
                        withAnimation(.easeOut(duration: 0.2)) {
                            proxy.scrollTo(last.id, anchor: .bottom)
                        }
                    }
                }
            }
        case .taskThread:
            let tasks = TimeDilatorView.filteredTasksForSlot(
                allTasks: viewModel.orbOpenTasks,
                focusedSlotStart: planTimelineContext.focusedSlotStart,
                zoom: planTimelineContext.zoom
            )
            if tasks.isEmpty {
                orbExpandedTaskChatEmptyPlaceholder
            } else {
                let idx = min(max(0, selectedTickerIndex), tasks.count - 1)
                OrbExpandedTaskChatView(task: tasks[idx], orbViewModel: viewModel)
                    .id(tasks[idx].id)
            }
        }
    }

    private var orbExpandedTaskChatEmptyPlaceholder: some View {
        VStack(spacing: 12) {
            Image(systemName: "bubble.left.and.bubble.right")
                .font(.system(size: 40))
                .foregroundStyle(.tertiary)
            Text("No task in this time slot")
                .font(.system(size: 16, weight: .semibold))
            Text("Move the plan to a scheduled task, or open Tasks to pick one.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(24)
    }

    // MARK: - Orb assistant bubbles

    private func messageBubble(_ message: OrbMessage) -> some View {
        let isUser = message.isUser
        return HStack(alignment: .bottom, spacing: 0) {
            if isUser { Spacer(minLength: 52) }
            VStack(alignment: .leading, spacing: 8) {
                if !message.attachedImages.isEmpty {
                    let isSingle = message.attachedImages.count == 1
                    let thumbSize: CGFloat = isSingle ? 220 : 108
                    let columns = isSingle
                        ? [GridItem(.fixed(thumbSize))]
                        : [GridItem(.fixed(thumbSize), spacing: 4), GridItem(.fixed(thumbSize), spacing: 4)]
                    LazyVGrid(columns: columns, spacing: 4) {
                        ForEach(message.attachedImages.indices, id: \.self) { idx in
                            Image(uiImage: message.attachedImages[idx])
                                .resizable()
                                .scaledToFill()
                                .frame(width: thumbSize, height: thumbSize)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                .clipped()
                        }
                    }
                    .frame(maxWidth: isSingle ? 220 : 220)
                }
                if let fileName = message.attachedFileName {
                    HStack(spacing: 8) {
                        Image(systemName: "doc.fill")
                            .font(.system(size: 16))
                            .foregroundStyle(isUser ? .white.opacity(0.9) : .secondary)
                        Text(fileName)
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(isUser ? .white : .primary)
                            .lineLimit(2)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .frame(maxWidth: 260, alignment: .leading)
                    .background(
                        isUser ? Color(red: 0.0, green: 0.48, blue: 1.0) : Color(.tertiarySystemFill),
                        in: RoundedRectangle(cornerRadius: 18, style: .continuous)
                    )
                }
                if !message.attachedImages.isEmpty, !message.text.isEmpty {
                    Text(message.text)
                        .font(.system(size: 14))
                        .foregroundStyle(isUser ? .white.opacity(0.9) : .secondary)
                }
                if message.attachedImages.isEmpty, message.attachedFileName == nil, !message.text.isEmpty {
                    Text(message.text)
                        .font(.system(size: 15))
                        .foregroundStyle(isUser ? .white : .primary)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(
                            isUser ? Color(red: 0.0, green: 0.48, blue: 1.0) : Color(.tertiarySystemFill),
                            in: RoundedRectangle(cornerRadius: 18, style: .continuous)
                        )
                }
                if let proposal = message.proposal, !isUser {
                    HomeActionProposalCard(
                        proposal: proposal,
                        isBusy: false,
                        errorMessage: nil,
                        assignee: nil,
                        onApprove: {},
                        onReject: {},
                        onTweak: {},
                        onEditField: nil,
                        pillsOnly: false,
                        showsControls: false
                    )
                    .frame(maxWidth: 320, alignment: .leading)
                }
            }
            if !isUser { Spacer(minLength: 52) }
        }
    }

    /// Same outcome as `TimeDilatorView`’s long-press on the spine (Plan segment + seed + expand). Respects the same collapsed-strip guard.
    private func openPlanCreateFromSpineInteraction(date: Date, orbStripMinimize: CGFloat) {
        guard orbStripMinimize < 0.12 else { return }
        /// Strip AI “teleport” (e.g. Get directions) so the Plan wizard shows the timeline, not a stale CTA.
        viewModel.teleportCard = nil
        planCreateScheduleSeed = date
        bottomStripSlotListExpanded = false
        expandedSheetSegment = .plan
        pendingSpineFocusDate = date
        snapExpansion(open: true)
    }

    /// Next / previous dated task, or one spine grid step when nothing has a schedule (empty strip + empty plan pane).
    private func navigateAdjacentScheduledEvent(next: Bool) {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        expandedSheetSegment = .plan
        let ref = Date()
        let z = planTimelineContext.zoom
        let timed: [(Obj, Date)] = viewModel.orbOpenTasks.compactMap { o in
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

    /// Slot list row: focus spine + pager on this task and return to the expanded Plan pane.
    private func openExpandedPlanForSlotListTask(taskId: UUID) {
        guard let task = viewModel.orbOpenTasks.first(where: { $0.id == taskId }) else { return }
        expandedSheetSegment = .plan
        if expansionProgress < 0.5 {
            snapExpansion(open: true)
        }
        let ref = Date()
        let eventDate = task.startDate ?? task.dueDate ?? ref
        focusPlanOnDatedTask(task, eventDate: eventDate, referenceNow: ref)
        withAnimation(.spring(response: 0.42, dampingFraction: 0.88)) {
            bottomStripSlotListExpanded = false
        }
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
            allTasks: viewModel.orbOpenTasks,
            focusedSlotStart: planTimelineContext.focusedSlotStart,
            zoom: z
        )
        if let idx = filtered.firstIndex(where: { $0.id == task.id }) {
            selectedTickerIndex = idx
        } else {
            selectedTickerIndex = 0
        }
    }

    /// Rolls the time spine to the visible plan card’s expected start without changing the focused tick slot (task list stays stable).
    private func rollPlanSpineToVisibleTaskStart(taskIndex: Int) {
        let tasks = TimeDilatorView.filteredTasksForSlot(
            allTasks: viewModel.orbOpenTasks,
            focusedSlotStart: planTimelineContext.focusedSlotStart,
            zoom: planTimelineContext.zoom
        )
        guard taskIndex >= 0, taskIndex < tasks.count, let start = tasks[taskIndex].startDate else { return }
        let ref = Date()
        let snapped = TimeDilatorView.snappedDate(for: start, zoom: planTimelineContext.zoom)
        withAnimation(.interactiveSpring(response: 0.38, dampingFraction: 0.86)) {
            planTimelineContext.pinnedCenterDate = snapped
            planTimelineContext.scrollOffset = snapped.timeIntervalSince(ref)
        }
    }

    /// Timeline + task row (+ optional teleport card). Collapsed strip, or expanded **plan** strip (unchanged from pre-tab layout).
    @ViewBuilder
    private func orbPlanBody(
        containerH: CGFloat,
        expansionProgress p: CGFloat,
        minimize: CGFloat,
        detailT: Double,
        horizontalPadding: CGFloat,
        hideReadoutForPlanCreate: Bool,
        showsExpandedSlotTaskList: Bool,
        showEmbeddedTimelineSpine: Bool
    ) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            /// During **Create a plan** the strip must stay the timeline; never swap it for a stale chat teleport (Get directions).
            if p > 0.5, let tCard = viewModel.teleportCard, !hideReadoutForPlanCreate {
                teleportCardRow(tCard)
                    .padding(.horizontal, max(0, horizontalPadding))
            } else {
                TimeDilatorView(
                    planTimeline: planTimelineContext,
                    embedded: true,
                    orbTasks: viewModel.orbOpenTasks,
                    onStartTask: { id in
                        if let onActivateTask { onActivateTask(id) }
                        else { onOpenTask?(id) }
                    },
                    onLongPressStartForPlanning: { id in
                        openExpandedPlanForSlotListTask(taskId: id)
                    },
                    onLongPressEmptyStartForPlanning: {
                        let ref = Date()
                        let anchor =
                            planTimelineContext.pinnedCenterDate
                            ?? planTimelineContext.focusedSlotStart
                            ?? ref.addingTimeInterval(planTimelineContext.scrollOffset)
                        let snapped = TimeDilatorView.snappedDate(for: anchor, zoom: planTimelineContext.zoom)
                        openPlanCreateFromSpineInteraction(date: snapped, orbStripMinimize: minimize)
                    },
                    onStopWorkSession: onStopWorkSession,
                    onOpenTaskDetails: { _ in
                        expandedSheetSegment = .plan
                        if expansionProgress < 0.5 {
                            snapExpansion(open: true)
                        }
                    },
                    onStartEmptySlot: {
                        let ref = Date()
                        let anchor =
                            planTimelineContext.pinnedCenterDate
                            ?? planTimelineContext.focusedSlotStart
                            ?? ref.addingTimeInterval(planTimelineContext.scrollOffset)
                        let snapped = TimeDilatorView.snappedDate(for: anchor, zoom: planTimelineContext.zoom)
                        openPlanCreateFromSpineInteraction(date: snapped, orbStripMinimize: minimize)
                    },
                    showEmbeddedTimelineSpine: showEmbeddedTimelineSpine,
                    orbExpansionMinimize: minimize,
                    sliderVisibilityOpacity: CGFloat(detailT),
                    onLongPressSpineExpandFromCollapsed: { date in
                        openPlanCreateFromSpineInteraction(date: date, orbStripMinimize: minimize)
                    },
                    pendingSpineFocusDate: $pendingSpineFocusDate,
                    hideReadoutForPlanCreate: hideReadoutForPlanCreate,
                    showsExpandedSlotTaskList: showsExpandedSlotTaskList,
                    slotListTopInsetBelowMiniOrb: showsExpandedSlotTaskList ? orbStripSlotListScrollTopInset : 0,
                    onSlotListSelectTask: { id in
                        openExpandedPlanForSlotListTask(taskId: id)
                    },
                    onTickerInfoTapOpenSlotList: (p > 0.5
                        && expandedSheetSegment == .plan
                        && !showsExpandedSlotTaskList
                        && detailT > 0.45)
                        ? {
                            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                            withAnimation(.spring(response: 0.42, dampingFraction: 0.88)) {
                                bottomStripSlotListExpanded = true
                            }
                        }
                        : nil,
                    selectedTickerIndex: $selectedTickerIndex,
                    onSwipeAdjacentSchedule: { next in navigateAdjacentScheduledEvent(next: next) },
                    suppressPlanSpineRollForNextTickerChange: $suppressTickerSpineRoll,
                    currentUserId: user.id
                )
                .padding(.horizontal, max(0, horizontalPadding))
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    // MARK: - Bottom action strip (collapsible)

    /// Strip side inset. **16** matches the long-standing expanded Plan strip padding (wider than the old 18pt collapsed-only inset).
    private var actionStripHorizontalInset: CGFloat { 16 }

    @ViewBuilder
    private func collapsedContent(
        containerH: CGFloat,
        expansionProgress p: CGFloat,
        planCreateCarouselMode: Bool,
        cardWidth: CGFloat
    ) -> some View {
        let cardW = nonNegativeFinite(cardWidth)
        let isExpanded = p > 0.5
        let minimize = smoothstep(p * 2.5)
        let detailT = Double(1 - minimize)
        let stripHidden = bottomStripCollapsed && !isExpanded
        let showPlanExpandedStripHandle =
            isExpanded
            && expandedSheetSegment == .plan
            && !planCreateCarouselMode
            && viewModel.teleportCard == nil
        /// Expanded chat gives the bottom pane a tiny fixed height; keep padding inside that budget so width/height don’t fight.
        let bottomPadding: CGFloat = {
            if stripHidden { return 0 }
            if isExpanded && expandedSheetSegment == .chat { return 4 }
            if planCreateCarouselMode && isExpanded { return 10 }
            /// Insets for task row live in `readoutSection` + handle row; keep outer bottom flush so top/bottom balance.
            if isExpanded && expandedSheetSegment == .plan { return 0 }
            return 10
        }()
        /// Full-height strip only when the plan body must fill space (slot list scroll, plan-create spine). Otherwise hug content (no dead band under the task row).
        let planStripAbsorbsVerticalSpace =
            (isExpanded
                && expandedSheetSegment == .plan
                && bottomStripSlotListExpanded
                && !planCreateCarouselMode
                && viewModel.teleportCard == nil)
            || (planCreateCarouselMode && isExpanded)

        VStack(alignment: .leading, spacing: 0) {
            if stripHidden {
                HStack {
                    Spacer(minLength: 0)
                    Capsule()
                        .fill(Color.primary.opacity(0.18))
                        .frame(width: 48, height: 4)
                    Spacer(minLength: 0)
                }
                .frame(height: OrbPlanCreateCarouselLayout.userCollapsedStripReserve)
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
                .onTapGesture {
                    withAnimation(.spring(response: 0.38, dampingFraction: 0.82)) {
                        bottomStripCollapsed = false
                        bottomStripSlotListExpanded = false
                    }
                }
                .accessibilityLabel("Tap to show task strip")
            }

            if !stripHidden {
                if showPlanExpandedStripHandle {
                    planExpandedBottomStripHandleRow()
                } else {
                    HStack {
                        Spacer(minLength: 0)
                        Capsule()
                            .fill(Color.primary.opacity(0.22))
                            .frame(width: 38, height: 5)
                        Spacer(minLength: 0)
                    }
                    .padding(.top, 10)
                    .padding(.bottom, 3 * (1 - minimize))
                    .opacity(detailT)
                    .frame(height: minimize > 0.97 ? 0 : nil)
                    .clipped()
                    .contentShape(Rectangle())
                    .onTapGesture {
                        if p < 0.45 { snapExpansion(open: true) }
                    }
                    .accessibilityLabel("Drag up to open assistant")
                    .simultaneousGesture(expandDrag(travel: containerH))
                    /// Keep long-press **off** the plan strip (`TimeDilatorView`); a parent long-press steals touches from `UISlider` / timeline.
                    .simultaneousGesture(
                        LongPressGesture(minimumDuration: 0.5, maximumDistance: 12)
                            .onEnded { _ in
                                guard !bottomStripCollapsed else { return }
                                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                                withAnimation(.spring(response: 0.38, dampingFraction: 0.82)) {
                                    bottomStripCollapsed = true
                                    bottomStripSlotListExpanded = false
                                }
                            }
                    )
                }

                ZStack(alignment: .topLeading) {
                    if !isExpanded || expandedSheetSegment == .plan {
                        orbPlanBody(
                            containerH: containerH,
                            expansionProgress: p,
                            minimize: minimize,
                            detailT: detailT,
                            horizontalPadding: 0,
                            hideReadoutForPlanCreate: planCreateCarouselMode,
                            showsExpandedSlotTaskList: bottomStripSlotListExpanded
                                && !planCreateCarouselMode
                                && viewModel.teleportCard == nil,
                            /// Show spine + zoom while plan-create carousels need the strip (Back / Next), and when
                            /// the full slot task list is open so the list scrolls with the timeline fixed at the bottom.
                            showEmbeddedTimelineSpine: planCreateCarouselMode
                                || (bottomStripSlotListExpanded && viewModel.teleportCard == nil)
                        )
                        .frame(
                            maxWidth: .infinity,
                            maxHeight: planStripAbsorbsVerticalSpace ? .infinity : nil,
                            alignment: .top
                        )
                        .transition(
                            .asymmetric(
                                insertion: .move(edge: .bottom).combined(with: .opacity),
                                removal: .move(edge: .bottom).combined(with: .opacity)
                            )
                        )
                    }
                }
                .frame(
                    maxWidth: .infinity,
                    maxHeight: planStripAbsorbsVerticalSpace ? .infinity : nil,
                    alignment: .topLeading
                )
                .clipped()
                .animation(.spring(response: 0.45, dampingFraction: 0.88), value: expandedSheetSegment)
            }
        }
        /// Padding (not a fixed `frame(width:)`) so layout matches the pre-lock strip; width stays static via outer bounds.
        .padding(.horizontal, actionStripHorizontalInset)
        .padding(.bottom, bottomPadding)
        /// Hard horizontal bounds: collapse/uncollapse only changes height, never width.
        .frame(
            minWidth: cardW,
            maxWidth: cardW,
            maxHeight: planStripAbsorbsVerticalSpace ? .infinity : nil,
            alignment: .topLeading
        )
        .animation(.spring(response: 0.38, dampingFraction: 0.82), value: bottomStripCollapsed)
        .animation(.spring(response: 0.42, dampingFraction: 0.88), value: bottomStripSlotListExpanded)
    }

    /// Visible only when the orb sheet is expanded on **Plan** (replaces the fading collapsed-strip pill so the handle stays usable at full expansion).
    private func planExpandedBottomStripHandleRow() -> some View {
        HStack {
            Spacer(minLength: 0)
            Capsule()
                .fill(Color.primary.opacity(0.22))
                .frame(width: 38, height: 5)
            Spacer(minLength: 0)
        }
        .padding(.top, 8)
        /// No extra band under the pill — vertical rhythm matches `readoutSection` top/bottom (8pt) for the task row.
        .padding(.bottom, 0)
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
        .gesture(planBottomStripHandleDrag())
        .simultaneousGesture(
            LongPressGesture(minimumDuration: 0.5, maximumDistance: 12)
                .onEnded { _ in
                    guard !bottomStripCollapsed else { return }
                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                    withAnimation(.spring(response: 0.38, dampingFraction: 0.82)) {
                        bottomStripCollapsed = true
                        bottomStripSlotListExpanded = false
                    }
                }
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(bottomStripSlotListExpanded ? "Task list strip" : "Plan strip")
        .accessibilityHint("Swipe up to show every task in the selected time period. Swipe down to shrink the list, then again to hide the strip.")
    }

    private func planBottomStripHandleDrag() -> some Gesture {
        DragGesture(minimumDistance: 20, coordinateSpace: .local)
            .onEnded { value in
                let dy = value.translation.height
                guard abs(dy) >= 32 else { return }
                if dy < 0 {
                    guard !bottomStripSlotListExpanded else { return }
                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                    withAnimation(.spring(response: 0.42, dampingFraction: 0.88)) {
                        bottomStripSlotListExpanded = true
                    }
                } else {
                    if bottomStripSlotListExpanded {
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                        withAnimation(.spring(response: 0.42, dampingFraction: 0.88)) {
                            bottomStripSlotListExpanded = false
                        }
                    } else {
                        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                        withAnimation(.spring(response: 0.38, dampingFraction: 0.82)) {
                            bottomStripCollapsed = true
                        }
                    }
                }
            }
    }

    @ViewBuilder
    private func teleportCardRow(_ card: TeleportCard) -> some View {
        let tint = teleportTint(for: card)
        Button {
            viewModel.handleTeleportAction(card)
        } label: {
            HStack(spacing: 12) {
                Image(systemName: card.icon)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(tint)
                    .frame(width: 38, height: 38)
                    .background(tint.opacity(0.14), in: RoundedRectangle(cornerRadius: 10, style: .continuous))

                VStack(alignment: .leading, spacing: 2) {
                    Text(card.title)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.primary)
                    Text(card.subtitle)
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Image(systemName: "arrow.up.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.tertiary)
            }
        }
        .buttonStyle(.plain)
        .transition(.opacity.combined(with: .move(edge: .bottom)))
    }

    // MARK: - Action card dispatch

    private func handleActionCardPrimary(_ card: ActionCard) {
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        switch card {
        case .getDirections(_, let address):
            if let encoded = address.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
               let url = URL(string: "maps://?daddr=\(encoded)") {
                UIApplication.shared.open(url)
            }
        case .reviewTasks:
            onOpenTasks?()
        case .checkEquipment:
            onOpenInventory?()
        case .focusTask(_, let taskId, _, _, _, _):
            onOpenTask?(taskId)
        case .nextTask(_, let taskId, _):
            if let taskId { onOpenTask?(taskId) }
            else { onOpenTasks?() }
        case .dayPreview:
            onOpenTasks?()
        case .allClear:
            break
        case .planWizardSearch:
            break
        }
    }

    private func teleportTint(for card: TeleportCard) -> Color {
        switch card.action {
        case .getDirections: return .orange
        case .openTask: return .blue
        case .openProject: return .green
        case .viewTools: return .purple
        case .none: return .blue
        }
    }

    // MARK: - Gestures

    private func expandDrag(travel: CGFloat) -> AnyGesture<DragGesture.Value> {
        AnyGesture(
            DragGesture(minimumDistance: 14, coordinateSpace: .local)
                .onChanged { value in
                    let dx = abs(value.translation.width)
                    let dy = abs(value.translation.height)
                    if !isDragging {
                        guard max(dx, dy) >= 14 else { return }
                        // Shallow angles (horizontal / diagonal) belong to the spine + zoom slider; only
                        // clearly vertical drags expand the sheet. Using `dx > dy` let 45° diagonals
                        // steal the gesture and fight UISlider / timeline, which also left `isDragging`
                        // stuck when the recognizer cancelled.
                        let angleFromHorizontal = atan2(Double(dy), Double(dx))
                        if angleFromHorizontal < .pi / 4 + 0.12 { return }
                        isDragging = true
                        dragAnchor = expansionProgress
                    }
                    let t = max(140, travel * 0.85)
                    expansionProgress = min(1, max(0, dragAnchor - value.translation.height / t))
                }
                .onEnded { value in
                    let wasDragging = isDragging
                    isDragging = false
                    guard wasDragging else { return }
                    let vy = value.predictedEndTranslation.height - value.translation.height
                    snapExpansion(open: expansionProgress > 0.38 || vy < -520)
                }
        )
    }

    private func collapseDrag(travel: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 12, coordinateSpace: .local)
            .onChanged { value in
                if !isDragging {
                    isDragging = true
                    dragAnchor = expansionProgress
                }
                let t = max(140, travel * 0.85)
                expansionProgress = min(1, max(0, dragAnchor - value.translation.height / t))
            }
            .onEnded { value in
                isDragging = false
                let d = value.translation.height
                let predicted = value.predictedEndTranslation.height
                snapExpansion(open: !(d > 72 || predicted > 130))
            }
    }

    private func snapExpansion(open: Bool) {
        withAnimation(.spring(response: 0.45, dampingFraction: 0.86)) {
            expansionProgress = open ? 1 : 0
        }
        if open && !viewModel.isChatExpanded { viewModel.expandChat() }
        if !open && viewModel.isChatExpanded { viewModel.collapseChat() }
    }
}

// MARK: - Orb plan **Chat** segment: task thread

private struct OrbExpandedTaskChatView: View {
    let task: Obj
    @ObservedObject var orbViewModel: OrbViewModel

    var body: some View {
        TaskChatFullScreenView(
            task: task.asTaskDetailed(),
            viewModel: orbViewModel.taskChatDetailVM,
            showsNavigationChrome: false,
            usesParentBottomComposer: true
        )
        .environmentObject(ProfileContextStore.shared)
        .onAppear {
            orbViewModel.orbTaskChatFocusedTask = task
            Task { await orbViewModel.taskChatDetailVM.loadTaskData(for: task.asTaskDetailed()) }
        }
        .onChange(of: task.id) { _, _ in
            orbViewModel.taskChatDetailVM.clearStagingComposer()
            orbViewModel.orbTaskChatFocusedTask = task
            Task { await orbViewModel.taskChatDetailVM.loadTaskData(for: task.asTaskDetailed()) }
        }
    }
}

// MARK: - Plan empty swipe

/// Captures vertical swipes when the expanded Plan pane has no task pager (nothing scheduled in range).
struct PlanEmptyScheduleSwipeSurface: View {
    var onSwipeNext: () -> Void
    var onSwipePrevious: () -> Void

    private let swipeCommitThreshold: CGFloat = 40
    private let swipeRecognitionDistance: CGFloat = 10

    var body: some View {
        Color.clear
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: swipeRecognitionDistance, coordinateSpace: .local)
                    .onEnded { value in
                        let dx = abs(value.translation.width)
                        let dy = value.translation.height
                        let predictedDY = value.predictedEndTranslation.height
                        let dominantDY = abs(predictedDY) > abs(dy) ? predictedDY : dy
                        guard abs(dominantDY) >= abs(dx), abs(dominantDY) >= swipeCommitThreshold else { return }
                        if dominantDY < 0 {
                            onSwipeNext()
                        } else {
                            onSwipePrevious()
                        }
                    }
            )
    }
}

// MARK: - Helpers

private func smoothstep(_ t: CGFloat) -> CGFloat {
    guard t.isFinite else { return 0 }
    let x = min(1, max(0, t))
    return x * x * (3 - 2 * x)
}

/// SwiftUI rejects `.frame` dimensions that are negative or non-finite; `max(0, x)` does not fix NaN.
private func nonNegativeFinite(_ x: CGFloat) -> CGFloat {
    guard x.isFinite else { return 0 }
    return Swift.max(0, x)
}

extension Color {
    fileprivate var gradient: LinearGradient {
        LinearGradient(colors: [self, self.opacity(0.82)], startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

// MARK: - Previews

#Preview("Collapsed") {
    OrbContainerView(viewModel: OrbViewModel(user: previewUser), user: previewUser, onShowMap: {})
        .frame(height: 520)
        .background(Color(.systemGroupedBackground))
        .environmentObject(ScratchpadStore())
        .environmentObject(HomeMapKitBridge())
        .environmentObject(TasksViewPresenter())
        .environmentObject(InventoryViewPresenter())
        .environmentObject(TaskWorkSessionStore.shared)
        .environmentObject(ScanDeepLinkCoordinator())
        .environmentObject(PlanCreateSpineNavBridge())
}

#Preview("Expanded") {
    let vm = OrbViewModel(user: previewUser)
    OrbContainerView(viewModel: vm, user: previewUser, onShowMap: {})
        .frame(height: 560)
        .background(Color(.systemGroupedBackground))
        .environmentObject(ScratchpadStore())
        .environmentObject(HomeMapKitBridge())
        .onAppear {
            vm.expandChat()
        }
        .environmentObject(TasksViewPresenter())
        .environmentObject(InventoryViewPresenter())
        .environmentObject(TaskWorkSessionStore.shared)
        .environmentObject(ScanDeepLinkCoordinator())
        .environmentObject(PlanCreateSpineNavBridge())
}

private let previewUser = User(
    id: UUID(),
    email: "user@example.com",
    firstName: "John",
    lastName: "Doe",
    role: .user
)
