import SwiftUI

struct SystemCortexView: View {
    @State private var selectedPanel: CortexPanel = .pulse
    @Namespace private var panelAnimation
    
    var body: some View {
        VStack(spacing: 0) {
            panelPicker
            
            TabView(selection: $selectedPanel) {
                PulsePanel()
                    .tag(CortexPanel.pulse)
                
                ExplorerPanel()
                    .tag(CortexPanel.explorer)
                
                QueryPanel()
                    .tag(CortexPanel.query)
                
                AnomalyPanel()
                    .tag(CortexPanel.anomalies)
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .animation(.easeInOut(duration: 0.25), value: selectedPanel)
        }
        .navigationTitle("System Cortex")
        .navigationBarTitleDisplayMode(.inline)
        .background(Color(.systemGroupedBackground))
    }
    
    private var panelPicker: some View {
        HStack(spacing: 4) {
            ForEach(CortexPanel.allCases) { panel in
                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                        selectedPanel = panel
                    }
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: panel.icon)
                            .font(.system(size: 15, weight: .semibold))
                        Text(panel.label)
                            .font(.system(size: 10, weight: .semibold))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(
                        selectedPanel == panel
                        ? AnyShapeStyle(Color.indigo.opacity(0.15))
                        : AnyShapeStyle(Color.clear)
                    )
                    .foregroundStyle(selectedPanel == panel ? .indigo : .secondary)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(.ultraThinMaterial)
    }
}

// MARK: - Panel Enum

enum CortexPanel: String, CaseIterable, Identifiable {
    case pulse, explorer, query, anomalies
    
    var id: String { rawValue }
    
    var label: String {
        switch self {
        case .pulse: return "Pulse"
        case .explorer: return "Explorer"
        case .query: return "Query"
        case .anomalies: return "Anomalies"
        }
    }
    
