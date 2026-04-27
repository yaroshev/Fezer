import Foundation

// MARK: - Draft

/// AI + `Store` resolution output for plan creation (wizard state).
struct PlanIntentDraft: Sendable {
    var planActionSelection: PlanWizardActionSelection
    var whatNeedsToHappen: String
    var reviewWhat: [Obj]
    var reviewWhere: [Obj]
    var reviewWho: PlanWhoConfirmed
    var planStart: Date
    var planEnd: Date
    /// When false, the wizard shows the default window without opening the custom schedule panel.
    var scheduleCustomExpanded: Bool
}

// MARK: - Service

/// Parses a single natural-language line into structured plan fields using the same **Agent** schema + resolver
/// pipeline as the rest of the app (AI proposes JSON → `AgentResolver` hits `Store`).
@MainActor
enum PlanCreateIntentService {

    enum ServiceError: LocalizedError {
        case notSignedIn
        case parseFailed

        var errorDescription: String? {
            switch self {
            case .notSignedIn: return "Not signed in."
            case .parseFailed: return "Couldn’t understand that. Try rephrasing or use Build manually."
            }
        }
    }

    static func parseIntent(_ rawLine: String) async throws -> PlanIntentDraft {
        let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !line.isEmpty else {
            throw ServiceError.parseFailed
        }
        guard let user = AuthManager.shared.currentUser else {
            throw ServiceError.notSignedIn
        }
        let apiKey = AIConfig.shared.apiKey

        let orgId = try await ProfileContextStore.shared.resolvedWorkspaceOrgId()
        let orgName = ProfileContextStore.shared.activeCompany?.name ?? "Workspace"
        let orgMemberRows = try await Store.shared.members(orgId: orgId)
        let role = orgMemberRows.first(where: { $0.userId == user.id })?.role ?? .member

        let context = AgentContext(
            userId: user.id,
            userName: user.displayName,
            orgId: orgId,
            orgName: orgName,
            orgRole: role,
            timestamp: Date(),
            deviceLocation: nil
        )

        return try await parseIntentCore(
            line: line,
            context: context,
            user: user,
            preferLLM: apiKey != nil,
            apiKey: apiKey
        )
    }

    /// Primary path uses Gemini + `AgentIntent`; any failure falls back to a local heuristic intent (still resolved via `Store`).
    private static func parseIntentCore(
        line: String,
        context: AgentContext,
        user: User,
        preferLLM: Bool,
        apiKey: String?
    ) async throws -> PlanIntentDraft {
        let schema = try await AgentSchemaBuilder.build(message: line, context: context)

        if preferLLM, let apiKey {
            if let intent = await requestPlanIntentJSONLoose(
                userLine: line,
                schemaPrompt: schema.systemPrompt,
                apiKey: apiKey
            ) {
                let resolved = await AgentResolver.resolve(intent, context: context, schema: schema)
                return await buildDraftSafe(from: resolved, userLine: line, context: context, user: user)
            }
        }

        let heuristic = AgentIntent(action: .createTask, params: heuristicIntent(line).params, resolve: nil)
        let resolved = await AgentResolver.resolve(heuristic, context: context, schema: schema)
        return await buildDraftSafe(from: resolved, userLine: line, context: context, user: user)
    }

    // MARK: - Gemini → AgentIntent

    /// Returns `nil` when the model/network response can’t be used — caller falls back to heuristics (no user-facing error).
    private static func requestPlanIntentJSONLoose(
        userLine: String,
        schemaPrompt: String,
        apiKey: String
    ) async -> AgentIntent? {
        let appendix = """

        === PLAN CREATION (draft only) ===
        The user is starting a **field work plan** in the Plan wizard. Respond with action **create_task** only.
        Params must include:
        - title: short task title (3–8 words)
        - description: concrete on-site work (preserve the user’s wording)
        - plan_action_id: one of \(PlanCreateWizardActionCatalog.stepOneOptions.map(\.id).joined(separator: ", ")) — best verb match
        - priority: medium (unless clearly urgent)
        - materials_needed: optional comma-separated names of tools/supplies/bundles mentioned
        - start_date / due_date: ISO8601 if a time was implied; otherwise omit (the app defaults)

        Resolve refs for fuzzy names:
        - assignee → domain user when a person is named
        - location → domain object, object_type "site", when a job site / place name appears
        Omit resolve slots you cannot justify.

        Output ONLY valid JSON matching AgentIntent (action, params, resolve). No markdown.
        """

        let system = schemaPrompt + appendix
        guard let text = await generateGeminiJSONLoose(systemPrompt: system, userMessage: userLine, apiKey: apiKey),
              !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return nil
        }

