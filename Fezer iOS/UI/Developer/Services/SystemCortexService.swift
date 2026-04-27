import Foundation
import Supabase

@MainActor
final class SystemCortexService {
    static let shared = SystemCortexService()
    
    private let supabase = SupabaseService.shared.supabaseClient
    private init() {}
    
    // MARK: - Entity Stats
    
    struct EntityStat: Identifiable {
        let id = UUID()
        let table: String
        let count: Int
        let icon: String
        let color: String
        
        var displayName: String {
            table.replacingOccurrences(of: "_", with: " ").capitalized
        }
    }
    
    func fetchEntityStats() async -> [EntityStat] {
        let tableConfig: [(String, String, String)] = [
            ("users", "person.2.fill", "indigo"),
            ("tools", "wrench.and.screwdriver.fill", "blue"),
            ("supplies", "shippingbox.fill", "orange"),
            ("projects", "building.2.fill", "green"),
            ("tasks", "checklist", "purple"),
            ("teams", "person.3.fill", "teal"),
            ("companies", "building.fill", "pink"),
            ("notifications", "bell.fill", "yellow"),
            ("chats", "bubble.left.and.bubble.right.fill", "mint"),
            ("chat_messages", "text.bubble.fill", "gray"),
            ("attendance", "clock.fill", "red"),
            ("tool_logs", "doc.text.fill", "brown"),
            ("swap_requests", "arrow.triangle.swap", "indigo"),
            ("access_requests", "key.fill", "orange"),
            ("points_events", "star.fill", "yellow"),
            ("pins", "mappin.and.ellipse", "red"),
            ("photos", "photo.fill", "blue"),
        ]
        
        return await withTaskGroup(of: EntityStat?.self) { group in
            for (table, icon, color) in tableConfig {
                group.addTask {
                    do {
                        let response = try await {
                            if table == "projects" {
                                return try await self.supabase.schema("api").from("object")
                                    .select("id")
                                    .eq("type", value: V2ObjectType.project.rawValue)
                                    .execute()
                            }
                            return try await self.supabase.schema("api").from(table).select("id").execute()
                        }()
                        if let arr = try? JSONSerialization.jsonObject(with: response.data) as? [[String: Any]] {
                            return EntityStat(table: table, count: arr.count, icon: icon, color: color)
                        }
                        return EntityStat(table: table, count: 0, icon: icon, color: color)
                    } catch {
                        return EntityStat(table: table, count: -1, icon: icon, color: color)
                    }
                }
            }
            var stats: [EntityStat] = []
            for await stat in group {
                if let s = stat { stats.append(s) }
            }
            return stats.sorted { $0.count > $1.count }
        }
    }
    
    // MARK: - System Summary
    
    struct SystemSummary {
        let totalEntities: Int
        let totalTables: Int
        let toolsCheckedOut: Int
        let toolsAvailable: Int
        let suppliesCheckedOut: Int
        let activeProjects: Int
        let totalUsers: Int
        let sessionValid: Bool
        let sessionExpiresIn: TimeInterval?
        let latencyMs: Double
    }
    
    func fetchSystemSummary() async -> SystemSummary {
        let start = CFAbsoluteTimeGetCurrent()
        
        async let toolStats = fetchStatusCounts(table: "tools")
        async let supplyStats = fetchStatusCounts(table: "supplies")
        async let projectCount = fetchActiveProjectObjectCount()
        async let userCount = fetchCount(table: "users")
        async let sessionInfo = checkSession()
        
        let tools = await toolStats
        let supplies = await supplyStats
        let projects = await projectCount
        let users = await userCount
        let session = await sessionInfo
        let ms = (CFAbsoluteTimeGetCurrent() - start) * 1000
        
        let totalEntities = tools.values.reduce(0, +) + supplies.values.reduce(0, +) + projects + users
        
        return SystemSummary(
            totalEntities: totalEntities,
            totalTables: DatabaseDiagnosticsService.knownTables.count,
            toolsCheckedOut: tools["checked-out"] ?? 0,
            toolsAvailable: tools["available"] ?? 0,
            suppliesCheckedOut: supplies["checked-out"] ?? 0,
            activeProjects: projects,
            totalUsers: users,
            sessionValid: session.0,
            sessionExpiresIn: session.1,
            latencyMs: ms
        )
    }
    
    private func fetchStatusCounts(table: String) async -> [String: Int] {
        do {
            let response = try await supabase
                .schema("api")
                .from(table)
                .select("status")
                .execute()
            guard let arr = try? JSONSerialization.jsonObject(with: response.data) as? [[String: Any]] else { return [:] }
            var counts: [String: Int] = [:]
            for row in arr {
                if let status = row["status"] as? String {
                    counts[status, default: 0] += 1
                }
            }
            return counts
        } catch {
            return [:]
        }
    }

