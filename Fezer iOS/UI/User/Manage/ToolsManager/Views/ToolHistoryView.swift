import SwiftUI

struct ToolHistoryView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var toolService = ToolTrackingService.shared
    @State private var toolLogs: [ToolLog] = []
    @State private var isLoading = false
    @State private var errorMessage: String?
    
    let userId: UUID
    
    var body: some View {
        NavigationView {
            VStack {
                if isLoading {
                    ProgressView("Loading history...")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if toolLogs.isEmpty {
                    emptyStateView
                } else {
                    historyList
                }
            }
            .navigationTitle("Tool History")
            .navigationBarTitleDisplayMode(.inline)
            .navigationBarItems(trailing: Button("Done") {
                dismiss()
            })
            .onAppear {
                Task {
                    await loadToolHistory()
                }
            }
            .refreshable {
                await loadToolHistory()
            }
        }
    }
    
    private var emptyStateView: some View {
        VStack(spacing: 16) {
            Image(systemName: "clock.arrow.circlepath")
                .font(.system(size: 60))
                .foregroundColor(.gray)
            
            Text("No Tool History")
                .font(.title2)
                .fontWeight(.semibold)
                .foregroundColor(.primary)
            
            Text("Your tool checkout and return history will appear here.")
                .font(.body)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    
    private var historyList: some View {
        ScrollView {
            LazyVStack(spacing: 12) {
                ForEach(groupedLogs, id: \.date) { group in
                    VStack(spacing: 8) {
                        // Date Header
                        HStack {
                            Text(group.date)
                                .font(.headline)
                                .fontWeight(.semibold)
                                .foregroundColor(.primary)
                            
                            Spacer()
                            
                            Text("\(group.logs.count) activities")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 8)
                        
                        // Logs for this date
                        ForEach(group.logs) { log in
                            ToolHistoryRow(log: log)
                        }
                    }
                }
            }
            .padding(.vertical)
        }
    }
    
    private var groupedLogs: [(date: String, logs: [ToolLog])] {
        let grouped = Dictionary(grouping: toolLogs) { log in
            let formatter = DateFormatter()
            formatter.dateStyle = .medium
            return formatter.string(from: log.timestamp)
        }
        
        return grouped.map { (date: $0.key, logs: $0.value.sorted { $0.timestamp > $1.timestamp }) }
            .sorted { $0.date > $1.date }
    }
    
    private func loadToolHistory() async {
        isLoading = true
        errorMessage = nil
        
        do {
            let logs = try await toolService.fetchToolLogs(for: userId)
            await MainActor.run {
                self.toolLogs = logs.sorted { $0.timestamp > $1.timestamp }
            }
        } catch {
            await MainActor.run {
                self.errorMessage = error.localizedDescription
            }
        }
        
        isLoading = false
    }
}

// MARK: - Tool History Row
struct ToolHistoryRow: View {
    let log: ToolLog
    @State private var tool: Tool?
    
    var body: some View {
        HStack(spacing: 12) {
            // Action Icon
            actionIcon
                .frame(width: 40, height: 40)
                .background(actionColor.opacity(0.1))
                .cornerRadius(8)
            
            // Log Details
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(log.actionDescription)
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.primary)
                    
                    Spacer()
                    
                    Text(timeString)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                if let toolName = tool?.name {
                    Text(toolName)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                if !log.locationDisplay.isEmpty && log.locationDisplay != "Unknown Location" {
                    HStack(spacing: 4) {
                        Image(systemName: "location")
                            .font(.caption2)
                            .foregroundColor(.blue)
                        
                        Text(log.locationDisplay)
                            .font(.caption)
                            .foregroundColor(.blue)
                    }
                }
                
                if let notes = log.notes, !notes.isEmpty {
                    Text(notes)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .italic()
                }
            }
        }
        .padding(12)
        .background(Color(.secondarySystemBackground))
        .cornerRadius(12)
        .padding(.horizontal, 16)
        .onAppear {
            Task {
                await loadToolInfo()
            }
        }
    }
    
    private var actionIcon: some View {
        Image(systemName: iconName)
            .font(.title3)
            .foregroundColor(actionColor)
    }
    
    private var iconName: String {
        switch log.action {
        case .checkOut:
            return "arrow.up.right.circle.fill"
        case .checkIn:
            return "arrow.down.left.circle.fill"
        case .transfer:
            return "arrow.left.arrow.right.circle.fill"
        case .maintenance:
            return "wrench.circle.fill"
        case .lost:
            return "exclamationmark.triangle.fill"
        case .found:
            return "checkmark.circle.fill"
        case .created:
            return "plus.circle.fill"
        case .updated:
            return "pencil.circle.fill"
        }
    }
    
    private var actionColor: Color {
        switch log.action {
        case .checkOut:
            return .orange
        case .checkIn:
            return .green
        case .transfer:
            return .blue
        case .maintenance:
            return .red
        case .lost:
            return .black
        case .found:
            return .green
        case .created:
            return .blue
        case .updated:
            return .gray
        }
    }
    
    private var timeString: String {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        return formatter.string(from: log.timestamp)
    }
    
    private func loadToolInfo() async {
        do {
            let fetchedTool = try await ToolTrackingService.shared.fetchTool(byId: log.toolId)
            await MainActor.run {
                self.tool = fetchedTool
            }
        } catch {
            print("Failed to load tool info for log: \(error)")
        }
    }
}

struct ToolHistoryView_Previews: PreviewProvider {
    static var previews: some View {
        ToolHistoryView(userId: UUID())
    }
} 