import SwiftUI
import Supabase

// MARK: - Supporting Types

enum QuerySource: String, CaseIterable {
    case tables = "Tables"
    case views = "Views"
}

enum FilterOperator: String, CaseIterable, Identifiable {
    case eq, neq, gt, gte, lt, lte, like, ilike

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .eq:    return "="
        case .neq:   return "≠"
        case .gt:    return ">"
        case .gte:   return "≥"
        case .lt:    return "<"
        case .lte:   return "≤"
        case .like:  return "~"
        case .ilike: return "~*"
        }
    }

    var label: String {
        switch self {
        case .eq:    return "equals"
        case .neq:   return "not equals"
        case .gt:    return "greater than"
        case .gte:   return "≥ greater or equal"
        case .lt:    return "less than"
        case .lte:   return "≤ less or equal"
        case .like:  return "like (case sensitive)"
        case .ilike: return "ilike (case insensitive)"
        }
    }
}

struct QueryFilter: Identifiable {
    let id = UUID()
    var column: String = ""
    var op: FilterOperator = .eq
    var value: String = ""
}

struct QueryHistoryEntry: Identifiable {
    let id = UUID()
    let table: String
    let rowCount: Int
    let latencyMs: Double
    let timestamp: Date
}

// MARK: - ViewModel

@MainActor
final class APIExplorerViewModel: ObservableObject {
    @Published var source: QuerySource = .tables
    @Published var selectedTable: String = DatabaseDiagnosticsService.knownTables.first ?? "tools"
    @Published var selectedView: String = DatabaseDiagnosticsService.knownViews.first ?? "tasks_detailed"
    @Published var filters: [QueryFilter] = []
    @Published var limit: Int = 25
    @Published var orderColumn: String = ""
    @Published var ascending: Bool = true

    @Published var isRunning = false
    @Published var resultJSON = ""
    @Published var rowCount = 0
    @Published var latencyMs: Double = 0
    @Published var errorMessage: String? = nil
    @Published var hasResult = false
    @Published var history: [QueryHistoryEntry] = []

    private let supabase = SupabaseService.shared.supabaseClient

    var activeSource: String {
        source == .tables ? selectedTable : selectedView
    }

    func run() async {
        guard !isRunning else { return }
        isRunning = true
        errorMessage = nil
        hasResult = false

        let start = CFAbsoluteTimeGetCurrent()

        do {
            var query = supabase.from(activeSource).select("*")

            for f in filters {
                let col = f.column.trimmingCharacters(in: .whitespaces)
                let val = f.value.trimmingCharacters(in: .whitespaces)
                guard !col.isEmpty, !val.isEmpty else { continue }
                switch f.op {
                case .eq:    query = query.eq(col, value: val)
                case .neq:   query = query.neq(col, value: val)
                case .gt:    query = query.gt(col, value: val)
                case .gte:   query = query.gte(col, value: val)
                case .lt:    query = query.lt(col, value: val)
                case .lte:   query = query.lte(col, value: val)
                case .like:  query = query.like(col, pattern: val)
                case .ilike: query = query.ilike(col, pattern: val)
                }
            }

            let trimmedOrder = orderColumn.trimmingCharacters(in: .whitespaces)
            let response: PostgrestResponse<Data>
            if !trimmedOrder.isEmpty {
                response = try await query.order(trimmedOrder, ascending: ascending).limit(limit).execute()
            } else {
                response = try await query.limit(limit).execute()
            }
            let elapsed = (CFAbsoluteTimeGetCurrent() - start) * 1000

            if let obj = try? JSONSerialization.jsonObject(with: response.data),
               let pretty = try? JSONSerialization.data(withJSONObject: obj, options: [.prettyPrinted]),
               let str = String(data: pretty, encoding: .utf8) {
                resultJSON = str
            } else {
                resultJSON = String(data: response.data, encoding: .utf8) ?? "Empty response"
            }

            rowCount = (try? JSONSerialization.jsonObject(with: response.data) as? [[String: Any]])?.count ?? 0
            latencyMs = elapsed
            hasResult = true

            history.insert(
                QueryHistoryEntry(table: activeSource, rowCount: rowCount, latencyMs: elapsed, timestamp: Date()),
                at: 0
            )
            if history.count > 15 { history = Array(history.prefix(15)) }

        } catch {
            latencyMs = (CFAbsoluteTimeGetCurrent() - start) * 1000
            errorMessage = error.localizedDescription
        }

        isRunning = false
    }

    func addFilter() { filters.append(QueryFilter()) }
    func removeFilter(_ id: UUID) { filters.removeAll { $0.id == id } }
    func clearAll() { filters = []; resultJSON = ""; rowCount = 0; latencyMs = 0; errorMessage = nil; hasResult = false }
}

// MARK: - Main View

struct APIExplorerView: View {
    @StateObject private var vm = APIExplorerViewModel()
    @State private var showHistory = false
    @State private var copyFeedback = false

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                sourceCard
                queryConfigCard
                runButton

