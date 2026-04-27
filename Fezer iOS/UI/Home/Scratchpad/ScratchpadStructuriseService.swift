import Foundation

/// Sends the active clipboard page to Gemini and returns a structured `[ScratchpadLine]` ready
/// to drop into the page. Stateless / fire-and-forget — the caller stores the result via
/// `ScratchpadStore.applyStructuriseResult`.
///
/// Output format (LLM contract):
/// ```
/// [GROUP NAME]
/// - task
/// - task
///
/// [GROUP NAME]
/// - task
/// ```
/// Group names become `.plain` (body) lines, tasks become `.todo` lines indented one level.
@MainActor
final class ScratchpadStructuriseService {
    static let shared = ScratchpadStructuriseService()

    private let config = AIConfig.shared
    private let endpoint = "https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent"

    enum StructuriseError: LocalizedError {
        case missingAPIKey
        case emptyInput
        case http(Int, String)
        case blocked(String)
        case malformed
        case empty
        case truncated(prompt: Int, output: Int)

        var errorDescription: String? {
            switch self {
            case .missingAPIKey:
                return "AI is not configured. Add the Gemini API key in Developer settings and try again."
            case .emptyInput:
                return "Nothing to structurise — add some content to this page first."
            case .http(let code, let body):
                let snippet = body.count > 160 ? String(body.prefix(160)) + "…" : body
                return "Structurise failed (HTTP \(code)): \(snippet)"
            case .blocked(let reason):
                return "AI provider blocked the request: \(reason)"
            case .malformed:
                return "AI returned a response Fezer couldn't parse. Try again."
            case .empty:
                return "AI returned an empty result. Try again with more detail."
            case .truncated(let promptTokens, let outputTokens):
                return "AI ran out of room (prompt \(promptTokens) / output \(outputTokens) tokens). Try splitting this page into smaller chunks."
            }
        }
    }

    private init() {}

    /// Run structurise on the given lines. Returns a normalized `[ScratchpadLine]` to display.
    func structurise(lines: [ScratchpadLine]) async throws -> [ScratchpadLine] {
        guard let apiKey = config.apiKey else { throw StructuriseError.missingAPIKey }
        let inputText = Self.flattenForAI(lines: lines)
        guard !inputText.isEmpty else { throw StructuriseError.emptyInput }

        let prompt = Self.buildPrompt(content: inputText)
        Self.debugLogPrompt(prompt)
        let raw = try await callGemini(prompt: prompt, apiKey: apiKey)
        Self.debugLogResponse(raw)
        let parsed = Self.parseStructuredOutput(raw)
        Self.debugLogParsed(parsed)
        guard !parsed.isEmpty else { throw StructuriseError.empty }
        return parsed
    }

    // MARK: - Network

