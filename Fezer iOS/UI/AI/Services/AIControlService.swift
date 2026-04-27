import Foundation

@MainActor
class AIControlService: ObservableObject {
    static let shared = AIControlService()

    @Published var isProcessing = false
    @Published var lastError: String?

    /// After each response, populated with actionable context the UI can use
    /// to build a dynamic card (task ID, project address, etc.).
    @Published var lastResponseContext: ResponseContext?

    private let config = AIConfig.shared
    private let executor = AICommandExecutor.shared

    private init() {}

    private struct Trace {
        let id: String

        init() {
            id = String(UUID().uuidString.prefix(8))
        }

        func log(_ message: String) {
            debugLog("[AI][\(id)] \(message)")
        }
    }

    struct ResponseContext: Equatable {
        var mentionedTaskId: UUID?
        var mentionedTaskName: String?
        var mentionedProjectId: UUID?
        var mentionedProjectAddress: String?
        var mentionedProjectName: String?
        var suggestedAction: SuggestedAction?

        enum SuggestedAction: Equatable {
            case getDirections(String)
            case openTask(UUID)
            case openProject(UUID)
            case viewInventory
        }
    }

    struct ChatReply {
        let content: String
        let metadata: [String: Any]
    }

    func processPrompt(_ prompt: String, history: [ChatMessage] = []) async -> ChatReply {
        let trace = Trace()
        let trimmed = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        let lower = trimmed.lowercased()

        trace.log("user prompt: \(trimmed)")
        trace.log("history count: \(history.count)")

        if ["hi", "hello", "hey", "yo"].contains(lower) || lower.hasPrefix("hi ") || lower.hasPrefix("hello ") {
            lastResponseContext = nil
            trace.log("shortcut reply: greeting")
            return ChatReply(content: "Hi — ask about your projects and tasks, or tell me what to do.", metadata: [:])
        }

        let helpPhrases: Set<String> = [
            "?",
            "help",
            "what can you do",
            "what do you do",
            "how can you help",
            "show help"
        ]
        if helpPhrases.contains(lower) {
            lastResponseContext = nil
            trace.log("shortcut reply: capability help")
            return ChatReply(
                content: "I can manage your projects and tasks, look up your tools and supplies, give you directions to job sites, and tell you what to focus on next. Just ask naturally.",
                metadata: [:]
            )
        }

        guard let key = config.apiKey else {
            trace.log("missing API key")
            return ChatReply(content: "AI unavailable: missing API key.", metadata: [:])
        }

        isProcessing = true
        lastError = nil
        lastResponseContext = nil
        defer { isProcessing = false }

        do {
            let snapshot = try await buildContextSnapshot()
            trace.log("context snapshot built: \(snapshot.count) chars")
            let parseResult = try await parseWithRetry(prompt: prompt, history: history, apiKey: key, context: snapshot, trace: trace)

            if parseResult.command.type == .unknown {
                trace.log("parser chose contextual response")
                let contextualReply = try await respondWithContext(prompt, history: history, apiKey: key, context: snapshot)
                trace.log("contextual reply: \(contextualReply)")
                return ChatReply(content: contextualReply, metadata: [:])
            }

            lastResponseContext = parseResult.responseContext
            if parseResult.command.requiresApproval {
                let proposal = makeProposal(for: parseResult.command, sourcePrompt: prompt)
                trace.log("proposal generated: kind=\(proposal.kind), title=\(proposal.title)")
                return ChatReply(
                    content: proposal.summary,
                    metadata: ["proposal": proposal.jsonObject]
                )
            }

            trace.log("executing command immediately: \(parseResult.command.type.rawValue)")
            let result = try await executor.execute(parseResult.command)
            trace.log("execution result: \(result)")
            return ChatReply(content: result, metadata: [:])
        } catch let error as AIError {
            // Transient: never fall through to the "contextual" reply because that pretends the AI reasoned
            // about the prompt when really the service was down. Be honest so the user can retry.
            if case .serviceUnavailable(let msg) = error {
                trace.log("service unavailable after retry: \(msg)")
                lastError = msg
                return ChatReply(
                    content: msg,
                    metadata: ["transientError": true]
                )
            }
            return await fallbackReply(for: error, prompt: prompt, history: history, apiKey: key, trace: trace)
        } catch {
            return await fallbackReply(for: error, prompt: prompt, history: history, apiKey: key, trace: trace)
        }
    }

