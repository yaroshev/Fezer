import Foundation
import Supabase

@MainActor
final class DatabaseDiagnosticsService: ObservableObject {
    static let shared = DatabaseDiagnosticsService()
    
    private let supabase = SupabaseService.shared.supabaseClient
    private init() {}
    
    static let knownTables: [String] = [
        "users", "tools", "tool_logs",
        "supplies",
        "projects", "project_teams",
        "tasks", "task_updates", "task_attachments", "task_checklist_items",
        "task_share_invites", "task_collaborators", "task_categories",
        "teams", "team_members",
        "companies", "company_members",
        "chats", "chat_participants", "chat_messages",
        "attendance", "photos", "project_task_photos",
        "availability", "pins",
        "notifications", "access_requests",
        "user_credentials", "credentials",
        "swap_requests", "avatars",
        "points_events"
    ]
    
    static let knownViews: [String] = [
        "tasks_detailed", "shared_tasks_detailed",
        "chats_with_last_message",
        "company_with_counts", "teams_with_counts",
        "task_statistics",
        "user_points_totals"
    ]
    
    static let knownRPCs: [String] = [
        "ensure_user_self",
        "delete_user_cascade",
        "accept_task_invite",
        "award_points",
        "is_developer"
    ]
    
    /// Maps known RLS policy names to their tables (from migrations)
    static let knownPolicies: [String: [String]] = [
        "chats": ["chats_select", "chats_insert", "chats_update", "chats_delete"],
        "chat_participants": ["chat_participants_select", "chat_participants_insert", "chat_participants_delete"],
        "chat_messages": ["chat_messages_select", "chat_messages_insert"],
        "companies": ["companies_select", "companies_insert", "companies_update", "companies_delete"],
        "company_members": ["company_members_select", "company_members_insert", "company_members_update", "company_members_delete"],
        "teams": ["teams_select", "teams_insert", "teams_update", "teams_delete"],
        "team_members": ["team_members_select", "team_members_insert", "team_members_update", "team_members_delete"],
        "points_events": ["read_points_events_authenticated", "self_insert_points_events"],
    ]
    
    // MARK: - Connection Check
    
    func checkConnection() async -> DiagnosticResult {
        let start = CFAbsoluteTimeGetCurrent()
        do {
            let _ = try await supabase
                .schema("api")
                .from("users")
                .select("id", head: true)
                .limit(1)
                .execute()
            let ms = (CFAbsoluteTimeGetCurrent() - start) * 1000
            return DiagnosticResult(
                name: "Supabase Connection",
                status: ms < 2000 ? .pass : .warning,
                detail: String(format: "Reachable (%.0fms)", ms),
                latencyMs: ms
            )
        } catch {
            let ms = (CFAbsoluteTimeGetCurrent() - start) * 1000
            return DiagnosticResult(
                name: "Supabase Connection",
                status: .fail,
                detail: "Unreachable: \(error.localizedDescription)",
                latencyMs: ms
            )
        }
    }
    
    // MARK: - Auth / Session Check
    
    func checkAuth() async -> DiagnosticResult {
        do {
            let session = try await supabase.auth.session
            let expiry = Date(timeIntervalSince1970: TimeInterval(session.expiresAt))
            let remaining = expiry.timeIntervalSinceNow
            
            if remaining < 0 {
                return DiagnosticResult(name: "Auth Session", status: .fail,
                                        detail: "Token expired \(Int(-remaining))s ago")
            } else if remaining < 300 {
                return DiagnosticResult(name: "Auth Session", status: .warning,
                                        detail: "Token expires in \(Int(remaining))s — refresh soon")
            }
            return DiagnosticResult(name: "Auth Session", status: .pass,
                                    detail: "Valid, expires in \(Int(remaining / 60))min • uid: \(session.user.id.uuidString.prefix(8))…")
        } catch {
            return DiagnosticResult(name: "Auth Session", status: .fail,
                                    detail: "No session: \(error.localizedDescription)")
        }
    }
    
    // MARK: - Table Access Checks
    
