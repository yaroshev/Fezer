import SwiftUI

struct ActiveTasksSheet: View {
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationView {
            VStack(alignment: .leading, spacing: 20) {
                // Tasks Breakdown
                VStack(spacing: 12) {
                    TaskBreakdownRow(title: "Electrical Installation", count: 3, priority: "High")
                    TaskBreakdownRow(title: "Plumbing Work", count: 2, priority: "Medium")
                    TaskBreakdownRow(title: "Painting", count: 1, priority: "Low")
                    TaskBreakdownRow(title: "Floor Installation", count: 1, priority: "Medium")
                }
                
                // Progress Overview
                VStack(alignment: .leading, spacing: 12) {
                    Text("Progress Overview")
                        .font(.headline)
                        .fontWeight(.semibold)
                    
                    VStack(spacing: 8) {
                        ProgressRow(label: "Started Today", value: "3 tasks")
                        ProgressRow(label: "Due This Week", value: "5 tasks")
                        ProgressRow(label: "Overdue", value: "0 tasks")
                    }
                }
                
                Spacer()
            }
            .padding(20)
            .navigationTitle("Active Tasks Breakdown")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}

struct TaskBreakdownRow: View {
    let title: String
    let count: Int
    let priority: String
    
    var body: some View {
        HStack {
            VStack(alignment: .leading) {
                Text(title)
                    .font(.subheadline)
                    .fontWeight(.medium)
                Text("\(count) task\(count == 1 ? "" : "s")")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
            
            Text(priority)
                .font(.caption)
                .fontWeight(.semibold)
                .foregroundColor(priority == "High" ? .red : priority == "Medium" ? .orange : .green)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color(.systemGray6))
                .cornerRadius(8)
        }
        .padding()
        .background(Color(.systemBackground))
        .cornerRadius(8)
    }
}

struct ProgressRow: View {
    let label: String
    let value: String
    
    var body: some View {
        HStack {
            Text(label)
                .font(.subheadline)
            Spacer()
            Text(value)
                .font(.subheadline)
                .fontWeight(.semibold)
                .foregroundColor(.blue)
        }
        .padding()
        .background(Color(.systemGray6))
        .cornerRadius(8)
    }
} 