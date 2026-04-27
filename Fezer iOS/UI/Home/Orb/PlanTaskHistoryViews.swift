import SwiftUI

// MARK: - What / Where full-screen (same Plan body replacement + transition as Who)

struct PlanExpandedWhatView: View {
    let task: Obj
    var onClose: () -> Void

    var body: some View {
        PlanExpandedTaskContextShell(
            title: "What's Involved",
            onClose: onClose
        ) {
            PlanExpandedTaskContextRows(rows: Self.buildRows(task))
        }
    }

    private static func buildRows(_ task: Obj) -> [(String, String)] {
        var rows: [(String, String)] = []
        if let mat = task.materialsNeeded, !mat.isEmpty {
            rows.append(("Materials", mat))
        }
        if rows.isEmpty {
            rows.append(("Materials", "–"))
        }
        return rows
    }
}

struct PlanExpandedWhereView: View {
    let task: Obj
    var onClose: () -> Void

    var body: some View {
        PlanExpandedTaskContextShell(
            title: "Where",
            onClose: onClose
        ) {
            PlanExpandedTaskContextRows(rows: Self.buildRows(task))
        }
    }

    private static func buildRows(_ task: Obj) -> [(String, String)] {
        var rows: [(String, String)] = []
        if let path = task.locationPath, !path.isEmpty {
            rows.append(("Location", path))
        } else if let name = task.locationName, !name.isEmpty {
            rows.append(("Location", name))
        }
        if let code = task.locationCode, !code.isEmpty {
            rows.append(("Code", code))
        }
        if let locType = task.locationTypeName, !locType.isEmpty {
            rows.append(("Type", locType))
        }
        if rows.isEmpty {
            rows.append(("Location", "–"))
        }
        return rows
    }
}

private struct PlanExpandedTaskContextShell<Content: View>: View {
    let title: String
    var onClose: () -> Void
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Button {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    onClose()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "chevron.down")
                            .font(.system(size: 14, weight: .semibold))
                        Text("Action Plan")
                            .font(.system(size: 15, weight: .semibold))
                    }
                    .foregroundStyle(.blue)
                }
                .buttonStyle(.plain)
                Spacer()
                Text(title)
                    .font(.system(size: 17, weight: .bold))
                Spacer()
                Color.clear.frame(width: 64, height: 1)
            }
            .padding(.horizontal, 4)
            .padding(.bottom, 10)

            Divider().opacity(0.35)

            ScrollView(showsIndicators: false) {
                content()
                    .padding(.top, 16)
                    .padding(.bottom, 28)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}

private struct PlanExpandedTaskContextRows: View {
    let rows: [(String, String)]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                HStack(alignment: .top, spacing: 8) {
                    Text(row.0)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 64, alignment: .leading)
                    Text(row.1)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 4)
    }
}

// MARK: - Merged rows (status + immediate comment → one event)

enum PlanHistoryDisplayItem: Identifiable, Hashable {
    case single(Evt)
    /// Chronological order: status event first, then the comment that followed within the merge window.
    case mergedStatusAndComment(status: Evt, comment: Evt)

    var id: UUID {
        switch self {
        case .single(let e): return e.id
        case .mergedStatusAndComment(let s, _): return s.id
        }
    }

    /// Use for ordering and the “when” line (latest instant in the group).
    var sortDate: Date {
        switch self {
        case .single(let e): return e.occurredAt
        case .mergedStatusAndComment(let s, let c): return max(s.occurredAt, c.occurredAt)
        }
    }

    /// Drives icon / accent (status change, not the trailing comment bubble).
    var leadingEvent: Evt {
        switch self {
        case .single(let e): return e
        case .mergedStatusAndComment(let s, _): return s
        }
    }

    /// Where to read optional photo attachment preview.
    var photoEvent: Evt {
        switch self {
        case .single(let e): return e
        case .mergedStatusAndComment(_, let c): return c
        }
    }