    /// Parses with a single backoff retry for transient (5xx / 429 / network) failures.
    private func parseWithRetry(prompt: String, history: [ChatMessage], apiKey: String, context: String, trace: Trace) async throws -> ParseResult {
        do {
            return try await parseCommand(from: prompt, history: history, apiKey: apiKey, context: context, trace: trace)
        } catch let error as AIError {
            if case .serviceUnavailable = error {
                trace.log("retrying parse after transient failure")
                try? await Task.sleep(nanoseconds: 600_000_000)
                return try await parseCommand(from: prompt, history: history, apiKey: apiKey, context: context, trace: trace)
            }
            throw error
        }
    }

    private func fallbackReply(for error: Error, prompt: String, history: [ChatMessage], apiKey: String, trace: Trace) async -> ChatReply {
        trace.log("primary path failed: \(describe(error))")
        do {
            let snapshot = (try? await buildContextSnapshot()) ?? ""
            let fallback = try await respondWithContext(prompt, history: history, apiKey: apiKey, context: snapshot)
            trace.log("fallback contextual reply: \(fallback)")
            return ChatReply(content: fallback, metadata: [:])
        } catch let fallbackError {
            lastError = fallbackError.localizedDescription
            let failure = userVisibleFailureMessage(primaryError: error, fallbackError: fallbackError)
            trace.log("fallback failed: \(describe(fallbackError))")
            trace.log("final user-visible failure: \(failure)")
            return ChatReply(content: failure, metadata: [:])
        }
    }

    func executeApprovedProposal(_ proposal: AIProposalCard) async throws -> String {
        debugLog("[AI][approve] executing approved proposal: \(proposal.kind) | \(proposal.title)")
        return try await executor.execute(AICommand(payload: proposal.command))
    }

    // MARK: - Context Snapshot

