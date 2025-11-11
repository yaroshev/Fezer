import SwiftUI

struct AssignmentsSummarySheet: View {
    let tasks: [TaskDetailed]
    let onNavigate: (String) -> Void
    let onView: (TaskDetailed) -> Void

    var body: some View {
        List {
            ForEach(tasks) { task in
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 8) {
                        Image(systemName: task.isOverdue ? "exclamationmark.triangle.fill" : "play.circle.fill")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(task.isOverdue ? .red : .blue)
                        Text(task.title)
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(.primary)
                            .lineLimit(2)
                    }
                    HStack(spacing: 12) {
                        if let projectName = task.projectName { label(icon: "building.2", text: projectName) }
                        if let due = task.formattedDueDate { label(icon: "calendar", text: due, tint: task.isOverdue ? .red : .secondary) }
                    }
                    if let desc = task.description, !desc.isEmpty {
                        Text(desc)
                            .font(.system(size: 13))
                            .foregroundColor(.secondary)
                            .lineLimit(3)
                    }
                    HStack(spacing: 10) {
                        Spacer()
                        Button(action: {
                            onView(task)
                        }) {
                            Label("View", systemImage: "doc.text.magnifyingglass")
                        }
                        .buttonStyle(.bordered)
                        Button(action: {
                            let address = task.projectLocation?.trimmingCharacters(in: .whitespacesAndNewlines)
                            ?? task.location?.trimmingCharacters(in: .whitespacesAndNewlines)
                            ?? ""
                            onNavigate(address)
                        }) {
                            Label("Navigate", systemImage: "map.fill")
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.blue)
                        .disabled((task.projectLocation?.isEmpty ?? true) && (task.location?.isEmpty ?? true))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(Color(.systemBackground))
                .cornerRadius(12)
                .shadow(color: .black.opacity(0.05), radius: 2, x: 0, y: 1)
                .listRowSeparator(.hidden)
                .listRowInsets(EdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 12))
                .listRowBackground(Color(.systemGroupedBackground))
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Your active tasks")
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


