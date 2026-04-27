import Foundation
import SwiftUI
import UIKit

/// Multiline line editor with reliable **empty backspace** (delete line) for the clipboard.
final class ClipboardLineUITextView: UITextView {
    var onDeleteWhenEmpty: (() -> Void)?

    override func didMoveToSuperview() {
        super.didMoveToSuperview()
        relaxAncestorScrollViewTouches()
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        relaxAncestorScrollViewTouches()
    }

    /// SwiftUI’s `ScrollView` uses `UIScrollView` ancestors; `delaysContentTouches = false` makes
    /// text selection feel snappier. Do **not** set `canCancelContentTouches = false` on ancestors —
    /// that blocks the scroll view from taking over drags that start on `UITextView`, so the page won’t scroll.
    private func relaxAncestorScrollViewTouches() {
        var v: UIView? = superview
        var seen = Set<ObjectIdentifier>()
        while let cur = v {
            if let scroll = cur as? UIScrollView, scroll !== self {
                let id = ObjectIdentifier(scroll)
                guard !seen.contains(id) else {
                    v = cur.superview
                    continue
                }
                seen.insert(id)
                scroll.delaysContentTouches = false
            }
            v = cur.superview
        }
    }

    override func deleteBackward() {
        if (text ?? "").isEmpty {
            onDeleteWhenEmpty?()
            return
        }
        super.deleteBackward()
    }

    override var intrinsicContentSize: CGSize {
        let targetWidth = bounds.width > 1
            ? bounds.width
            : (superview?.bounds.width ?? UIScreen.main.bounds.width) - 72
        let h = sizeThatFits(CGSize(width: max(1, targetWidth), height: .greatestFiniteMagnitude)).height
        return CGSize(width: UIView.noIntrinsicMetric, height: max(24, h))
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        invalidateIntrinsicContentSize()
    }
}

struct ClipboardLineTextEditor: UIViewRepresentable {
    @Binding var text: String
    var isFocused: Bool
    /// When `false`, the line is read-only (shared note, viewer).
    var isEditable: Bool = true
    var primaryTextColor: UIColor
    var secondaryTextColor: UIColor
    var useSecondaryStyle: Bool
    /// Drives font, weight, and monospacing per `ScratchpadListStyle` (headings/quote/code).
    var listStyle: ScratchpadListStyle = .bullet
    var onDeleteWhenEmpty: () -> Void
    var onTextChange: (String) -> Void
    /// When the user pastes multiple lines, delivers split segments so the parent can create one row per line.
    var onMultilinePaste: ([String]) -> Void
    /// Return key: text before the cursor, text after the cursor (moved to the new row).
    var onReturnPressed: (String, String) -> Void
    var onEditingBegan: () -> Void
    var onEditingEnded: () -> Void