    private func buildContextSnapshot() async throws -> String {
        guard let userId = AuthManager.shared.currentUser?.id else { return "" }
        let store = Store.shared

        async let tasksResult = store.visibleTasks(userId: userId, includeCompleted: false, limit: 20)
        async let projectsResult = store.projects(limit: 30)
        async let toolsResult = store.tools(limit: 50)
        async let suppliesResult = store.supplies(limit: 30)

        let tasks = (try? await tasksResult) ?? []
        let projects = (try? await projectsResult) ?? []
        let tools = (try? await toolsResult) ?? []
        let supplies = (try? await suppliesResult) ?? []

        var lines: [String] = []
        lines.append("=== USER'S CURRENT DATA (only this user's visible items) ===")
        lines.append("User ID: \(userId.uuidString)")

        if !tasks.isEmpty {
            lines.append("\nTASKS (\(tasks.count)):")
            for t in tasks.prefix(15) {
                let status = t.taskStatus.displayName
                let priority = t.taskPriority.rawValue
                let assignee = t.assignedFullName ?? "unassigned"
                let creator = t.creatorFullName ?? ""
                let projectInfo = t.projectName ?? "no project"
                let address = t.projectLocation ?? ""
                if address.isEmpty, let pid = t.projectId,
                   let proj = projects.first(where: { $0.id == pid }) {
                    let resolved = proj.meta.string("location") ?? ""
                    if !resolved.isEmpty {
                        var line = "- \(t.name) | status: \(status) | priority: \(priority) | assignee: \(assignee) | project: \(projectInfo) | project address: \(resolved)"
                        let location = t.locationPath ?? t.locationName ?? ""
                        if !location.isEmpty { line += " | unit/location: \(location)" }
                        let dueStr = t.dueDate.map { Formatters.dateTimeShort.string(from: $0) } ?? "no due date"
                        line += " | due: \(dueStr)"
                        if !creator.isEmpty { line += " | created by: \(creator)" }
                        if let mat = t.materialsNeeded, !mat.isEmpty { line += " | materials: \(mat)" }
                        line += " | id: \(t.id.uuidString)"
                        lines.append(line)
                        continue
                    }
                }
                let location = t.locationPath ?? t.locationName ?? ""
                let dueStr = t.dueDate.map { Formatters.dateTimeShort.string(from: $0) } ?? "no due date"
                var line = "- \(t.name) | status: \(status) | priority: \(priority) | assignee: \(assignee) | project: \(projectInfo)"
                if !address.isEmpty { line += " | project address: \(address)" }
                if !location.isEmpty { line += " | unit/location: \(location)" }
                line += " | due: \(dueStr)"
                if !creator.isEmpty { line += " | created by: \(creator)" }
                if let mat = t.materialsNeeded, !mat.isEmpty { line += " | materials: \(mat)" }
                line += " | id: \(t.id.uuidString)"
                lines.append(line)
            }
        } else {
            lines.append("\nTASKS: none")
        }

        if !projects.isEmpty {
            lines.append("\nPROJECTS (\(projects.count)):")
            for p in projects.prefix(15) {
                let loc = p.displayLocation
                let active = p.isProjectActive ? "Active" : "Inactive"
                lines.append("- \(p.name) | address: \(loc) | status: \(active) | id: \(p.id.uuidString)")
            }
        }

        if !tools.isEmpty {
            lines.append("\nTOOLS (\(tools.count)):")
            for tool in tools.prefix(25) {
                let status = tool.itemStatus.rawValue
                let cat = tool.categoryName ?? "uncategorized"
                let bundle = tool.bundleName ?? ""
                var line = "- \(tool.name) | status: \(status) | category: \(cat)"
                if !bundle.isEmpty { line += " | bundle: \(bundle)" }
                if let sn = tool.serialNumber { line += " | serial: \(sn)" }
                lines.append(line)
            }
        }

        if !supplies.isEmpty {
            lines.append("\nSUPPLIES (\(supplies.count)):")
            for s in supplies.prefix(15) {
                let qty = s.quantityDisplay
                lines.append("- \(s.name) | qty: \(qty)")
            }
        }

        return lines.joined(separator: "\n")
    }

    // MARK: - Command Parsing

    private struct ParseResult {
        let command: AICommand
        let rawText: String?
        let responseContext: ResponseContext?
    }

