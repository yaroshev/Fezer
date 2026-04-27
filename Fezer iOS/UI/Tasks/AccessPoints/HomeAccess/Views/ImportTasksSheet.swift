import SwiftUI
import UniformTypeIdentifiers

struct ImportTasksSheet: View {
    let initialStatus: FezerTaskStatus
    let onImport: (ParsedTaskGroup) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var rawText: String = ""
    @State private var parsed: ParsedTaskGroup = ParsedTaskGroup(header: nil, tasks: [])
    @State private var didPasteOnAppear = false

    private var totalItems: Int { parsed.tasks.reduce(0) { $0 + $1.totalCount } }
    private var completedItems: Int { parsed.tasks.reduce(0) { $0 + $1.completedCount } }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                inputSection
                if !parsed.tasks.isEmpty {
                    Divider()
                    previewSection
                }
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Import Tasks")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Import") {
                        onImport(parsed)
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .disabled(parsed.tasks.isEmpty)
                }
            }
            .onAppear {
                if !didPasteOnAppear {
                    didPasteOnAppear = true
                    if let clipboard = UIPasteboard.general.string, !clipboard.isEmpty {
                        rawText = clipboard
                        parsed = TaskImportParser.parse(clipboard)
                    }
                }
            }
        }
        .presentationDetents([.large])
    }

    // MARK: - Input

    private var inputSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("Paste your task list", systemImage: "doc.on.clipboard")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Button {
                    if let clipboard = UIPasteboard.general.string {
                        rawText = clipboard
                        parsed = TaskImportParser.parse(clipboard)
                    }
                } label: {
                    Label("Paste", systemImage: "doc.on.clipboard.fill")
                        .font(.system(size: 13, weight: .medium))
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)

            TextEditor(text: $rawText)
                .font(.system(size: 13, design: .monospaced))
                .scrollContentBackground(.hidden)
                .padding(10)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color(.secondarySystemGroupedBackground))
                )
                .frame(minHeight: 120, maxHeight: 180)
                .padding(.horizontal, 16)
                .onChange(of: rawText) { _, newValue in
                    parsed = TaskImportParser.parse(newValue)
                }

            if rawText.isEmpty {
                Text("Copy a task list from Notes or any app and it will auto-paste here.")
                    .font(.system(size: 12))
                    .foregroundStyle(.tertiary)
                    .padding(.horizontal, 16)
            }
        }
        .padding(.bottom, 8)
    }

    // MARK: - Preview

    private var previewSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                summaryBadge(
                    icon: "list.bullet.rectangle",
                    value: "\(parsed.tasks.count)",
                    label: parsed.tasks.count == 1 ? "task" : "tasks",
                    tint: .blue
                )
                summaryBadge(
                    icon: "checklist",
                    value: "\(totalItems)",
                    label: totalItems == 1 ? "item" : "items",
                    tint: .green
                )
                if completedItems > 0 {
                    summaryBadge(
                        icon: "checkmark.circle.fill",
                        value: "\(completedItems)",
                        label: "done",
                        tint: .orange
                    )
                }
                if let header = parsed.header {
                    Spacer()
                    Text(header)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)

            Divider()

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 6) {
                    ForEach(parsed.tasks) { task in
                        taskPreviewRow(task)
                    }
                }
                .padding(16)
            }
        }
    }

    private func taskPreviewRow(_ task: ParsedTask) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Image(systemName: "doc.text")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.blue)
                Text(task.title)
                    .font(.system(size: 14, weight: .semibold))
                    .lineLimit(1)
                Spacer()
                if task.totalCount > 0 {
                    Text("\(task.completedCount)/\(task.totalCount)")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundStyle(task.completedCount == task.totalCount && task.totalCount > 0 ? .green : .secondary)
                }
            }

            if !task.items.isEmpty {
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(task.items) { item in
                        HStack(spacing: 6) {
                            Image(systemName: item.isCompleted ? "checkmark.circle.fill" : "circle")
                                .font(.system(size: 12))
                                .foregroundStyle(item.isCompleted ? .green : Color(.tertiaryLabel))
                            Text(item.text)
                                .font(.system(size: 13))
                                .strikethrough(item.isCompleted)
                                .foregroundStyle(item.isCompleted ? .secondary : .primary)
                                .lineLimit(1)
                        }
                    }
                }
                .padding(.leading, 18)
            }
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        )
    }

    private func summaryBadge(icon: String, value: String, label: String, tint: Color) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
                .font(.system(size: 11, weight: .semibold))
            Text(value)
                .font(.system(size: 13, weight: .bold, design: .rounded))
            Text(label)
                .font(.system(size: 11, weight: .medium))
        }
        .foregroundStyle(tint)
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(
            Capsule(style: .continuous)
                .fill(tint.opacity(0.12))
        )
    }
}