    /// Active projects in v2 (`api.object` rows with `type = project`, not archived).
    private func fetchActiveProjectObjectCount() async -> Int {
        do {
            let response = try await supabase
                .schema("api")
                .from("object")
                .select("id")
                .eq("type", value: V2ObjectType.project.rawValue)
                .neq("status", value: V2ObjectStatus.archived.rawValue)
                .execute()
            if let arr = try? JSONSerialization.jsonObject(with: response.data) as? [[String: Any]] {
                return arr.count
            }
            return 0
        } catch {
            return 0
        }
    }

    private func fetchCount(table: String) async -> Int {
        do {
            let response = try await supabase
                .schema("api")
                .from(table)
                .select("id")
                .execute()
            if let arr = try? JSONSerialization.jsonObject(with: response.data) as? [[String: Any]] {
                return arr.count
            }
            return 0
        } catch {
            return 0
        }
    }
    
    private func checkSession() async -> (Bool, TimeInterval?) {
        do {
            let session = try await supabase.auth.session
            let expiry = Date(timeIntervalSince1970: TimeInterval(session.expiresAt))
            return (true, expiry.timeIntervalSinceNow)
        } catch {
            return (false, nil)
        }
    }
    
    // MARK: - Entity Explorer
    
    struct TableRow: Identifiable {
        let id: String
        let fields: [(key: String, value: String)]
    }
    
    struct TableSchema {
        let columns: [String]
        let rows: [TableRow]
        let totalCount: Int
    }
    
    func fetchTableData(table: String, limit: Int = 50, offset: Int = 0, searchColumn: String? = nil, searchValue: String? = nil) async throws -> TableSchema {
        var query = supabase
            .schema("api")
            .from(table)
            .select("*")
        
        if let col = searchColumn, let val = searchValue, !val.isEmpty {
            query = query.ilike(col, pattern: "%\(val)%")
        }
        
        let response = try await query
            .range(from: offset, to: offset + limit - 1)
            .execute()
        
        guard let arr = try? JSONSerialization.jsonObject(with: response.data) as? [[String: Any]] else {
            return TableSchema(columns: [], rows: [], totalCount: 0)
        }
        
        var allColumns: [String] = []
        if let first = arr.first {
            allColumns = Array(first.keys).sorted()
            if let idIdx = allColumns.firstIndex(of: "id") {
                allColumns.remove(at: idIdx)
                allColumns.insert("id", at: 0)
            }
        }
        
        let rows: [TableRow] = arr.compactMap { dict in
            guard let id = dict["id"] else { return nil }
            let idStr = "\(id)"
            let fields: [(key: String, value: String)] = allColumns.map { col in
                let val = dict[col]
                if val is NSNull || val == nil {
                    return (key: col, value: "null")
                }
                return (key: col, value: "\(val!)")
            }
            return TableRow(id: idStr, fields: fields)
        }
        
        return TableSchema(columns: allColumns, rows: rows, totalCount: arr.count)
    }
    
    // MARK: - Query Execution
    
    struct QueryResult {
        let columns: [String]
        let rows: [[String: String]]
        let rowCount: Int
        let latencyMs: Double
        let error: String?
    }
    
    func executeQuery(table: String, selectColumns: String = "*", filters: [(column: String, op: String, value: String)] = [], limit: Int = 100, orderBy: String? = nil, ascending: Bool = true) async -> QueryResult {
        let start = CFAbsoluteTimeGetCurrent()
        
        do {
            var query = supabase
                .schema("api")
                .from(table)
                .select(selectColumns)
            
            for filter in filters {
                switch filter.op {
                case "eq": query = query.eq(filter.column, value: filter.value)
                case "neq": query = query.neq(filter.column, value: filter.value)
                case "gt": query = query.gt(filter.column, value: filter.value)
                case "gte": query = query.gte(filter.column, value: filter.value)
                case "lt": query = query.lt(filter.column, value: filter.value)
                case "lte": query = query.lte(filter.column, value: filter.value)
                case "like": query = query.like(filter.column, pattern: filter.value)
                case "ilike": query = query.ilike(filter.column, pattern: "%\(filter.value)%")
                default: break
                }
            }
            
            let response: PostgrestResponse<Data>
            if let orderCol = orderBy {
                response = try await query.order(orderCol, ascending: ascending).limit(limit).execute()
            } else {
                response = try await query.limit(limit).execute()
            }
            let ms = (CFAbsoluteTimeGetCurrent() - start) * 1000
            
            guard let arr = try? JSONSerialization.jsonObject(with: response.data) as? [[String: Any]] else {
                return QueryResult(columns: [], rows: [], rowCount: 0, latencyMs: ms, error: nil)
            }
            
            var columns: [String] = []
            if let first = arr.first {
                columns = Array(first.keys).sorted()
                if let idIdx = columns.firstIndex(of: "id") {
                    columns.remove(at: idIdx)
                    columns.insert("id", at: 0)
                }
            }
            
            let rows: [[String: String]] = arr.map { dict in
                var row: [String: String] = [:]
                for (k, v) in dict {
                    if v is NSNull { row[k] = "null" }
                    else { row[k] = "\(v)" }
                }
                return row
            }
            
            return QueryResult(columns: columns, rows: rows, rowCount: arr.count, latencyMs: ms, error: nil)
        } catch {
            let ms = (CFAbsoluteTimeGetCurrent() - start) * 1000
            return QueryResult(columns: [], rows: [], rowCount: 0, latencyMs: ms, error: error.localizedDescription)
        }
    }
    
