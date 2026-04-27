import SwiftUI
import UniformTypeIdentifiers

struct TaskChecklistSection: View {
    let task: TaskDetailed
    @ObservedObject var viewModel: TaskDetailViewModel
    
    @State private var editingItemId: UUID?
    @State private var editingText = ""
    @State private var expandedItemId: UUID?
    @State private var editingCommentItemId: UUID?
    @State private var editingCommentText = ""
    @State private var itemToDelete: Obj?
    @State private var itemToAssign: Obj?
    @State private var showImportSheet = false
    @State private var showDocumentPickerForItem: Obj?

    private var completedCount: Int { viewModel.checklistItems.filter(\.isCompleted).count }
    private var totalCount: Int { viewModel.checklistItems.count }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Text("CHECKLIST")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.secondary)
                    .kerning(0.5)
                Spacer()
                if totalCount > 0 {
                    Text("\(completedCount)/\(totalCount)")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundColor(completedCount == totalCount ? .green : .secondary)
                }
                Button { showImportSheet = true } label: {
                    Image(systemName: "square.and.arrow.down")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.blue)
                }
            }

            if totalCount > 0 {
                checklistProgressBar
            }

            VStack(alignment: .leading, spacing: 2) {
                ForEach(viewModel.checklistItems, id: \.id) { item in
                    checklistRow(item)
                        .contextMenu {
                            Button {
                                itemToAssign = item
                            } label: { Label("Assign to…", systemImage: "person.badge.plus") }
                            Button {
                                expandedItemId = expandedItemId == item.id ? nil : item.id
                                editingCommentItemId = item.id
                                editingCommentText = item.itemComment ?? ""
                            } label: { Label("Add comment", systemImage: "text.bubble") }
                            Button {
                                showDocumentPickerForItem = item
                            } label: { Label("Attach file…", systemImage: "paperclip") }
                            Button(role: .destructive) {
                                itemToDelete = item
                            } label: { Label("Delete", systemImage: "trash") }
                        }
                }

                HStack(spacing: 8) {
                    TextField("Add item…", text: $viewModel.newChecklistText)
                        .font(.system(size: 14))
                        .textFieldStyle(.plain)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(Color(.tertiarySystemGroupedBackground))
                        .cornerRadius(8)

                    Button(action: { Task { await viewModel.addChecklistItem(to: task) } }) {
                        Image(systemName: "plus.circle.fill")
                            .foregroundColor(.green)
                            .font(.system(size: 22))
                    }
                    .disabled(viewModel.newChecklistText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                .padding(.top, 4)
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        )
        .confirmationDialog("Delete Item", isPresented: Binding(
            get: { itemToDelete != nil },
            set: { if !$0 { itemToDelete = nil } }
        ), titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                if let item = itemToDelete {
                    Task { await viewModel.deleteChecklistItem(item, parentTaskId: task.id) }
                }
                itemToDelete = nil
            }
            Button("Cancel", role: .cancel) {
                itemToDelete = nil
            }
        } message: {
            Text("This checklist item will be removed.")
        }
        .sheet(item: $itemToAssign) { item in
            AssignChecklistItemSheet(
                task: task,
                item: item,
                viewModel: viewModel,
                onDismiss: { itemToAssign = nil }
            )
        }
        .sheet(isPresented: $showImportSheet) {
            ChecklistImportSheet(task: task, viewModel: viewModel)
        }
        .fileImporter(isPresented: Binding(
            get: { showDocumentPickerForItem != nil },
            set: { if !$0 { showDocumentPickerForItem = nil } }
        ), allowedContentTypes: [.item], allowsMultipleSelection: false) { result in
            guard let item = showDocumentPickerForItem else { return }
            showDocumentPickerForItem = nil
            switch result {
            case .success(let urls):
                guard let url = urls.first else { return }
                let started = url.startAccessingSecurityScopedResource()
                defer { if started { url.stopAccessingSecurityScopedResource() } }
                do {
                    let data = try Data(contentsOf: url)
                    let uti = UTType(filenameExtension: url.pathExtension)
                    let type = uti?.identifier ?? "application/octet-stream"
                    Task {
                        await viewModel.uploadChecklistItemAttachment(item: item, data: data, fileName: url.lastPathComponent, fileType: type)
                    }
                } catch {
                    viewModel.errorMessage = "Couldn't read selected file."
                }
            case .failure:
                break
            }
        }
        .alert("Upload complete", isPresented: Binding(
            get: { viewModel.uploadSuccessMessage != nil },
            set: { _ in viewModel.uploadSuccessMessage = nil }
        )) {
            Button("OK") { }
        } message: {
            Text(viewModel.uploadSuccessMessage ?? "")
        }
    }

    private var checklistProgressBar: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color(.tertiarySystemGroupedBackground))
                    .frame(height: 6)
                Capsule()
                    .fill(completedCount == totalCount ? Color.green : Color.blue)
                    .frame(
                        width: totalCount > 0
                            ? geo.size.width * CGFloat(completedCount) / CGFloat(totalCount)
                            : 0,
                        height: 6
                    )
                    .animation(.easeInOut(duration: 0.3), value: completedCount)
            }
        }
        .frame(height: 6)
    }

    private func checklistRow(_ item: Obj) -> some View {
        let isEditing = editingItemId == item.id
        let isExpanded = expandedItemId == item.id
        let attachments = viewModel.checklistItemAttachments[item.id] ?? []
        let hasComment = (item.itemComment ?? "").isEmpty == false
        let hasDetails = hasComment || !attachments.isEmpty

        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                Button(action: { Task { await viewModel.toggleChecklistCompletion(item, parentTaskId: task.id) } }) {
                    Image(systemName: item.isCompleted ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 18))
                        .foregroundColor(item.isCompleted ? .green : Color(.tertiaryLabel))
                }
                .buttonStyle(.plain)

                VStack(alignment: .leading, spacing: 2) {
                    if isEditing {
                        TextField("Item text", text: $editingText)
                            .font(.system(size: 14, weight: .medium))
                            .textFieldStyle(.plain)
                            .onSubmit {
                                if let it = viewModel.checklistItems.first(where: { $0.id == item.id }) {
                                    Task { await viewModel.updateChecklistItem(it, itemText: editingText) }
                                }
                                editingItemId = nil
                            }
                            .onAppear { editingText = item.itemText ?? item.name }
                    } else {
                        HStack(alignment: .top, spacing: 4) {
                            Button {
                                if let prevId = editingItemId, prevId != item.id,
                                   let prev = viewModel.checklistItems.first(where: { $0.id == prevId }) {
                                    Task { await viewModel.updateChecklistItem(prev, itemText: editingText) }
                                }
                                editingItemId = item.id
                                editingText = item.itemText ?? item.name
                            } label: {
                                Text(item.itemText ?? item.name)
                                    .font(.system(size: 14, weight: .medium))
                                    .strikethrough(item.isCompleted)
                                    .foregroundColor(item.isCompleted ? .secondary : .primary)
                                    .multilineTextAlignment(.leading)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .buttonStyle(.plain)

                            if item.assignedTo != nil {
                                Image(systemName: "person.crop.circle.fill")
                                    .font(.system(size: 12))
                                    .foregroundColor(.secondary)
                            }
                            if hasDetails {
                                Button {
                                    withAnimation(.easeInOut(duration: 0.2)) {
                                        expandedItemId = item.id
                                        editingCommentItemId = item.id
                                        editingCommentText = item.itemComment ?? ""
                                    }
                                } label: {
                                    HStack(spacing: 4) {
                                        if hasComment {
                                            Image(systemName: "text.bubble.fill")
                                                .font(.system(size: 12))
                                                .foregroundColor(.blue)
                                        }
                                        if !attachments.isEmpty {
                                            Image(systemName: "paperclip")
                                                .font(.system(size: 12))
                                                .foregroundColor(.blue)
                                        }
                                    }
                                    .padding(.horizontal, 4)
                                    .padding(.vertical, 2)
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("Open comment and attachments")
                            }
                        }
                    }

                    if item.isCompleted, let completedAt = item.completedAt {
                        Text(viewModel.relativeTimeString(completedAt))
                            .font(.system(size: 11))
                            .foregroundStyle(.tertiary)
                    }
                }

                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        expandedItemId = isExpanded ? nil : item.id
                        if !isExpanded {
                            editingCommentItemId = item.id
                            editingCommentText = item.itemComment ?? ""
                        }
                    }
                } label: {
                    Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
            }
            .padding(.vertical, 6)
            .contentShape(Rectangle())

            if isExpanded {
                VStack(alignment: .leading, spacing: 10) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Comment")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(.secondary)
                            .kerning(0.5)
                        TextEditor(text: editingCommentItemId == item.id ? $editingCommentText : .constant(item.itemComment ?? ""))
                            .font(.system(size: 14))
                            .scrollContentBackground(.hidden)
                            .frame(minHeight: 60, maxHeight: 100)
                            .padding(8)
                            .background(Color(.tertiarySystemGroupedBackground))
                            .cornerRadius(8)
                            .onAppear {
                                if isExpanded && editingCommentItemId == item.id {
                                    editingCommentText = item.itemComment ?? ""
                                }
                            }
                            .onChange(of: isExpanded) { _, stillExpanded in
                                if !stillExpanded && editingCommentItemId == item.id {
                                    let text = editingCommentText.trimmingCharacters(in: .whitespacesAndNewlines)
                                    let current = item.itemComment?.trimmingCharacters(in: .whitespacesAndNewlines)
                                    if text != current {
                                        Task { await viewModel.updateChecklistItemComment(item, comment: text.isEmpty ? nil : text) }
                                    }
                                    editingCommentItemId = nil
                                }
                            }
                        Button("Save comment") {
                            let text = editingCommentText.trimmingCharacters(in: .whitespacesAndNewlines)
                            Task { await viewModel.updateChecklistItemComment(item, comment: text.isEmpty ? nil : text) }
                            editingCommentItemId = nil
                        }
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(.blue)
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("Attachments")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(.secondary)
                                .kerning(0.5)
                            Spacer()
                            Button {
                                showDocumentPickerForItem = item
                            } label: {
                                Label("Add file", systemImage: "plus.circle.fill")
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundColor(.blue)
                            }
                        }
                        if attachments.isEmpty {
                            Text("No files attached")
                                .font(.system(size: 13))
                                .foregroundColor(.secondary)
                                .padding(.vertical, 8)
                        } else {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 8) {
                                    ForEach(attachments, id: \.id) { att in
                                        checklistItemAttachmentChip(att, item: item)
                                    }
                                }
                                .padding(.vertical, 4)
                            }
                        }
                    }
                }
                .padding(.leading, 28)
                .padding(.trailing, 8)
                .padding(.bottom, 10)
                .background(Color(.tertiarySystemGroupedBackground).opacity(0.5))
                .cornerRadius(8)
                .padding(.leading, 28)
                .padding(.top, 2)
            }
        }
    }

    private func checklistItemAttachmentChip(_ att: Obj, item: Obj) -> some View {
        HStack(spacing: 6) {
            Image(systemName: fileIcon(for: att.fileType ?? ""))
                .font(.system(size: 12))
                .foregroundColor(.secondary)
            Text(att.fileName ?? att.name)
                .font(.system(size: 12, weight: .medium))
                .lineLimit(1)
                .truncationMode(.middle)
            Button {
                Task {
                    if let url = await viewModel.getSignedChecklistItemAttachmentURL(att) {
                        await MainActor.run { UIApplication.shared.open(url) }
                    }
                }
            } label: {
                Image(systemName: "arrow.down.circle")
                    .font(.system(size: 14))
                    .foregroundColor(.blue)
            }
            Button {
                Task { await viewModel.deleteChecklistItemAttachment(att) }
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 14))
                    .foregroundColor(.secondary)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Color(.systemBackground))
        .cornerRadius(8)
    }

    private func fileIcon(for fileType: String) -> String {
        let t = fileType.lowercased()
        if t.contains("image") { return "photo.fill" }
        if t.contains("pdf") { return "doc.fill" }
        if t.contains("video") { return "video.fill" }
        return "doc.fill"
    }
}