    /// Chronological list, merging a status change with the **next** comment by the same actor when it is quick and non-empty.
    static func merged(from events: [Evt]) -> [PlanHistoryDisplayItem] {
        let sorted = events.sorted { $0.occurredAt < $1.occurredAt }
        var out: [PlanHistoryDisplayItem] = []
        var i = 0
        while i < sorted.count {
            if i + 1 < sorted.count,
               TaskAction.fromEventType(sorted[i].type) == .statusChanged,
               TaskAction.fromEventType(sorted[i + 1].type) == .comment,
               let aid = sorted[i].actorId, aid == sorted[i + 1].actorId,
               !sorted[i + 1].isWorkSessionStartComment {
                let commentText = sorted[i + 1].content?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                let gap = sorted[i + 1].occurredAt.timeIntervalSince(sorted[i].occurredAt)
                if !commentText.isEmpty, gap >= 0, gap <= 180 {
                    out.append(.mergedStatusAndComment(status: sorted[i], comment: sorted[i + 1]))
                    i += 2
                    continue
                }
            }
            out.append(.single(sorted[i]))
            i += 1
        }
        return out
    }
}

// MARK: - Formatting

private enum PlanTaskHistoryFormatting {
    /// Human-readable duration from fractional hours (e.g. 3.66 h → "3h 40m", 0.31 h → "19m").
    static func durationLabel(decimalHours: Double) -> String {
        guard decimalHours > 0 else { return "0m" }
        let totalMinutes = max(1, Int((decimalHours * 60.0).rounded()))
        let h = totalMinutes / 60
        let m = totalMinutes % 60
        if h > 0, m > 0 { return "\(h)h \(m)m" }
        if h > 0 { return "\(h)h" }
        return "\(m)m"
    }
}

// MARK: - Copy (who · what · when — primary line is the “what”, timestamps stay in the row)

private struct PlanWorkSessionEndDetail: Equatable {
    let durationLabel: String
    let what: String?
    let challenges: String?
    let markedComplete: Bool
    let freeformNotes: String?
}

private enum PlanTaskHistoryCopy {
    /// Structured “end session” row (hours_logged + work_session); nil for other events.
    static func workSessionEndDetail(for evt: Evt) -> PlanWorkSessionEndDetail? {
        guard TaskAction.fromEventType(evt.type) == .hoursLogged,
              evt.payload.string("update_type") == "work_session" else { return nil }
        let dur = PlanTaskHistoryFormatting.durationLabel(decimalHours: evt.hoursLoggedValue ?? 0)
        let raw = evt.content ?? ""
        let parts = parseWorkSessionSummary(raw)
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let freeform: String?
        if parts.whatIDid == nil, parts.challenges == nil, parts.taskComplete == nil, !trimmed.isEmpty {
            freeform = trimmed
        } else {
            freeform = nil
        }
        let ch = parts.challenges?.trimmingCharacters(in: .whitespacesAndNewlines)
        let chNorm = ch.flatMap { $0.isEmpty ? nil : $0 }
        let whatTrimmed = parts.whatIDid.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.flatMap { $0.isEmpty ? nil : $0 }
        return PlanWorkSessionEndDetail(
            durationLabel: dur,
            what: whatTrimmed,
            challenges: (chNorm == nil || chNorm == "None noted") ? nil : chNorm,
            markedComplete: parts.taskComplete == true,
            freeformNotes: freeform
        )
    }

    static func primaryLine(
        for item: PlanHistoryDisplayItem,
        nameForActor: (UUID?) -> String
    ) -> String {
        switch item {
        case .single(let evt):
            return primaryLine(for: evt, nameForActor: nameForActor)
        case .mergedStatusAndComment(let status, let comment):
            return mergedStatusCommentLine(status: status, comment: comment, nameForActor: nameForActor)
        }
    }

    private static func mergedStatusCommentLine(
        status: Evt,
        comment: Evt,
        nameForActor: (UUID?) -> String
    ) -> String {
        let name = nameForActor(status.actorId)
        let note = comment.content?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let oldS = status.oldValue.flatMap { resolveStatusLabel($0) }
        let newS = status.newValue.flatMap { resolveStatusLabel($0) }

        if status.payload.bool("completion_review_rejected") == true {
            return note.isEmpty
                ? "\(name) sent this task back to active work."
                : "\(name) sent this task back to active work and said: “\(note)”"
        }

        if let o = oldS, let n = newS {
            if isStartActive(from: o, to: n) {
                return note.isEmpty
                    ? "\(name) started this task."
                    : "\(name) started this task and said: “\(note)”"
            }
            if status.newValue == FezerTaskStatus.pendingCompletionReview.rawValue {
                return note.isEmpty
                    ? "\(name) submitted this task for the creator to confirm."
                    : "\(name) submitted this task for the creator to confirm and said: “\(note)”"
            }
            return note.isEmpty
                ? "\(name) changed the status from \(o) to \(n)."
                : "\(name) changed the status from \(o) to \(n) and said: “\(note)”"
        }

        return note.isEmpty
            ? "\(name) updated this task."
            : "\(name) updated this task and said: “\(note)”"
    }

