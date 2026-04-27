import SwiftUI
import UIKit

/// Capsule field that runs **search** (global object search) or **assist** (orb / AI) depending on mode.
/// In assist mode the field grows vertically for long inputs (matching the task-thread composer style).
struct QueryBar: View {
    @Environment(\.colorScheme) private var colorScheme

    @Binding var isSearchMode: Bool
    @Binding var text: String
    let isTextFieldFocused: FocusState<Bool>.Binding

    var onSubmitSearch: (_ initialQuery: String?) -> Void
    var onSubmitAssist: () -> Void
    /// Assist mode only: first focus on **Ask AI** opens the v2 in-orb assistant pane.
    var onAssistFieldFocused: (() -> Void)? = nil
    /// Overrides the default placeholder (e.g. "Tell me what to change…" when a proposal is awaiting tweaks).
    var placeholderOverride: String? = nil
    /// Called whenever the bar's rendered height changes (used by HomeView to push content up).
    var onHeightChange: ((CGFloat) -> Void)? = nil
    /// Photos staged in the input bar before sending (assist mode only).
    var pendingPhotos: [UIImage] = []
    var onRemovePendingPhoto: ((Int) -> Void)? = nil

    /// Tracks live bar height so corner radius can morph from pill → rounded-rect as the field grows.
    @State private var measuredHeight: CGFloat = 56

    private let compactHeight: CGFloat = 56
    private let compactCorner: CGFloat = 28
    private let expandedCorner: CGFloat = 22

    private var cornerRadius: CGFloat {
        guard measuredHeight > compactHeight else { return compactCorner }
        let progress = min(1, (measuredHeight - compactHeight) / 40)
        return compactCorner - progress * (compactCorner - expandedCorner)
    }

    private var trimmedQuery: String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var canSendAssist: Bool {
        !trimmedQuery.isEmpty || !pendingPhotos.isEmpty
    }

    /// Assist mode: show send as soon as there is text or photos are staged.
    private var showsAssistSendControl: Bool {
        !isSearchMode && canSendAssist
    }

    private var modeToggleIconName: String {
        isSearchMode ? "magnifyingglass" : "sparkles"
    }

    private var fieldPlaceholder: String {
        if isSearchMode { return "Search" }
        if let placeholderOverride, !placeholderOverride.isEmpty { return placeholderOverride }
        return "Tell Fezer what to do"
    }

