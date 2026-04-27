import SwiftUI

/// Full-bleed clipboard under home chrome; data stays on device.
struct HomeScratchpadView: View {
    @ObservedObject var store: ScratchpadStore
    /// Top inset so content clears the orb row (back / title / pages) painted above this layer.
    var topChromeInset: CGFloat = 56
    /// Space below the scroll content so the last lines clear the floating query bar **and** the keyboard.
    var scrollBottomInset: CGFloat = 120
    /// When `true` (e.g. shared note, viewer), editing controls are disabled.
    var isReadOnly: Bool = false
    /// Subtle status under the page chrome: sync state or read-only.
    var syncStatusText: String? = nil
    var onConvertLineToTask: (ScratchpadLine) -> Void = { _ in }
    var onFocusedLineChange: (UUID?) -> Void = { _ in }
    @Binding var jumpFocusTo: UUID?

    /// Tracked from `UITextView` callbacks — must be `@State`, not `@FocusState` (no `.focused()` binding).
    @State private var focusedLineId: UUID?
    @Environment(\.colorScheme) private var colorScheme

    private let rowSpacing: CGFloat = 8
    /// Shared width so checkboxes, bullets, dashes, and numbers share one vertical gutter; text lines up.
    private let listMarkerColumnWidth: CGFloat = 32
    /// Slim chevron column to the left of the list marker, only painted when a row has children.
    private let collapseGutterWidth: CGFloat = 18
    /// Optical alignment with the 17pt body in `ClipboardLineTextEditor` (cap height vs glyph bounds).
    private let listGlyphVerticalNudge: CGFloat = 2