    private func callGemini(prompt: String, apiKey: String) async throws -> String {
        guard let url = URL(string: "\(endpoint)?key=\(apiKey)") else {
            throw StructuriseError.malformed
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        // Gemini 2.5 Flash treats `maxOutputTokens` as a COMBINED cap for invisible "thinking"
        // tokens + visible output. Default thinking can burn 800–2000 tokens before any output is
        // written, which silently truncates structured responses mid-line. Two fixes:
        //   • thinkingConfig.thinkingBudget = 0 → disable reasoning entirely (this is a pure
        //     text-transformation task with a known schema, no chain-of-thought needed).
        //   • maxOutputTokens = 8192 → generous headroom for long task lists.
        let body: [String: Any] = [
            "contents": [
                ["role": "user", "parts": [["text": prompt]]]
            ],
            "generationConfig": [
                "temperature": 0.25,
                "maxOutputTokens": 8192,
                "responseMimeType": "text/plain",
                "thinkingConfig": ["thinkingBudget": 0]
            ]
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw StructuriseError.http(-1, "No response")
        }
        guard (200...299).contains(http.statusCode) else {
            let snippet = String(data: data, encoding: .utf8) ?? ""
            throw StructuriseError.http(http.statusCode, snippet)
        }
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        if let pf = json?["promptFeedback"] as? [String: Any],
           let reason = pf["blockReason"] as? String {
            throw StructuriseError.blocked(reason)
        }

        // Log usage metadata so token-budget regressions are obvious in the console.
        Self.debugLogUsage(json?["usageMetadata"] as? [String: Any])

        guard let candidates = json?["candidates"] as? [[String: Any]],
              let first = candidates.first,
              let content = first["content"] as? [String: Any],
              let parts = content["parts"] as? [[String: Any]] else {
            throw StructuriseError.malformed
        }

        // Concatenate ALL text parts — Gemini occasionally splits long output across multiple parts.
        let text = parts.compactMap { $0["text"] as? String }.joined()

        // If the model hit the token cap, surface a clean error rather than silently returning
        // a half-line (which the parser would then accept and the user would see as truncated).
        if let finishReason = first["finishReason"] as? String, finishReason == "MAX_TOKENS" {
            let usage = json?["usageMetadata"] as? [String: Any]
            let promptTokens = (usage?["promptTokenCount"] as? Int) ?? 0
            let outputTokens = (usage?["candidatesTokenCount"] as? Int) ?? text.count / 4
            throw StructuriseError.truncated(prompt: promptTokens, output: outputTokens)
        }

        guard !text.isEmpty else { throw StructuriseError.malformed }
        return text
    }

    // MARK: - Prompt

    private static func buildPrompt(content: String) -> String {
        """
        You are a senior execution planner. Restructure the raw input below into a clean, \
        prioritized action plan that the user can execute from top to bottom.

        HARD RULES (violating any of these = failure):
        1. COVER EVERY TASK from the input. Do not silently drop tasks. If something is genuinely \
           noise (a header, a separator, a comment), you may omit it — otherwise include it.
        2. Produce BETWEEN 3 AND 6 groups. Never 1, never 2, never more than 6. If the content \
           is small, split by phase or area to reach at least 3.
        3. Order the groups by logical execution sequence (what must happen first goes first). \
           Inside each group, order tasks by end date (earliest first); tasks with no date go \
           last, ordered by dependency.
        4. Each task line must start with an imperative verb (Install, Paint, Inspect, Clean, …) \
           and stay short (ideally ≤ 8 words for the action itself, before the metadata tag).
        5. PRESERVE END DATES. If the input gives two dates (start | end), the SECOND is the end \
           date — the one that matters. Append it at the end of the line in the metadata tag. \
           Use ISO format (YYYY-MM-DD). If only one date is given, treat it as the end date. \
           If no date is present, omit the date.
        6. Combine status + date into a single trailing tag in parentheses:
              • Complete  →  " (done)"           ← omit the date for done items
              • Overdue   →  " (overdue, due YYYY-MM-DD)"
              • Pending with date  →  " (due YYYY-MM-DD)"
              • Pending no date  →  no tag
           Examples:
              - Install handrails (due 2026-04-23)
              - Paint meter closet doors (overdue, due 2026-04-21)
              - Install kitchen cabinets (done)
              - Define general site scope
        7. Strip noise from each task: WBS / ID codes (e.g. "14.1.2.1"), pipe separators, \
           the start date column, and internal jargon. Keep the human-readable action + the \
           metadata tag from rule 6.
        8. Group names: 1–4 words, ALL CAPS, describe the actual work (trade, system, phase, \
           or area) — derived from the content, not from a fixed taxonomy.
        9. Merge only exact duplicates. Near-duplicates stay as separate tasks.
        10. Output ONLY the grouped result in the format below. No preamble, no explanation, \
            no closing remarks, no markdown bold/italics, no code fences.

        OUTPUT FORMAT (exactly this shape):
        [GROUP NAME]
        - Task line (due 2026-04-23)
        - Task line (overdue, due 2026-04-21)

        [GROUP NAME]
        - Task line (done)
        - Task line (due 2026-05-04)

        ===== INPUT =====
        \(content)
        ===== END INPUT =====
        """
    }

    /// Flattens scratchpad lines into a single text blob the AI can read; preserves checkbox
    /// state and indentation so the model has signal about what's done vs pending.
    static func flattenForAI(lines: [ScratchpadLine]) -> String {
        var out: [String] = []
        for line in lines {
            if line.listStyle == .divider {
                out.append("---")
                continue
            }
            let trimmed = line.text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            let indent = String(repeating: "  ", count: max(0, line.depth))
            let prefix: String
            switch line.listStyle {
            case .todo: prefix = line.isDone ? "[x] " : "[ ] "
            case .bullet: prefix = "- "
            case .dash: prefix = "– "
            case .numbered: prefix = "1. "
            case .plain: prefix = ""
            case .heading1: prefix = "# "
            case .heading2: prefix = "## "
            case .heading3: prefix = "### "
            case .quote: prefix = "> "
            case .code: prefix = "`"
            case .divider: prefix = ""
            }
            if line.listStyle == .code {
                out.append("\(indent)`\(trimmed)`")
            } else {
                out.append("\(indent)\(prefix)\(trimmed)")
            }
        }
        return out.joined(separator: "\n")
    }

    // MARK: - Parser

    /// Parses the AI's `[GROUP NAME]` / `- task` block format into `[ScratchpadLine]`.
    /// Group names are returned as `.plain` lines at depth 0; tasks as `.todo` lines at depth 1.
    /// Tolerant of: code fences, leading/trailing whitespace, bullet variants (`*`, `•`, numbered).
    static func parseStructuredOutput(_ raw: String) -> [ScratchpadLine] {
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        // Strip surrounding markdown fences if Gemini returned ```...```.
        if text.hasPrefix("```") {
            text = text.replacingOccurrences(of: "```\\w*\\n?", with: "", options: .regularExpression)
            text = text.replacingOccurrences(of: "```", with: "")
            text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        }

        var result: [ScratchpadLine] = []
        var hasOpenGroup = false
        for rawLine in text.split(whereSeparator: { $0 == "\n" || $0 == "\r" }) {
            let line = String(rawLine).trimmingCharacters(in: .whitespaces)
            if line.isEmpty { continue }
            if let group = parseGroupHeader(line) {
                if hasOpenGroup {
                    // Visual breathing room between groups (empty body line).
                    result.append(ScratchpadLine(text: "", depth: 0, listStyle: .plain))
                }
                result.append(ScratchpadLine(text: group, depth: 0, listStyle: .plain))
                hasOpenGroup = true
                continue
            }
            if let task = parseTask(line) {
                result.append(ScratchpadLine(text: task, depth: hasOpenGroup ? 1 : 0, listStyle: .todo))
                continue
            }
            // Plain narrative fallback — keep it as-is at depth 0 so user can decide.
            result.append(ScratchpadLine(text: line, depth: hasOpenGroup ? 1 : 0, listStyle: .plain))
        }
        return result
    }

    private static func parseGroupHeader(_ line: String) -> String? {
        // `[GROUP NAME]` or `**GROUP NAME**` or `# GROUP NAME` styles, in priority order.
        if line.hasPrefix("[") && line.hasSuffix("]"), line.count >= 3 {
            let inner = String(line.dropFirst().dropLast()).trimmingCharacters(in: .whitespaces)
            if !inner.isEmpty { return inner }
        }
        if line.hasPrefix("**") && line.hasSuffix("**"), line.count >= 5 {
            let inner = String(line.dropFirst(2).dropLast(2)).trimmingCharacters(in: .whitespaces)
            if !inner.isEmpty { return inner }
        }
        if line.hasPrefix("#") {
            let inner = line.drop(while: { $0 == "#" }).trimmingCharacters(in: .whitespaces)
            if !inner.isEmpty { return inner }
        }
        return nil
    }

    // MARK: - Debug logging

    /// Console-visible round-trip logging for the structurise call. DEBUG-only — stripped from
    /// release builds. Uses banner separators so the prompt / response blocks are easy to scan.
    private static func debugLogPrompt(_ prompt: String) {
        #if DEBUG
        print("\n────────── STRUCTURISE → AI (prompt) ──────────")
        print(prompt)
        print("────────── /prompt (\(prompt.count) chars) ──────────\n")
        #endif
    }

    private static func debugLogResponse(_ raw: String) {
        #if DEBUG
        print("\n────────── STRUCTURISE ← AI (raw response) ──────────")
        print(raw)
        print("────────── /response (\(raw.count) chars) ──────────\n")
        #endif
    }

    /// Token-usage breakdown from `usageMetadata`. Critical for diagnosing truncation: if
    /// `thoughtsTokenCount` is non-zero with `thinkingBudget: 0` set, something is misconfigured.
    /// If `candidatesTokenCount` is suspiciously low vs. expected output, the cap is too tight.
    private static func debugLogUsage(_ usage: [String: Any]?) {
        #if DEBUG
        guard let u = usage else {
            print("[STRUCTURISE] usageMetadata: <none>")
            return
        }
        let prompt = u["promptTokenCount"] as? Int ?? -1
        let output = u["candidatesTokenCount"] as? Int ?? -1
        let thoughts = u["thoughtsTokenCount"] as? Int ?? 0
        let total = u["totalTokenCount"] as? Int ?? -1
        print("[STRUCTURISE] tokens — prompt: \(prompt), output: \(output), thoughts: \(thoughts), total: \(total)")
        #endif
    }

    private static func debugLogParsed(_ lines: [ScratchpadLine]) {
        #if DEBUG
        print("────────── STRUCTURISE parsed (\(lines.count) lines) ──────────")
        for l in lines {
            let indent = String(repeating: "  ", count: max(0, l.depth))
            let marker: String
            switch l.listStyle {
            case .todo: marker = l.isDone ? "[x]" : "[ ]"
            case .bullet: marker = "•"
            case .dash: marker = "–"
            case .numbered: marker = "1."
            case .plain: marker = " "
            case .heading1: marker = "#"
            case .heading2: marker = "##"
            case .heading3: marker = "###"
            case .quote: marker = ">"
            case .code: marker = "`"
            case .divider: marker = "—"
            }
            print("\(indent)\(marker) \(l.text)")
        }
        print("────────── /parsed ──────────\n")
        #endif
    }

    private static func parseTask(_ line: String) -> String? {
        // Accept `-`, `*`, `•`, `–`, `—`, or `N.` task markers.
        let bulletPrefixes = ["- ", "* ", "• ", "– ", "— "]
        for prefix in bulletPrefixes {
            if line.hasPrefix(prefix) {
                let body = String(line.dropFirst(prefix.count)).trimmingCharacters(in: .whitespaces)
                return body.isEmpty ? nil : body
            }
        }
        if let match = line.range(of: #"^\d+[\.\)]\s+"#, options: .regularExpression) {
            let body = String(line[match.upperBound...]).trimmingCharacters(in: .whitespaces)
            return body.isEmpty ? nil : body
        }
        return nil
    }
}