    // MARK: - Anomaly Detection
    
    struct Anomaly: Identifiable {
        let id = UUID()
        let severity: AnomalySeverity
        let category: String
        let title: String
        let detail: String
        let table: String
        let count: Int
        let icon: String
    }
    
    enum AnomalySeverity: String {
        case critical, warning, info
        
        var color: String {
            switch self {
            case .critical: return "red"
            case .warning: return "orange"
            case .info: return "blue"
            }
        }
        
        var icon: String {
            switch self {
            case .critical: return "exclamationmark.octagon.fill"
            case .warning: return "exclamationmark.triangle.fill"
            case .info: return "info.circle.fill"
            }
        }
    }
    
    func runAnomalyScan() async -> [Anomaly] {
        var anomalies: [Anomaly] = []
        
        async let stuckTools = detectStuckCheckouts(table: "tools", entityName: "Tools")
        async let stuckSupplies = detectStuckCheckouts(table: "supplies", entityName: "Supplies")
        async let orphanedTeamMembers = detectOrphanedRecords(child: "team_members", childFK: "team_id", parent: "teams", label: "Team Members")
        async let orphanedCompanyMembers = detectOrphanedRecords(child: "company_members", childFK: "company_id", parent: "companies", label: "Company Members")
        async let orphanedMessages = detectOrphanedRecords(child: "chat_messages", childFK: "chat_id", parent: "chats", label: "Chat Messages")
        async let duplicateQRTools = detectDuplicateQRCodes(table: "tools", label: "Tools")
        async let duplicateQRSupplies = detectDuplicateQRCodes(table: "supplies", label: "Supplies")
        async let usersNoEmail = detectNullField(table: "users", column: "email", label: "Users missing email")
        async let usersNoRole = detectNullField(table: "users", column: "role", label: "Users missing role")
        async let emptyTables = detectEmptyTables()
        async let lostItems = detectLostItems()
        
        let results = await [stuckTools, stuckSupplies, orphanedTeamMembers, orphanedCompanyMembers, orphanedMessages, duplicateQRTools, duplicateQRSupplies, usersNoEmail, usersNoRole] + emptyTables + lostItems
        
        for a in results where a != nil {
            anomalies.append(a!)
        }
        
        return anomalies.sorted { sev($0.severity) < sev($1.severity) }
    }
    
    private func sev(_ s: AnomalySeverity) -> Int {
        switch s { case .critical: return 0; case .warning: return 1; case .info: return 2 }
    }
    
    private func detectStuckCheckouts(table: String, entityName: String) async -> Anomaly? {
        do {
            let response = try await supabase
                .schema("api")
                .from(table)
                .select("id, name, status")
                .eq("status", value: "checked-out")
                .execute()
            guard let arr = try? JSONSerialization.jsonObject(with: response.data) as? [[String: Any]] else { return nil }
            if arr.count > 0 {
                return Anomaly(
                    severity: arr.count > 10 ? .warning : .info,
                    category: "Inventory",
                    title: "\(arr.count) \(entityName) checked out",
                    detail: "Currently \(arr.count) \(entityName.lowercased()) in checked-out status. Verify none are stuck.",
                    table: table,
                    count: arr.count,
                    icon: "arrow.uturn.right.circle.fill"
                )
            }
            return nil
        } catch { return nil }
    }
    