// MARK: - Checklist Import Sheet

struct ChecklistImportSheet: View {
    let task: TaskDetailed
    @ObservedObject var viewModel: TaskDetailViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var rawText = ""
    @State private var isImporting = false
    @State private var didPasteOnAppear = false

    private var parsedLines: [String] {
        Self.parseLines(rawText)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Paste your list below — each line becomes a checklist item.")
                            .font(.system(size: 13))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button {
                            if let clipboard = UIPasteboard.general.string {
                                rawText = clipboard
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
                        .frame(minHeight: 180, maxHeight: 300)
                        .padding(.horizontal, 16)
                }
                .padding(.bottom, 8)

                if !parsedLines.isEmpty {
                    Divider()
                    importPreview
                }

                Spacer(minLength: 0)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Import Checklist")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    if isImporting {
                        ProgressView()
                    } else {
                        Button("Import") {
                            isImporting = true
                            let lines = parsedLines
                            Task {
                                await viewModel.importChecklistItems(lines: lines, to: task)
                                isImporting = false
                                dismiss()
                            }
                        }
                        .fontWeight(.semibold)
                        .disabled(parsedLines.isEmpty)
                    }
                }
            }
            .onAppear {
                if !didPasteOnAppear {
                    didPasteOnAppear = true
                    if let clipboard = UIPasteboard.general.string, !clipboard.isEmpty {
                        rawText = clipboard
                    }
                }
            }
            .interactiveDismissDisabled(isImporting)
        }
        .presentationDetents([.medium, .large])
    }

    private var importPreview: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "checklist")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.green)
                Text("\(parsedLines.count)")
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(.green)
                Text(parsedLines.count == 1 ? "item" : "items")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.green)
                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)

            Divider()

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 2) {
                    ForEach(Array(parsedLines.enumerated()), id: \.offset) { _, line in
                        HStack(spacing: 8) {
                            Image(systemName: "circle")
                                .font(.system(size: 14))
                                .foregroundStyle(Color(.tertiaryLabel))
                            Text(line)
                                .font(.system(size: 14))
                                .lineLimit(1)
                        }
                        .padding(.vertical, 4)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
            }
        }
    }

    /// Parse raw pasted text into clean checklist item strings.
    /// Handles Notes, markdown, numbered lists, bullet points, checkboxes,
    /// blank lines, and section headers.
    static func parseLines(_ text: String) -> [String] {
        text.components(separatedBy: .newlines)
            .map { line in
                var cleaned = line.trimmingCharacters(in: .whitespaces)
                // Markdown checkboxes: "- [ ] text" / "- [x] text"
                if let range = cleaned.range(of: #"^-\s*\[[ xX]\]\s*"#, options: .regularExpression) {
                    cleaned = String(cleaned[range.upperBound...])
                }
                // Unicode checkboxes: ☐ ☑ ✓ ✗ ✔ ✘
                else if let range = cleaned.range(of: #"^[☐☑✓✗✔✘]\s*"#, options: .regularExpression) {
                    cleaned = String(cleaned[range.upperBound...])
                }
                // Bullet points: "- text", "• text", "* text"
                else if let range = cleaned.range(of: #"^[-•*]\s+"#, options: .regularExpression) {
                    cleaned = String(cleaned[range.upperBound...])
                }
                // Numbered lists: "1. text", "1) text"
                else if let range = cleaned.range(of: #"^\d+[.)]\s+"#, options: .regularExpression) {
                    cleaned = String(cleaned[range.upperBound...])
                }
                return cleaned.trimmingCharacters(in: .whitespaces)
            }
            .filter { !$0.isEmpty }
    }
}