    private static func isStartActive(from oldName: String, to newName: String) -> Bool {
        let activeNames: Set<String> = ["Active", FezerTaskStatus.active.displayName]
        let startNames: Set<String> = ["Upcoming", FezerTaskStatus.upcoming.displayName]
        return startNames.contains(oldName) && activeNames.contains(newName)
    }

    private static func resolveStatusLabel(_ raw: String) -> String {
        if let s = FezerTaskStatus(rawValue: raw) { return s.displayName }
        return FezerTaskStatus.fromLegacyStatus(raw).displayName
    }

    private static func primaryLine(for evt: Evt, nameForActor: (UUID?) -> String) -> String {
        let name = nameForActor(evt.actorId)
        switch TaskAction.fromEventType(evt.type) {
        case .created:
            return "\(name) created this task."
        case .statusChanged:
            if evt.payload.bool("completion_review_rejected") == true {
                return "\(name) sent this task back to active work."
            }
            let oldS = evt.oldValue.flatMap { resolveStatusLabel($0) }
            let newS = evt.newValue.flatMap { resolveStatusLabel($0) }
            if let o = oldS, let n = newS {
                if isStartActive(from: o, to: n) {
                    return "\(name) started this task."
                }
                if evt.newValue == FezerTaskStatus.pendingCompletionReview.rawValue {
                    return "\(name) submitted this task for the creator to confirm."
                }
                if evt.newValue == FezerTaskStatus.completed.rawValue {
                    return "\(name) marked this task completed."
                }
                return "\(name) changed the status from \(o) to \(n)."
            }
            return "\(name) changed the status of this task."
        case .assigned:
            if evt.payload.bool("unassigned") == true {
                return "\(name) removed the assignee."
            }
            if let uidStr = evt.payload.string("assigned_to"), let uid = UUID(uuidString: uidStr) {
                let assignee = nameForActor(uid)
                return "\(name) assigned \(assignee) to this task."
            }
            return "\(name) updated who is assigned."
        case .comment:
            if evt.isWorkSessionStartComment {
                let note = evt.content?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                return note.isEmpty
                    ? "\(name) started a timed work session on this task."
                    : "\(name) started a timed work session and said: “\(note)”"
            }
            let c = evt.content?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let photoPath = evt.photoUrl?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let hasPhoto = !photoPath.isEmpty
            if hasPhoto, c.isEmpty {
                return "\(name) added a photo."
            }
            if hasPhoto, !c.isEmpty {
                return "\(name) added a photo and wrote: “\(c)”"
            }
            return c.isEmpty ? "\(name) left a comment." : "\(name) said: “\(c)”"
        case .photo:
            return "\(name) added a photo."
        case .completed:
            return "\(name) marked this task completed."
        case .hoursLogged:
            return workSessionLine(evt: evt, actorName: name)
        case .updated:
            return "\(name) edited this task."
        }
    }

    private static func workSessionLine(evt: Evt, actorName: String) -> String {
        let h = evt.hoursLoggedValue ?? 0
        let dur = PlanTaskHistoryFormatting.durationLabel(decimalHours: h)
        guard evt.payload.string("update_type") == "work_session" else {
            if let c = evt.content?.trimmingCharacters(in: .whitespacesAndNewlines), !c.isEmpty {
                return "\(actorName) logged \(dur) and noted: “\(c)”"
            }
            return "\(actorName) logged \(dur) on this task."
        }
        let raw = evt.content ?? ""
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let parts = parseWorkSessionSummary(raw)
        if parts.whatIDid == nil, parts.challenges == nil, parts.taskComplete == nil, !trimmed.isEmpty {
            return "\(actorName) recorded \(dur) of work. Notes: \(trimmed)"
        }
        return "\(actorName) recorded \(dur) of work."
    }