    private var pageSelection: Binding<Int> {
        Binding(
            get: { store.activePageIndex },
            set: { newValue in
                guard store.pages.indices.contains(newValue) else { return }
                store.selectPage(at: newValue)
            }
        )
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            clipboardBackground
            VStack(alignment: .leading, spacing: 0) {
                if let syncStatusText, !syncStatusText.isEmpty {
                    Text(syncStatusText)
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(.tertiary)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .padding(.horizontal, 20)
                        .padding(.bottom, 2)
                }
                TabView(selection: pageSelection) {
                    ForEach(Array(store.pages.enumerated()), id: \.element.id) { idx, _ in
                        pageEditor(pageIndex: idx)
                            .tag(idx)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
            }
            .padding(.top, topChromeInset + 4)
        }
        .onChange(of: focusedLineId) { _, id in
            onFocusedLineChange(id)
        }
        .onChange(of: jumpFocusTo) { _, id in
            guard let id else { return }
            focusedLineId = id
            jumpFocusTo = nil
        }
        .onChange(of: store.activePageIndex) { _, _ in
            jumpFocusTo = store.lines.first?.id
        }
    }

    private func pageEditor(pageIndex: Int) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    VStack(alignment: .leading, spacing: rowSpacing) {
                        ForEach(store.visibleLines(forPageIndex: pageIndex)) { line in
                            scratchRow(line: line, pageIndex: pageIndex)
                                .id(line.id)
                        }
                    }
                    addLineControl(pageIndex: pageIndex)
                        .id("clipboard-add-line-\(pageIndex)")
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, scrollBottomInset)
            }
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: store.lines.count) { _, _ in
                guard pageIndex == store.activePageIndex, focusedLineId != nil else { return }
                scrollFocusedLineIntoView(proxy: proxy, pageIndex: pageIndex, animated: true)
            }
            .onChange(of: focusedLineId) { _, _ in
                scrollFocusedLineIntoView(proxy: proxy, pageIndex: pageIndex, animated: true)
            }
            .onChange(of: scrollBottomInset) { _, _ in
                DispatchQueue.main.async {
                    scrollFocusedLineIntoView(proxy: proxy, pageIndex: pageIndex, animated: true)
                }
            }
        }
    }

    private func scrollFocusedLineIntoView(proxy: ScrollViewProxy, pageIndex: Int, animated: Bool) {
        guard pageIndex == store.activePageIndex, let id = focusedLineId else { return }
        if animated {
            withAnimation(.easeOut(duration: 0.22)) {
                proxy.scrollTo(id, anchor: .bottom)
            }
        } else {
            var transaction = Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) {
                proxy.scrollTo(id, anchor: .bottom)
            }
        }
    }

    private func addLineControl(pageIndex: Int) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Divider()
            Button {
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                let lastId = store.lines(forPageIndex: pageIndex).last?.id
                let style = store.lines(forPageIndex: pageIndex).last?.listStyle ?? .bullet
                let id = store.appendLine(afterId: lastId, listStyle: style, pageIndex: pageIndex)
                jumpFocusTo = id
            } label: {
                Label("Add line", systemImage: "plus.circle.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.accentColor)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(.vertical, 4)
            .disabled(isReadOnly)
            .accessibilityHint("Inserts a new line below on this page, matching the last line’s list style")
        }
        .padding(.top, rowSpacing)
    }

    private var clipboardBackground: some View {
        Color(.systemBackground)
            .ignoresSafeArea()
    }

    @ViewBuilder
    private func scratchRow(line: ScratchpadLine, pageIndex: Int) -> some View {
        if line.listStyle == .divider {
            dividerRow(line: line, pageIndex: pageIndex)
        } else {
            editableRow(line: line, pageIndex: pageIndex)
        }
    }

    @ViewBuilder
    private func dividerRow(line: ScratchpadLine, pageIndex: Int) -> some View {
        HStack {
            Rectangle()
                .fill(Color.secondary.opacity(0.35))
                .frame(height: 1)
        }
        .padding(.vertical, 12)
        .padding(.leading, CGFloat(line.depth) * 18)
        .contentShape(Rectangle())
        .contextMenu {
            lineContextMenuButtons(line: line, pageIndex: pageIndex)
        }
        .accessibilityLabel("Divider")
    }

    @ViewBuilder
    private func editableRow(line: ScratchpadLine, pageIndex: Int) -> some View {
        let bind = Binding<String>(
            get: { store.lines(forPageIndex: pageIndex).first(where: { $0.id == line.id })?.text ?? "" },
            set: { store.updateText(id: line.id, text: $0, pageIndex: pageIndex) }
        )
        let liveText = bind.wrappedValue
        let showSlashPalette = !isReadOnly
            && focusedLineId == line.id
            && liveText.trimmingCharacters(in: .whitespaces) == "/"
        let fullLines = store.lines(forPageIndex: pageIndex)
        let fullIdx = fullLines.firstIndex(where: { $0.id == line.id }) ?? 0
        let canCollapse = ScratchpadLine.hasChildren(lines: fullLines, lineIndex: fullIdx)
        let placeholder = placeholderText(for: line.listStyle)

        HStack(alignment: .top, spacing: 6) {
            collapseChevron(line: line, canCollapse: canCollapse, pageIndex: pageIndex)
                .frame(width: collapseGutterWidth, alignment: .center)

            if line.listStyle == .plain || line.listStyle.isHeading {
                Color.clear
                    .frame(minWidth: 0, maxWidth: 0, minHeight: 36, alignment: .top)
                    .contentShape(Rectangle())
            } else {
                lineLeadingGlyph(line: line, lineIndex: fullIdx, pageIndex: pageIndex)
                    .frame(minWidth: listMarkerColumnWidth, maxWidth: listMarkerColumnWidth, minHeight: 36, alignment: .top)
                    .contentShape(Rectangle())
                    .contextMenu {
                        lineContextMenuButtons(line: line, pageIndex: pageIndex)
                    }
            }

            VStack(alignment: .leading, spacing: 0) {
                ZStack(alignment: .topLeading) {
                    ClipboardLineTextEditor(
                        text: bind,
                        isFocused: focusedLineId == line.id,
                        isEditable: !isReadOnly,
                        primaryTextColor: editorPrimaryColor(for: line.listStyle),
                        secondaryTextColor: .secondaryLabel,
                        useSecondaryStyle: line.listStyle == .todo && line.isDone,
                        listStyle: line.listStyle,
                        onDeleteWhenEmpty: {
                            deleteEmptyLine(lineId: line.id, pageIndex: pageIndex)
                        },
                        onTextChange: { _ in },
                        onMultilinePaste: { segments in
                            applyMultilinePaste(segments: segments, startingLineId: line.id, pageIndex: pageIndex)
                        },
                        onReturnPressed: { prefix, suffix in
                            store.updateText(id: line.id, text: prefix, pageIndex: pageIndex)
                            let newId = store.appendLine(
                                afterId: line.id,
                                listStyle: nextLineStyleAfterReturn(line.listStyle),
                                text: suffix,
                                pageIndex: pageIndex
                            )
                            jumpFocusTo = newId
                            UIImpactFeedbackGenerator(style: .light).impactOccurred()
                        },
                        onEditingBegan: {
                            DispatchQueue.main.async {
                                focusedLineId = line.id
                            }
                        },
                        onEditingEnded: {
                            DispatchQueue.main.async {
                                if focusedLineId == line.id {
                                    focusedLineId = nil
                                }
                            }
                        }
                    )
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityLabel(line.listStyle.accessibilityLabel)

                    if bind.wrappedValue.isEmpty, focusedLineId != line.id {
                        Text(placeholder)
                            .font(placeholderFont(for: line.listStyle))
                            .foregroundStyle(.tertiary)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .modifier(LineStyleDecorationModifier(style: line.listStyle))

                if showSlashPalette {
                    slashCommandPalette(lineId: line.id, pageIndex: pageIndex)
                        .padding(.top, 8)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
            }
        }
        .padding(.vertical, line.listStyle.isHeading ? 8 : 5)
        .padding(.leading, CGFloat(line.depth) * 18)
        .contentShape(Rectangle())
        .contextMenu {
            if line.listStyle.isHeading {
                lineContextMenuButtons(line: line, pageIndex: pageIndex)
            }
        }
        .animation(.easeOut(duration: 0.18), value: showSlashPalette)
    }

    @ViewBuilder
    private func collapseChevron(line: ScratchpadLine, canCollapse: Bool, pageIndex: Int) -> some View {
        if canCollapse {
            Button {
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                store.toggleCollapsed(id: line.id, pageIndex: pageIndex)
            } label: {
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .rotationEffect(.degrees(line.isCollapsed ? 0 : 90))
                    .frame(width: collapseGutterWidth, height: 36, alignment: .center)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(isReadOnly)
            .accessibilityLabel(line.isCollapsed ? "Expand group" : "Collapse group")
        } else {
            Color.clear
                .frame(width: collapseGutterWidth, height: 36)
        }
    }

    private func editorPrimaryColor(for style: ScratchpadListStyle) -> UIColor {
        switch style {
        case .quote: return .secondaryLabel
        case .code: return .label
        default: return .label
        }
    }

    private func placeholderText(for style: ScratchpadListStyle) -> String {
        switch style {
        case .heading1: return "Heading 1"
        case .heading2: return "Heading 2"
        case .heading3: return "Heading 3"
        case .quote: return "Quote"
        case .code: return "Code"
        default: return "Write…"
        }
    }

    private func placeholderFont(for style: ScratchpadListStyle) -> Font {
        switch style {
        case .heading1: return .system(size: 28, weight: .bold)
        case .heading2: return .system(size: 22, weight: .semibold)
        case .heading3: return .system(size: 18, weight: .semibold)
        case .quote: return Font.system(size: 17).italic()
        case .code: return .system(size: 15, design: .monospaced)
        default: return .system(size: 17, weight: .regular)
        }
    }

    /// What style the row created by Return inherits — keep list rows but treat
    /// headings/dividers/quotes/code as "one-shot" so the next row drops back to body.
    private func nextLineStyleAfterReturn(_ style: ScratchpadListStyle) -> ScratchpadListStyle {
        switch style {
        case .heading1, .heading2, .heading3, .divider, .quote, .code: return .plain
        default: return style
        }
    }

    @ViewBuilder
    private func lineLeadingGlyph(line: ScratchpadLine, lineIndex: Int, pageIndex: Int) -> some View {
        let lines = store.lines(forPageIndex: pageIndex)
        switch line.listStyle {
        case .todo:
            Button {
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                store.toggleDone(id: line.id, pageIndex: pageIndex)
            } label: {
                Image(systemName: line.isDone ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 17, weight: .regular))
                    .foregroundStyle(line.isDone ? Color.accentColor : .secondary)
                    .offset(y: listGlyphVerticalNudge)
                    .frame(maxWidth: .infinity, minHeight: 36, alignment: .top)
            }
            .buttonStyle(.plain)
            .disabled(isReadOnly)
        case .bullet:
            Text("•")
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(.secondary.opacity(0.85))
                .offset(y: listGlyphVerticalNudge)
                .frame(maxWidth: .infinity, alignment: .center)
        case .dash:
            Text("–")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(.secondary.opacity(0.85))
                .offset(y: listGlyphVerticalNudge)
                .frame(maxWidth: .infinity, alignment: .center)
        case .numbered:
            let n = ScratchpadLine.numberedOrdinal(lines: lines, lineIndex: lineIndex)
            Text("\(n).")
                .font(.system(size: 17, weight: .medium))
                .monospacedDigit()
                .foregroundStyle(.secondary.opacity(0.9))
                .offset(y: listGlyphVerticalNudge)
                .frame(maxWidth: .infinity, alignment: .trailing)
        case .plain, .heading1, .heading2, .heading3, .quote, .code, .divider:
            EmptyView()
        }
    }

    @ViewBuilder
    private func lineContextMenuButtons(line: ScratchpadLine, pageIndex: Int) -> some View {
        if !isReadOnly {
            Button {
                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                onConvertLineToTask(line)
            } label: {
                Label("Convert to action", systemImage: "checkmark.circle")
            }

            if line.listStyle == .todo {
                Button {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    store.toggleDone(id: line.id, pageIndex: pageIndex)
                } label: {
                    Label(
                        line.isDone ? "Mark as not done" : "Mark as done",
                        systemImage: line.isDone ? "circle" : "checkmark.circle.fill"
                    )
                }
            }

            Divider()

            Menu("Format") {
                Menu("Heading") {
                    Button {
                        store.setLineListStyle(id: line.id, style: .heading1, pageIndex: pageIndex)
                    } label: {
                        Label("Heading 1", systemImage: "textformat.size.larger")
                    }
                    Button {
                        store.setLineListStyle(id: line.id, style: .heading2, pageIndex: pageIndex)
                    } label: {
                        Label("Heading 2", systemImage: "textformat.size")
                    }
                    Button {
                        store.setLineListStyle(id: line.id, style: .heading3, pageIndex: pageIndex)
                    } label: {
                        Label("Heading 3", systemImage: "textformat.size.smaller")
                    }
                }
                Menu("List style") {
                    Button {
                        store.setLineListStyle(id: line.id, style: .bullet, pageIndex: pageIndex)
                    } label: {
                        Label("Bullet", systemImage: "list.bullet")
                    }
                    Button {
                        store.setLineListStyle(id: line.id, style: .numbered, pageIndex: pageIndex)
                    } label: {
                        Label("Numbered", systemImage: "list.number")
                    }
                    Button {
                        store.setLineListStyle(id: line.id, style: .dash, pageIndex: pageIndex)
                    } label: {
                        Label("Dash", systemImage: "minus")
                    }
                    Button {
                        store.setLineListStyle(id: line.id, style: .plain, pageIndex: pageIndex)
                    } label: {
                        Label("Body", systemImage: "paragraph")
                    }
                    Button {
                        store.setLineListStyle(id: line.id, style: .todo, pageIndex: pageIndex)
                    } label: {
                        Label("To-do", systemImage: "checklist")
                    }
                }
                Menu("Block") {
                    Button {
                        store.setLineListStyle(id: line.id, style: .quote, pageIndex: pageIndex)
                    } label: {
                        Label("Quote", systemImage: "quote.opening")
                    }
                    Button {
                        store.setLineListStyle(id: line.id, style: .code, pageIndex: pageIndex)
                    } label: {
                        Label("Code", systemImage: "chevron.left.forwardslash.chevron.right")
                    }
                    Button {
                        store.setLineListStyle(id: line.id, style: .divider, pageIndex: pageIndex)
                    } label: {
                        Label("Divider", systemImage: "minus")
                    }
                }
                if ScratchpadLine.hasChildren(lines: store.lines(forPageIndex: pageIndex), lineIndex: store.lineIndex(id: line.id, pageIndex: pageIndex) ?? 0) {
                    Button {
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                        store.toggleCollapsed(id: line.id, pageIndex: pageIndex)
                    } label: {
                        Label(
                            line.isCollapsed ? "Expand group" : "Collapse group",
                            systemImage: line.isCollapsed ? "chevron.down" : "chevron.right"
                        )
                    }
                }

                if line.depth < ScratchpadLine.maxDepth {
                    Button {
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                        store.indentLine(id: line.id, pageIndex: pageIndex)
                    } label: {
                        Label("Indent", systemImage: "increase.indent")
                    }
                }
                if line.depth > 0 {
                    Button {
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                        store.outdentLine(id: line.id, pageIndex: pageIndex)
                    } label: {
                        Label("Outdent", systemImage: "decrease.indent")
                    }
                }

                let linesForMove = store.lines(forPageIndex: pageIndex)
                if linesForMove.count > 1,
                   let rowIdx = linesForMove.firstIndex(where: { $0.id == line.id }) {
                    if rowIdx > 0 {
                        Button {
                            UIImpactFeedbackGenerator(style: .light).impactOccurred()
                            store.moveLineUp(id: line.id, pageIndex: pageIndex)
                        } label: {
                            Label("Move up", systemImage: "arrow.up")
                        }
                    }
                    if rowIdx < linesForMove.count - 1 {
                        Button {
                            UIImpactFeedbackGenerator(style: .light).impactOccurred()
                            store.moveLineDown(id: line.id, pageIndex: pageIndex)
                        } label: {
                            Label("Move down", systemImage: "arrow.down")
                        }
                    }
                }
            }

            Button {
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                let newId = store.appendLine(afterId: line.id, listStyle: line.listStyle, pageIndex: pageIndex)
                jumpFocusTo = newId
            } label: {
                Label("New line below", systemImage: "text.badge.plus")
            }

            Divider()

            Button(role: .destructive) {
                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                store.removeLine(id: line.id, pageIndex: pageIndex)
                if focusedLineId == line.id {
                    focusedLineId = store.lines(forPageIndex: pageIndex).last?.id
                }
            } label: {
                Label("Delete", systemImage: "trash")
            }
        }
    }

    /// Pasted text with several lines becomes several clipboard rows (Return alone still wraps inside the row).
    private func applyMultilinePaste(segments: [String], startingLineId: UUID, pageIndex: Int) {
        guard segments.count > 1 else { return }
        let lines = store.lines(forPageIndex: pageIndex)
        let style = lines.first(where: { $0.id == startingLineId })?.listStyle ?? .bullet
        store.updateText(id: startingLineId, text: segments[0], pageIndex: pageIndex)
        var afterId = startingLineId
        for segment in segments.dropFirst() {
            afterId = store.appendLine(afterId: afterId, listStyle: style, text: segment, pageIndex: pageIndex)
        }
        jumpFocusTo = afterId
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    private func deleteEmptyLine(lineId: UUID, pageIndex: Int) {
        let lines = store.lines(forPageIndex: pageIndex)
        guard lines.count > 1 else {
            UIImpactFeedbackGenerator(style: .rigid).impactOccurred()
            return
        }
        guard let idx = lines.firstIndex(where: { $0.id == lineId }) else { return }
        store.removeLine(id: lineId, pageIndex: pageIndex)
        let after = store.lines(forPageIndex: pageIndex)
        let focusIndex = max(0, idx - 1)
        if after.indices.contains(focusIndex) {
            jumpFocusTo = after[focusIndex].id
        }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    private func slashCommandPalette(lineId: UUID, pageIndex: Int) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                slashPaletteRow(title: "Start a plan (task from line)", systemImage: "checkmark.circle") {
                    if let line = store.lines(forPageIndex: pageIndex).first(where: { $0.id == lineId }) {
                        onConvertLineToTask(line)
                    }
                    store.updateText(id: lineId, text: "", pageIndex: pageIndex)
                }
                slashSectionDivider(title: "Headings")
                slashPaletteRow(title: "Heading 1", systemImage: "textformat.size.larger") {
                    store.setLineListStyle(id: lineId, style: .heading1, pageIndex: pageIndex)
                    store.updateText(id: lineId, text: "", pageIndex: pageIndex)
                }
                Divider().padding(.leading, 44)
                slashPaletteRow(title: "Heading 2", systemImage: "textformat.size") {
                    store.setLineListStyle(id: lineId, style: .heading2, pageIndex: pageIndex)
                    store.updateText(id: lineId, text: "", pageIndex: pageIndex)
                }
                Divider().padding(.leading, 44)
                slashPaletteRow(title: "Heading 3", systemImage: "textformat.size.smaller") {
                    store.setLineListStyle(id: lineId, style: .heading3, pageIndex: pageIndex)
                    store.updateText(id: lineId, text: "", pageIndex: pageIndex)
                }
                slashSectionDivider(title: "Lists")
                slashPaletteRow(title: "To-do", systemImage: "checklist") {
                    store.setLineListStyle(id: lineId, style: .todo, pageIndex: pageIndex)
                    store.updateText(id: lineId, text: "", pageIndex: pageIndex)
                }
                Divider().padding(.leading, 44)
                slashPaletteRow(title: "Bullet", systemImage: "list.bullet") {
                    store.setLineListStyle(id: lineId, style: .bullet, pageIndex: pageIndex)
                    store.updateText(id: lineId, text: "", pageIndex: pageIndex)
                }
                Divider().padding(.leading, 44)
                slashPaletteRow(title: "Numbered", systemImage: "list.number") {
                    store.setLineListStyle(id: lineId, style: .numbered, pageIndex: pageIndex)
                    store.updateText(id: lineId, text: "", pageIndex: pageIndex)
                }
                Divider().padding(.leading, 44)
                slashPaletteRow(title: "Dash", systemImage: "minus") {
                    store.setLineListStyle(id: lineId, style: .dash, pageIndex: pageIndex)
                    store.updateText(id: lineId, text: "", pageIndex: pageIndex)
                }
                slashSectionDivider(title: "Blocks")
                slashPaletteRow(title: "Body", systemImage: "paragraph") {
                    store.setLineListStyle(id: lineId, style: .plain, pageIndex: pageIndex)
                    store.updateText(id: lineId, text: "", pageIndex: pageIndex)
                }
                Divider().padding(.leading, 44)
                slashPaletteRow(title: "Quote", systemImage: "quote.opening") {
                    store.setLineListStyle(id: lineId, style: .quote, pageIndex: pageIndex)
                    store.updateText(id: lineId, text: "", pageIndex: pageIndex)
                }
                Divider().padding(.leading, 44)
                slashPaletteRow(title: "Code", systemImage: "chevron.left.forwardslash.chevron.right") {
                    store.setLineListStyle(id: lineId, style: .code, pageIndex: pageIndex)
                    store.updateText(id: lineId, text: "", pageIndex: pageIndex)
                }
                Divider().padding(.leading, 44)
                slashPaletteRow(title: "Divider", systemImage: "minus") {
                    store.setLineListStyle(id: lineId, style: .divider, pageIndex: pageIndex)
                    store.updateText(id: lineId, text: "", pageIndex: pageIndex)
                    let newId = store.appendLine(afterId: lineId, listStyle: .plain, pageIndex: pageIndex)
                    jumpFocusTo = newId
                }
                slashSectionDivider(title: "Structure")
                slashPaletteRow(title: "Indent", systemImage: "increase.indent") {
                    store.indentLine(id: lineId, pageIndex: pageIndex)
                    store.updateText(id: lineId, text: "", pageIndex: pageIndex)
                }
                Divider().padding(.leading, 44)
                slashPaletteRow(title: "Outdent", systemImage: "decrease.indent") {
                    store.outdentLine(id: lineId, pageIndex: pageIndex)
                    store.updateText(id: lineId, text: "", pageIndex: pageIndex)
                }
                Divider().padding(.leading, 44)
                slashPaletteRow(title: "New line below", systemImage: "text.badge.plus") {
                    let style = store.lines(forPageIndex: pageIndex).first(where: { $0.id == lineId })?.listStyle ?? .bullet
                    store.updateText(id: lineId, text: "", pageIndex: pageIndex)
                    let newId = store.appendLine(afterId: lineId, listStyle: style, pageIndex: pageIndex)
                    jumpFocusTo = newId
                }
            }
            .padding(.vertical, 4)
        }
        .frame(maxHeight: 320)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Color.primary.opacity(colorScheme == .dark ? 0.12 : 0.08), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.12), radius: 10, x: 0, y: 6)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Slash commands")
    }

    @ViewBuilder
    private func slashSectionDivider(title: String) -> some View {
        HStack(spacing: 8) {
            Text(title)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.tertiary)
                .textCase(.uppercase)
            Rectangle()
                .fill(Color.secondary.opacity(0.18))
                .frame(height: 1)
        }
        .padding(.horizontal, 12)
        .padding(.top, 8)
        .padding(.bottom, 4)
    }

    private func slashPaletteRow(
        title: String,
        systemImage: String,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            action()
        } label: {
            HStack(spacing: 10) {
                Image(systemName: systemImage)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(.secondary)
                    .frame(width: 22, alignment: .center)
                Text(title)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.primary)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// Paints the left-bar (quote) and rounded background (code) decorations.
/// Kept as a `ViewModifier` so the editor itself stays a clean text-only surface.
private struct LineStyleDecorationModifier: ViewModifier {
    let style: ScratchpadListStyle

    func body(content: Content) -> some View {
        switch style {
        case .quote:
            content
                .padding(.leading, 10)
                .overlay(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                        .fill(Color.secondary.opacity(0.5))
                        .frame(width: 3)
                        .padding(.vertical, 2)
                }
        case .code:
            content
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(Color.secondary.opacity(0.12))
                )
        default:
            content
        }
    }
}
