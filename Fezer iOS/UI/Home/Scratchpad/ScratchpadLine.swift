import Foundation

struct ScratchpadLine: Identifiable, Equatable {
    var id: UUID
    var text: String
    /// Nesting level for lists (0 = top level).
    var depth: Int
    var listStyle: ScratchpadListStyle
    var isDone: Bool
    /// When `true`, descendants of this line (any line below at deeper `depth` until a sibling
    /// at `depth <= self.depth`) are hidden in the editor. Local UI state, persisted across
    /// launches and synced to the server so collaborators see the same fold state.
    var isCollapsed: Bool

    init(
        id: UUID = UUID(),
        text: String = "",
        depth: Int = 0,
        listStyle: ScratchpadListStyle = .bullet,
        isDone: Bool = false,
        isCollapsed: Bool = false
    ) {
        self.id = id
        self.text = text
        self.depth = min(max(depth, 0), Self.maxDepth)
        self.listStyle = listStyle
        self.isDone = (listStyle == .todo) ? isDone : false
        self.isCollapsed = isCollapsed
    }

    static let maxDepth = 6

    /// Ordinal for a numbered row among consecutive numbered lines at the same depth.
    static func numberedOrdinal(lines: [ScratchpadLine], lineIndex: Int) -> Int {
        guard lines.indices.contains(lineIndex), lines[lineIndex].listStyle == .numbered else { return 1 }
        let d = lines[lineIndex].depth
        var count = 1
        var j = lineIndex - 1
        while j >= 0 {
            let lj = lines[j]
            if lj.depth < d { break }
            if lj.depth == d {
                if lj.listStyle != .numbered { break }
                count += 1
            }
            j -= 1
        }
        return count
    }

    /// `true` if there is at least one descendant immediately below `lineIndex` (deeper depth).
    /// Heading lines are also treated as having children when followed by any same-or-deeper
    /// line, so a heading without indented bullets can still be collapsed.
    static func hasChildren(lines: [ScratchpadLine], lineIndex: Int) -> Bool {
        guard lines.indices.contains(lineIndex) else { return false }
        let line = lines[lineIndex]
        let next = lineIndex + 1
        guard next < lines.count else { return false }
        if line.listStyle.isHeading {
            // A heading "owns" everything below it until the next heading of equal-or-higher rank
            // *or* a non-heading line at depth 0 lower than the heading's depth.
            return true
        }
        return lines[next].depth > line.depth
    }

    /// Range of indices whose visibility is controlled by the parent at `lineIndex`. Empty if no children.
    static func descendantRange(lines: [ScratchpadLine], lineIndex: Int) -> Range<Int> {
        guard lines.indices.contains(lineIndex) else { return lineIndex..<lineIndex }
        let parent = lines[lineIndex]
        let start = lineIndex + 1
        var end = start
        while end < lines.count {
            let candidate = lines[end]
            if parent.listStyle.isHeading {
                // Heading collapses everything until next heading at equal-or-higher rank
                // (lower numeric value = higher rank), regardless of indent depth.
                if candidate.listStyle.isHeading,
                   headingRank(candidate.listStyle) <= headingRank(parent.listStyle) {
                    break
                }
            } else if candidate.depth <= parent.depth {
                break
            }
            end += 1
        }
        return start..<end
    }

    private static func headingRank(_ style: ScratchpadListStyle) -> Int {
        switch style {
        case .heading1: return 1
        case .heading2: return 2
        case .heading3: return 3
        default: return Int.max
        }
    }
}

extension ScratchpadLine: Codable {
    private enum CodingKeys: String, CodingKey {
        case id
        case text
        case depth
        case listStyle
        case isDone
        case isTodo
        case isCollapsed
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        text = try c.decode(String.self, forKey: .text)
        if let d = try c.decodeIfPresent(Int.self, forKey: .depth) {
            depth = min(max(d, 0), Self.maxDepth)
        } else {
            depth = 0
        }
        isDone = try c.decodeIfPresent(Bool.self, forKey: .isDone) ?? false
        if let style = try c.decodeIfPresent(ScratchpadListStyle.self, forKey: .listStyle) {
            listStyle = style
        } else {
            let legacyTodo = try c.decodeIfPresent(Bool.self, forKey: .isTodo) ?? false
            listStyle = legacyTodo ? .todo : .bullet
        }
        if listStyle != .todo {
            isDone = false
        }
        isCollapsed = try c.decodeIfPresent(Bool.self, forKey: .isCollapsed) ?? false
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(text, forKey: .text)
        try c.encode(depth, forKey: .depth)
        try c.encode(listStyle, forKey: .listStyle)
        try c.encode(isDone, forKey: .isDone)
        if isCollapsed {
            try c.encode(true, forKey: .isCollapsed)
        }
    }

    /// Decodes one line from a JSON object in `meta.lines` (server sync).
    static func from(jsonValue: JSONValue) -> ScratchpadLine? {
        guard case .object(let obj) = jsonValue else { return nil }
        guard let idStr = obj["id"]?.stringValue, let id = UUID(uuidString: idStr) else { return nil }
        let text = obj["text"]?.stringValue ?? ""
        let depth = min(max(obj["depth"]?.intValue ?? 0, 0), Self.maxDepth)
        let style: ScratchpadListStyle
        if let raw = obj["listStyle"]?.stringValue, let s = ScratchpadListStyle(rawValue: raw) {
            style = s
        } else if obj["isTodo"]?.boolValue == true {
            style = .todo
        } else {
            style = .bullet
        }
        let isDone = obj["isDone"]?.boolValue ?? false
        let isCollapsed = obj["isCollapsed"]?.boolValue ?? false
        return ScratchpadLine(id: id, text: text, depth: depth, listStyle: style, isDone: isDone, isCollapsed: isCollapsed)
    }

    /// Encodes for `meta.lines` JSONB.
    func asJSONValue() -> JSONValue {
        var obj: [String: JSONValue] = [
            "id": .string(id.uuidString),
            "text": .string(text),
            "depth": .number(Double(depth)),
            "listStyle": .string(listStyle.rawValue),
            "isDone": .bool(listStyle == .todo ? isDone : false),
        ]
        if isCollapsed {
            obj["isCollapsed"] = .bool(true)
        }
        return .object(obj)
    }
}