    var icon: String {
        switch self {
        case .pulse: return "waveform.path.ecg"
        case .explorer: return "tablecells"
        case .query: return "terminal.fill"
        case .anomalies: return "ant.fill"
        }
    }
}

// MARK: - Pulse Panel

struct PulsePanel: View {
    @State private var summary: SystemCortexService.SystemSummary?
    @State private var entityStats: [SystemCortexService.EntityStat] = []
    @State private var isLoading = true
    @State private var pulsePhase: CGFloat = 0
    
    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                if isLoading {
                    pulseLoadingView
                } else if let summary {
                    systemHealthCard(summary)
                    sessionCard(summary)
                    metricsGrid(summary)
                    entityBreakdownSection
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 40)
        }
        .refreshable { await loadData() }
        .task { await loadData() }
    }
    
    private var pulseLoadingView: some View {
        VStack(spacing: 16) {
            ZStack {
                Circle()
                    .stroke(Color.indigo.opacity(0.2), lineWidth: 3)
                    .frame(width: 60, height: 60)
                Circle()
                    .trim(from: 0, to: 0.3)
                    .stroke(Color.indigo, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    .frame(width: 60, height: 60)
                    .rotationEffect(.degrees(pulsePhase))
                Image(systemName: "brain.head.profile")
                    .font(.system(size: 24))
                    .foregroundStyle(.indigo)
            }
            .onAppear {
                withAnimation(.linear(duration: 1).repeatForever(autoreverses: false)) {
                    pulsePhase = 360
                }
            }
            Text("Scanning system...")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 60)
    }
    
    private func systemHealthCard(_ summary: SystemCortexService.SystemSummary) -> some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(summary.sessionValid ? Color.green.opacity(0.15) : Color.red.opacity(0.15))
                        .frame(width: 52, height: 52)
                    Circle()
                        .stroke(summary.sessionValid ? Color.green : Color.red, lineWidth: 2.5)
                        .frame(width: 52, height: 52)
                    Image(systemName: summary.sessionValid ? "checkmark.shield.fill" : "xmark.shield.fill")
                        .font(.system(size: 22))
                        .foregroundStyle(summary.sessionValid ? .green : .red)
                }
                
                VStack(alignment: .leading, spacing: 4) {
                    Text(summary.sessionValid ? "System Healthy" : "Session Invalid")
                        .font(.headline).fontWeight(.bold)
                    Text("\(summary.totalEntities) entities across \(summary.totalTables) tables")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                
                Spacer()
                
                VStack(alignment: .trailing, spacing: 2) {
                    Text(String(format: "%.0fms", summary.latencyMs))
                        .font(.system(.title3, design: .monospaced))
                        .fontWeight(.bold)
                        .foregroundStyle(summary.latencyMs < 1000 ? .green : (summary.latencyMs < 3000 ? .orange : .red))
                    Text("latency")
                        .font(.system(.caption2, design: .monospaced))
                        .foregroundStyle(.tertiary)
                }
            }
        }
        .padding(16)
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }
    
    private func sessionCard(_ summary: SystemCortexService.SystemSummary) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "key.fill")
                .font(.system(size: 14))
                .foregroundStyle(.indigo)
                .frame(width: 28)
            
            VStack(alignment: .leading, spacing: 2) {
                Text("Auth Session")
                    .font(.subheadline).fontWeight(.semibold)
                if let expires = summary.sessionExpiresIn {
                    let mins = Int(expires / 60)
                    Text(mins > 0 ? "Expires in \(mins)min" : "Expired")
                        .font(.caption)
                        .foregroundStyle(mins > 5 ? .green : (mins > 0 ? .orange : .red))
                } else {
                    Text("No session")
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }
            
            Spacer()
            
            Circle()
                .fill(summary.sessionValid ? .green : .red)
                .frame(width: 8, height: 8)
        }
        .padding(14)
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }
    
    private func metricsGrid(_ summary: SystemCortexService.SystemSummary) -> some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
            metricCard(value: "\(summary.totalUsers)", label: "Users", icon: "person.2.fill", color: .indigo)
            metricCard(value: "\(summary.activeProjects)", label: "Projects", icon: "building.2.fill", color: .green)
            metricCard(value: "\(summary.toolsAvailable)", label: "Tools Available", icon: "wrench.fill", color: .blue)
            metricCard(value: "\(summary.toolsCheckedOut)", label: "Tools Out", icon: "arrow.uturn.right", color: .orange)
            metricCard(value: "\(summary.suppliesCheckedOut)", label: "Supplies Out", icon: "shippingbox.fill", color: .purple)
            metricCard(value: "\(summary.totalTables)", label: "Tables", icon: "tablecells.fill", color: .teal)
        }
    }
    
    private func metricCard(value: String, label: String, icon: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(color)
                Spacer()
            }
            Text(value)
                .font(.system(.title, design: .rounded))
                .fontWeight(.bold)
                .foregroundStyle(.primary)
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(14)
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }
    
    private var entityBreakdownSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "chart.bar.fill")
                    .foregroundStyle(.indigo)
                Text("Entity Breakdown")
                    .font(.headline).fontWeight(.bold)
                Spacer()
                Text("\(entityStats.count) tables")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            
            let maxCount = entityStats.map(\.count).max() ?? 1
            
            ForEach(entityStats) { stat in
                HStack(spacing: 10) {
                    Image(systemName: stat.icon)
                        .font(.system(size: 12))
                        .foregroundStyle(colorFromString(stat.color))
                        .frame(width: 20)
                    
                    Text(stat.displayName)
                        .font(.system(.caption, design: .monospaced))
                        .frame(width: 110, alignment: .leading)
                        .lineLimit(1)
                    
                    GeometryReader { geo in
                        let fraction = stat.count >= 0 ? CGFloat(stat.count) / CGFloat(max(maxCount, 1)) : 0
                        RoundedRectangle(cornerRadius: 3)
                            .fill(colorFromString(stat.color).opacity(0.6))
                            .frame(width: geo.size.width * max(fraction, 0.02))
                    }
                    .frame(height: 14)
                    
                    Text(stat.count >= 0 ? "\(stat.count)" : "err")
                        .font(.system(.caption, design: .monospaced))
                        .fontWeight(.semibold)
                        .foregroundStyle(stat.count < 0 ? .red : .primary)
                        .frame(width: 40, alignment: .trailing)
                }
            }
        }
        .padding(16)
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }
    
    private func loadData() async {
        isLoading = true
        async let s = SystemCortexService.shared.fetchSystemSummary()
        async let e = SystemCortexService.shared.fetchEntityStats()
        summary = await s
        entityStats = await e
        isLoading = false
    }
}

// MARK: - Explorer Panel

struct ExplorerPanel: View {
    @State private var selectedTable: String = "users"
    @State private var schema: SystemCortexService.TableSchema?
    @State private var isLoading = false
    @State private var searchText = ""
    @State private var searchColumn = "name"
    @State private var expandedRow: String?
    @State private var errorMessage: String?
    
