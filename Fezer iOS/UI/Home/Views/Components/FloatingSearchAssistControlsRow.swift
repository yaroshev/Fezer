import SwiftUI

/// Floating **search / assist** capsule + primary **FAB** (or **profile** on home), shared by home and map (no full-width bar background).
/// On **home**, pass `homeProfileWorkspaceBinding` + `onHomeProfileTap` (tap = personal profile or company page when a company workspace is active; long-press = workspace picker) instead of the FAB when the field is not focused; while focused, the FAB keeps keyboard dismiss / assist attach behavior.
/// On **map**, pass `mapFabMenuExpanded` so the FAB dismisses the keyboard, toggles the map action menu, and shows the correct icon/label.
struct FloatingSearchAssistControlsRow: View {
    @EnvironmentObject private var profileStore: ProfileContextStore
    @Environment(\.companyMembersFABBridge) private var companyMembersFABBridge

    @Binding var isSearchMode: Bool
    @Binding var query: String
    var isQueryFieldFocused: FocusState<Bool>.Binding
    /// Used when `orbTaskThreadMode` is true (orb task chat composer).
    @ObservedObject var taskThreadComposer: TaskDetailViewModel
    /// When bound (map screen), FAB reflects expanded map actions menu instead of “add tab”.
    var mapFabMenuExpanded: Binding<Bool>? = nil
    /// When `mapFabMenuExpanded` is the clipboard menu (not map), adjusts accessibility labels.
    var scratchpadFabMenu: Bool = false
    /// Clipboard: **tap** creates a new page (see `ScratchpadPlusFABTrailing`). Long-press opens `mapFabMenuExpanded`.
    var onScratchpadPlusNewPage: (() -> Void)? = nil
    /// When bound (project details from map), FAB toggles the project mode radial menu; shows “x” while open.
    var projectModeMenuExpanded: Binding<Bool>? = nil
    /// Hide the FAB (e.g. Pages mode) while keeping the query bar.
    var hideProjectFAB: Bool = false
    /// When set from `MapScreen`, long-press on the FAB runs the same blueprint quick-switcher as the in-canvas FAB.
    var projectQuickLayerChrome: ProjectDetailsMapChromeBridge? = nil
    /// Orb plan **Chat** task thread: home bar sends task comments (`QueryBar` task-thread styling).
    var orbTaskThreadMode: Bool = false

    var onSubmitSearch: (String?) -> Void
    var onSubmitAssist: () -> Void
    var onAssistFieldFocused: (() -> Void)? = nil
    var onFABAction: () -> Void
    /// Forwarded to `QueryBar`: overrides the default assist placeholder (used when a proposal is in Tweak mode).
    var assistPlaceholderOverride: String? = nil
    /// When set together with `onHomeProfileTap`, home uses a profile control instead of the FAB while the query field is unfocused.
    var homeProfileWorkspaceBinding: Binding<Bool>? = nil
    var onHomeProfileTap: (() -> Void)? = nil
    /// Called when `QueryBar` height changes so the parent can adjust bottom clearance.
    var onBarHeightChange: ((CGFloat) -> Void)? = nil
    /// Attachment bubble actions — when all three are provided, the FAB in attach mode shows a `Menu` instead of the sheet.
    var onFABAttachPhoto: (() -> Void)? = nil
    var onFABAttachCamera: (() -> Void)? = nil
    var onFABAttachFile: (() -> Void)? = nil
    /// Pending photos staged in the assist composer (from OrbViewModel).
    var assistPendingPhotos: [UIImage] = []
    var onRemoveAssistPendingPhoto: ((Int) -> Void)? = nil

    private var usesHomeProfileTrailing: Bool {
        homeProfileWorkspaceBinding != nil && onHomeProfileTap != nil && !orbTaskThreadMode
    }

    /// True when a FAB tap should open an attachment picker (photo/camera/file).
    private var isAttachMode: Bool {
        (!isSearchMode && isQueryFieldFocused.wrappedValue) || orbTaskThreadMode
    }

    /// All three attach callbacks are wired — show a `Menu` bubble instead of the system action sheet.
    private var canShowAttachBubble: Bool {
        isAttachMode && onFABAttachPhoto != nil && onFABAttachCamera != nil && onFABAttachFile != nil
    }

    /// Clipboard FAB handles its own **×** while the action menu is open; keep it whenever the query field isn’t eating the FAB for keyboard/attach.
    private var usesScratchpadPlusTrailing: Bool {
        scratchpadFabMenu
            && !orbTaskThreadMode
            && !isQueryFieldFocused.wrappedValue
            && onScratchpadPlusNewPage != nil
            && mapFabMenuExpanded != nil
    }

    /// “X” / dimmed FAB only when dismissing keyboard (search field), map menus, or project tools — not when composing an AI message.
    private var fabShowsDismissStyle: Bool {
        (isSearchMode && isQueryFieldFocused.wrappedValue)
            || (mapFabMenuExpanded?.wrappedValue ?? false)
            || (projectModeMenuExpanded?.wrappedValue ?? false)
    }

    private var fabAccessibilityLabel: String {
        if isSearchMode && isQueryFieldFocused.wrappedValue { return "Dismiss keyboard" }
        if !isSearchMode && isQueryFieldFocused.wrappedValue { return orbTaskThreadMode ? "Add attachment" : "Add to message" }
        if mapFabMenuExpanded?.wrappedValue == true { return "Close menu" }
        if projectModeMenuExpanded?.wrappedValue == true { return "Close project tools" }
        if projectModeMenuExpanded != nil { return "Project tools" }
        if mapFabMenuExpanded != nil {
            if usesScratchpadPlusTrailing { return "New page" }
            return scratchpadFabMenu ? "Clipboard actions" : "Map actions"
        }
        return orbTaskThreadMode ? "Add attachment" : "Add tab"
    }