    private func parseCommand(from prompt: String, history: [ChatMessage] = [], apiKey: String, context: String, trace: Trace? = nil) async throws -> ParseResult {
        let systemPrompt = """
        You are Fezer AI — a sharp, action-oriented assistant inside a construction management app.
        Be concise. Be useful. No fluff.

        You have access to the user's live data below. Use it to answer questions accurately.

        \(context)

        === INSTRUCTIONS ===

        Analyze the user's request and respond with a JSON command:
        {
            "type": "<command_type>",
            "parameters": { ... }
        }

        Available command types:
        - "createProject": params: name, location, description
        - "createTask": params: title, project (name), projectAddress, description, priority, person, dueDate
        - "assignTask": params: task (title), person
        - "listProjects": params: (none)
        - "listTasks": params: project (optional), mine (bool), includeCompleted (bool)
        - "completeTask": params: task (title), hoursLogged (optional)
        - "updateTask": params: task (title), title, status, person
        - "deleteTask": params: task (title)
        - "listTools": params: category (optional), search (optional)
        - "listSupplies": params: search (optional)
        - "getTaskDetail": params: task (title or partial match)
        - "getProjectDetail": params: project (name or partial match)
        - "taskInventory": params: task (title) — tools/supplies allocated to a task
        - "createNote": params: title (optional), body — routes to the clipboard / scratchpad. Use for free-form capture, reminders to yourself, observations, lists that are NOT to be executed.
        - "createCompany": params: name — only when user explicitly asks to create a company/org/workspace.
        - "updateCompany": params: company (name to match), newName, statement, address, phone, website, email — only set the fields the user actually mentioned.
        - "unknown": for questions you can answer from the context data above

        CRITICAL RULES:
        1. ALL data shown above belongs to THIS user only. Only reference data that appears above.
        2. When a user asks about tools, supplies, inventory → use listTools/listSupplies/taskInventory
        3. When a user asks "what do I need for task X" → use taskInventory
        4. When asking about a specific task's details → use getTaskDetail
        5. When asking about a project's details, address → use getProjectDetail
        6. For informational questions you CAN answer from the context data (like "how many DeWalt tools", "what's my next task", "tell me about my projects") → respond with type "unknown" and put your natural-language answer in the "answer" parameter
        7. When mentioning tasks with locations, ALWAYS include the PROJECT ADDRESS (not just the unit/room name). The unit/location is WHERE within the project, the project address is WHERE to physically go.
        8. NEVER invent or hallucinate data. If a field is empty or missing, say so. Only use data from the context above.
        9. When user asks "my tasks" or "tasks I have" or any task question without specifying someone else → always scope to their tasks (listTasks with mine=true, or answer from context)
        10. When user asks about a task and you have creator info from context, include who created/assigned it

        ROUTING RULES (DECIDE BETWEEN note / task / project / company):
        - "jot down", "note", "remember", "capture", "write down", "add to clipboard", "for my notes" → createNote
        - "remind me to …", "I need to …", "task to …", "schedule …", "assign … to someone" → createTask
        - "new project", "create project", "start project", "set up a project" → createProject
        - "create company", "new company", "new workspace", "new organization" → createCompany
        - "update the company", "change company address/phone/email/website", "rename the company" → updateCompany
        - If the content is observational or a personal reminder with no clear deliverable, lean createNote.
        - If the content names an assignee, deadline, or specific outcome, lean createTask.
        - NEVER create a task when the user asked for a note. NEVER create a note when the user asked for a task.

        When type is "unknown" and you can answer from context:
        {"type": "unknown", "parameters": {"answer": "Your helpful answer here using the real data above"}}

        When the request is truly unclear:
        {"type": "unknown", "parameters": {}}

        Respond ONLY with valid JSON. No markdown, no explanations.
        """

        let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent?key=\(apiKey)")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        var contentMessages: [[String: Any]] = []
        for m in history.suffix(10) {
            let role = (m.senderType == .user) ? "user" : "model"
            contentMessages.append(["role": role, "parts": [["text": m.content]]])
        }
        contentMessages.append(["role": "user", "parts": [["text": prompt]]])

        let requestBody: [String: Any] = [
            "systemInstruction": [
                "role": "system",
                "parts": [["text": systemPrompt]]
            ],
            "contents": contentMessages,
            // Gemini 2.5 Flash counts invisible "thinking" tokens against `maxOutputTokens`.
            // For a JSON-classification task we don't need reasoning; disabling thinking and
            // raising the cap prevents silent mid-JSON truncation.
            "generationConfig": [
                "temperature": 0.2,
                "maxOutputTokens": 4096,
                "responseMimeType": "application/json",
                "thinkingConfig": ["thinkingBudget": 0]
            ]
        ]

        request.httpBody = try JSONSerialization.data(withJSONObject: requestBody)
        trace?.log("parse request prepared with \(contentMessages.count) content messages")
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: request)
        } catch {
            // Connection drops, timeouts, DNS — treat as transient so the caller can retry or show a clean unavailable message.
            trace?.log("parse network error: \(error.localizedDescription)")
            throw AIError.serviceUnavailable("AI service is temporarily unavailable. Please try again.")
        }

        guard let httpResponse = response as? HTTPURLResponse,
              (200...299).contains(httpResponse.statusCode) else {
            let status = (response as? HTTPURLResponse)?.statusCode ?? -1
            if let body = String(data: data, encoding: .utf8) {
                self.lastError = "HTTP \(status): \(body)"
                trace?.log("parse HTTP failure: \(self.lastError ?? "unknown")")
            }
            // Transient: 5xx server-side, 429 rate-limit, -1 for network. Treat distinctly from a genuinely
            // malformed parser response so the UI can show "try again" rather than pretending to reason.
            if status >= 500 || status == 429 || status == -1 {
                throw AIError.serviceUnavailable("AI service is temporarily unavailable. Please try again.")
            }
            throw AIError.invalidCommand
        }

        let root = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        if let pf = root?["promptFeedback"] as? [String: Any],
           let reason = pf["blockReason"] as? String {
            self.lastError = "AI blocked: \(reason)"
            throw AIError.invalidCommand
        }
        guard let json = root,
              let candidates = json["candidates"] as? [[String: Any]],
              let firstCandidate = candidates.first,
              let content = firstCandidate["content"] as? [String: Any],
              let parts = content["parts"] as? [[String: Any]],
              let firstPart = parts.first,
              let text = firstPart["text"] as? String else {
            throw AIError.invalidCommand
        }

        let cleanedText = text
            .replacingOccurrences(of: "```json", with: "")
            .replacingOccurrences(of: "```", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        trace?.log("raw parser reply: \(cleanedText)")

        guard let commandData = cleanedText.data(using: .utf8),
              let commandDict = try? JSONSerialization.jsonObject(with: commandData) as? [String: Any],
              let typeString = commandDict["type"] as? String,
              let parameters = commandDict["parameters"] as? [String: Any] else {
            trace?.log("parser reply was not valid command JSON; returning unknown")
            return ParseResult(command: AICommand(type: .unknown, parameters: [:]), rawText: cleanedText, responseContext: nil)
        }

        let commandType = AICommand.AICommandType(rawValue: typeString) ?? .unknown
        trace?.log("parsed command: type=\(commandType.rawValue), parameters=\(parameters)")

        if commandType == .unknown, let answer = parameters["answer"] as? String, !answer.isEmpty {
            return ParseResult(command: AICommand(type: .unknown, parameters: parameters), rawText: answer, responseContext: nil)
        }

        return ParseResult(command: AICommand(type: commandType, parameters: parameters), rawText: cleanedText, responseContext: nil)
    }

    // MARK: - Contextual Conversation

    private func respondWithContext(_ prompt: String, history: [ChatMessage] = [], apiKey: String, context: String) async throws -> String {
        let system = """
        You are Fezer AI — a sharp, helpful assistant in a construction management app.
        Below is the user's live data. Use it to answer their question accurately.
        Be concise — 1-3 sentences. Use bullet points for lists. No boilerplate.
        When referring to tasks at specific locations, always include the PROJECT ADDRESS, not just the unit number.
        If you don't know something, say so briefly.

        \(context)
        """

        let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent?key=\(apiKey)")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        var contentMessages: [[String: Any]] = []
        for m in history.suffix(10) {
            let role = (m.senderType == .user) ? "user" : "model"
            contentMessages.append(["role": role, "parts": [["text": m.content]]])
        }
        contentMessages.append(["role": "user", "parts": [["text": prompt]]])

        let body: [String: Any] = [
            "systemInstruction": [
                "role": "system",
                "parts": [["text": system]]
            ],
            "contents": contentMessages,
            // 2.5 Flash thinking-token trap (see notes above): disable reasoning, raise cap so
            // multi-sentence answers aren't cut off mid-word.
            "generationConfig": [
                "temperature": 0.4,
                "maxOutputTokens": 2048,
                "thinkingConfig": ["thinkingBudget": 0]
            ]
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            let bodyText = String(data: data, encoding: .utf8) ?? ""
            self.lastError = "HTTP \((response as? HTTPURLResponse)?.statusCode ?? -1): \(bodyText)"
            throw AIError.executionFailed("Context response failed: \(summarizeErrorBody(bodyText))")
        }
        if let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] {
            if let pf = json["promptFeedback"] as? [String: Any],
               let reason = pf["blockReason"] as? String {
                self.lastError = "AI blocked: \(reason)"
                throw AIError.executionFailed("Context response blocked: \(reason)")
            }
            if let candidates = json["candidates"] as? [[String: Any]],
               let first = candidates.first,
               let content = first["content"] as? [String: Any],
               let parts = content["parts"] as? [[String: Any]],
               let text = parts.first?["text"] as? String {
                return text.trimmingCharacters(in: .whitespacesAndNewlines)
            }
        }
        throw AIError.executionFailed("Context response came back empty")
    }
}