    private let tables = DatabaseDiagnosticsService.knownTables
    
    var body: some View {
        VStack(spacing: 0) {
            tablePickerBar
            searchBar
            
            if isLoading {
                ProgressView("Loading \(selectedTable)...")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let error = errorMessage {
                errorView(error)
            } else if let schema {
                dataList(schema)
            } else {
                emptyState
            }
        }
        .task { await loadTable() }
    }
    
    private var tablePickerBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(tables, id: \.self) { table in
                    Button {
                        selectedTable = table
                        Task { await loadTable() }
                    } label: {
                        Text(table.replacingOccurrences(of: "_", with: " "))
                            .font(.system(.caption, design: .monospaced))
                            .fontWeight(selectedTable == table ? .bold : .regular)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(selectedTable == table ? Color.indigo : Color(.systemGray5))
                            .foregroundStyle(selectedTable == table ? .white : .primary)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
        }
        .background(.ultraThinMaterial)
    }
    
    private var searchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
            TextField("Search \(selectedTable)...", text: $searchText)
                .font(.system(.subheadline, design: .monospaced))
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .onSubmit { Task { await loadTable() } }
            
            if !searchText.isEmpty {
                Button { searchText = ""; Task { await loadTable() } } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
            }
            
            Menu {
                ForEach(schema?.columns ?? ["name", "id", "email", "status"], id: \.self) { col in
                    Button(col) { searchColumn = col }
                }
            } label: {
                HStack(spacing: 4) {
                    Text(searchColumn)
                        .font(.system(.caption, design: .monospaced))
                    Image(systemName: "chevron.down")
                        .font(.system(size: 9, weight: .bold))
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color(.systemGray5))
                .clipShape(Capsule())
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(Color(.systemGray6))
    }
    
    private func dataList(_ schema: SystemCortexService.TableSchema) -> some View {
        ScrollView {
            LazyVStack(spacing: 1) {
                HStack {
                    Text("\(schema.rows.count) rows")
                        .font(.system(.caption, design: .monospaced))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("\(schema.columns.count) columns")
                        .font(.system(.caption, design: .monospaced))
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                
                ForEach(schema.rows) { row in
                    rowView(row, columns: schema.columns)
                }
            }
            .padding(.bottom, 40)
        }
    }
    
    private func rowView(_ row: SystemCortexService.TableRow, columns: [String]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(.spring(response: 0.3)) {
                    expandedRow = expandedRow == row.id ? nil : row.id
                }
            } label: {
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        if let nameField = row.fields.first(where: { $0.key == "name" || $0.key == "email" || $0.key == "title" }) {
                            Text(nameField.value)
                                .font(.system(.subheadline, design: .monospaced))
                                .fontWeight(.medium)
                                .foregroundStyle(.primary)
                                .lineLimit(1)
                        }
                        Text(row.id.prefix(8) + "...")
                            .font(.system(.caption2, design: .monospaced))
                            .foregroundStyle(.tertiary)
                    }
                    
                    Spacer()
                    
                    if let statusField = row.fields.first(where: { $0.key == "status" }) {
                        Text(statusField.value)
                            .font(.system(.caption2, design: .monospaced))
                            .fontWeight(.semibold)
                            .foregroundStyle(.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(statusColor(statusField.value), in: Capsule())
                    }
                    
                    Image(systemName: expandedRow == row.id ? "chevron.up" : "chevron.down")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.tertiary)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
            .buttonStyle(.plain)
            
            if expandedRow == row.id {
                VStack(spacing: 0) {
                    ForEach(Array(row.fields.enumerated()), id: \.offset) { _, field in
                        HStack(alignment: .top) {
                            Text(field.key)
                                .font(.system(.caption2, design: .monospaced))
                                .foregroundStyle(.secondary)
                                .frame(width: 100, alignment: .trailing)
                            
                            Text(field.value)
                                .font(.system(.caption, design: .monospaced))
                                .foregroundStyle(.primary)
                                .textSelection(.enabled)
                            
                            Spacer()
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 4)
                    }
                    
                    HStack {
                        Spacer()
                        Button {
                            UIPasteboard.general.string = row.fields.map { "\($0.key): \($0.value)" }.joined(separator: "\n")
                        } label: {
                            Label("Copy", systemImage: "doc.on.doc")
                                .font(.caption2)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.mini)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                }
                .padding(.bottom, 8)
                .background(Color(.systemGray5).opacity(0.5))
                .transition(.asymmetric(
                    insertion: .opacity.combined(with: .move(edge: .top)),
                    removal: .opacity
                ))
            }
        }
        .background(Color(.systemBackground))
    }
    
    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "tray")
                .font(.system(size: 36))
                .foregroundStyle(.tertiary)
            Text("Select a table to explore")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    
    private func errorView(_ message: String) -> some View {
        VStack(spacing: 12) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 32))
                .foregroundStyle(.orange)
            Text(message)
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
            Button("Retry") { Task { await loadTable() } }
                .buttonStyle(.bordered)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    
    private func loadTable() async {
        isLoading = true
        errorMessage = nil
        do {
            schema = try await SystemCortexService.shared.fetchTableData(
                table: selectedTable,
                searchColumn: searchText.isEmpty ? nil : searchColumn,
                searchValue: searchText.isEmpty ? nil : searchText
            )
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }
    
    private func statusColor(_ status: String) -> Color {
        switch status {
        case "available": return .green
        case "checked-out": return .orange
        case "maintenance": return Color(red: 0.9, green: 0.55, blue: 0.1)
        case "lost": return .red
        default: return .blue
        }
    }
}