    func checkTable(_ table: String) async -> DiagnosticResult {
        let start = CFAbsoluteTimeGetCurrent()
        do {
            let response = try await supabase
                .schema("api")
                .from(table)
                .select("*", head: true)
                .limit(1)
                .execute()
            let ms = (CFAbsoluteTimeGetCurrent() - start) * 1000
            let statusCode = response.status
            if (200...299).contains(statusCode) {
                return DiagnosticResult(name: table, status: .pass,
                                        detail: String(format: "OK (%d, %.0fms)", statusCode, ms),
                                        latencyMs: ms)
            }
            return DiagnosticResult(name: table, status: .warning,
                                    detail: "HTTP \(statusCode)",
                                    latencyMs: ms)
        } catch {
            let ms = (CFAbsoluteTimeGetCurrent() - start) * 1000
            let parsed = parseError(error)
            let status: DiagnosticStatus = parsed.isRLS ? .rlsDenied
                : (parsed.isMissing ? .missing : .fail)
            return DiagnosticResult(name: table, status: status,
                                    detail: parsed.short,
                                    latencyMs: ms)
        }
    }
    
    func checkAllTables() async -> [DiagnosticResult] {
        await withTaskGroup(of: DiagnosticResult.self) { group in
            for table in Self.knownTables {
                group.addTask { await self.checkTable(table) }
            }
            var results: [DiagnosticResult] = []
            for await result in group { results.append(result) }
            return results.sorted { $0.status.sortOrder < $1.status.sortOrder }
        }
    }
    
    // MARK: - View Access Checks
    
    func checkAllViews() async -> [DiagnosticResult] {
        await withTaskGroup(of: DiagnosticResult.self) { group in
            for view in Self.knownViews {
                group.addTask { await self.checkTable(view) }
            }
            var results: [DiagnosticResult] = []
            for await result in group { results.append(result) }
            return results.sorted { $0.status.sortOrder < $1.status.sortOrder }
        }
    }
    
    // MARK: - RPC Checks
    
    func checkRPC(_ name: String) async -> DiagnosticResult {
        let start = CFAbsoluteTimeGetCurrent()
        do {
            let _ = try await supabase
                .schema("api")
                .rpc(name)
                .execute()
            let ms = (CFAbsoluteTimeGetCurrent() - start) * 1000
            return DiagnosticResult(name: name, status: .pass,
                                    detail: String(format: "Callable (%.0fms)", ms),
                                    latencyMs: ms)
        } catch {
            let ms = (CFAbsoluteTimeGetCurrent() - start) * 1000
            let msg = error.localizedDescription
            if msg.contains("argument") || msg.contains("parameter") {
                return DiagnosticResult(name: name, status: .pass,
                                        detail: String(format: "Exists, needs params (%.0fms)", ms),
                                        latencyMs: ms)
            }
            let status: DiagnosticStatus = msg.contains("42883") || msg.contains("does not exist")
                ? .missing : .fail
            return DiagnosticResult(name: name, status: status,
                                    detail: shortError(msg),
                                    latencyMs: ms)
        }
    }
    
    func checkAllRPCs() async -> [DiagnosticResult] {
        await withTaskGroup(of: DiagnosticResult.self) { group in
            for rpc in Self.knownRPCs {
                group.addTask { await self.checkRPC(rpc) }
            }
            var results: [DiagnosticResult] = []
            for await result in group { results.append(result) }
            return results.sorted { $0.status.sortOrder < $1.status.sortOrder }
        }
    }
    
    // MARK: - RLS Policy Probing
    
    /// Probes SELECT, INSERT, UPDATE, DELETE on a table and returns per-operation results.
    /// Non-destructive: INSERT uses a bogus payload that will fail on constraints (proving
    /// the policy allowed it through), UPDATE/DELETE target a non-existent row.
    func probeTableRLS(_ table: String) async -> RLSTableProbe {
        let bogusId = "00000000-0000-0000-0000-000000000000"
        
        async let sel = probeOperation(table: table, op: .select)
        async let ins = probeOperation(table: table, op: .insert, bogusId: bogusId)
        async let upd = probeOperation(table: table, op: .update, bogusId: bogusId)
        async let del = probeOperation(table: table, op: .delete, bogusId: bogusId)
        
        let results = await [sel, ins, upd, del]
        let policies = Self.knownPolicies[table] ?? []
        
        return RLSTableProbe(
            table: table,
            operations: results,
            knownPolicies: policies
        )
    }
    
    func probeAllRLS() async -> [RLSTableProbe] {
        await withTaskGroup(of: RLSTableProbe.self) { group in
            for table in Self.knownTables {
                group.addTask { await self.probeTableRLS(table) }
            }
            var probes: [RLSTableProbe] = []
            for await probe in group { probes.append(probe) }
            return probes.sorted { a, b in
                let aIssues = a.operations.filter { $0.verdict == .blocked }.count
                let bIssues = b.operations.filter { $0.verdict == .blocked }.count
                if aIssues != bIssues { return aIssues > bIssues }
                return a.table < b.table
            }
        }
    }
    
