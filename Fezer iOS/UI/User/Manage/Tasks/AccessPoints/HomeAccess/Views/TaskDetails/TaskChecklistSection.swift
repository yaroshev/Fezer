import SwiftUI

struct TaskChecklistSection: View {
    let task: TaskDetailed
    @ObservedObject var viewModel: TaskDetailViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "checklist")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.green)
                Text("Checklist")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.primary)
                Spacer()
                let completedCount = viewModel.checklistItems.filter { $0.isCompleted }.count
                let totalCount = viewModel.checklistItems.count
                HStack(spacing: 4) {
                    Text("\(completedCount)/\(totalCount)")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(.white)
                    Image(systemName: "checkmark")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(.white)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(RoundedRectangle(cornerRadius: 8).fill(Color.green))
            }
            VStack(alignment: .leading, spacing: 8) {
                ForEach(viewModel.checklistItems, id: \.id) { item in
                    Button(action: { Task { await viewModel.toggleChecklistCompletion(item) } }) {
                        enhancedChecklistItemRow(item)
                    }
                    .buttonStyle(.plain)
                }
                HStack(spacing: 8) {
                    TextField("Add checklist item", text: $viewModel.newChecklistText)
                        .font(.system(size: 14))
                        .textFieldStyle(.plain)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Color(.systemGray6))
                        .cornerRadius(8)
                    Button(action: { Task { await viewModel.addChecklistItem(to: task) } }) {
                        Image(systemName: "plus.circle.fill").foregroundColor(.green).font(.title3)
                    }
                    .disabled(viewModel.newChecklistText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                .padding(.top, 4)
            }
        }
        .padding(12)
        .background(Color(.systemBackground))
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.05), radius: 2, x: 0, y: 1)
    }

    private func enhancedChecklistItemRow(_ item: TaskChecklistItem) -> some View {
        HStack(spacing: 12) {
            Image(systemName: item.isCompleted ? "checkmark.circle.fill" : "circle")
                .font(.system(size: 20))
                .foregroundColor(item.isCompleted ? .green : .gray)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.itemText)
                    .font(.system(size: 14, weight: .medium))
                    .strikethrough(item.isCompleted)
                    .foregroundColor(item.isCompleted ? .secondary : .primary)
                if item.isCompleted, let completedAt = item.completedAt {
                    Text("Completed \(viewModel.relativeTimeString(completedAt))")
                        .font(.system(size: 11, weight: .regular))
                        .foregroundColor(.secondary)
                }
            }
            Spacer()
        }
        .padding(.vertical, 4)
    }
}


