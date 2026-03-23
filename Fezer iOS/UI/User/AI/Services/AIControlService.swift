import Foundation

/// Main AI service for controlling the app via natural language prompts
@MainActor
class AIControlService: ObservableObject {
    static let shared = AIControlService()
    
    @Published var isProcessing = false
    @Published var lastError: String?
    
    private let config = AIConfig.shared
    private let executor = AICommandExecutor.shared
    
    private init() {}
    
    /// Process a user prompt with full conversation history and execute the appropriate commands
    func processPrompt(_ prompt: String, history: [ChatMessage] = []) async -> String {
        let lower = prompt.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if ["hi", "hello", "hey", "yo"].contains(lower) || lower.hasPrefix("hi ") || lower.hasPrefix("hello ") {
            return "Hi! I'm your Fezer assistant. I can create and list projects, create/assign/complete tasks, and answer questions about your work. Try: \"List my projects\" or \"Create a task 'Pour concrete' in Downtown Office and assign to John.\""
        }
        if lower.contains("what can you do") || lower.contains("help") || lower == "?" {
            return "I can: **Create** projects and tasks. **List** projects and tasks (yours, by project, or all). **Assign** tasks to people. **Complete** or **update** tasks. **Delete** tasks. Try: \"List my tasks\" or \"Complete the task 'Install windows'\" or \"Create a project called New Building at 123 Main St.\""
        }
        
        guard let key = config.apiKey else {
            return "AI unavailable: missing API key."
        }
        
        isProcessing = true
        lastError = nil
        defer { isProcessing = false }
        
        do {
            let parseResult = try await parseCommand(from: prompt, history: history, apiKey: key)
            if parseResult.command.type == .unknown {
                if let raw = parseResult.rawText { return raw }
                return try await respondConversationally(prompt, history: history, apiKey: key)
            }
            return try await executor.execute(parseResult.command)
        } catch {
            do {
                return try await respondConversationally(prompt, history: history, apiKey: key)
            } catch let fallbackError {
                lastError = fallbackError.localizedDescription
                return "AI error: \(fallbackError.localizedDescription)"
            }
        }
    }
    
    // MARK: - Command Parsing
    
    private struct ParseResult {
        let command: AICommand
        let rawText: String?
    }
    