// MARK: - Query Panel

struct QueryPanel: View {
    @State private var selectedTable: String = "users"
    @State private var selectColumns: String = "*"
    @State private var filters: [QueryFilter] = []
    @State private var limit: Int = 50
    @State private var orderBy: String = ""
    @State private var ascending: Bool = false
    @State private var result: SystemCortexService.QueryResult?
    @State private var isExecuting = false
    @State private var queryHistory: [QueryHistoryItem] = []
    @State private var showHistory = false
    
    private let tables = DatabaseDiagnosticsService.knownTables
    private let operators = ["eq", "neq", "gt", "gte", "lt", "lte", "like", "ilike"]
    
    struct QueryFilter: Identifiable {
        let id = UUID()
        var column: String = ""
        var op: String = "eq"
        var value: String = ""
    }
    
    struct QueryHistoryItem: Identifiable {
        let id = UUID()
        let table: String
        let columns: String
        let filterCount: Int
        let resultCount: Int
        let latencyMs: Double
        let timestamp: Date
    }
    
    var body: some View {
        VStack(spacing: 0) {
            queryBuilder
            
            if isExecuting {
                executingView
            } else if let result {
                resultView(result)
            }
        }
    }
    
    private var queryBuilder: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                queryPreview
                
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("TABLE")
                            .font(.system(.caption2, design: .monospaced))
                            .foregroundStyle(.secondary)
                        Menu {
                            ForEach(tables, id: \.self) { table in
                                Button(table) { selectedTable = table }
                            }
                        } label: {
                            HStack {
                                Text(selectedTable)
                                    .font(.system(.subheadline, design: .monospaced))
                                Image(systemName: "chevron.down")
                                    .font(.system(size: 9))
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(Color(.systemGray5))
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                        }
                    }
                    