        let cleaned = text
            .replacingOccurrences(of: "```json", with: "")
            .replacingOccurrences(of: "```", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        guard let data = cleaned.data(using: .utf8) else {
            return nil
        }

        if let intent = try? JSONDecoder().decode(AgentIntent.self, from: data) {
            return intent
        }
        return fallbackIntentLenient(originalLine: userLine, jsonLine: cleaned)
    }

    private static func fallbackIntentLenient(originalLine: String, jsonLine: String) -> AgentIntent? {
        guard let data = jsonLine.data(using: .utf8),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let actionStr = obj["action"] as? String,
              let action = AgentAction(rawValue: actionStr) else {
            return nil
        }

        var params: [String: JSONValue] = [:]
        if let p = obj["params"] as? [String: Any],
           let decoded = try? decodeJSONValues(p) {
            params = decoded
        }
        var resolve: [String: AgentRef]? = nil
        if let r = obj["resolve"] as? [String: Any],
           let m = try? decodeResolveMap(r) {
            resolve = m
        }
        return AgentIntent(action: action, params: params, resolve: resolve)
    }

    private static func decodeJSONValues(_ raw: [String: Any]) throws -> [String: JSONValue] {
        let data = try JSONSerialization.data(withJSONObject: raw)
        return try JSONDecoder().decode([String: JSONValue].self, from: data)
    }

    private static func decodeResolveMap(_ raw: [String: Any]) throws -> [String: AgentRef] {
        var out: [String: AgentRef] = [:]
        for (k, v) in raw {
            guard let sub = v as? [String: Any],
                  let hint = sub["hint"] as? String,
                  let domainStr = sub["domain"] as? String,
                  let domain = RefDomain(rawValue: domainStr) else { continue }
            let objType = sub["object_type"] as? String ?? sub["objectType"] as? String
            out[k] = AgentRef(hint: hint, domain: domain, objectType: objType)
        }
        return out
    }

    private static func heuristicIntent(_ line: String) -> AgentIntent {
        let short = String(line.prefix(96))
        let params: [String: JSONValue] = [
            "title": .string(short),
            "description": .string(line),
            "plan_action_id": .string(inferPlanActionId(from: line)),
            "priority": .string("medium"),
        ]
        return AgentIntent(action: .createTask, params: params, resolve: nil)
    }

    private static func inferPlanActionId(from line: String) -> String {
        let lower = line.lowercased()
        let scored = PlanCreateWizardActionCatalog.stepOneOptions.map { opt -> (String, Int) in
            let terms: [String]
            switch opt.id {
            case "build": terms = ["build", "construct", "frame", "erect"]
            case "get": terms = ["get", "pick up", "pickup", "fetch", "grab"]
            case "move": terms = ["move", "bring", "take", "deliver", "haul"]
            case "fix": terms = ["fix", "repair", "mend", "patch"]
            case "install": terms = ["install", "mount", "hang"]
            case "clean": terms = ["clean", "wipe", "sweep", "wash"]
            case "remove": terms = ["remove", "demo", "demolish", "strip", "take out"]
            case "inspect": terms = ["inspect", "check", "survey", "assess"]
            default: terms = []
            }
            let c = terms.filter { lower.contains($0) }.count
            return (opt.id, c)
        }
        let best = scored.max(by: { $0.1 < $1.1 })
        return (best?.1 ?? 0) > 0 ? best!.0 : "other"
    }

