import SwiftUI

struct AssignmentsListSheet: View {
    let tasks: [TaskDetailed]
    let onSelect: (TaskDetailed) -> Void
    
    var body: some View {
        List {
            ForEach(tasks) { task in
                Button(action: { onSelect(task) }) {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 8) {
                            Image(systemName: task.status == .completed ? "checkmark.circle.fill" : (task.isOverdue ? "exclamationmark.triangle.fill" : "circle.fill"))
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(task.isOverdue ? .red : (task.status == .completed ? .green : .blue))
                            Text(task.title)
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundColor(.primary)
                                .lineLimit(2)
                        }
                        HStack(spacing: 12) {
                            if let projectName = task.projectName { label(icon: "building.2", text: projectName) }
                            if let due = task.formattedDueDate { label(icon: "calendar", text: due, tint: task.isOverdue ? .red : .secondary) }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
                    .background(Color(.systemBackground))
                    .cornerRadius(12)
                    .shadow(color: .black.opacity(0.05), radius: 2, x: 0, y: 1)
                }
                .buttonStyle(.plain)
                .listRowSeparator(.hidden)
                .listRowInsets(EdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 12))
                .listRowBackground(Color(.systemGroupedBackground))
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Your assignments")
    }
    
    private func label(icon: String, text: String, tint: Color = .secondary) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 12))
                .foregroundColor(tint)
            Text(text)
                .font(.system(size: 13))
                .foregroundColor(.secondary)
        }
    }
}