    private struct WorkSessionParts {
        var whatIDid: String?
        var challenges: String?
        var taskComplete: Bool?
    }

    private static func parseWorkSessionSummary(_ raw: String) -> WorkSessionParts {
        var p = WorkSessionParts()
        for line in raw.split(separator: "\n", omittingEmptySubsequences: false).map(String.init) {
            let t = line.trimmingCharacters(in: .whitespaces)
            if t.hasPrefix("What I did:") {
                p.whatIDid = t.replacingOccurrences(of: "What I did:", with: "").trimmingCharacters(in: .whitespaces)
            } else if t.hasPrefix("Challenges:") {
                p.challenges = t.replacingOccurrences(of: "Challenges:", with: "").trimmingCharacters(in: .whitespaces)
            } else if t.hasPrefix("Task complete:") {
                let v = t.replacingOccurrences(of: "Task complete:", with: "").trimmingCharacters(in: .whitespaces).lowercased()
                p.taskComplete = (v == "yes")
            }
        }
        return p
    }
}

// MARK: - Event row (inline + expanded modes)

struct PlanTaskHistoryEventRow: View {
    let item: PlanHistoryDisplayItem
    let tint: Color
    var style: Style = .inline
    var nameForActor: (UUID?) -> String = { _ in "Someone" }

    enum Style {
        case inline
        case expanded
    }

    private var thumbSize: CGFloat { style == .inline ? 40 : 48 }

    private var leading: Evt { item.leadingEvent }
    private var photoEvt: Evt { item.photoEvent }

    private var primaryText: String {
        PlanTaskHistoryCopy.primaryLine(for: item, nameForActor: nameForActor)
    }

    private var workSessionEnd: PlanWorkSessionEndDetail? {
        switch item {
        case .single(let e):
            return PlanTaskHistoryCopy.workSessionEndDetail(for: e)
        case .mergedStatusAndComment:
            return nil
        }
    }

    private var narrativeSize: CGFloat { style == .inline ? 14 : 16 }
    private var metaSize: CGFloat { style == .inline ? 12 : 13 }

    var body: some View {
        let accent = leading.planTaskHistoryAccentColor
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 10) {
                leadingVisual(accent: accent)
                    .frame(width: thumbSize, height: thumbSize)

                VStack(alignment: .leading, spacing: 8) {
                    if let end = workSessionEnd {
                        workSessionEndNarrative(end: end, actorName: nameForActor(leading.actorId))
                    } else {
                        Text(primaryText)
                            .font(.system(size: narrativeSize, weight: .medium))
                            .foregroundStyle(.primary)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    HStack(spacing: 6) {
                        Text(relativeLabel(for: item.sortDate))
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.tertiary)
                        Text("·")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.tertiary.opacity(0.55))
                        Text(timestampShort(item.sortDate))
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.tertiary)
                    }
                }

                Spacer(minLength: 4)
            }

            /// Inline Plan stream: single tappable thumbnail; expanded layout may show a large strip.
            if photoEvt.shouldShowHistoryPhotoPreview, style == .expanded {
                PlanHistoryPhotoStrip(storagePath: photoEvt.photoUrl, cornerRadius: style == .inline ? 10 : 12)
                    .padding(.leading, thumbSize + 10)
                    .padding(.top, 10)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func workSessionEndNarrative(end: PlanWorkSessionEndDetail, actorName: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            (
                Text(actorName).fontWeight(.semibold)
                    + Text(" recorded ")
                    + Text(end.durationLabel).fontWeight(.semibold)
                    + Text(" of work")
            )
            .font(.system(size: narrativeSize, weight: .medium))
            .foregroundStyle(.primary)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)

            if let w = end.what {
                planStreamLabeledDetail(title: "What they did", text: w, fontSize: metaSize)
            }
            if let c = end.challenges {
                planStreamLabeledDetail(title: "Challenges", text: c, fontSize: metaSize)
            }
            if end.markedComplete {
                Text("Marked complete when ending this session.")
                    .font(.system(size: metaSize, weight: .medium))
                    .foregroundStyle(.secondary)
            }
            if let n = end.freeformNotes {
                Text(n)
                    .font(.system(size: metaSize, weight: .regular))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func planStreamLabeledDetail(title: String, text: String, fontSize: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title.uppercased())
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.tertiary)
                .tracking(0.4)
            Text(text)
                .font(.system(size: fontSize, weight: .regular))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func relativeLabel(for date: Date) -> String {
        let f = RelativeDateTimeFormatter()
        f.unitsStyle = .abbreviated
        return f.localizedString(for: date, relativeTo: Date())
    }

    private func timestampShort(_ date: Date) -> String {
        date.formatted(
            .dateTime
                .month(.abbreviated)
                .day()
                .hour(.twoDigits(amPM: .abbreviated))
                .minute(.twoDigits)
        )
    }

    @ViewBuilder
    private func leadingVisual(accent: Color) -> some View {
        if photoEvt.shouldShowHistoryPhotoPreview {
            PlanHistoryPhotoThumbnail(storagePath: photoEvt.photoUrl, size: thumbSize, tint: tint)
        } else {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(accent.opacity(0.18))
                Image(systemName: leading.planTaskHistoryIconName)
                    .font(.system(size: style == .inline ? 15 : 17, weight: .semibold))
                    .foregroundStyle(accent)
            }
        }
    }
}