    /// Returns concatenated model text, or `nil` if the response is unusable.
    private static func generateGeminiJSONLoose(systemPrompt: String, userMessage: String, apiKey: String) async -> String? {
        let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent?key=\(apiKey)")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let body: [String: Any] = [
            "systemInstruction": [
                "role": "system",
                "parts": [["text": systemPrompt]]
            ],
            "contents": [["role": "user", "parts": [["text": userMessage]]]],
            // 2.5 Flash counts invisible reasoning tokens against `maxOutputTokens`. For a
            // schema-bound JSON intent extraction we don't need chain-of-thought; disabling it
            // reclaims the full budget for actual output and prevents truncated/invalid JSON.
            "generationConfig": [
                "temperature": 0.12,
                "maxOutputTokens": 4096,
                "responseMimeType": "application/json",
                "thinkingConfig": ["thinkingBudget": 0]
            ]
        ]
        guard let httpBody = try? JSONSerialization.data(withJSONObject: body) else { return nil }
        request.httpBody = httpBody

        let data: Data
        let response: URLResponse?
        do {
            (data, response) = try await URLSession.shared.data(for: request)
        } catch {
            return nil
        }
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            return nil
        }
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }
        if let pf = root["promptFeedback"] as? [String: Any],
           pf["blockReason"] != nil {
            return nil
        }
        return extractGeminiModelText(from: root)
    }

    /// Walks all `candidates` / `parts` — Gemini sometimes splits output across multiple parts.
    private static func extractGeminiModelText(from root: [String: Any]) -> String? {
        guard let candidates = root["candidates"] as? [[String: Any]] else { return nil }
        var chunks: [String] = []
        for candidate in candidates {
            guard let content = candidate["content"] as? [String: Any],
                  let parts = content["parts"] as? [[String: Any]] else { continue }
            for part in parts {
                if let t = part["text"] as? String, !t.isEmpty {
                    chunks.append(t)
                }
            }
        }
        let joined = chunks.joined().trimmingCharacters(in: .whitespacesAndNewlines)
        return joined.isEmpty ? nil : joined
    }

    // MARK: - Resolved → draft

    /// Builds a draft; material lookups and object reads never surface hard failures (empty slots → user edits in preview).
    private static func buildDraftSafe(
        from resolved: ResolvedIntent,
        userLine: String,
        context: AgentContext,
        user: User
    ) async -> PlanIntentDraft {
        let effective: ResolvedIntent
        switch resolved.action {
        case .createTask:
            effective = resolved
        case .answer:
            let hint = resolved.params.string("text") ?? userLine
            effective = ResolvedIntent(action: .createTask, params: heuristicIntent(hint).params, resolved: [:])
        default:
            effective = ResolvedIntent(action: .createTask, params: heuristicIntent(userLine).params, resolved: [:])
        }

        let planAction = planActionSelection(from: effective.params)

        let description = effective.params.string("description")
            ?? effective.params.string("title")
            ?? userLine

        let materialsList = effective.params.string("materials_needed") ?? ""
        let reviewWhat = await resolveMaterialObjectsSoft(materialsLine: materialsList)

        let reviewWhere: [Obj]
        if let loc = effective.resolved["location"], loc.isTerminal, let id = loc.uuid {
            if let o = try? await Store.shared.object(id: id), o.type == V2ObjectType.site.rawValue {
                reviewWhere = [o]
            } else {
                reviewWhere = []
            }
        } else {
            reviewWhere = []
        }

        let reviewWho = await resolveWho(resolved: effective, user: user)

        var planStart = effective.params.date("start_date") ?? effective.params.date("due_date")
        var planEnd = effective.params.date("due_date")
        if planStart == nil, planEnd != nil {
            planStart = planEnd!.addingTimeInterval(-3600)
        }

        let scheduleCustomExpanded: Bool
        if planStart == nil {
            let anchor = naturalLanguageScheduleAnchor(userLine, context: context)
            let seed = TimeDilatorView.snappedDate(for: anchor, zoom: 0)
            planStart = seed
            planEnd = seed.addingTimeInterval(3600)
            scheduleCustomExpanded = false
        } else {
            if planEnd == nil || planEnd! <= planStart! {
                planEnd = planStart!.addingTimeInterval(3600)
            }
            scheduleCustomExpanded = true
        }

        return PlanIntentDraft(
            planActionSelection: planAction,
            whatNeedsToHappen: description.trimmingCharacters(in: .whitespacesAndNewlines),
            reviewWhat: reviewWhat,
            reviewWhere: reviewWhere,
            reviewWho: reviewWho,
            planStart: planStart!,
            planEnd: planEnd!,
            scheduleCustomExpanded: scheduleCustomExpanded
        )
    }

    private static func planActionSelection(from params: [String: JSONValue]) -> PlanWizardActionSelection {
        let id = params.string("plan_action_id")?.lowercased()
        if let id, let match = PlanCreateWizardActionCatalog.stepOneOptions.first(where: { $0.id == id }) {
            return PlanWizardActionSelection(option: match)
        }
        let title = params.string("title") ?? ""
        let inferred = inferPlanActionId(from: title)
        if let match = PlanCreateWizardActionCatalog.stepOneOptions.first(where: { $0.id == inferred }) {
            return PlanWizardActionSelection(option: match)
        }
        if let other = PlanCreateWizardActionCatalog.stepOneOptions.first(where: { $0.id == "other" }) {
            return PlanWizardActionSelection(option: other)
        }
        return PlanWizardActionSelection(
            actionId: "other",
            displayLabel: "Other",
            internalKind: .other
        )
    }

    /// Quick hints when the model omits ISO dates — keeps “tomorrow …” lines from defaulting only to “now”.
    private static func naturalLanguageScheduleAnchor(_ userLine: String, context: AgentContext) -> Date {
        let lower = userLine.lowercased()
        let cal = Calendar.current
        let ref = context.timestamp
        if lower.contains("tomorrow") {
            let day = cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: ref)) ?? ref.addingTimeInterval(86400)
            return cal.date(bySettingHour: 9, minute: 0, second: 0, of: day)
                ?? day.addingTimeInterval(9 * 3600)
        }
        if lower.contains("today") {
            let dayStart = cal.startOfDay(for: ref)
            return max(ref, dayStart)
        }
        return ref
    }

    private static func resolveMaterialObjectsSoft(materialsLine: String) async -> [Obj] {
        let parts = materialsLine
            .components(separatedBy: CharacterSet(charactersIn: ",;"))
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        guard !parts.isEmpty else { return [] }

        var seen = Set<UUID>()
        var out: [Obj] = []
        for p in parts.prefix(8) {
            guard let hits = try? await Store.shared.searchObjects(query: p, type: nil, limit: 4) else { continue }
            guard let first = hits.first, seen.insert(first.id).inserted else { continue }
            out.append(first)
        }
        return out
    }

    private static func resolveWho(resolved: ResolvedIntent, user: User) async -> PlanWhoConfirmed {
        let assignee = resolved.resolved["assignee"]
        guard let rv = assignee, rv.isTerminal, let uid = rv.uuid else {
            return PlanWhoConfirmed(
                myself: true,
                wholeCompanies: [],
                users: [],
                contacts: [],
                participantTaskRoles: PlanParticipantTaskRoles()
            )
        }

        if uid == user.id {
            return PlanWhoConfirmed(
                myself: true,
                wholeCompanies: [],
                users: [],
                contacts: [],
                participantTaskRoles: PlanParticipantTaskRoles()
            )
        }
        if let u = try? await Store.shared.lookupUser(uid) {
            var pr = PlanParticipantTaskRoles()
            pr.users[uid] = .contributor
            return PlanWhoConfirmed(
                myself: false,
                wholeCompanies: [],
                users: [u],
                contacts: [],
                participantTaskRoles: pr
            )
        }

        return PlanWhoConfirmed(
            myself: true,
            wholeCompanies: [],
            users: [],
            contacts: [],
            participantTaskRoles: PlanParticipantTaskRoles()
        )
    }
}