    private func probeOperation(table: String, op: CRUDOperation, bogusId: String = "") async -> RLSOperationResult {
        let start = CFAbsoluteTimeGetCurrent()
        do {
            switch op {
            case .select:
                let _ = try await supabase
                    .schema("api")
                    .from(table)
                    .select("*")
                    .limit(1)
                    .execute()
                
            case .insert:
                let payload: [String: String] = ["id": bogusId]
                let _ = try await supabase
                    .schema("api")
                    .from(table)
                    .insert(payload)
                    .execute()
                
            case .update:
                let payload: [String: String] = ["id": bogusId]
                let _ = try await supabase
                    .schema("api")
                    .from(table)
                    .update(payload)
                    .eq("id", value: bogusId)
                    .execute()
                
            case .delete:
                let _ = try await supabase
                    .schema("api")
                    .from(table)
                    .delete()
                    .eq("id", value: bogusId)
                    .execute()
            }
            
            let ms = (CFAbsoluteTimeGetCurrent() - start) * 1000
            return RLSOperationResult(operation: op, verdict: .allowed,
                                       pgCode: nil, message: "OK", detail: nil, hint: nil, latencyMs: ms)
        } catch {
            let ms = (CFAbsoluteTimeGetCurrent() - start) * 1000
            let parsed = parseError(error)
            
            if parsed.isRLS {
                return RLSOperationResult(
                    operation: op, verdict: .blocked,
                    pgCode: parsed.code, message: parsed.message,
                    detail: parsed.detail, hint: parsed.hint, latencyMs: ms)
            }
            
            if parsed.isMissing {
                return RLSOperationResult(
                    operation: op, verdict: .tableNotFound,
                    pgCode: parsed.code, message: parsed.message,
                    detail: parsed.detail, hint: parsed.hint, latencyMs: ms)
            }
            
            // Constraint errors (23502 NOT NULL, 23505 unique, 23503 FK) mean the
            // operation passed through RLS — the DB layer rejected it on schema rules.
            if let code = parsed.code, code.hasPrefix("23") {
                return RLSOperationResult(
                    operation: op, verdict: .allowed,
                    pgCode: parsed.code, message: "RLS passed (constraint: \(parsed.shortMessage))",
                    detail: parsed.detail, hint: parsed.hint, latencyMs: ms)
            }
            
            return RLSOperationResult(
                operation: op, verdict: .error,
                pgCode: parsed.code, message: parsed.message,
                detail: parsed.detail, hint: parsed.hint, latencyMs: ms)
        }
    }
    
    // MARK: - Data Integrity Checks
    
    func checkDataIntegrity() async -> [DiagnosticResult] {
        var results: [DiagnosticResult] = []
        
        results.append(await countWhere(table: "users", label: "Users missing email",
                                         column: "email", op: .isNull))
        results.append(await countWhere(table: "users", label: "Users missing role",
                                         column: "role", op: .isNull))
        results.append(await orphanCheck(
            childTable: "team_members", childFK: "team_id",
            parentTable: "teams", parentPK: "id",
            label: "Orphaned team_members"))
        results.append(await orphanCheck(
            childTable: "company_members", childFK: "company_id",
            parentTable: "companies", parentPK: "id",
            label: "Orphaned company_members"))
        results.append(await orphanCheck(
            childTable: "chat_messages", childFK: "chat_id",
            parentTable: "chats", parentPK: "id",
            label: "Orphaned chat_messages"))
        
        return results
    }
    
    // MARK: - Row Counts
    
    func fetchRowCounts() async -> [DiagnosticResult] {
        await withTaskGroup(of: DiagnosticResult.self) { group in
            for table in Self.knownTables {
                group.addTask { await self.rowCount(table) }
            }
            var results: [DiagnosticResult] = []
            for await result in group { results.append(result) }
            return results.sorted { a, b in
                let aCount = Int(a.detail.components(separatedBy: " ").first ?? "0") ?? 0
                let bCount = Int(b.detail.components(separatedBy: " ").first ?? "0") ?? 0
                return aCount > bCount
            }
        }
    }
    
    // MARK: - Full Diagnostic Run
    