    private var resolvedFont: UIFont {
        switch listStyle {
        case .heading1:
            return UIFont.systemFont(ofSize: 28, weight: .bold)
        case .heading2:
            return UIFont.systemFont(ofSize: 22, weight: .semibold)
        case .heading3:
            return UIFont.systemFont(ofSize: 18, weight: .semibold)
        case .quote:
            return UIFont.italicSystemFont(ofSize: 17)
        case .code:
            return UIFont.monospacedSystemFont(ofSize: 15, weight: .regular)
        default:
            return UIFont.systemFont(ofSize: 17, weight: .regular)
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIView(context: Context) -> ClipboardLineUITextView {
        let tv = ClipboardLineUITextView()
        tv.delegate = context.coordinator
        tv.backgroundColor = .clear
        tv.font = resolvedFont
        tv.adjustsFontForContentSizeCategory = true
        tv.isScrollEnabled = false
        tv.isSelectable = true
        tv.isEditable = isEditable
        /// Helps drag-selection inside a parent `ScrollView` feel responsive.
        tv.delaysContentTouches = false
        tv.canCancelContentTouches = true
        tv.textContainer.lineFragmentPadding = 0
        /// Pull first line up slightly so it lines up with list glyphs (SwiftUI `Text`/SF Symbols sit tighter to the top).
        tv.textContainerInset = UIEdgeInsets(top: -1, left: 0, bottom: 0, right: 0)
        tv.textContainer.widthTracksTextView = true
        tv.textContainer.lineBreakMode = .byWordWrapping
        tv.keyboardDismissMode = .interactive
        tv.autocorrectionType = .yes
        tv.autocapitalizationType = .sentences
        tv.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        tv.setContentHuggingPriority(.defaultLow, for: .horizontal)
        tv.textColor = useSecondaryStyle ? secondaryTextColor : primaryTextColor
        tv.text = text
        return tv
    }

    func updateUIView(_ uiView: ClipboardLineUITextView, context: Context) {
        context.coordinator.parent = self
        let color = useSecondaryStyle ? secondaryTextColor : primaryTextColor
        if uiView.textColor != color {
            uiView.textColor = color
        }
        let nextFont = resolvedFont
        if uiView.font != nextFont {
            uiView.font = nextFont
            uiView.invalidateIntrinsicContentSize()
        }
        // Only re-write `uiView.text` when the binding genuinely diverges from what the
        // text view shows. Replays ("user just typed -> binding caught up") are a no-op,
        // and external updates (live poll, structurise) preserve the caret + marked text
        // so autocorrect / IME / fast typists don't get yanked back to the start of the line.
        if uiView.text != text {
            if uiView.isFirstResponder, uiView.markedTextRange == nil {
                let oldRange = uiView.selectedRange
                uiView.text = text
                let len = (uiView.text as NSString).length
                let safeLoc = max(0, min(oldRange.location, len))
                uiView.selectedRange = NSRange(location: safeLoc, length: 0)
            } else if !uiView.isFirstResponder {
                uiView.text = text
            }
            // If the user has marked text in flight (autocorrect / IME composition),
            // skip the rewrite entirely — touching `text` cancels the composition and
            // is the classic cause of "characters drop while typing".
        }
        uiView.isSelectable = true
        uiView.isEditable = isEditable
        uiView.onDeleteWhenEmpty = { [weak uiView] in
            guard uiView != nil else { return }
            context.coordinator.parent.onDeleteWhenEmpty()
        }
        if isEditable, isFocused, !uiView.isFirstResponder {
            // Re-check on the next runloop in case `isFocused` flipped before the closure ran;
            // chasing a stale focus value caused other rows to grab the keyboard mid-type.
            let coordinator = context.coordinator
            DispatchQueue.main.async { [weak uiView] in
                guard let uiView, !uiView.isFirstResponder, coordinator.parent.isFocused else { return }
                uiView.becomeFirstResponder()
            }
        } else if !isEditable, uiView.isFirstResponder {
            uiView.resignFirstResponder()
        }
    }

    final class Coordinator: NSObject, UITextViewDelegate {
        var parent: ClipboardLineTextEditor

        init(_ parent: ClipboardLineTextEditor) {
            self.parent = parent
        }

        /// Physical Return / Enter only (not part of a larger paste).
        private static func isReturnKeyInsertion(_ replacement: String) -> Bool {
            replacement == "\n" || replacement == "\r\n" || replacement == "\r"
        }

        func textView(_ textView: UITextView, shouldChangeTextIn range: NSRange, replacementText text: String) -> Bool {
            if !parent.isEditable { return false }
            if Self.isReturnKeyInsertion(text) {
                let current = textView.text ?? ""
                let ns = current as NSString
                let prefix = ns.substring(to: range.location)
                let suffix = ns.substring(from: range.location + range.length)
                parent.onReturnPressed(prefix, suffix)
                textView.text = prefix
                textView.invalidateIntrinsicContentSize()
                return false
            }
            guard text.contains(where: { $0.isNewline }) else {
                return true
            }

            let current = textView.text ?? ""
            let combined = (current as NSString).replacingCharacters(in: range, with: text)
            let segments = combined.components(separatedBy: .newlines)
            guard segments.count > 1 else {
                return true
            }

            parent.onMultilinePaste(segments)
            textView.text = segments[0]
            textView.invalidateIntrinsicContentSize()
            return false
        }

        func textViewDidBeginEditing(_ textView: UITextView) {
            parent.onEditingBegan()
        }

        func textViewDidEndEditing(_ textView: UITextView) {
            parent.onEditingEnded()
        }

        func textViewDidChange(_ textView: UITextView) {
            let next = textView.text ?? ""
            if parent.text != next {
                parent.text = next
            }
            parent.onTextChange(next)
            textView.invalidateIntrinsicContentSize()
        }
    }
}