                if let err = vm.errorMessage { errorCard(err) }
                if vm.hasResult { resultsCard }
                if !vm.history.isEmpty { historyCard }

                Spacer(minLength: 40)
            }
            .padding(.horizontal, 16)
            .padding(.top, 10)
        }
        .navigationTitle("API Explorer")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                if vm.isRunning {
                    ProgressView()
                } else {
                    Button { Task { await vm.run() } } label: {
                        Image(systemName: "play.fill").foregroundStyle(.indigo)
                    }
                }
            }
            ToolbarItem(placement: .navigationBarLeading) {
                if vm.hasResult || !vm.filters.isEmpty {
                    Button("Clear") { vm.clearAll() }
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    // MARK: - Source Card

    private var sourceCard: some View {
        VStack(spacing: 12) {
            Picker("Source", selection: $vm.source) {
                ForEach(QuerySource.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)

            if vm.source == .tables {
                tableChips(selection: $vm.selectedTable, options: DatabaseDiagnosticsService.knownTables)
            } else {
                tableChips(selection: $vm.selectedView, options: DatabaseDiagnosticsService.knownViews)
            }
        }
        .padding(14)
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private func tableChips(selection: Binding<String>, options: [String]) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(options, id: \.self) { table in
                    let isSelected = selection.wrappedValue == table
                    Button { selection.wrappedValue = table } label: {
                        Text(table)
                            .font(.system(.caption, design: .monospaced))
                            .fontWeight(isSelected ? .bold : .regular)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(isSelected ? Color.indigo : Color(.systemGray5))
                            .foregroundStyle(isSelected ? .white : .primary)
                            .clipShape(Capsule())
                            .animation(.easeInOut(duration: 0.15), value: isSelected)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.vertical, 2)
        }
    }

    // MARK: - Query Config

    private var queryConfigCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label("Filters", systemImage: "line.3.horizontal.decrease")
                    .font(.subheadline).fontWeight(.semibold)
                Spacer()
                Button { vm.addFilter() } label: {
                    Image(systemName: "plus.circle.fill")
                        .foregroundStyle(.indigo)
                        .font(.system(size: 22))
                }
                .buttonStyle(.plain)
            }

            if vm.filters.isEmpty {
                Text("No filters — fetching all rows up to limit")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            } else {
                ForEach(Array(vm.filters.enumerated()), id: \.element.id) { idx, filter in
                    filterRow(idx: idx, filter: filter)
                }
            }

            Divider()

            HStack(spacing: 12) {
                Label("Limit", systemImage: "number")
                    .font(.subheadline).fontWeight(.semibold)
                    .frame(width: 70, alignment: .leading)
                Spacer()
                Picker("", selection: $vm.limit) {
                    Text("10").tag(10)
                    Text("25").tag(25)
                    Text("50").tag(50)
                    Text("100").tag(100)
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: 180)
            }

            HStack(spacing: 8) {
                Label("Order", systemImage: "arrow.up.arrow.down")
                    .font(.subheadline).fontWeight(.semibold)
                    .frame(width: 70, alignment: .leading)
                TextField("column", text: $vm.orderColumn)
                    .font(.system(.caption, design: .monospaced))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Color(.systemGray5))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                Button {
                    vm.ascending.toggle()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: vm.ascending ? "arrow.up" : "arrow.down")
                        Text(vm.ascending ? "ASC" : "DESC")
                    }
                    .font(.caption).fontWeight(.semibold)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Color(.systemGray5))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(14)
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private func filterRow(idx: Int, filter: QueryFilter) -> some View {
        HStack(spacing: 6) {
            TextField("column", text: $vm.filters[idx].column)
                .font(.system(.caption, design: .monospaced))
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .background(Color(.systemGray5))
                .clipShape(RoundedRectangle(cornerRadius: 8))

            Picker("", selection: $vm.filters[idx].op) {
                ForEach(FilterOperator.allCases) { op in
                    Text(op.symbol).tag(op)
                }
            }
            .pickerStyle(.menu)
            .frame(width: 44)
            .padding(.horizontal, 4)
            .padding(.vertical, 4)
            .background(Color(.systemGray5))
            .clipShape(RoundedRectangle(cornerRadius: 8))

            TextField("value", text: $vm.filters[idx].value)
                .font(.system(.caption, design: .monospaced))
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .background(Color(.systemGray5))
                .clipShape(RoundedRectangle(cornerRadius: 8))

            Button { vm.removeFilter(filter.id) } label: {
                Image(systemName: "minus.circle.fill")
                    .foregroundStyle(.red.opacity(0.8))
                    .font(.system(size: 18))
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - Run Button

    private var runButton: some View {
        Button { Task { await vm.run() } } label: {
            HStack(spacing: 10) {
                if vm.isRunning {
                    ProgressView().tint(.white)
                } else {
                    Image(systemName: "play.fill")
                }
                Text(vm.isRunning ? "Running..." : "Run Query")
                    .fontWeight(.semibold)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(vm.isRunning ? Color.indigo.opacity(0.6) : Color.indigo)
            .foregroundStyle(.white)
            .clipShape(RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(.plain)
        .disabled(vm.isRunning)
    }

    // MARK: - Error Card

    private func errorCard(_ message: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "xmark.circle.fill").foregroundStyle(.red)
                Text("Query Failed")
                    .font(.subheadline).fontWeight(.bold).foregroundStyle(.red)
                Spacer()
                Text(String(format: "%.0fms", vm.latencyMs))
                    .font(.caption2).foregroundStyle(.tertiary)
            }
            Text(message)
                .font(.system(.caption, design: .monospaced))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .background(Color.red.opacity(0.08))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.red.opacity(0.2), lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    // MARK: - Results Card

    private var resultsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 14) {
                HStack(spacing: 6) {
                    Circle().fill(.green).frame(width: 8, height: 8)
                    Text("\(vm.rowCount) row\(vm.rowCount == 1 ? "" : "s")")
                        .font(.subheadline).fontWeight(.semibold)
                }
                HStack(spacing: 4) {
                    Image(systemName: "clock").font(.caption2).foregroundStyle(.secondary)
                    Text(String(format: "%.0fms", vm.latencyMs))
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Button { copyJSON() } label: {
                    HStack(spacing: 4) {
                        Image(systemName: copyFeedback ? "checkmark" : "doc.on.doc").font(.system(size: 12))
                        Text(copyFeedback ? "Copied!" : "Copy JSON").font(.caption).fontWeight(.medium)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Color(.systemGray5))
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)
                .foregroundStyle(copyFeedback ? .green : .primary)
            }

            Divider()

            if vm.resultJSON.count > 80_000 {
                VStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle").foregroundStyle(.orange).font(.title3)
                    Text("Response is \(vm.resultJSON.count / 1000)KB — too large to render. Use Copy JSON to access full data.")
                        .font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
            } else {
                Text(syntaxHighlightedJSON(vm.resultJSON))
                    .font(.system(.caption2, design: .monospaced))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
            }
        }
        .padding(14)
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    // MARK: - History Card

    private var historyCard: some View {
        DisclosureGroup(isExpanded: $showHistory) {
            VStack(spacing: 0) {
                ForEach(vm.history) { entry in
                    HStack(spacing: 10) {
                        Image(systemName: "clock.arrow.circlepath")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                            .frame(width: 18)
                        Text(entry.table)
                            .font(.system(.caption, design: .monospaced))
                            .fontWeight(.medium)
                        Spacer()
                        Text("\(entry.rowCount)r")
                            .font(.caption2).foregroundStyle(.secondary)
                        Text(String(format: "%.0fms", entry.latencyMs))
                            .font(.caption2).foregroundStyle(.tertiary)
                        Text(entry.timestamp, style: .time)
                            .font(.caption2).foregroundStyle(.tertiary)
                    }
                    .padding(.vertical, 6)
                    if entry.id != vm.history.last?.id { Divider() }
                }
            }
            .padding(.top, 6)
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "clock.arrow.circlepath").foregroundStyle(.indigo)
                Text("Query History (\(vm.history.count))")
                    .font(.subheadline).fontWeight(.semibold)
            }
        }
        .padding(14)
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    // MARK: - Helpers

    private func copyJSON() {
        UIPasteboard.general.string = vm.resultJSON
        withAnimation { copyFeedback = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            withAnimation { copyFeedback = false }
        }
    }

    private func syntaxHighlightedJSON(_ json: String) -> AttributedString {
        let nsStr = NSMutableAttributedString(string: json)
        let nsLen = (json as NSString).length
        let fullRange = NSRange(location: 0, length: nsLen)

        nsStr.addAttribute(.foregroundColor, value: UIColor.label, range: fullRange)
        nsStr.addAttribute(.font, value: UIFont.monospacedSystemFont(ofSize: 11, weight: .regular), range: fullRange)

        func apply(_ pattern: String, group: Int, color: UIColor) {
            guard let rx = try? NSRegularExpression(pattern: pattern) else { return }
            rx.enumerateMatches(in: json, range: NSRange(location: 0, length: nsLen)) { match, _, _ in
                if let r = match?.range(at: group) {
                    nsStr.addAttribute(.foregroundColor, value: color, range: r)
                }
            }
        }

        apply(#""([^"\\]+)"\s*:"#,                       group: 1, color: UIColor.systemIndigo)
        apply(#":\s*"([^"\\]*(?:\\.[^"\\]*)*)""#,        group: 1, color: UIColor.systemMint)
        apply(#":\s*(-?\d+\.?\d*(?:[eE][+-]?\d+)?)"#,   group: 1, color: UIColor.systemOrange)
        apply(#":\s*(true|false)"#,                       group: 1, color: UIColor.systemBlue)
        apply(#":\s*(null)"#,                             group: 1, color: UIColor.systemRed.withAlphaComponent(0.65))

        return (try? AttributedString(nsStr, including: \.uiKit)) ?? AttributedString(json)
    }
}

#Preview {
    NavigationView { APIExplorerView() }
}