    private func parseCommand(from prompt: String, history: [ChatMessage] = [], apiKey: String) async throws -> ParseResult {
        // Use Gemini API to parse the command
        let systemPrompt = """
        You are Fezer AI, a friendly, action-oriented assistant inside a construction management app.
        - Be concise and confident.
        - If the request is ambiguous, ask ONE short clarifying question instead of refusing.
        - Prefer taking action.
        
        Analyze the user's request and extract a command in JSON format with this structure:
        {
            "type": "createProject" | "createTask" | "assignTask" | "listProjects" | "listTasks" | "completeTask" | "updateTask" | "deleteTask" | "unknown",
            "parameters": {
                // createProject: "name", "location", "description"
                // createTask: "title", "project" or "projectAddress", "description", "priority", "person", "dueDate"
                // assignTask: "task", "person"
                // listProjects: (no params)
                // listTasks: "project" (optional), "mine" or "assignedTo": "me" (optional), "includeCompleted" (optional bool)
                // completeTask: "task", "hoursLogged" (optional)
                // updateTask: "task", "title", "status", "person" (optional - any to update)
                // deleteTask: "task"
            }
        }
        
        Important rules:
        - Extract project names/addresses exactly as mentioned
        - Extract person names (first name, last name, or email)
        - If user wants to create AND assign in one go, use createTask with "person" parameter
        - For dates, use ISO8601 format: "2024-12-25T00:00:00Z"
        
        Examples:
        - "How many projects do I have?" / "List my projects" → {"type": "listProjects", "parameters": {}}
        - "List my tasks" / "What tasks are assigned to me?" → {"type": "listTasks", "parameters": {"mine": true}}
        - "List tasks in Downtown Office" → {"type": "listTasks", "parameters": {"project": "Downtown Office"}}
        - "Create a project called 'Downtown Office' at 123 Main St" → {"type": "createProject", "parameters": {"name": "Downtown Office", "location": "123 Main St"}}
        - "Create a task 'Install windows' in Downtown Office" → {"type": "createTask", "parameters": {"title": "Install windows", "project": "Downtown Office"}}
        - "Complete the task 'Install windows'" → {"type": "completeTask", "parameters": {"task": "Install windows"}}
        - "Assign 'Install windows' to John Smith" → {"type": "assignTask", "parameters": {"task": "Install windows", "person": "John Smith"}}
        - "Delete the task 'Old task'" → {"type": "deleteTask", "parameters": {"task": "Old task"}}
        
        Respond ONLY with valid JSON. No markdown, no explanations, just the JSON object.
        """
        
        // Call Gemini API
        let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent?key=\(apiKey)")!
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        // Build conversation history for context
        var contentMessages: [[String: Any]] = []
        for m in history {
            let role = (m.senderType == .user) ? "user" : "model"
            contentMessages.append(["role": role, "parts": [["text": m.content]]])
        }
        // Add current prompt
        contentMessages.append(["role": "user", "parts": [["text": prompt]]])
        
        let requestBody: [String: Any] = [
            "systemInstruction": [
                "role": "system",
                "parts": [["text": systemPrompt]]
            ],
            "contents": contentMessages,
            "generationConfig": [
                "temperature": 0.3,
                "maxOutputTokens": 500
            ]
        ]
        
        request.httpBody = try JSONSerialization.data(withJSONObject: requestBody)
        
        let (data, response) = try await URLSession.shared.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse,
              (200...299).contains(httpResponse.statusCode) else {
            if let body = String(data: data, encoding: .utf8) {
                self.lastError = "HTTP \( (response as? HTTPURLResponse)?.statusCode ?? -1 ): \(body)"
            }
            throw AIError.invalidCommand
        }
        
        // Parse response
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
        
        // Extract JSON from response (remove markdown code blocks if present)
        let cleanedText = text
            .replacingOccurrences(of: "```json", with: "")
            .replacingOccurrences(of: "```", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        
        guard let commandData = cleanedText.data(using: .utf8),
              let commandDict = try? JSONSerialization.jsonObject(with: commandData) as? [String: Any],
              let typeString = commandDict["type"] as? String,
              let parameters = commandDict["parameters"] as? [String: Any] else {
            return ParseResult(command: AICommand(type: .unknown, parameters: [:]), rawText: cleanedText)
        }
        
        let commandType: AICommand.AICommandType
        switch typeString {
        case "createProject": commandType = .createProject
        case "createTask": commandType = .createTask
        case "assignTask": commandType = .assignTask
        case "listProjects": commandType = .listProjects
        case "listTasks": commandType = .listTasks
        case "completeTask": commandType = .completeTask
        case "updateTask": commandType = .updateTask
        case "deleteTask": commandType = .deleteTask
        default: commandType = .unknown
        }
        
        return ParseResult(command: AICommand(type: commandType, parameters: parameters), rawText: cleanedText)
    }

    // MARK: - Conversational fallback
    private func respondConversationally(_ prompt: String, history: [ChatMessage] = [], apiKey: String) async throws -> String {
        let system = "You are Fezer AI. Be friendly, clear, and helpful. Answer directly in one or two sentences. When the user's intent is unclear, ask one short clarifying question. Avoid boilerplate like 'As an AI'."
        let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent?key=\(apiKey)")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        // Build full conversation history for context
        var contentMessages: [[String: Any]] = []
        for m in history {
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
            "generationConfig": ["temperature": 0.7, "maxOutputTokens": 200]
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            let bodyText = String(data: data, encoding: .utf8) ?? ""
            self.lastError = "HTTP \( (response as? HTTPURLResponse)?.statusCode ?? -1 ): \(bodyText)"
            return "AI request failed (HTTP \( (response as? HTTPURLResponse)?.statusCode ?? -1 )): \(bodyText)"
        }
        if let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] {
            if let pf = json["promptFeedback"] as? [String: Any],
               let reason = pf["blockReason"] as? String {
                self.lastError = "AI blocked: \(reason)"
                return "AI blocked: \(reason)"
            }
            if let candidates = json["candidates"] as? [[String: Any]],
               let first = candidates.first,
               let content = first["content"] as? [String: Any],
               let parts = content["parts"] as? [[String: Any]],
               let text = parts.first?["text"] as? String {
                return text.trimmingCharacters(in: .whitespacesAndNewlines)
            }
        }
        return "Sorry—I missed that. What would you like me to do?"
    }
}
