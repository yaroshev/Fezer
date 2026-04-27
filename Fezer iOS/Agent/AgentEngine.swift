import Foundation

// ============================================================================
// AGENT ENGINE — Public API for the AI agent pipeline.
// ============================================================================
//
// Usage (you couple the AI call and UI):
//
//   // 1. Build context from auth + device state
//   let context = AgentContext(userId: ..., orgId: ..., ...)
//
//   // 2. Build schema per message (runs filter, fetches only relevant data)
//   let schema = try await AgentEngine.buildSchema(
//       message: userMessage, context: context
//   )
//
//   // 3. Call your AI API with schema.systemPrompt + user message
//   //    Parse the AI response JSON into AgentIntent
//   let intent = try JSONDecoder().decode(AgentIntent.self, from: aiResponseData)
//
//   // 4. Process: resolve entities → plan or query
//   let response = await AgentEngine.process(intent, context: context, schema: schema)
//
//   // 5. Handle response
//   switch response {
//   case .plan(let plan):
//       // Show plan.summary + plan.steps to user for approval
//       // On approval:
//       let result = await AgentEngine.execute(plan, context: context)
//
//   case .queryResult(let qr):
//       // Display query results in UI
//
//   case .disambiguation(let resolved):
//       // Show resolved.ambiguities to user, let them pick
//       let picked = AgentEngine.disambiguate(resolved, picks: ["slot": pickedUUID])
//       let retry = await AgentEngine.processResolved(picked, context: context)
//
//   case .error(let msg):
//       // Show error
//   }
//
// ============================================================================

enum AgentEngine {

    /// Step 1 — Build schema from live org data, filtered to the message.
    /// Call per message. The filter narrows context so the AI sees only what matters.
    static func buildSchema(
        message: String,
        context: AgentContext
    ) async throws -> AgentSchema {
        try await AgentSchemaBuilder.build(message: message, context: context)
    }

    /// Step 2 — Process an intent parsed from AI output. Resolves entities, then plans or queries.
    static func process(
        _ intent: AgentIntent,
        context: AgentContext,
        schema: AgentSchema
    ) async -> AgentResponse {
        let resolved = await AgentResolver.resolve(intent, context: context, schema: schema)
        return await continueProcessing(resolved, context: context)
    }

    /// Step 2b — Re-process after disambiguation (user picked from candidates).
    static func processResolved(
        _ resolved: ResolvedIntent,
        context: AgentContext
    ) async -> AgentResponse {
        await continueProcessing(resolved, context: context)
    }

    /// Step 3 — Let user pick from ambiguous candidates. Returns updated ResolvedIntent.
    static func disambiguate(
        _ resolved: ResolvedIntent,
        picks: [String: UUID]
    ) -> ResolvedIntent {
        AgentResolver.resolveDisambiguation(resolved, picks: picks)
    }

    /// Step 4 — Execute an approved plan through Store.
    static func execute(
        _ plan: AgentPlan,
        context: AgentContext
    ) async -> AgentResult {
        await AgentExecutor.execute(plan, context: context)
    }

    // MARK: - Internal

    private static func continueProcessing(
        _ resolved: ResolvedIntent,
        context: AgentContext
    ) async -> AgentResponse {
        if resolved.needsDisambiguation {
            return .disambiguation(resolved)
        }

        if !resolved.failures.isEmpty {
            let names = resolved.failures.values.joined(separator: ", ")
            return .error("Could not find: \(names)")
        }

        if resolved.action.isMutation {
            do {
                let plan = try await AgentPlanner.plan(resolved, context: context)
                return .plan(plan)
            } catch {
                return .error(error.localizedDescription)
            }
        } else {
            do {
                let result = try await AgentExecutor.query(resolved, context: context)
                return .queryResult(result)
            } catch {
                return .error(error.localizedDescription)
            }
        }
    }
}