                    VStack(alignment: .leading, spacing: 4) {
                        Text("SELECT")
                            .font(.system(.caption2, design: .monospaced))
                            .foregroundStyle(.secondary)
                        TextField("*", text: $selectColumns)
                            .font(.system(.subheadline, design: .monospaced))
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(Color(.systemGray5))
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                }
                
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("FILTERS")
                            .font(.system(.caption2, design: .monospaced))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button {
                            filters.append(QueryFilter())
                        } label: {
                            Image(systemName: "plus.circle.fill")
                                .foregroundStyle(.indigo)
                        }
                    }
                    
                    ForEach(Array(filters.enumerated()), id: \.element.id) { index, _ in
                        filterRow(index: index)
                    }
                }
                
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("LIMIT")
                            .font(.system(.caption2, design: .monospaced))
                            .foregroundStyle(.secondary)
                        TextField("50", value: $limit, format: .number)
                            .font(.system(.subheadline, design: .monospaced))
                            .keyboardType(.numberPad)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(Color(.systemGray5))
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                            .frame(width: 80)
                    }
                    
                    VStack(alignment: .leading, spacing: 4) {
                        Text("ORDER BY")
                            .font(.system(.caption2, design: .monospaced))
                            .foregroundStyle(.secondary)
                        TextField("column", text: $orderBy)
                            .font(.system(.subheadline, design: .monospaced))
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(Color(.systemGray5))
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                    
                    VStack(alignment: .leading, spacing: 4) {
                        Text("DIR")
                            .font(.system(.caption2, design: .monospaced))
                            .foregroundStyle(.secondary)
                        Button {
                            ascending.toggle()
                        } label: {
                            Image(systemName: ascending ? "arrow.up" : "arrow.down")
                                .padding(.horizontal, 10)
                                .padding(.vertical, 7)
                                .background(Color(.systemGray5))
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                        }
                    }
                }
                
                HStack(spacing: 12) {
                    Button {
                        Task { await executeQuery() }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "play.fill")
                                .font(.system(size: 12))
                            Text("Execute")
                                .fontWeight(.semibold)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(Color.indigo)
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                    }
                    
                    Button {
                        showHistory.toggle()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "clock.arrow.circlepath")
                                .font(.system(size: 12))
                            Text("\(queryHistory.count)")
                                .font(.system(.caption, design: .monospaced))
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(Color(.systemGray5))
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                    }
                }
            }
            .padding(16)
        }
        .frame(maxHeight: result != nil ? 280 : .infinity)
        .sheet(isPresented: $showHistory) {
            historySheet
        }
    }
    
    private var queryPreview: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("PREVIEW")
                .font(.system(.caption2, design: .monospaced))
                .foregroundStyle(.secondary)
            
            let filterStr = filters.isEmpty ? "" : filters.map { "\($0.column) \($0.op) '\($0.value)'" }.joined(separator: " AND ")
            let query = "SELECT \(selectColumns) FROM \(selectedTable)\(filterStr.isEmpty ? "" : " WHERE \(filterStr)") LIMIT \(limit)"
            
            Text(query)
                .font(.system(.caption, design: .monospaced))
                .foregroundStyle(.indigo)
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.indigo.opacity(0.08))
                .clipShape(RoundedRectangle(cornerRadius: 8))
        }
    }
    
    private func filterRow(index: Int) -> some View {
        HStack(spacing: 6) {
            TextField("column", text: $filters[index].column)
                .font(.system(.caption, design: .monospaced))
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .background(Color(.systemGray5))
                .clipShape(RoundedRectangle(cornerRadius: 6))
            
            Menu {
                ForEach(operators, id: \.self) { op in
                    Button(op) { filters[index].op = op }
                }
            } label: {
                Text(filters[index].op)
                    .font(.system(.caption, design: .monospaced))
                    .fontWeight(.semibold)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                    .background(Color.indigo.opacity(0.15))
                    .clipShape(RoundedRectangle(cornerRadius: 6))
            }
            
            TextField("value", text: $filters[index].value)
                .font(.system(.caption, design: .monospaced))
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .background(Color(.systemGray5))
                .clipShape(RoundedRectangle(cornerRadius: 6))
            
            Button {
                filters.remove(at: index)
            } label: {
                Image(systemName: "minus.circle.fill")
                    .foregroundStyle(.red)
                    .font(.system(size: 16))
            }
        }
    }
    
    private var executingView: some View {
        VStack(spacing: 12) {
            ProgressView()
            Text("Executing query...")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    
    private func resultView(_ result: SystemCortexService.QueryResult) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                if let error = result.error {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.red)
                    Text(error)
                        .font(.system(.caption, design: .monospaced))
                        .foregroundStyle(.red)
                        .lineLimit(2)
                } else {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                    Text("\(result.rowCount) rows")
                        .font(.system(.caption, design: .monospaced))
                        .fontWeight(.semibold)
                    Spacer()
                    Text(String(format: "%.0fms", result.latencyMs))
                        .font(.system(.caption, design: .monospaced))
                        .foregroundStyle(.tertiary)
                    
                    Button {
                        let csv = formatCSV(result)
                        UIPasteboard.general.string = csv
                    } label: {
                        Image(systemName: "doc.on.doc")
                            .font(.system(size: 12))
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(Color(.systemGray6))
            
            if result.error == nil {
                ScrollView(.horizontal, showsIndicators: true) {
                    ScrollView(.vertical, showsIndicators: true) {
                        resultTable(result)
                    }
                }
            }
        }
    }
    
    private func resultTable(_ result: SystemCortexService.QueryResult) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                ForEach(result.columns, id: \.self) { col in
                    Text(col)
                        .font(.system(.caption2, design: .monospaced))
                        .fontWeight(.bold)
                        .foregroundStyle(.indigo)
                        .frame(width: columnWidth(col), alignment: .leading)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 8)
                }
            }
            .background(Color(.systemGray5))
            
            ForEach(Array(result.rows.enumerated()), id: \.offset) { index, row in
                HStack(spacing: 0) {
                    ForEach(result.columns, id: \.self) { col in
                        Text(row[col] ?? "null")
                            .font(.system(.caption2, design: .monospaced))
                            .foregroundStyle(row[col] == "null" ? .tertiary : .primary)
                            .frame(width: columnWidth(col), alignment: .leading)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 6)
                            .lineLimit(1)
                    }
                }
                .background(index % 2 == 0 ? Color.clear : Color(.systemGray6).opacity(0.5))
            }
        }
    }
    
    private func columnWidth(_ col: String) -> CGFloat {
        if col == "id" { return 80 }
        if col.hasSuffix("_at") || col.hasSuffix("_date") { return 160 }
        if col.hasSuffix("_id") { return 80 }
        return 120
    }
    
    private func formatCSV(_ result: SystemCortexService.QueryResult) -> String {
        var csv = result.columns.joined(separator: ",") + "\n"
        for row in result.rows {
            csv += result.columns.map { row[$0] ?? "" }.joined(separator: ",") + "\n"
        }
        return csv
    }
    
    private func executeQuery() async {
        isExecuting = true
        let filterTuples = filters.filter { !$0.column.isEmpty && !$0.value.isEmpty }
            .map { (column: $0.column, op: $0.op, value: $0.value) }
        
        result = await SystemCortexService.shared.executeQuery(
            table: selectedTable,
            selectColumns: selectColumns,
            filters: filterTuples,
            limit: limit,
            orderBy: orderBy.isEmpty ? nil : orderBy,
            ascending: ascending
        )
        
        if let r = result, r.error == nil {
            queryHistory.insert(QueryHistoryItem(
                table: selectedTable,
                columns: selectColumns,
                filterCount: filterTuples.count,
                resultCount: r.rowCount,
                latencyMs: r.latencyMs,
                timestamp: Date()
            ), at: 0)
            if queryHistory.count > 20 { queryHistory.removeLast() }
        }
        
        isExecuting = false
    }
    
    private var historySheet: some View {
        NavigationView {
            List {
                if queryHistory.isEmpty {
                    Text("No queries executed yet")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(queryHistory) { item in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text("SELECT \(item.columns) FROM \(item.table)")
                                    .font(.system(.caption, design: .monospaced))
                                    .fontWeight(.semibold)
                                Spacer()
                                Text(String(format: "%.0fms", item.latencyMs))
                                    .font(.system(.caption2, design: .monospaced))
                                    .foregroundStyle(.tertiary)
                            }
                            HStack {
                                Text("\(item.resultCount) rows")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                if item.filterCount > 0 {
                                    Text("\(item.filterCount) filters")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Text(item.timestamp.formatted(date: .omitted, time: .standard))
                                    .font(.caption2)
                                    .foregroundStyle(.tertiary)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Query History")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") { showHistory = false }
                }
            }
        }
    }
}

