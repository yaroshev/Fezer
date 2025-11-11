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
        // Heuristic quick replies (premade prompts) - only if no history
        if history.isEmpty {
            let lower = prompt.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if ["hi", "hello", "hey", "yo"].contains(lower) || lower.hasPrefix("hi ") || lower.hasPrefix("hello ") {
                return "Hi! What can I help you do today? I can create projects and tasks, assign work, and answer things like 'How many projects do I have?'."
            }
            if lower.contains("what can you do") || lower.contains("help") || lower == "?" {
                return "I can: 1) create projects, 2) create/assign tasks, 3) tell you project/task stats, 4) find projects by name/address. Try: 'Create a task \"Pour concrete\" in Downtown Office and assign to John.'"
            }
        }
        
        let apiKey = config.apiKey
        
        isProcessing = true
        lastError = nil
        defer { isProcessing = false }
        
        do {
            // If configured, try structured command parsing with full history
            if let key = apiKey {
                let command = try await parseCommand(from: prompt, history: history, apiKey: key)
                if command.type == .unknown {
                    // Answer conversationally with full history
                    return try await respondConversationally(prompt, history: history, apiKey: key)
                }
                let result = try await executor.execute(command)
                return result
            } else {
                // Not configured → explicit error, no canned fallback
                return "AI unavailable: missing API key."
            }
        } catch {
            // Parsing failed → try conversational answer with full history, else return explicit error
            if let key = apiKey {
                do { return try await respondConversationally(prompt, history: history, apiKey: key) } catch { /* swallow and fall through */ }
            }
            lastError = error.localizedDescription
            return "AI error: \(error.localizedDescription)"
        }
    }
    
    // MARK: - Command Parsing
    
    private func parseCommand(from prompt: String, history: [ChatMessage] = [], apiKey: String) async throws -> AICommand {
        // Use Gemini API to parse the command
        let systemPrompt = """
        You are Fezer AI, a friendly, action-oriented assistant inside a construction management app.
        - Be concise and confident.
        - If the request is ambiguous, ask ONE short clarifying question instead of refusing.
        - Prefer taking action.
        
        Analyze the user's request and extract a command in JSON format with this structure:
        {
            "type": "createProject" | "createTask" | "assignTask" | "unknown",
            "parameters": {
                // For createProject:
                "name": "project name",
                "location": "address or location",
                "description": "optional description"
                
                // For createTask:
                "title": "task title",
                "project": "project name" OR "projectAddress": "project address",
                "description": "optional description",
                "priority": "urgent" | "high" | "medium" | "low",
                "person": "person name to assign to",
                "dueDate": "ISO8601 date string"
                
                // For assignTask:
                "task": "task title or description",
                "person": "person name"
            }
        }
        
        Important rules:
        - Extract project names/addresses exactly as mentioned
        - Extract person names (first name, last name, or email)
        - If user wants to create AND assign in one go, use createTask with "person" parameter
        - For dates, use ISO8601 format: "2024-12-25T00:00:00Z"
        
        Examples:
        - "Create a project called 'Downtown Office' at 123 Main St" 
          → {"type": "createProject", "parameters": {"name": "Downtown Office", "location": "123 Main St"}}
        - "Create a task 'Install windows' in the Downtown Office project" 
          → {"type": "createTask", "parameters": {"title": "Install windows", "project": "Downtown Office"}}
        - "Create a task at the project at 123 Main St to paint walls and assign it to John" 
          → {"type": "createTask", "parameters": {"title": "paint walls", "projectAddress": "123 Main St", "person": "John"}}
        - "Assign 'Install windows' to John Smith" 
          → {"type": "assignTask", "parameters": {"task": "Install windows", "person": "John Smith"}}
        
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
            throw AIError.invalidCommand
        }
        
        let commandType: AICommand.AICommandType
        switch typeString {
        case "createProject":
            commandType = .createProject
        case "createTask":
            commandType = .createTask
        case "assignTask":
            commandType = .assignTask
        default:
            commandType = .unknown
        }
        
        return AICommand(type: commandType, parameters: parameters)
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