    var body: some View {
        HStack(alignment: .bottom, spacing: 12) {
            Group {
                if orbTaskThreadMode {
                    TaskThreadComposerBar(
                        text: $query,
                        isTextFieldFocused: isQueryFieldFocused,
                        viewModel: taskThreadComposer,
                        onSubmitAssist: onSubmitAssist
                    )
                } else {
                    QueryBar(
                        isSearchMode: $isSearchMode,
                        text: $query,
                        isTextFieldFocused: isQueryFieldFocused,
                        onSubmitSearch: onSubmitSearch,
                        onSubmitAssist: onSubmitAssist,
                        onAssistFieldFocused: onAssistFieldFocused,
                        placeholderOverride: assistPlaceholderOverride,
                        onHeightChange: onBarHeightChange,
                        pendingPhotos: assistPendingPhotos,
                        onRemovePendingPhoto: onRemoveAssistPendingPhoto
                    )
                }
            }
            /// Without `minWidth: 0`, the field’s intrinsic width can win on narrow phones and shove the 56pt trailing control off-screen.
            .frame(minWidth: 0, maxWidth: .infinity)
            .layoutPriority(1)

            Group {
                if let bridge = companyMembersFABBridge,
                   !orbTaskThreadMode,
                   !isQueryFieldFocused.wrappedValue
                {
                    CompanyDirectoryPlusFABTrailing(bridge: bridge)
                        .frame(width: 56, height: 56)
                } else if usesHomeProfileTrailing, !isQueryFieldFocused.wrappedValue,
                          let ws = homeProfileWorkspaceBinding, let onProfile = onHomeProfileTap
                {
                    ProfilePicker(
                        isWorkspaceOverlayPresented: ws,
                        profileStore: profileStore,
                        onProfileTap: onProfile,
                        avatarSize: 52
                    )
                    .frame(width: 56, height: 56)
                } else if usesScratchpadPlusTrailing,
                          let menuBinding = mapFabMenuExpanded,
                          let onNewPage = onScratchpadPlusNewPage
                {
                    ScratchpadPlusFABTrailing(menuExpanded: menuBinding, onNewPage: onNewPage)
                        .frame(width: 56, height: 56)
                        .projectDetailsQuickLayerFABIfMapProjectContext(projectQuickLayerChrome, hideProjectFAB: hideProjectFAB)
                } else if canShowAttachBubble {
                    Menu {
                        Button {
                            UIImpactFeedbackGenerator(style: .light).impactOccurred()
                            onFABAttachPhoto?()
                        } label: {
                            Label("Photo Library", systemImage: "photo")
                        }
                        Button {
                            UIImpactFeedbackGenerator(style: .light).impactOccurred()
                            onFABAttachCamera?()
                        } label: {
                            Label("Camera", systemImage: "camera")
                        }
                        Button {
                            UIImpactFeedbackGenerator(style: .light).impactOccurred()
                            onFABAttachFile?()
                        } label: {
                            Label("File", systemImage: "doc")
                        }
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(Color.white)
                            .frame(width: 56, height: 56)
                            .background(Color.blue)
                            .clipShape(Circle())
                            .shadow(color: .black.opacity(0.12), radius: 6, x: 0, y: 4)
                    }
                    .menuOrder(.fixed)
                    .accessibilityLabel("Add attachment")
                    .projectDetailsQuickLayerFABIfMapProjectContext(projectQuickLayerChrome, hideProjectFAB: hideProjectFAB)
                } else {
                    FAB(
                        systemImage: fabShowsDismissStyle ? "xmark" : "plus",
                        accessibilityLabel: fabAccessibilityLabel,
                        usesProminentStyle: !fabShowsDismissStyle,
                        action: onFABAction
                    )
                    .projectDetailsQuickLayerFABIfMapProjectContext(projectQuickLayerChrome, hideProjectFAB: hideProjectFAB)
                }
            }
            .opacity(hideProjectFAB ? 0 : 1)
            .allowsHitTesting(!hideProjectFAB)
        }
    }
}

/// Replaces the home profile avatar while on the embedded company directory; forwards tap/long-press to `CompanyMembersFABBridge`.
private struct CompanyDirectoryPlusFABTrailing: View {
    @ObservedObject var bridge: CompanyMembersFABBridge

    @State private var isPlusPressed = false
    @State private var didPressHaptic = false

    var body: some View {
        Image(systemName: "plus")
            .font(.system(size: 22, weight: .bold))
            .foregroundColor(.white)
            .frame(width: 56, height: 56)
            .background(Color.blue)
            .clipShape(Circle())
            .shadow(color: Color.black.opacity(0.2), radius: 10, x: 0, y: 6)
            .scaleEffect(isPlusPressed ? 0.92 : 1)
            .animation(.snappy(duration: 0.18), value: isPlusPressed)
            .contentShape(Circle())
            .onTapGesture {
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                bridge.sendPlusTap()
            }
            .onLongPressGesture(
                minimumDuration: 0.35,
                maximumDistance: 80,
                pressing: { pressing in
                    isPlusPressed = pressing
                    if pressing, !didPressHaptic {
                        didPressHaptic = true
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    }
                    if !pressing { didPressHaptic = false }
                },
                perform: {
                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                    bridge.sendPlusLongPress()
                }
            )
            .accessibilityElement()
            .accessibilityAddTraits(.isButton)
            .accessibilityLabel("Add")
            .accessibilityHint("Tap to add. Hold for more options.")
    }
}