// MARK: - Anomaly Panel

struct AnomalyPanel: View {
    @State private var anomalies: [SystemCortexService.Anomaly] = []
    @State private var isScanning = false
    @State private var scanComplete = false
    @State private var scanPhase: CGFloat = 0
    
    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                if isScanning {
                    scanningView
                } else if scanComplete {
                    scoreHeader
                    
                    if anomalies.isEmpty {
                        cleanBillOfHealth
                    } else {
                        anomalyList
                    }
                } else {
                    startScanView
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 40)
        }
        .refreshable { await runScan() }
    }
    
    private var startScanView: some View {
        VStack(spacing: 20) {
            Image(systemName: "ant.fill")
                .font(.system(size: 48))
                .foregroundStyle(.indigo)
            
            Text("Anomaly Scanner")
                .font(.title2).fontWeight(.bold)
            
            Text("Deep-scan your database for orphaned records, stuck states, duplicate QR codes, data integrity issues, and more.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 20)
            
            Button {
                Task { await runScan() }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "bolt.fill")
                    Text("Run Deep Scan")
                        .fontWeight(.semibold)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(Color.indigo)
                .foregroundStyle(.white)
                .clipShape(RoundedRectangle(cornerRadius: 14))
            }
            .padding(.horizontal, 20)
        }
        .padding(.vertical, 40)
    }
    
    private var scanningView: some View {
        VStack(spacing: 20) {
            ZStack {
                ForEach(0..<3, id: \.self) { i in
                    Circle()
                        .stroke(Color.indigo.opacity(0.3 - Double(i) * 0.1), lineWidth: 2)
                        .frame(width: CGFloat(60 + i * 30), height: CGFloat(60 + i * 30))
                        .scaleEffect(1 + (scanPhase / 360) * 0.1)
                }
                
                Image(systemName: "ant.fill")
                    .font(.system(size: 28))
                    .foregroundStyle(.indigo)
                    .rotationEffect(.degrees(scanPhase))
            }
            .onAppear {
                withAnimation(.linear(duration: 2).repeatForever(autoreverses: false)) {
                    scanPhase = 360
                }
            }
            
            Text("Scanning for anomalies...")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            
            Text("Checking orphans, duplicates, integrity, stuck states...")
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .padding(.vertical, 60)
    }
    
    private var scoreHeader: some View {
        HStack(spacing: 0) {
            let critCount = anomalies.filter { $0.severity == .critical }.count
            let warnCount = anomalies.filter { $0.severity == .warning }.count
            let infoCount = anomalies.filter { $0.severity == .info }.count
            
            scoreCell(count: critCount, label: "Critical", color: .red)
            Divider().frame(height: 40)
            scoreCell(count: warnCount, label: "Warning", color: .orange)
            Divider().frame(height: 40)
            scoreCell(count: infoCount, label: "Info", color: .blue)
            Divider().frame(height: 40)
            scoreCell(count: anomalies.count, label: "Total", color: .indigo)
        }
        .padding(.vertical, 12)
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }
    
    private func scoreCell(count: Int, label: String, color: Color) -> some View {
        VStack(spacing: 4) {
            Text("\(count)")
                .font(.title2).fontWeight(.bold).monospacedDigit()
                .foregroundStyle(count > 0 ? color : .secondary)
            Text(label)
                .font(.caption2).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
    
    private var cleanBillOfHealth: some View {
        VStack(spacing: 16) {
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 48))
                .foregroundStyle(.green)
            Text("All Clear")
                .font(.title2).fontWeight(.bold)
            Text("No anomalies detected. Your data is clean.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
    }
    
    private var anomalyList: some View {
        VStack(spacing: 10) {
            ForEach(anomalies) { anomaly in
                anomalyCard(anomaly)
            }
        }
    }
    
    private func anomalyCard(_ anomaly: SystemCortexService.Anomaly) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: anomaly.severity.icon)
                .font(.system(size: 18))
                .foregroundStyle(colorFromString(anomaly.severity.color))
                .frame(width: 28)
            
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(anomaly.title)
                        .font(.subheadline)
                        .fontWeight(.semibold)
                    Spacer()
                    Text(anomaly.category)
                        .font(.system(.caption2, design: .monospaced))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(colorFromString(anomaly.severity.color), in: Capsule())
                }
                
                Text(anomaly.detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                
                HStack(spacing: 8) {
                    Image(systemName: "tablecells")
                        .font(.system(size: 10))
                    Text(anomaly.table)
                        .font(.system(.caption2, design: .monospaced))
                    if anomaly.count > 0 {
                        Text("(\(anomaly.count))")
                            .font(.system(.caption2, design: .monospaced))
                            .foregroundStyle(.tertiary)
                    }
                }
                .foregroundStyle(.tertiary)
            }
        }
        .padding(14)
        .background(colorFromString(anomaly.severity.color).opacity(0.06))
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .strokeBorder(colorFromString(anomaly.severity.color).opacity(0.2), lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }
    
    private func runScan() async {
        scanPhase = 0
        isScanning = true
        anomalies = await SystemCortexService.shared.runAnomalyScan()
        isScanning = false
        scanComplete = true
    }
}

// MARK: - Shared Utility

private func colorFromString(_ name: String) -> Color {
    switch name {
    case "red": return .red
    case "orange": return .orange
    case "yellow": return .yellow
    case "green": return .green
    case "blue": return .blue
    case "indigo": return .indigo
    case "purple": return .purple
    case "teal": return .teal
    case "cyan": return .cyan
    case "pink": return .pink
    case "mint": return .mint
    case "brown": return .brown
    case "gray": return .gray
    default: return .primary
    }
}
