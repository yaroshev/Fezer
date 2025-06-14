import SwiftUI

struct TaskPreviewCard: View {
    let taskNumber: Int
    let taskData: (title: String, assignee: String, status: String)
    let onSeeMore: () -> Void
    let onDismiss: () -> Void
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Header with close button
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Task #\(taskNumber)")
                        .font(.subheadline)
                        .fontWeight(.bold)
                        .foregroundColor(.primary)
                    
                    Text(taskData.title)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
                
                Spacer()
                
                Button(action: onDismiss) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title3)
                        .foregroundColor(.gray)
                }
            }
            
            // Quick Info
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("ASSIGNED TO")
                        .font(.caption2)
                        .fontWeight(.semibold)
                        .foregroundColor(.secondary)
                    Spacer()
                    Text("STATUS")
                        .font(.caption2)
                        .fontWeight(.semibold)
                        .foregroundColor(.secondary)
                }
                
                HStack {
                    Text(taskData.assignee)
                        .font(.caption)
                        .fontWeight(.medium)
                    Spacer()
                    Text(taskData.status)
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundColor(statusColor(for: taskData.status))
                }
            }
            
            // See More Button (Compact)
            Button(action: onSeeMore) {
                HStack {
                    Text("Details")
                        .font(.caption)
                        .fontWeight(.semibold)
                    
                    Image(systemName: "arrow.right")
                        .font(.caption2)
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 32)
                .background(Color.blue)
                .cornerRadius(8)
            }
        }
        .padding(12)
        .background(Color(.systemBackground))
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.15), radius: 8, x: 0, y: 4)
        .frame(width: 180)
    }
    
    private func statusColor(for status: String) -> Color {
        switch status {
        case "In Progress": return .blue
        case "Completed": return .green
        case "Not Started": return .gray
        default: return .primary
        }
    }
} 