    func runFullDiagnostics() async -> FullDiagnosticsReport {
        async let conn = checkConnection()
        async let auth = checkAuth()
        async let tables = checkAllTables()
        async let views = checkAllViews()
        async let rpcs = checkAllRPCs()
        async let integrity = checkDataIntegrity()
        async let counts = fetchRowCounts()
        async let rls = probeAllRLS()
        
        return await FullDiagnosticsReport(
            connection: conn,
            auth: auth,
            tables: tables,
            views: views,
            rpcs: rpcs,
            integrity: integrity,
            rowCounts: counts,
            rlsProbes: rls,
            timestamp: Date()
        )
    }
    
    // MARK: - Error Parsing
    
    private struct ParsedError {
        let code: String?
        let message: String
        let detail: String?
        let hint: String?
        let shortMessage: String
        
        var isRLS: Bool {
            code == "42501" || message.contains("permission denied") ||
            message.contains("row-level security")
        }
        var isMissing: Bool {
            code == "42P01" || message.contains("does not exist")
        }
        var short: String {
            if shortMessage.count > 140 { return String(shortMessage.prefix(137)) + "…" }
            return shortMessage
        }
    }
    
    private func parseError(_ error: Error) -> ParsedError {
        if let pg = error as? PostgrestError {
            return ParsedError(
                code: pg.code,
                message: pg.message,
                detail: pg.detail,
                hint: pg.hint,
                shortMessage: pg.message
            )
        }
        let msg = error.localizedDescription
        return ParsedError(code: nil, message: msg, detail: nil, hint: nil, shortMessage: shortError(msg))
    }
    
    // MARK: - Helpers
    
    private func rowCount(_ table: String) async -> DiagnosticResult {
        do {
            let response = try await supabase
                .schema("api")
                .from(table)
                .select("id")
                .execute()
            if let arr = try? JSONSerialization.jsonObject(with: response.data) as? [[String: Any]] {
                return DiagnosticResult(name: table, status: .info, detail: "\(arr.count) rows")
            }
            return DiagnosticResult(name: table, status: .info, detail: "0 rows")
        } catch {
            return DiagnosticResult(name: table, status: .warning, detail: "Count unavailable")
        }
    }
    
    private enum ColumnOp { case isNull }
    
    private func countWhere(table: String, label: String, column: String, op: ColumnOp) async -> DiagnosticResult {
        do {
            var q = supabase
                .schema("api")
                .from(table)
                .select("id")
            
            switch op {
            case .isNull:
                q = q.is(column, value: nil)
            }
            
            let response = try await q.execute()
            if let arr = try? JSONSerialization.jsonObject(with: response.data) as? [[String: Any]] {
                if arr.isEmpty {
                    return DiagnosticResult(name: label, status: .pass, detail: "None found")
                }
                return DiagnosticResult(name: label, status: .warning, detail: "\(arr.count) records")
            }
            return DiagnosticResult(name: label, status: .pass, detail: "None found")
        } catch {
            return DiagnosticResult(name: label, status: .info,
                                    detail: "Check skipped: \(shortError(error.localizedDescription))")
        }
    }
    
    private func orphanCheck(childTable: String, childFK: String,
                             parentTable: String, parentPK: String,
                             label: String) async -> DiagnosticResult {
        do {
            let parentResponse = try await supabase
                .schema("api").from(parentTable).select(parentPK).limit(1000).execute()
            let childResponse = try await supabase
                .schema("api").from(childTable).select(childFK).limit(1000).execute()
            
            guard let parents = try? JSONSerialization.jsonObject(with: parentResponse.data) as? [[String: Any]],
                  let children = try? JSONSerialization.jsonObject(with: childResponse.data) as? [[String: Any]] else {
                return DiagnosticResult(name: label, status: .info, detail: "Parse failed")
            }
            
            let parentIds = Set(parents.compactMap { $0[parentPK] as? String })
            let orphans = children.filter { row in
                guard let fk = row[childFK] as? String else { return false }
                return !parentIds.contains(fk)
            }
            
            if orphans.isEmpty {
                return DiagnosticResult(name: label, status: .pass, detail: "None found")
            }
            return DiagnosticResult(name: label, status: .warning,
                                    detail: "\(orphans.count) orphaned rows")
        } catch {
            return DiagnosticResult(name: label, status: .info,
                                    detail: "Check skipped: \(shortError(error.localizedDescription))")
        }
    }
    
    private func shortError(_ msg: String) -> String {
        if msg.count > 120 { return String(msg.prefix(117)) + "…" }
        return msg
    }
}