// MARK: - Photo thumbnail (storage path → signed URL)

/// Drives `fullScreenCover(item:)` so the URL is never out of sync with presentation (avoids an all-black sheet).
private struct PlanHistoryPresentedPhoto: Identifiable {
    let id = UUID()
    let url: URL
}

private struct PlanHistoryPhotoThumbnail: View {
    let storagePath: String?
    let size: CGFloat
    let tint: Color

    @State private var urlString: String?
    @State private var presentedPhoto: PlanHistoryPresentedPhoto?

    var body: some View {
        AsyncImageView(
            url: urlString,
            size: size,
            cornerRadius: 10,
            initials: nil,
            initialsTextColor: tint,
            initialsFill: AnyShapeStyle(tint.opacity(0.12))
        )
        .overlay {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.5)
        }
        .overlay(alignment: .bottomTrailing) {
            if urlString != nil {
                Image(systemName: "arrow.up.left.and.arrow.down.right")
                    .font(.system(size: max(10, size * 0.2), weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(3)
                    .background(.ultraThinMaterial, in: Circle())
                    .padding(2)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture {
            guard let raw = urlString?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else { return }
            guard let u = planHistorySafeImageURL(from: raw) else { return }
            presentedPhoto = PlanHistoryPresentedPhoto(url: u)
        }
        .fullScreenCover(item: $presentedPhoto) { item in
            PlanHistoryAttachmentFullscreen(url: item.url)
        }
        .accessibilityLabel("Photo")
        .accessibilityHint("Opens full screen preview")
        .accessibilityAddTraits(.isButton)
        .task(id: storagePath) {
            urlString = await PlanHistoryAttachmentURLResolver.bestURLString(for: storagePath)
        }
    }
}

private struct PlanHistoryPhotoStrip: View {
    let storagePath: String?
    let cornerRadius: CGFloat

    @State private var urlString: String?
    @State private var presentedPhoto: PlanHistoryPresentedPhoto?

    var body: some View {
        Group {
            if let urlString, let u = planHistorySafeImageURL(from: urlString) {
                AsyncImage(url: u) { phase in
                    switch phase {
                    case .empty:
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .fill(Color(.tertiarySystemFill))
                            .frame(height: 160)
                            .overlay { ProgressView() }
                    case .success(let image):
                        image
                            .resizable()
                            .scaledToFill()
                            .frame(maxWidth: .infinity)
                            .frame(height: 160)
                            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                    case .failure:
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .fill(Color(.tertiarySystemFill))
                            .frame(height: 120)
                            .overlay {
                                Image(systemName: "photo")
                                    .font(.system(size: 28))
                                    .foregroundStyle(.tertiary)
                            }
                    @unknown default:
                        EmptyView()
                    }
                }
                .contentShape(Rectangle())
                .onTapGesture {
                    presentedPhoto = PlanHistoryPresentedPhoto(url: u)
                }
            }
        }
        .fullScreenCover(item: $presentedPhoto) { item in
            PlanHistoryAttachmentFullscreen(url: item.url)
        }
        .task(id: storagePath) {
            urlString = await PlanHistoryAttachmentURLResolver.bestURLString(for: storagePath)
        }
    }
}

private struct PlanHistoryAttachmentFullscreen: View {
    let url: URL
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                Color.black.ignoresSafeArea()
                GeometryReader { proxy in
                    let w = proxy.size.width
                    let h = proxy.size.height
                    AsyncImage(url: url) { phase in
                        switch phase {
                        case .success(let image):
                            // Pin width to the screen; otherwise layout uses image pixel size → looks “max zoomed”.
                            ScrollView([.horizontal, .vertical]) {
                                image
                                    .resizable()
                                    .scaledToFit()
                                    .frame(width: w)
                            }
                            .frame(width: w, height: h)
                        case .empty:
                            ProgressView("Loading…")
                                .tint(.white)
                                .foregroundStyle(.white)
                                .frame(width: w, height: h)
                        case .failure:
                            VStack(spacing: 12) {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .font(.system(size: 36))
                                Text("Couldn’t load this image")
                                    .font(.subheadline)
                            }
                            .foregroundStyle(.white.opacity(0.85))
                            .frame(width: w, height: h)
                        @unknown default:
                            EmptyView()
                        }
                    }
                    .frame(width: w, height: h)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") {
                        dismiss()
                    }
                    .tint(.white)
                }
            }
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbarBackground(Color.black.opacity(0.35), for: .navigationBar)
        }
    }
}

