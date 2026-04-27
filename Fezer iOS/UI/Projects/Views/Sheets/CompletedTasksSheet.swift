import SwiftUI

struct CompletedTasksSheet: View {
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationView {
            VStack(alignment: .leading, spacing: 20) {
                // Completion Stats
                HStack(spacing: 20) {
                    StatBox(title: "This Week", value: "8", color: .green)
                    StatBox(title: "This Month", value: "23", color: .blue)
                    StatBox(title: "Total", value: "47", color: .purple)
                }
                .padding(.top, 10)
                
                // Recent Completions
                VStack(alignment: .leading, spacing: 12) {
                    Text("Recent Completions")
                        .font(.headline)
                        .fontWeight(.semibold)
                    
                    VStack(spacing: 8) {
                        CompletedTaskRow(title: "Kitchen Wiring", completedBy: "John Smith", date: "Today")
                        CompletedTaskRow(title: "Bathroom Plumbing", completedBy: "Mike Johnson", date: "Yesterday")
                        CompletedTaskRow(title: "Living Room Paint", completedBy: "Team Alpha", date: "2 days ago")
                        CompletedTaskRow(title: "Floor Prep", completedBy: "Sarah Wilson", date: "3 days ago")
                    }
                }
                
                // Efficiency Stats
                VStack(alignment: .leading, spacing: 12) {
                    Text("Efficiency Metrics")
                        .font(.headline)
                        .fontWeight(.semibold)
                    
                    VStack(spacing: 8) {
                        ProgressRow(label: "Average Completion Time", value: "2.3 days")
                        ProgressRow(label: "On-Time Completion Rate", value: "94%")
                        ProgressRow(label: "Quality Rating", value: "4.8/5.0")
                    }
                }
                
                Spacer()
            }
            .padding(20)
            .navigationTitle("Completed Tasks History")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}

private struct StatBox: View {
    let title: String
    let value: String
    let color: Color

    var body: some View {
        VStack(spacing: 6) {
            Text(value)
                .font(.title2.bold())
                .foregroundStyle(color)
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(color.opacity(0.12))
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

struct CompletedTaskRow: View {
    let title: String
    let completedBy: String
    let date: String
    
    var body: some View {
        HStack {
            VStack(alignment: .leading) {
                Text(title)
                    .font(.subheadline)
                    .fontWeight(.medium)
                Text("by \(completedBy)")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
            
            Text(date)
                .font(.caption)
                .foregroundColor(.blue)
        }
        .padding()
        .background(Color(.systemBackground))
        .cornerRadius(8)
    }
} 