// MARK: - Models

enum DiagnosticStatus: String, Codable {
    case pass
    case warning
    case fail
    case rlsDenied
    case missing
    case info
    
    var sortOrder: Int {
        switch self {
        case .fail: return 0
        case .missing: return 1
        case .rlsDenied: return 2
        case .warning: return 3
        case .info: return 4
        case .pass: return 5
        }
    }
    
    var icon: String {
        switch self {
        case .pass: return "checkmark.circle.fill"
        case .warning: return "exclamationmark.triangle.fill"
        case .fail: return "xmark.octagon.fill"
        case .rlsDenied: return "lock.shield.fill"
        case .missing: return "questionmark.diamond.fill"
        case .info: return "info.circle.fill"
        }
    }
    
    var label: String {
        switch self {
        case .pass: return "Pass"
        case .warning: return "Warning"
        case .fail: return "Fail"
        case .rlsDenied: return "RLS Denied"
        case .missing: return "Missing"
        case .info: return "Info"
        }
    }
}

struct DiagnosticResult: Identifiable {
    let id = UUID()
    let name: String
    let status: DiagnosticStatus
    let detail: String
    var latencyMs: Double? = nil
}

// MARK: - RLS Models

enum CRUDOperation: String, CaseIterable, Identifiable {
    case select = "SELECT"
    case insert = "INSERT"
    case update = "UPDATE"
    case delete = "DELETE"
    
    var id: String { rawValue }
    
    var icon: String {
        switch self {
        case .select: return "eye"
        case .insert: return "plus.circle"
        case .update: return "pencil"
        case .delete: return "trash"
        }
    }
    
    var shortLabel: String {
        switch self {
        case .select: return "S"
        case .insert: return "I"
        case .update: return "U"
        case .delete: return "D"
        }
    }
}

enum RLSVerdict: String {
    case allowed      // Operation passed through RLS
    case blocked      // RLS policy denied this operation
    case tableNotFound
    case error        // Non-RLS error
    
    var icon: String {
        switch self {
        case .allowed: return "checkmark.circle.fill"
        case .blocked: return "lock.shield.fill"
        case .tableNotFound: return "questionmark.diamond.fill"
        case .error: return "exclamationmark.triangle.fill"
        }
    }
}

struct RLSOperationResult: Identifiable {
    let id = UUID()
    let operation: CRUDOperation
    let verdict: RLSVerdict
    let pgCode: String?
    let message: String
    let detail: String?
    let hint: String?
    let latencyMs: Double
}

struct RLSTableProbe: Identifiable {
    let id = UUID()
    let table: String
    let operations: [RLSOperationResult]
    let knownPolicies: [String]
    
    var hasIssues: Bool { operations.contains { $0.verdict == .blocked || $0.verdict == .error } }
    var blockedCount: Int { operations.filter { $0.verdict == .blocked }.count }
    var blockedOps: [CRUDOperation] { operations.filter { $0.verdict == .blocked }.map(\.operation) }
    var allowedOps: [CRUDOperation] { operations.filter { $0.verdict == .allowed }.map(\.operation) }
}

// MARK: - Report

struct FullDiagnosticsReport {
    let connection: DiagnosticResult
    let auth: DiagnosticResult
    let tables: [DiagnosticResult]
    let views: [DiagnosticResult]
    let rpcs: [DiagnosticResult]
    let integrity: [DiagnosticResult]
    let rowCounts: [DiagnosticResult]
    let rlsProbes: [RLSTableProbe]
    let timestamp: Date
    
    var allResults: [DiagnosticResult] {
        [connection, auth] + tables + views + rpcs + integrity
    }
    
    var passCount: Int { allResults.filter { $0.status == .pass }.count }
    var warnCount: Int { allResults.filter { $0.status == .warning }.count }
    var failCount: Int { allResults.filter { $0.status == .fail || $0.status == .missing }.count }
    var rlsCount: Int { allResults.filter { $0.status == .rlsDenied }.count }
    
    var rlsBlockedTotal: Int { rlsProbes.reduce(0) { $0 + $1.blockedCount } }
    var rlsTablesWithIssues: Int { rlsProbes.filter(\.hasIssues).count }
    
    var overallHealth: DiagnosticStatus {
        if failCount > 0 { return .fail }
        if rlsCount > 3 { return .warning }
        if warnCount > 5 { return .warning }
        return .pass
    }
}
