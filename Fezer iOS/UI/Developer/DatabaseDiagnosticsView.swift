import SwiftUI

struct DatabaseDiagnosticsView: View {
    @StateObject private var vm = DatabaseDiagnosticsViewModel()
    
    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                headerCard
                
                if let report = vm.report {
                    scoreboard(report)
                    
                    // RLS issues first — the main attraction
                    rlsPolicySection(report.rlsProbes)
                    
                    resultSection("Connection & Auth", results: [report.connection, report.auth],
                                  icon: "network", collapsed: false)
                    
                    resultSection("Tables (\(report.tables.count))", results: report.tables,
                                  icon: "tablecells")
                    
                    resultSection("Views (\(report.views.count))", results: report.views,
                                  icon: "eye")
                    
                    resultSection("RPC Functions (\(report.rpcs.count))", results: report.rpcs,
                                  icon: "function")
                    
                    resultSection("Data Integrity", results: report.integrity,
                                  icon: "shield.checkered")
                    
                    rowCountsSection(report.rowCounts)
                    
                    Text("Ran at \(report.timestamp.formatted(date: .abbreviated, time: .standard))")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                        .padding(.bottom, 40)
                }
            }
            .padding(.horizontal, 16)
        }
        .navigationTitle("DB Diagnostics")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    Task { await vm.run() }
                } label: {
                    if vm.isRunning {
                        ProgressView()
                    } else {
                        Image(systemName: "arrow.clockwise")
                    }
                }
                .disabled(vm.isRunning)
            }
        }
        .task { await vm.run() }
    }
    
    // MARK: - Header
    
    private var headerCard: some View {
        VStack(spacing: 8) {
            Image(systemName: "stethoscope")
                .font(.system(size: 36))
                .foregroundStyle(.indigo)
            Text("Database Diagnostics")
                .font(.title2).fontWeight(.bold)
            Text("Probes connectivity, RLS policies, schema, and data integrity against Supabase.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 20)
    }
    
    // MARK: - Scoreboard
    
    private func scoreboard(_ report: FullDiagnosticsReport) -> some View {
        HStack(spacing: 0) {
            scoreCell(count: report.passCount, label: "Pass", color: .green)
            Divider().frame(height: 40)
            scoreCell(count: report.warnCount, label: "Warn", color: .yellow)
            Divider().frame(height: 40)
            scoreCell(count: report.rlsBlockedTotal, label: "RLS", color: .orange)
            Divider().frame(height: 40)
            scoreCell(count: report.failCount, label: "Fail", color: .red)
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
    
    // MARK: - RLS Policy Section
    
    @ViewBuilder
    private func rlsPolicySection(_ probes: [RLSTableProbe]) -> some View {
        let withIssues = probes.filter(\.hasIssues)
        let clean = probes.filter { !$0.hasIssues }
        
        VStack(spacing: 12) {
            // Header
            HStack(spacing: 10) {
                Image(systemName: "lock.shield")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(.orange)
                Text("RLS Policy Audit")
                    .font(.headline).fontWeight(.bold)
                Spacer()
                if !withIssues.isEmpty {
                    Text("\(withIssues.count) table\(withIssues.count == 1 ? "" : "s") blocked")
                        .font(.caption).fontWeight(.semibold)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(.orange, in: Capsule())
                } else {
                    Text("All clear")
                        .font(.caption).fontWeight(.semibold)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(.green, in: Capsule())
                }
            }
            .padding(.horizontal, 4)
            
            // Tables with issues — always expanded
            if !withIssues.isEmpty {
                VStack(spacing: 0) {
                    ForEach(withIssues) { probe in
                        rlsTableCard(probe)
                        if probe.id != withIssues.last?.id {
                            Divider().padding(.leading, 16)
                        }
                    }
                }
                .background(Color(.systemGray6))
                .clipShape(RoundedRectangle(cornerRadius: 14))
            }
            
            // Clean tables — collapsed
            if !clean.isEmpty {
                DisclosureGroup {
                    VStack(spacing: 0) {
                        ForEach(clean) { probe in
                            rlsCleanRow(probe)
                            if probe.id != clean.last?.id {
                                Divider().padding(.leading, 44)
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                        Text("\(clean.count) tables passing all operations")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(12)
                .background(Color(.systemGray6))
                .clipShape(RoundedRectangle(cornerRadius: 14))
            }
        }
    }
    
    private func rlsTableCard(_ probe: RLSTableProbe) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            // Table name + CRUD badges
            HStack(spacing: 8) {
                Text(probe.table)
                    .font(.system(.subheadline, design: .monospaced))
                    .fontWeight(.bold)
                Spacer()
                crudBadges(probe)
            }
            
            // Known policies for this table
            if !probe.knownPolicies.isEmpty {
                HStack(spacing: 4) {
                    Image(systemName: "doc.text")
                        .font(.system(size: 10))
                        .foregroundStyle(.tertiary)
                    Text("Policies: \(probe.knownPolicies.joined(separator: ", "))")
                        .font(.system(.caption2, design: .monospaced))
                        .foregroundStyle(.tertiary)
                }
            }
            
            // Detail for each blocked operation
            ForEach(probe.operations.filter { $0.verdict == .blocked || $0.verdict == .error }) { op in
                rlsOperationDetail(op)
            }
        }
        .padding(14)
    }
    
    private func crudBadges(_ probe: RLSTableProbe) -> some View {
        HStack(spacing: 4) {
            ForEach(probe.operations) { op in
                Text(op.operation.shortLabel)
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundStyle(.white)
                    .frame(width: 22, height: 22)
                    .background(verdictColor(op.verdict), in: RoundedRectangle(cornerRadius: 5))
            }
        }
    }
    
    private func rlsOperationDetail(_ op: RLSOperationResult) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Image(systemName: op.verdict.icon)
                    .font(.system(size: 12))
                    .foregroundStyle(verdictColor(op.verdict))
                Text(op.operation.rawValue)
                    .font(.system(.caption, design: .monospaced))
                    .fontWeight(.semibold)
                    .foregroundStyle(verdictColor(op.verdict))
                if let code = op.pgCode {
                    Text(code)
                        .font(.system(.caption2, design: .monospaced))
                        .foregroundStyle(.tertiary)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(Color(.systemGray5), in: Capsule())
                }
                Spacer()
                Text(String(format: "%.0fms", op.latencyMs))
                    .font(.system(.caption2, design: .monospaced))
                    .foregroundStyle(.tertiary)
            }
            
            Text(op.message)
                .font(.system(.caption, design: .monospaced))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            
            if let detail = op.detail, !detail.isEmpty {
                Text("Detail: \(detail)")
                    .font(.system(.caption2, design: .monospaced))
                    .foregroundStyle(.tertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let hint = op.hint, !hint.isEmpty {
                Text("Hint: \(hint)")
                    .font(.system(.caption2, design: .monospaced))
                    .foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(10)
        .background(verdictColor(op.verdict).opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
    
    private func rlsCleanRow(_ probe: RLSTableProbe) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 14))
                .foregroundStyle(.green)
                .frame(width: 24)
            Text(probe.table)
                .font(.system(.subheadline, design: .monospaced))
            Spacer()
            crudBadges(probe)
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 4)
    }
    
    private func verdictColor(_ verdict: RLSVerdict) -> Color {
        switch verdict {
        case .allowed: return .green
        case .blocked: return .orange
        case .tableNotFound: return .red
        case .error: return .yellow
        }
    }
    
    // MARK: - Generic Section
    
    @ViewBuilder
    private func resultSection(_ title: String, results: [DiagnosticResult],
                               icon: String, collapsed: Bool = true) -> some View {
        DisclosureGroup {
            VStack(spacing: 0) {
                ForEach(results) { r in
                    resultRow(r)
                    if r.id != results.last?.id {
                        Divider().padding(.leading, 44)
                    }
                }
            }
        } label: {
            sectionHeader(title, icon: icon, results: results)
        }
        .padding(12)
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }
    
    private func sectionHeader(_ title: String, icon: String, results: [DiagnosticResult]) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(.indigo)
                .frame(width: 28)
            Text(title)
                .font(.subheadline).fontWeight(.semibold)
            Spacer()
            statusDots(results)
        }
    }
    
    private func statusDots(_ results: [DiagnosticResult]) -> some View {
        HStack(spacing: 3) {
            let fails = results.filter { $0.status == .fail || $0.status == .missing }.count
            let warns = results.filter { $0.status == .warning || $0.status == .rlsDenied }.count
            let passes = results.filter { $0.status == .pass }.count
            
            if fails > 0 { dotBadge(count: fails, color: .red) }
            if warns > 0 { dotBadge(count: warns, color: .orange) }
            if passes > 0 { dotBadge(count: passes, color: .green) }
        }
    }
    
    private func dotBadge(count: Int, color: Color) -> some View {
        Text("\(count)")
            .font(.system(size: 11, weight: .bold, design: .rounded))
            .foregroundStyle(.white)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(color, in: Capsule())
    }
    
    // MARK: - Row
    
    private func resultRow(_ r: DiagnosticResult) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: r.status.icon)
                .font(.system(size: 14))
                .foregroundStyle(statusColor(r.status))
                .frame(width: 24, height: 24)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(r.name)
                    .font(.system(.subheadline, design: .monospaced))
                    .fontWeight(.medium)
                Text(r.detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(3)
            }
            
            Spacer()
            
            if let ms = r.latencyMs {
                Text(String(format: "%.0fms", ms))
                    .font(.system(.caption2, design: .monospaced))
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(.vertical, 8)
    }
    
    // MARK: - Row Counts
    
    private func rowCountsSection(_ counts: [DiagnosticResult]) -> some View {
        DisclosureGroup {
            VStack(spacing: 0) {
                ForEach(counts) { r in
                    HStack {
                        Text(r.name)
                            .font(.system(.subheadline, design: .monospaced))
                        Spacer()
                        Text(r.detail)
                            .font(.system(.subheadline, design: .monospaced))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 6)
                    if r.id != counts.last?.id { Divider() }
                }
            }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "number")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(.indigo)
                    .frame(width: 28)
                Text("Row Counts")
                    .font(.subheadline).fontWeight(.semibold)
                Spacer()
            }
        }
        .padding(12)
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }
    
    // MARK: - Helpers
    
    private func statusColor(_ status: DiagnosticStatus) -> Color {
        switch status {
        case .pass: return .green
        case .warning: return .yellow
        case .fail, .missing: return .red
        case .rlsDenied: return .orange
        case .info: return .blue
        }
    }
}

// MARK: - ViewModel

@MainActor
final class DatabaseDiagnosticsViewModel: ObservableObject {
    @Published var report: FullDiagnosticsReport?
    @Published var isRunning = false
    
    func run() async {
        guard !isRunning else { return }
        isRunning = true
        defer { isRunning = false }
        report = await DatabaseDiagnosticsService.shared.runFullDiagnostics()
    }
}