    private func detectOrphanedRecords(child: String, childFK: String, parent: String, label: String) async -> Anomaly? {
        do {
            let parentResponse = try await supabase
                .schema("api").from(parent).select("id").limit(1000).execute()
            let childResponse = try await supabase
                .schema("api").from(child).select(childFK).limit(1000).execute()
            
            guard let parents = try? JSONSerialization.jsonObject(with: parentResponse.data) as? [[String: Any]],
                  let children = try? JSONSerialization.jsonObject(with: childResponse.data) as? [[String: Any]] else { return nil }
            
            let parentIds = Set(parents.compactMap { $0["id"] as? String })
            let orphans = children.filter { row in
                guard let fk = row[childFK] as? String else { return false }
                return !parentIds.contains(fk)
            }
            
            if orphans.count > 0 {
                return Anomaly(
                    severity: .critical,
                    category: "Data Integrity",
                    title: "\(orphans.count) orphaned \(label.lowercased())",
                    detail: "Found \(orphans.count) records in \(child) referencing non-existent \(parent) rows.",
                    table: child,
                    count: orphans.count,
                    icon: "link.badge.plus"
                )
            }
            return nil
        } catch { return nil }
    }
    
    private func detectDuplicateQRCodes(table: String, label: String) async -> Anomaly? {
        do {
            let response = try await supabase
                .schema("api")
                .from(table)
                .select("qr_code")
                .execute()
            guard let arr = try? JSONSerialization.jsonObject(with: response.data) as? [[String: Any]] else { return nil }
            
            var qrCounts: [String: Int] = [:]
            for row in arr {
                if let qr = row["qr_code"] as? String, !qr.isEmpty {
                    qrCounts[qr, default: 0] += 1
                }
            }
            let dupes = qrCounts.filter { $0.value > 1 }
            if !dupes.isEmpty {
                return Anomaly(
                    severity: .critical,
                    category: "QR Codes",
                    title: "\(dupes.count) duplicate QR codes in \(label.lowercased())",
                    detail: "QR codes must be unique. Duplicates: \(dupes.keys.prefix(3).joined(separator: ", "))\(dupes.count > 3 ? "..." : "")",
                    table: table,
                    count: dupes.count,
                    icon: "qrcode"
                )
            }
            return nil
        } catch { return nil }
    }
    
    private func detectNullField(table: String, column: String, label: String) async -> Anomaly? {
        do {
            let response = try await supabase
                .schema("api")
                .from(table)
                .select("id")
                .is(column, value: nil)
                .execute()
            guard let arr = try? JSONSerialization.jsonObject(with: response.data) as? [[String: Any]] else { return nil }
            if arr.count > 0 {
                return Anomaly(
                    severity: .warning,
                    category: "Data Quality",
                    title: label,
                    detail: "\(arr.count) records with null \(column) in \(table).",
                    table: table,
                    count: arr.count,
                    icon: "exclamationmark.bubble.fill"
                )
            }
            return nil
        } catch { return nil }
    }
    
    private func detectEmptyTables() async -> [Anomaly?] {
        let criticalTables = ["users", "projects", "tools", "supplies"]
        var results: [Anomaly?] = []
        for table in criticalTables {
            let count: Int
            if table == "projects" {
                count = await fetchActiveProjectObjectCount()
            } else {
                count = await fetchCount(table: table)
            }
            if count == 0 {
                results.append(Anomaly(
                    severity: .info,
                    category: "Empty Tables",
                    title: "\(table) table is empty",
                    detail: "The \(table) table has zero rows. Seed data if needed.",
                    table: table,
                    count: 0,
                    icon: "tray.fill"
                ))
            }
        }
        return results
    }
    
    private func detectLostItems() async -> [Anomaly?] {
        var results: [Anomaly?] = []
        for table in ["tools", "supplies"] {
            do {
                let response = try await supabase
                    .schema("api")
                    .from(table)
                    .select("id, name")
                    .eq("status", value: "lost")
                    .execute()
                guard let arr = try? JSONSerialization.jsonObject(with: response.data) as? [[String: Any]] else { continue }
                if arr.count > 0 {
                    let names = arr.prefix(3).compactMap { $0["name"] as? String }.joined(separator: ", ")
                    results.append(Anomaly(
                        severity: .warning,
                        category: "Lost Items",
                        title: "\(arr.count) lost \(table)",
                        detail: "Items marked lost: \(names)\(arr.count > 3 ? "..." : "")",
                        table: table,
                        count: arr.count,
                        icon: "exclamationmark.magnifyingglass"
                    ))
                }
            } catch { continue }
        }
        return results
    }
    
    // MARK: - Record Operations
    
    func deleteRecord(table: String, id: String) async throws {
        let _ = try await supabase
            .schema("api")
            .from(table)
            .delete()
            .eq("id", value: id)
            .execute()
    }
    
    func updateRecord(table: String, id: String, column: String, value: String) async throws {
        let payload: [String: String] = [column: value]
        let _ = try await supabase
            .schema("api")
            .from(table)
            .update(payload)
            .eq("id", value: id)
            .execute()
    }
}