/// `URL(string:)` fails for some signed URLs with unescaped characters; this matches `AsyncImageView`’s trimming path.
private func planHistorySafeImageURL(from string: String) -> URL? {
    let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return nil }
    return URL(string: trimmed)
}

enum PlanHistoryAttachmentURLResolver {
    static func bestURLString(for storagePath: String?) async -> String? {
        var path = (storagePath ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !path.isEmpty else { return nil }

        if path.lowercased().hasPrefix("http") {
            if let range = path.range(of: "task-attachments/") {
                path = String(path[range.upperBound...])
                if let q = path.range(of: "?") { path = String(path[..<q.lowerBound]) }
            } else {
                return path
            }
        }

        if let signed = try? await SupabaseService.shared.supabaseClient.storage
            .from("task-attachments")
            .createSignedURL(path: path, expiresIn: 3600) {
            return signed.absoluteString
        }
        if let pub = try? SupabaseService.shared.supabaseClient.storage
            .from("task-attachments")
            .getPublicURL(path: path) {
            return pub.absoluteString
        }
        return nil
    }
}

// MARK: - Presentation helpers

extension EventRecord {
    fileprivate var shouldShowHistoryPhotoPreview: Bool {
        guard let p = photoUrl?.trimmingCharacters(in: .whitespacesAndNewlines), !p.isEmpty else {
            return false
        }
        let action = TaskAction.fromEventType(type)
        if action == .comment || action == .photo { return true }
        /// Work session end stores evidence on `hours_logged` (`WorkSessionCoordinator.endSession` → `logWorkSession`).
        if action == .hoursLogged, payload.string("update_type") == "work_session" { return true }
        return false
    }

    fileprivate var planTaskHistoryIconName: String {
        switch TaskAction.fromEventType(type) {
        case .created: return "plus.circle.fill"
        case .statusChanged: return "arrow.left.arrow.right.circle.fill"
        case .assigned: return "person.badge.plus.fill"
        case .comment: return "text.bubble.fill"
        case .photo: return "photo.fill"
        case .completed: return "checkmark.circle.fill"
        case .hoursLogged:
            return payload.string("update_type") == "work_session"
                ? "timer.circle.fill"
                : "clock.fill"
        case .updated: return "pencil.circle.fill"
        }
    }

    fileprivate var planTaskHistoryAccentColor: Color {
        switch TaskAction.fromEventType(type) {
        case .created: return .blue
        case .statusChanged: return .orange
        case .assigned: return .purple
        case .comment: return Color(hex: "1D9E75")
        case .photo: return .cyan
        case .completed: return .green
        case .hoursLogged: return .indigo
        case .updated: return .gray
        }
    }
}