private extension AIControlService {
    func describe(_ error: Error) -> String {
        if let localized = error as? LocalizedError, let description = localized.errorDescription {
            return description
        }
        return String(describing: error)
    }

    func summarizeErrorBody(_ body: String, maxLength: Int = 220) -> String {
        let compact = body
            .replacingOccurrences(of: "\n", with: " ")
            .replacingOccurrences(of: "  ", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard compact.count > maxLength else { return compact }
        return String(compact.prefix(maxLength)) + "..."
    }

    func userVisibleFailureMessage(primaryError: Error, fallbackError: Error) -> String {
        let primary = describe(primaryError)
        let fallback = describe(fallbackError)

        if primary.contains("missing API key") || fallback.contains("missing API key") {
            return "AI is not configured on this build. Add the Gemini API key and try again."
        }
        if primary.contains("blocked") || fallback.contains("blocked") {
            return "The AI provider blocked this request. Try rewording it more plainly."
        }

        let detail = lastError ?? fallback
        return "I couldn't process that request. Check the Xcode terminal for the AI trace. Failure: \(summarizeErrorBody(detail, maxLength: 140))"
    }

    func makeProposal(for command: AICommand, sourcePrompt: String) -> AIProposalCard {
        let kind = command.type.rawValue
        let summary: String
        let title: String
        let pills: [String]
        let fields: [AIProposalField]
        let approvalLabel: String
        // Track which labels the AI filled in from context rather than from the raw prompt.
        let promptLower = sourcePrompt.lowercased()
        var inferredLabels: [String] = []
        var missingRequired: [String] = []
        var sideEffects: [String] = []

        func markIfInferred(label: String, value: String?) {
            guard let value = value?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty else { return }
            if !promptLower.contains(value.lowercased()) {
                inferredLabels.append(label)
            }
        }

        switch command.type {
        case .createTask:
            let taskTitle = command.string("title") ?? "New task"
            // AI occasionally emits slashed keys like `unit/location`. Check all aliases so we don't drop it.
            let unitLocation = command.string("unit/location")
                ?? command.string("location")
                ?? command.string("locationName")
                ?? command.string("unit")
            title = taskTitle
            summary = "Task proposal ready for review."
            pills = compactPills(["Create", "Task", command.string("priority")?.capitalized])
            fields = compactFields([
                ("Title", taskTitle),
                ("Project", command.string("project")),
                ("Address", command.string("projectAddress")),
                ("Location", unitLocation),
                ("Assign to", command.string("person")),
                ("Due", command.string("dueDate")),
                ("Priority", command.string("priority")?.capitalized),
                ("Description", command.string("description"))
            ])
            approvalLabel = "Create task"
            markIfInferred(label: "Project", value: command.string("project"))
            markIfInferred(label: "Address", value: command.string("projectAddress"))
            markIfInferred(label: "Location", value: unitLocation)
            markIfInferred(label: "Assign to", value: command.string("person"))
            markIfInferred(label: "Due", value: command.string("dueDate"))
            markIfInferred(label: "Description", value: command.string("description"))
            if command.string("title") == nil { missingRequired.append("Title") }
            if let p = command.string("person"), !p.isEmpty {
                sideEffects.append("Notifies \(p) of the assignment.")
            }
            if command.string("dueDate") != nil {
                sideEffects.append("Adds a due-date reminder event.")
            }

        case .createProject:
            let projectName = command.string("name") ?? "New project"
            title = projectName
            summary = "Project proposal ready for review."
            pills = compactPills(["Create", "Project"])
            fields = compactFields([
                ("Name", projectName),
                ("Location", command.string("location")),
                ("Description", command.string("description"))
            ])
            approvalLabel = "Create project"
            markIfInferred(label: "Location", value: command.string("location"))
            markIfInferred(label: "Description", value: command.string("description"))
            if command.string("name") == nil { missingRequired.append("Name") }
            sideEffects.append("Creates the project under your active workspace.")

        case .assignTask:
            let taskTitle = command.string("task") ?? "Task"
            let person = command.string("person") ?? "Assignee"
            title = "Assign \(taskTitle)"
            summary = "Assignment proposal ready for review."
            pills = compactPills(["Assign", "Task"])
            fields = compactFields([
                ("Task", taskTitle),
                ("Assign to", person)
            ])
            approvalLabel = "Assign task"
            if command.string("task") == nil { missingRequired.append("Task") }
            if command.string("person") == nil { missingRequired.append("Assign to") }
            sideEffects.append("Notifies \(person) of the assignment.")

        case .updateTask:
            let taskTitle = command.string("task") ?? "Task"
            title = "Update \(taskTitle)"
            summary = "Task update proposal ready for review."
            pills = compactPills(["Update", "Task"])
            fields = compactFields([
                ("Task", taskTitle),
                ("New title", command.string("title")),
                ("Status", command.string("status")),
                ("Assign to", command.string("person"))
            ])
            approvalLabel = "Apply update"
            if command.string("task") == nil { missingRequired.append("Task") }
            if command.string("title") == nil && command.string("status") == nil && command.string("person") == nil {
                missingRequired.append("At least one change")
            }

        case .deleteTask:
            let taskTitle = command.string("task") ?? "Task"
            title = "Delete \(taskTitle)"
            summary = "Deletion proposal ready for review."
            pills = compactPills(["Delete", "Task"])
            fields = compactFields([
                ("Task", taskTitle)
            ])
            approvalLabel = "Delete task"
            if command.string("task") == nil { missingRequired.append("Task") }
            sideEffects.append("Removes the task and its event history.")

        case .completeTask:
            let taskTitle = command.string("task") ?? "Task"
            title = "Complete \(taskTitle)"
            summary = "Completion proposal ready for review."
            pills = compactPills(["Complete", "Task"])
            fields = compactFields([
                ("Task", taskTitle),
                ("Hours logged", command.string("hoursLogged"))
            ])
            approvalLabel = "Complete task"
            if command.string("task") == nil { missingRequired.append("Task") }
            sideEffects.append("Marks the task complete and notifies the creator if different.")

        case .createNote:
            let noteTitle = command.string("title") ?? defaultNoteTitle(from: command.string("body"))
            let body = command.string("body") ?? command.string("content") ?? ""
            title = noteTitle.isEmpty ? "New note" : noteTitle
            summary = "Note ready for your clipboard."
            pills = compactPills(["Capture", "Note"])
            fields = compactFields([
                ("Title", noteTitle),
                ("Body", body.count > 240 ? String(body.prefix(240)) + "…" : body)
            ])
            approvalLabel = "Save to clipboard"
            if command.string("title") == nil, !noteTitle.isEmpty { inferredLabels.append("Title") }
            if body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && noteTitle.isEmpty {
                missingRequired.append("Title or body")
            }
            sideEffects.append("Syncs with the clipboard the next time you open it.")

        case .createCompany:
            let companyName = command.string("name") ?? "New company"
            title = companyName
            summary = "Company proposal ready for review."
            pills = compactPills(["Create", "Company"])
            fields = compactFields([
                ("Name", companyName)
            ])
            approvalLabel = "Create company"
            if command.string("name") == nil { missingRequired.append("Name") }
            sideEffects.append("Creates a new organization with you as owner.")

        case .updateCompany:
            let ref = command.string("company") ?? command.string("name") ?? "Company"
            title = "Update \(ref)"
            summary = "Company update ready for review."
            pills = compactPills(["Update", "Company"])
            fields = compactFields([
                ("Company", ref),
                ("New name", command.string("newName") ?? command.string("rename")),
                ("Statement", command.string("statement")),
                ("Address", command.string("address")),
                ("Phone", command.string("phone")),
                ("Website", command.string("website")),
                ("Email", command.string("email"))
            ])
            approvalLabel = "Apply update"
            if command.string("company") == nil && command.string("name") == nil { missingRequired.append("Company") }
            let anyUpdate = ["newName", "rename", "statement", "address", "phone", "website", "email"]
                .contains { command.string($0) != nil }
            if !anyUpdate { missingRequired.append("At least one change") }

        default:
            title = "Review action"
            summary = "Review this proposal before Fezer makes the change."
            pills = compactPills(["Review"])
            fields = compactFields([])
            approvalLabel = "Approve"
        }

        let inputVersion = ProposalVersion(kind: .input, input: sourcePrompt, snapshot: nil, fields: [])
        let proposalVersion = ProposalVersion(
            kind: .proposal,
            input: nil,
            snapshot: command.payload,
            fields: fields,
            note: "AI proposal"
        )

        return AIProposalCard(
            kind: kind,
            title: title,
            summary: summary,
            pills: pills,
            fields: fields,
            sourcePrompt: sourcePrompt,
            command: command.payload,
            approvalLabel: approvalLabel,
            status: .pending,
            inferredFields: inferredLabels,
            missingRequired: missingRequired,
            sideEffects: sideEffects,
            versions: [inputVersion, proposalVersion],
            executedObjectId: nil
        )
    }

    func defaultNoteTitle(from body: String?) -> String {
        guard let body = body?.trimmingCharacters(in: .whitespacesAndNewlines), !body.isEmpty else { return "" }
        let firstLine = body.split(separator: "\n").first.map(String.init) ?? body
        return String(firstLine.trimmingCharacters(in: .whitespaces).prefix(60))
    }

    func compactPills(_ values: [String?]) -> [String] {
        values.compactMap {
            guard let value = $0?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty else { return nil }
            return value
        }
    }

    func compactFields(_ values: [(String, String?)]) -> [AIProposalField] {
        values.compactMap { label, value in
            guard let value = value?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty else { return nil }
            return AIProposalField(label: label, value: value)
        }
    }
}

private extension AICommand {
    var requiresApproval: Bool {
        switch type {
        case .createProject, .createTask, .assignTask, .completeTask, .updateTask, .deleteTask,
             .createNote, .createCompany, .updateCompany:
            return true
        case .listProjects, .listTasks, .listTools, .listSupplies, .getTaskDetail, .getProjectDetail, .taskInventory, .unknown:
            return false
        }
    }

    func string(_ key: String) -> String? {
        guard let value = parameters[key] else { return nil }
        if let string = value as? String { return string }
        if let number = value as? Double { return String(number) }
        if let number = value as? Int { return String(number) }
        return nil
    }
}

private extension AIProposalCard {
    var jsonObject: [String: Any] {
        guard let data = try? JSONEncoder().encode(self),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return [:]
        }
        return object
    }
}