    /// Align placeholder/single-line text centered; switch to top once the user has typed a newline.
    private var fieldFrameAlignment: Alignment {
        text.contains("\n")
            ? Alignment(horizontal: .leading, vertical: .top)
            : Alignment(horizontal: .leading, vertical: .center)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if !isSearchMode, !pendingPhotos.isEmpty {
                pendingPhotoStrip
            }
            HStack(alignment: isSearchMode ? .center : .bottom, spacing: 10) {
                if isSearchMode {
                    searchTextField
                } else {
                    assistTextField
                }

                if showsAssistSendControl {
                    assistSendButton
                } else {
                    searchAssistModeToggleButton
                }
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 4)
            .frame(minHeight: compactHeight)
        }
        .fixedSize(horizontal: false, vertical: true)
        .background(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        )
        .overlay(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .strokeBorder(Color.primary.opacity(colorScheme == .dark ? 0.18 : 0.10), lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .shadow(color: .black.opacity(colorScheme == .dark ? 0.35 : 0.12), radius: 6, x: 0, y: 4)
        .overlay {
            GeometryReader { g in
                Color.clear
                    .allowsHitTesting(false)
                    .onAppear {
                        measuredHeight = g.size.height
                        onHeightChange?(g.size.height)
                    }
                    .onChange(of: g.size.height) { _, h in
                        measuredHeight = h
                        onHeightChange?(h)
                    }
            }
        }
        .animation(.spring(response: 0.42, dampingFraction: 0.86), value: measuredHeight)
        .onChange(of: isSearchMode) { _, _ in measuredHeight = compactHeight }
    }

    private var searchTextField: some View {
        TextField(fieldPlaceholder, text: $text)
            .font(.system(size: 16, weight: .medium))
            .padding(.leading, 18)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .focused(isTextFieldFocused)
            .submitLabel(.search)
            .onSubmit {
                let trimmed = trimmedQuery
                onSubmitSearch(trimmed.isEmpty ? nil : trimmed)
            }
    }

    private var assistTextField: some View {
        TextField(fieldPlaceholder, text: $text, axis: .vertical)
            .font(.system(size: 16, weight: .medium))
            .padding(.leading, 18)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .focused(isTextFieldFocused)
            .onChange(of: isTextFieldFocused.wrappedValue) { _, focused in
                guard focused, let onAssistFieldFocused else { return }
                onAssistFieldFocused()
            }
            .submitLabel(.return)
            .lineLimit(1...14)
            .frame(minHeight: 48, maxHeight: 148, alignment: fieldFrameAlignment)
            .clipped()
            .onSubmit {
                guard canSendAssist else { return }
                onSubmitAssist()
            }
    }

    private var pendingPhotoStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(pendingPhotos.indices, id: \.self) { idx in
                    ZStack(alignment: .topTrailing) {
                        Image(uiImage: pendingPhotos[idx])
                            .resizable()
                            .scaledToFill()
                            .frame(width: 56, height: 56)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .clipped()
                        Button {
                            UIImpactFeedbackGenerator(style: .light).impactOccurred()
                            onRemovePendingPhoto?(idx)
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 18))
                                .symbolRenderingMode(.palette)
                                .foregroundStyle(.white, Color.black.opacity(0.55))
                        }
                        .buttonStyle(.plain)
                        .padding(2)
                        .offset(x: 4, y: -4)
                        .accessibilityLabel("Remove photo")
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 10)
            .padding(.bottom, 6)
        }
        .frame(height: 78)
    }

    /// Send control occupying the same trailing slot as the search/AI switcher (44×44, circle).
    private var assistSendButton: some View {
        Button {
            guard canSendAssist else { return }
            onSubmitAssist()
        } label: {
            Image(systemName: "arrow.up.circle.fill")
                .font(.system(size: 30))
                .symbolRenderingMode(.palette)
                .foregroundStyle(
                    canSendAssist ? Color.white : Color.secondary.opacity(0.45),
                    canSendAssist ? Color.accentColor : Color.secondary.opacity(0.25)
                )
                .frame(width: 44, height: 44)
        }
        .buttonStyle(.plain)
        .disabled(!canSendAssist)
        .accessibilityLabel("Send message")
    }

    // MARK: - Search / assist toggle (`OrbPalette` — matches orb body + aura)

    /// Core fill like `OrbView`’s `coreColors` (void / light), before the mode wash.
    private var modeToggleOrbBodyFill: LinearGradient {
        if colorScheme == .dark {
            LinearGradient(
                colors: [OrbPalette.voidTop, OrbPalette.voidMid, OrbPalette.voidDeep],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        } else {
            LinearGradient(
                colors: [OrbPalette.lightTop, OrbPalette.lightMid, OrbPalette.lightBottom],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }

    /// Search: **blue** accent — `pulse` + `mind` (matches orb’s cyan / sapphire side).
    private var modeToggleSearchWash: LinearGradient {
        let a = colorScheme == .dark ? 0.34 : 0.40
        let b = colorScheme == .dark ? 0.18 : 0.24
        return LinearGradient(
            stops: [
                .init(color: OrbPalette.pulse.opacity(a), location: 0),
                .init(color: OrbPalette.mind.opacity(b * 0.9), location: 0.5),
                .init(color: OrbPalette.mind.opacity(b * 0.5), location: 1)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    /// Assist: **purple** accent — `focus` (matches orb’s violet side).
    private var modeToggleAssistWash: LinearGradient {
        let a = colorScheme == .dark ? 0.32 : 0.36
        let b = colorScheme == .dark ? 0.14 : 0.18
        return LinearGradient(
            stops: [
                .init(color: OrbPalette.mind.opacity(b), location: 0),
                .init(color: OrbPalette.mind.opacity(b * 0.55), location: 0.38),
                .init(color: OrbPalette.focus.opacity(a * 0.65), location: 0.68),
                .init(color: OrbPalette.focus.opacity(a), location: 1)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    private static let assistAccentDeep = Color(red: 0.50, green: 0.36, blue: 0.97)

    private static var assistModeIconGradient: LinearGradient {
        LinearGradient(
            stops: [
                .init(color: OrbPalette.mind, location: 0),
                .init(color: OrbPalette.mind, location: 0.18),
                .init(color: OrbPalette.focus, location: 0.5),
                .init(color: assistAccentDeep, location: 1)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    private static var searchModeIconGradient: LinearGradient {
        LinearGradient(
            stops: [
                .init(color: OrbPalette.pulse, location: 0),
                .init(color: OrbPalette.mind, location: 0.48),
                .init(color: OrbPalette.mind, location: 0.88),
                .init(color: OrbPalette.focus.opacity(0.78), location: 1)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    /// Quiet, monochrome mode toggle. The previous build painted a heavy purple/blue gradient
    /// orb that read like a flagship AI feature competing with the input field. The toggle is
    /// utility chrome — it should disappear into the bar until needed.
    private var searchAssistModeToggleButton: some View {
        Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            isSearchMode.toggle()
        } label: {
            Image(systemName: modeToggleIconName)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(.secondary)
                .frame(width: 44, height: 44)
                .background {
                    Circle().fill(Color(.tertiarySystemFill))
                }
                .padding(2)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isSearchMode ? "Switch to assist" : "Switch to search")
    }
}

// MARK: - Orb plan task thread (staged attachments + scrollable text)

/// Home floating bar when the orb shows **task chat**: thumbnails sit above the field (ChatGPT-style staging); send uploads attachments + comment together.
///
/// **Compact** state matches `QueryBar` exactly (56pt capsule, same paddings) with a permanent send control like assist mode.
/// **Expanded** uses a fixed-corner rounded rectangle so growth is vertical with straight sides (not a tall pill).
struct TaskThreadComposerBar: View {
    @Environment(\.colorScheme) private var colorScheme

    @Binding var text: String
    let isTextFieldFocused: FocusState<Bool>.Binding
    @ObservedObject var viewModel: TaskDetailViewModel

    var onSubmitAssist: () -> Void

    private var trimmed: String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var canSend: Bool {
        !trimmed.isEmpty || !viewModel.attachments.isEmpty
    }

    private let expandedCorner: CGFloat = 22
    private let compactCorner: CGFloat = 28
    private let compactHeight: CGFloat = 56
    private let thumbSize: CGFloat = 56

    private var expanded: Bool {
        !viewModel.attachments.isEmpty
    }

    /// Interpolates corner radius from pill (28) toward rounded rect (22) as height grows beyond compact.
    private var cornerRadius: CGFloat {
        let h = viewModel.taskThreadComposerBarMeasuredHeight
        guard h > compactHeight else { return compactCorner }
        let progress = min(1, (h - compactHeight) / 40)
        return compactCorner - progress * (compactCorner - expandedCorner)
    }

    private var borderOpacity: CGFloat { colorScheme == .dark ? 0.18 : 0.10 }

    var body: some View {
        composerStack
            .background { composerFill }
            .overlay { composerStroke }
            .shadow(color: .black.opacity(colorScheme == .dark ? 0.35 : 0.12), radius: 6, x: 0, y: 4)
            .animation(.spring(response: 0.42, dampingFraction: 0.86), value: viewModel.taskThreadComposerBarMeasuredHeight)
            /// Overlay (not background): `GeometryReader` in background can claim flexible height and stretch the whole bar in an `HStack`.
            .overlay { composerHeightReporter }
    }

    private var composerStack: some View {
        VStack(alignment: .leading, spacing: 10) {
            if expanded {
                attachmentStrip
            }
            inputRow
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        /// Match `QueryBar` / blue `FAB` (56×56): compact thread with no attachment strip must read as a full 56pt capsule; still grows for multiline text.
        .frame(minHeight: expanded ? nil : compactHeight)
        /// Without this, a vertical `TextField` often expands to fill height offered by the home bottom row (~screen), not its content.
        .fixedSize(horizontal: false, vertical: true)
        /// Mask text/glyphs to the same shape as fill+stroke so nothing paints into the chat above.
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }

    private var attachmentStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(viewModel.attachments) { att in
                    stagedAttachmentThumbnail(att) {
                        viewModel.removeStagingAttachment(id: att.id)
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 10)
            .padding(.bottom, 2)
        }
        .frame(height: thumbSize + 22)
    }

    /// With no send control, center vertically so the pill matches the 56×56 FAB; with send + multiline, pin send to the bottom like iMessage.
    private var inputRowUsesBottomAlignment: Bool {
        canSend || isTextFieldFocused.wrappedValue || viewModel.isSubmittingComment
    }

    /// Row content height: `inputRow` is `minHeight` 56 with 4pt vertical padding → 48pt for the field.
    private let messageFieldMinHeight: CGFloat = 48

    /// Placeholder + single-line text stay vertically centered; after a newline, align to top so multiline scroll feels natural.
    private var messageFieldFrameAlignment: Alignment {
        text.contains("\n")
            ? Alignment(horizontal: .leading, vertical: .top)
            : Alignment(horizontal: .leading, vertical: .center)
    }

    private var inputRow: some View {
        HStack(alignment: inputRowUsesBottomAlignment ? .bottom : .center, spacing: 8) {
            // `fixedSize(vertical:)` on a vertical-axis `TextField` breaks internal scrolling and lets glyphs paint outside `maxHeight`.
            TextField("Message", text: $text, axis: .vertical)
                .font(.system(size: 15))
                .padding(.leading, 18)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .focused(isTextFieldFocused)
                .submitLabel(.return)
                .lineLimit(1...14)
                .frame(minHeight: messageFieldMinHeight, maxHeight: 148, alignment: messageFieldFrameAlignment)
                .clipped()

            if canSend || isTextFieldFocused.wrappedValue || viewModel.isSubmittingComment {
                taskThreadSendButton
            }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 4)
        .frame(
            minHeight: 56,
            alignment: inputRowUsesBottomAlignment
                ? .bottomLeading
                : Alignment(horizontal: .leading, vertical: .center)
        )
    }

    private var composerFill: some View {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .fill(Color(.secondarySystemGroupedBackground))
    }

    private var composerStroke: some View {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .strokeBorder(Color.primary.opacity(borderOpacity), lineWidth: 1)
    }

    private var composerHeightReporter: some View {
        GeometryReader { g in
            Color.clear
                .allowsHitTesting(false)
                .onAppear { viewModel.reportTaskThreadComposerBarHeight(g.size.height) }
                .onChange(of: g.size.height) { _, h in
                    viewModel.reportTaskThreadComposerBarHeight(h)
                }
        }
    }

    /// Same control as `QueryBar` assist send — always visible for task thread.
    @ViewBuilder
    private var taskThreadSendButton: some View {
        if viewModel.isSubmittingComment {
            ProgressView()
                .controlSize(.regular)
                .tint(Color.accentColor)
                .frame(width: 44, height: 44)
                .accessibilityLabel("Sending")
        } else {
            Button {
                guard canSend else { return }
                onSubmitAssist()
            } label: {
                Image(systemName: "arrow.up.circle.fill")
                    .font(.system(size: 30))
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(
                        canSend
                            ? Color.white
                            : Color.secondary.opacity(0.45),
                        canSend
                            ? Color.accentColor
                            : Color.secondary.opacity(0.25)
                    )
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .disabled(!canSend)
            .accessibilityLabel("Send message")
        }
    }

    private func stagedAttachmentThumbnail(_ att: TaskDetailViewModel.NewAttachment, onRemove: @escaping () -> Void) -> some View {
        ZStack(alignment: .topTrailing) {
            Group {
                if isLikelyImage(att.fileType), let ui = UIImage(data: att.data) {
                    Image(uiImage: ui)
                        .resizable()
                        .scaledToFill()
                } else {
                    VStack(spacing: 4) {
                        Image(systemName: "doc.fill")
                            .font(.system(size: 22))
                            .foregroundStyle(.secondary)
                        Text(att.fileName)
                            .font(.system(size: 9, weight: .medium))
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                            .multilineTextAlignment(.center)
                    }
                    .padding(4)
                    .frame(width: thumbSize, height: thumbSize)
                }
            }
            .frame(width: thumbSize, height: thumbSize)
            .clipped()
            .background(Color(.tertiarySystemFill))
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

            Button {
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                onRemove()
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 18))
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(.white, Color.black.opacity(0.55))
            }
            .buttonStyle(.plain)
            .padding(4)
            .offset(x: 4, y: -4)
            .accessibilityLabel("Remove attachment")
        }
    }

    private func isLikelyImage(_ mime: String) -> Bool {
        let m = mime.lowercased()
        if m.hasPrefix("image/") { return true }
        return m.contains("jpeg") || m.contains("png") || m.contains("heic") || m.contains("gif") || m.contains("webp")
    }
}
