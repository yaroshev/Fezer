import Foundation

struct ScratchpadPage: Identifiable, Equatable {
    var id: UUID
    /// User-visible name; empty string falls back to "Page N" in the UI.
    var title: String
    var lines: [ScratchpadLine]

    /// Server `api.object` id when this page is synced.
    var remoteId: UUID?
    /// Local edits not yet successfully pushed, or not yet created on the server.
    var isDirty: Bool
    var orgId: UUID?
    var createdBy: UUID?
    /// True when this page exists because someone shared a note with the user (not the owner).
    var isShared: Bool
    /// When `false`, the page is read-only (viewer on a shared note).
    var canEdit: Bool

    /// Snapshot of `lines` taken just before the most recent **Structurise** AI run.
    /// `nil` until the user has structurised at least once on this page.
    /// The version-toggle control swaps `lines` with this snapshot in-place (no destructive overwrite).
    var alternateVersionLines: [ScratchpadLine]?
    /// Which slot is currently displayed; `0` = current (post-structurise / latest edit), `1` = saved alternate.
    /// Always `0` when `alternateVersionLines` is `nil`.
    var versionIndex: Int

    init(
        id: UUID = UUID(),
        title: String = "",
        lines: [ScratchpadLine] = [ScratchpadLine()],
        remoteId: UUID? = nil,
        isDirty: Bool = true,
        orgId: UUID? = nil,
        createdBy: UUID? = nil,
        isShared: Bool = false,
        canEdit: Bool = true,
        alternateVersionLines: [ScratchpadLine]? = nil,
        versionIndex: Int = 0
    ) {
        self.id = id
        self.title = title
        self.lines = lines.isEmpty ? [ScratchpadLine()] : lines
        self.remoteId = remoteId
        self.isDirty = isDirty
        self.orgId = orgId
        self.createdBy = createdBy
        self.isShared = isShared
        self.canEdit = canEdit
        self.alternateVersionLines = alternateVersionLines
        self.versionIndex = (alternateVersionLines == nil) ? 0 : min(max(0, versionIndex), 1)
    }

    func displayTitle(pageNumber: Int) -> String {
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return t.isEmpty ? "Page \(pageNumber)" : t
    }

    var hasAlternateVersion: Bool { alternateVersionLines != nil }

    /// Full note as plain text (title + lines with list markers) for copy / share.
    func plainTextExport(pageNumber: Int) -> String {
        var out: [String] = []
        let name = displayTitle(pageNumber: pageNumber)
        if !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            out.append(name)
            out.append("")
        }
        for (idx, line) in lines.enumerated() {
            let indent = String(repeating: "  ", count: line.depth)
            let p: String
            switch line.listStyle {
            case .plain: p = ""
            case .bullet: p = "• "
            case .dash: p = "- "
            case .numbered:
                let n = ScratchpadLine.numberedOrdinal(lines: lines, lineIndex: idx)
                p = "\(n). "
            case .todo:
                p = (line.isDone ? "☑ " : "☐ ")
            case .heading1: p = "# "
            case .heading2: p = "## "
            case .heading3: p = "### "
            case .quote: p = "> "
            case .code: p = "    " // 4-space code indent (markdown-friendly)
            case .divider:
                out.append("———")
                continue
            }
            out.append(indent + p + line.text)
        }
        return out.joined(separator: "\n")
    }
}

extension ScratchpadPage: Codable {
    private enum CodingKeys: String, CodingKey {
        case id
        case title
        case lines
        case remoteId
        case isDirty
        case orgId
        case createdBy
        case isShared
        case canEdit
        case alternateVersionLines
        case versionIndex
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
        if let decodedLines = try c.decodeIfPresent([ScratchpadLine].self, forKey: .lines), !decodedLines.isEmpty {
            lines = decodedLines
        } else {
            lines = [ScratchpadLine()]
        }
        remoteId = try c.decodeIfPresent(UUID.self, forKey: .remoteId)
        isDirty = try c.decodeIfPresent(Bool.self, forKey: .isDirty) ?? true
        orgId = try c.decodeIfPresent(UUID.self, forKey: .orgId)
        createdBy = try c.decodeIfPresent(UUID.self, forKey: .createdBy)
        isShared = try c.decodeIfPresent(Bool.self, forKey: .isShared) ?? false
        canEdit = try c.decodeIfPresent(Bool.self, forKey: .canEdit) ?? true
        let altDecoded = try c.decodeIfPresent([ScratchpadLine].self, forKey: .alternateVersionLines)
        alternateVersionLines = (altDecoded?.isEmpty == true) ? nil : altDecoded
        let storedIdx = try c.decodeIfPresent(Int.self, forKey: .versionIndex) ?? 0
        versionIndex = (alternateVersionLines == nil) ? 0 : min(max(0, storedIdx), 1)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(title, forKey: .title)
        try c.encode(lines, forKey: .lines)
        try c.encodeIfPresent(remoteId, forKey: .remoteId)
        try c.encode(isDirty, forKey: .isDirty)
        try c.encodeIfPresent(orgId, forKey: .orgId)
        try c.encodeIfPresent(createdBy, forKey: .createdBy)
        try c.encode(isShared, forKey: .isShared)
        try c.encode(canEdit, forKey: .canEdit)
        try c.encodeIfPresent(alternateVersionLines, forKey: .alternateVersionLines)
        try c.encode(versionIndex, forKey: .versionIndex)
    }
}

/// Persisted shape for `UserDefaults`.
struct ScratchpadNotebook: Codable, Equatable {
    var pages: [ScratchpadPage]
    var activePageIndex: Int

    init(pages: [ScratchpadPage] = [ScratchpadPage()], activePageIndex: Int = 0) {
        self.pages = pages.isEmpty ? [ScratchpadPage()] : pages
        self.activePageIndex = min(max(0, activePageIndex), self.pages.count - 1)
    }
}
