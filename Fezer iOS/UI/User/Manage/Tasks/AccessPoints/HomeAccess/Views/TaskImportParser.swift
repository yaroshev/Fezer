import Foundation

// MARK: - Parsed structures for clipboard import

struct ParsedTaskGroup {
    let header: String?
    var tasks: [ParsedTask]
}

struct ParsedTask: Identifiable {
    let id = UUID()
    var title: String
    var items: [ParsedChecklistItem]
    
    var completedCount: Int { items.filter(\.isCompleted).count }
    var totalCount: Int { items.count }
}

struct ParsedChecklistItem: Identifiable {
    let id = UUID()
    var text: String
    var isCompleted: Bool
}

// MARK: - Parser

enum TaskImportParser {
    
    /// Parse structured text (from Notes, clipboard, etc.) into tasks with checklist items.
    ///
    /// Supported formats:
    /// ```
    /// Optional Header Line
    ///
    /// Unit 201
    /// - [ ] A 2-6v RH
    /// - [x] A 2-6 LH
    ///
    /// Unit 202
    /// - [ ] A 2-6 RH
    /// ```
    ///
    /// Any non-checkbox, non-empty line that isn't indented is treated as a task title.
    /// Lines starting with `- [ ]` or `- [x]` are checklist items under the preceding task.
    /// The first non-task line before any tasks is captured as the group header.
    static func parse(_ text: String) -> ParsedTaskGroup {
        let lines = text.components(separatedBy: .newlines)
        
        var header: String?
        var tasks: [ParsedTask] = []
        var currentTask: ParsedTask?
        var foundFirstTask = false
        
        for rawLine in lines {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            
            if line.isEmpty { continue }
            
            if let item = parseChecklistLine(line) {
                if currentTask != nil {
                    currentTask!.items.append(item)
                }
                continue
            }
            
            if isTaskTitle(line) {
                if let task = currentTask {
                    tasks.append(task)
                }
                currentTask = ParsedTask(title: line, items: [])
                foundFirstTask = true
                continue
            }
            
            if !foundFirstTask && header == nil {
                header = line
            }
        }
        
        if let task = currentTask {
            tasks.append(task)
        }
        
        return ParsedTaskGroup(header: header, tasks: tasks)
    }
    
    private static func parseChecklistLine(_ line: String) -> ParsedChecklistItem? {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        
        // - [ ] text  or  - [x] text  or  - [X] text
        if trimmed.hasPrefix("- [") {
            let afterDash = trimmed.dropFirst(3)
            guard let closeBracket = afterDash.firstIndex(of: "]") else { return nil }
            let marker = String(afterDash[afterDash.startIndex..<closeBracket]).trimmingCharacters(in: .whitespaces)
            let isCompleted = marker.lowercased() == "x"
            let textStart = afterDash.index(after: closeBracket)
            let text = String(afterDash[textStart...]).trimmingCharacters(in: .whitespaces)
            guard !text.isEmpty else { return nil }
            return ParsedChecklistItem(text: text, isCompleted: isCompleted)
        }
        
        // Also handle plain bullet items: - text, * text, • text (treated as unchecked)
        for prefix in ["- ", "* ", "• "] {
            if trimmed.hasPrefix(prefix) {
                let text = String(trimmed.dropFirst(prefix.count)).trimmingCharacters(in: .whitespaces)
                guard !text.isEmpty else { return nil }
                // Only treat as checklist if it doesn't look like a task title
                if !isTaskTitle(text) {
                    return ParsedChecklistItem(text: text, isCompleted: false)
                }
            }
        }
        
        return nil
    }
    
    /// Heuristic: a line is a task title if it looks like a group/unit/room/area header.
    private static func isTaskTitle(_ line: String) -> Bool {
        let lower = line.lowercased()
        let taskPrefixes = [
            "unit", "room", "suite", "area", "zone", "floor",
            "lot", "section", "building", "apartment", "apt",
            "house", "level", "bay", "space", "office", "door",
            "phase", "block", "wing", "hall", "garage", "store",
            "studio", "penthouse", "basement", "attic", "loft"
        ]
        for prefix in taskPrefixes {
            if lower.hasPrefix(prefix) {
                let rest = lower.dropFirst(prefix.count).trimmingCharacters(in: .whitespaces)
                if !rest.isEmpty || lower == prefix {
                    return true
                }
            }
        }
        // Numbered patterns like "201", "#201", "1.", "1)"
        if lower.first?.isNumber == true { return true }
        if lower.hasPrefix("#") && lower.dropFirst().first?.isNumber == true { return true }
        
        return false
    }
}
