import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct TaskStepsSection: View {
    let task: TaskDetailed
    @ObservedObject var viewModel: TaskDetailViewModel
    let onNavigateToChild: (Obj) -> Void

    @State private var subtasksExpanded = true
    @State private var checklistExpanded = true

    @State private var editingItemId: UUID?
    @State private var editingText = ""
    @State private var itemToDelete: Obj?
    @State private var itemToAssign: Obj?
    @State private var showDocumentPickerForItem: Obj?
    @State private var showImportSheet = false
    @State private var showLocationChecklistPicker = false
    /// Inline comment + attachments (parity with TaskChecklistSection; avoids burying in context menu only).
    @State private var expandedChecklistItemId: UUID?
    @State private var editingChecklistCommentItemId: UUID?
    @State private var editingChecklistCommentText = ""

    @State private var isCreatingSubtask = false
    @State private var editingSubtaskId: UUID?
    @State private var editingSubtaskText = ""
    @FocusState private var editingSubtaskFocused: Bool

    // MARK: - Selection Mode
    @State private var selectionMode = false
    @State private var selectedItems: Set<UUID> = []
    @State private var lastSelectedIndex: Int?
    @State private var showBulkDeleteConfirm = false
    @State private var isBulkOperating = false

    // MARK: - Session
    @ObservedObject private var workSessionStore = TaskWorkSessionStore.shared
    @State private var showStartSession = false
    @State private var showEndSession = false
    /// Presents **End** for another task’s active session so the user can finish it, then start this task.
    @State private var blockingSessionEndSpec: BlockingSessionEndSpec?
    @State private var queueStartAfterBlockingEnd = false

    private var checklistCompleted: Int { viewModel.checklistItems.filter(\.isCompleted).count }
    private var checklistTotal: Int { viewModel.checklistItems.count }
    private var subtaskCompleted: Int { viewModel.childTasks.filter { $0.taskStatus == .completed }.count }
    private var subtaskTotal: Int { viewModel.childTasks.count }
    private var totalCompleted: Int { checklistCompleted + subtaskCompleted }
    private var totalCount: Int { checklistTotal + subtaskTotal }
    private var hasSubtasks: Bool { !viewModel.childTasks.isEmpty }
    private var hasChecklistItems: Bool { !viewModel.checklistItems.isEmpty }
    private var needsGroupHeaders: Bool { hasSubtasks && hasChecklistItems }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            activityHeader

            if task.status != .completed && task.status != .cancelled {
                workTimerBlock
            }

            progressBlock

            if !viewModel.completedSessions.isEmpty {
                sessionStatsRow
            }

            if viewModel.isLoadingChildTasks && !hasSubtasks {
                HStack(spacing: 8) {
                    ProgressView().scaleEffect(0.7)
                    Text("Loading…")
                        .font(.system(size: 12))
                        .foregroundStyle(.tertiary)
                }
                .padding(.vertical, 4)
            }

            VStack(alignment: .leading, spacing: 2) {
                if hasSubtasks {
                    if needsGroupHeaders {
                        groupToggle("Sub-tasks", completed: subtaskCompleted, total: subtaskTotal, isExpanded: $subtasksExpanded)
                    }

                    if !needsGroupHeaders || subtasksExpanded {
                        ForEach(viewModel.childTasks) { child in
                            subtaskRow(child)
                        }
                    }
                }

                if hasChecklistItems {
                    if needsGroupHeaders {
                        groupToggle("Checklist", completed: checklistCompleted, total: checklistTotal, isExpanded: $checklistExpanded)
                            .padding(.top, hasSubtasks ? 6 : 0)
                    }

                    if !needsGroupHeaders || checklistExpanded {
                        ForEach(Array(viewModel.checklistItems.enumerated()), id: \.element.id) { index, item in
                            if selectionMode {
                                checklistSelectionRow(item, index: index)
                            } else {
                                checklistRow(item)
                            }
                        }
                    }
                }
            }

            if selectionMode {
                bulkActionBar
            }
        }
        .animation(.easeInOut(duration: 0.2), value: selectionMode)
        .onAppear {
            workSessionStore.publishFromDisk()
            viewModel.loadSessionState(for: task.id)
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
            workSessionStore.publishFromDisk()
            viewModel.loadSessionState(for: task.id)
        }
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
            Button("Cancel", role: .cancel) { itemToDelete = nil }
        } message: {
            Text("This item will be removed.")
        }
        .confirmationDialog(
            "Delete \(selectedItems.count) items?",
            isPresented: $showBulkDeleteConfirm,
            titleVisibility: .visible
        ) {
            Button("Delete \(selectedItems.count) Items", role: .destructive) {
                performBulkDelete()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This cannot be undone.")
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
        .sheet(isPresented: $showLocationChecklistPicker) {
            LocationChecklistPickerView(
                viewModel: LocationChecklistPickerViewModel(
                    taskId: task.id,
                    projectId: task.projectId,
                    companyId: task.companyId
                )
            ) { items in
                Task {
                    await viewModel.importLocationChecklistItems(items, to: task)
                }
            }
        }
        .fullScreenCover(isPresented: $showEndSession) {
            EndSessionSheet(task: task, viewModel: viewModel, isPresented: $showEndSession)
        }
        .fullScreenCover(isPresented: $showStartSession) {
            StartSessionSheet(task: task, viewModel: viewModel, isPresented: $showStartSession)
        }
        .fullScreenCover(item: $blockingSessionEndSpec) { spec in
            BlockingSessionEndOverlay(
                spec: spec,
                onSuccess: {
                    blockingSessionEndSpec = nil
                    viewModel.loadSessionState(for: task.id)
                    TaskWorkSessionStore.shared.publishFromDisk()
                    if queueStartAfterBlockingEnd {
                        queueStartAfterBlockingEnd = false
                        showStartSession = true
                    }
                },
                onCancel: {
                    blockingSessionEndSpec = nil
                    queueStartAfterBlockingEnd = false
                }
            )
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
    }

    // MARK: - Activity header & progress

    private var activityHeader: some View {
        HStack(spacing: 8) {
            if selectionMode {
                Text("\(selectedItems.count) selected")
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundColor(.blue)
            } else {
                Text("ACTIVITY")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.secondary)
                    .kerning(0.5)
                if totalCount > 0 {
                    Text("·")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.tertiary)
                    Text("\(totalCompleted)/\(totalCount)")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundColor(totalCompleted == totalCount ? .green : .secondary)
                }
            }

            Spacer()

            if selectionMode {
                Button(selectAllTitle) { toggleSelectAll() }
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(.blue)

                Button("Done") { exitSelectionMode() }
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.blue)
            } else {
                if viewModel.canManageTask(task) {
                    Menu {
                        Button {
                            viewModel.requirePhotoOnEnd.toggle()
                            viewModel.saveEndRequirements(for: task.id)
                        } label: {
                            Label(
                                "Require photos on end",
                                systemImage: viewModel.requirePhotoOnEnd ? "checkmark.circle.fill" : "circle"
                            )
                        }
                        Button {
                            viewModel.requireCommentOnEnd.toggle()
                            viewModel.saveEndRequirements(for: task.id)
                        } label: {
                            Label(
                                "Require notes on end",
                                systemImage: viewModel.requireCommentOnEnd ? "checkmark.circle.fill" : "circle"
                            )
                        }
                    } label: {
                        Image(systemName: "gearshape")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(.secondary)
                    }
                }
                if hasChecklistItems {
                    Button {
                        enterSelectionMode(with: nil)
                    } label: {
                        Image(systemName: "checklist")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(.blue)
                    }
                }
                Menu {
                    Button { showImportSheet = true } label: {
                        Label("Paste Text", systemImage: "doc.on.clipboard")
                    }
                    Button { showLocationChecklistPicker = true } label: {
                        Label("From Locations", systemImage: "mappin.and.ellipse")
                    }
                } label: {
                    Image(systemName: "square.and.arrow.down")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.blue)
                }
                addActionButton
            }
        }
    }

    private var progressBlock: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("PROGRESS")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.secondary)
                    .kerning(0.5)
                Spacer()
                Text("\(viewModel.progressPercent)%")
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundColor(viewModel.progressPercent >= 100 ? .green : .primary)
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color(.tertiarySystemGroupedBackground))
                    Capsule()
                        .fill(viewModel.progressPercent >= 100 ? Color.green : Color.blue)
                        .frame(width: max(0, geo.size.width * CGFloat(viewModel.progressPercent) / 100))
                        .animation(.easeInOut(duration: 0.3), value: viewModel.progressPercent)
                }
            }
            .frame(height: 6)
        }
    }

    private var selectAllTitle: String {
        selectedItems.count == viewModel.checklistItems.count ? "Deselect All" : "Select All"
    }

    // MARK: - Selection Helpers

    private func enterSelectionMode(with initialId: UUID?) {
        selectionMode = true
        selectedItems = []
        lastSelectedIndex = nil
        if let id = initialId {
            selectedItems.insert(id)
            lastSelectedIndex = viewModel.checklistItems.firstIndex(where: { $0.id == id })
        }
    }

    private func exitSelectionMode() {
        selectionMode = false
        selectedItems = []
        lastSelectedIndex = nil
    }

    private func toggleSelectAll() {
        if selectedItems.count == viewModel.checklistItems.count {
            selectedItems = []
            lastSelectedIndex = nil
        } else {
            selectedItems = Set(viewModel.checklistItems.map(\.id))
            lastSelectedIndex = nil
        }
    }

    private func tapSelect(item: Obj, index: Int) {
        if selectedItems.contains(item.id) {
            selectedItems.remove(item.id)
        } else {
            selectedItems.insert(item.id)
        }
        lastSelectedIndex = index
    }

    private func rangeSelect(to index: Int) {
        guard let anchor = lastSelectedIndex else {
            lastSelectedIndex = index
            selectedItems.insert(viewModel.checklistItems[index].id)
            return
        }
        let range = anchor <= index ? anchor...index : index...anchor
        for i in range {
            selectedItems.insert(viewModel.checklistItems[i].id)
        }
        lastSelectedIndex = index
    }

    // MARK: - Bulk Actions

    private var bulkActionBar: some View {
        HStack(spacing: 0) {
            bulkButton(icon: "checkmark.circle.fill", label: "Complete", color: .green, disabled: selectedItems.isEmpty) {
                performBulkComplete()
            }
            bulkButton(icon: "arrow.uturn.backward.circle", label: "Undo", color: .orange, disabled: selectedItems.isEmpty) {
                performBulkUncomplete()
            }
            bulkButton(icon: "trash", label: "Delete", color: .red, disabled: selectedItems.isEmpty) {
                showBulkDeleteConfirm = true
            }
        }
        .padding(.vertical, 4)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color(.tertiarySystemGroupedBackground))
        )
        .overlay {
            if isBulkOperating {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .overlay(ProgressView().scaleEffect(0.9))
            }
        }
    }

    private func bulkButton(icon: String, label: String, color: Color, disabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 18, weight: .semibold))
                Text(label)
                    .font(.system(size: 11, weight: .medium))
            }
            .foregroundColor(disabled ? .secondary : color)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(disabled || isBulkOperating)
    }

    private func performBulkDelete() {
        let ids = selectedItems
        isBulkOperating = true
        Task {
            await viewModel.bulkDeleteChecklistItems(ids: ids, taskId: task.id)
            isBulkOperating = false
            exitSelectionMode()
        }
    }

    private func performBulkComplete() {
        let ids = selectedItems
        isBulkOperating = true
        Task {
            await viewModel.bulkCompleteChecklistItems(ids: ids, taskId: task.id)
            isBulkOperating = false
            exitSelectionMode()
        }
    }

    private func performBulkUncomplete() {
        let ids = selectedItems
        isBulkOperating = true
        Task {
            await viewModel.bulkUncompleteChecklistItems(ids: ids, taskId: task.id)
            isBulkOperating = false
            exitSelectionMode()
        }
    }

    // MARK: - Notion-style Group Toggle

    private func groupToggle(_ title: String, completed: Int, total: Int, isExpanded: Binding<Bool>) -> some View {
        Button {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                isExpanded.wrappedValue.toggle()
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(Color(.tertiaryLabel))
                    .rotationEffect(.degrees(isExpanded.wrappedValue ? 90 : 0))

                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.primary)

                if total > 0 {
                    Text("·")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(Color(.tertiaryLabel))
                    Text("\(completed)/\(total)")
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundColor(completed == total ? .green : .secondary)
                }

                Spacer()
            }
            .padding(.vertical, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Subtask Row

    private func subtaskRow(_ child: Obj) -> some View {
        let grandchildCount = viewModel.childTaskCounts[child.id] ?? 0
        let isEditing = editingSubtaskId == child.id
        let canEditParent = viewModel.canEditTask(task)

        return HStack(spacing: 10) {
            Image(systemName: child.taskStatus == .completed ? "checkmark.circle.fill" : "circle")
                .font(.system(size: 18))
                .foregroundStyle(child.taskStatus == .completed ? .green : Color(.tertiaryLabel))

            VStack(alignment: .leading, spacing: 2) {
                if isEditing {
                    TextField("Task title", text: $editingSubtaskText)
                        .font(.system(size: 14, weight: .medium))
                        .textFieldStyle(.plain)
                        .focused($editingSubtaskFocused)
                        .submitLabel(.done)
                        .onSubmit { commitSubtaskRename(child) }
                } else {
                    Text(child.name)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(child.taskStatus == .completed ? .secondary : .primary)
                        .strikethrough(child.taskStatus == .completed)
                        .lineLimit(1)
                }

                if !isEditing {
                    HStack(spacing: 6) {
                        if let loc = child.spatialLabel, !loc.isEmpty {
                            Text(loc)
                                .font(.system(size: 11))
                                .foregroundStyle(.tertiary)
                                .lineLimit(1)
                        }
                        if grandchildCount > 0 {
                            HStack(spacing: 3) {
                                Image(systemName: "list.bullet.indent")
                                    .font(.system(size: 9, weight: .semibold))
                                Text("\(grandchildCount)")
                                    .font(.system(size: 11, weight: .medium, design: .rounded))
                            }
                            .foregroundStyle(.secondary)
                        }
                    }
                }
            }

            Spacer(minLength: 8)

            if isEditing {
                Button { commitSubtaskRename(child) } label: {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 22))
                        .foregroundStyle(.green)
                }
                .buttonStyle(.plain)
                Button {
                    editingSubtaskId = nil
                    editingSubtaskFocused = false
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 20))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            } else {
                priorityDot(child.taskPriority)
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.quaternary)
            }
        }
        .padding(.vertical, 6)
        .contentShape(Rectangle())
        .onTapGesture {
            guard !isEditing else { return }
            onNavigateToChild(child)
        }
        .contextMenu {
            if !isEditing {
                Button { onNavigateToChild(child) } label: { Label("Open", systemImage: "chevron.right") }
                if canEditParent {
                    Button {
                        editingSubtaskId = child.id
                        editingSubtaskText = child.name
                        editingSubtaskFocused = true
                    } label: { Label("Rename", systemImage: "pencil") }
                }
            }
        }
    }

    private func commitSubtaskRename(_ child: Obj) {
        Task {
            await viewModel.renameChildTask(child, newTitle: editingSubtaskText, parent: task)
            editingSubtaskId = nil
            editingSubtaskFocused = false
        }
    }

    // MARK: - Add Action Button

    private var addActionButton: some View {
        Menu {
            Button {
                DispatchQueue.main.async {
                    Task { await viewModel.addChecklistItem(to: task) }
                }
            } label: {
                Label("Checklist", systemImage: "checklist")
            }
            Button {
                DispatchQueue.main.async {
                    createTaskFromMenu()
                }
            } label: {
                Label("Task", systemImage: "square.and.pencil")
            }
            Button {
                DispatchQueue.main.async {
                    showImportSheet = true
                }
            } label: {
                Label("Bulk Import", systemImage: "square.and.arrow.down")
            }
            if task.projectId != nil {
                Button {
                    DispatchQueue.main.async {
                        showLocationChecklistPicker = true
                    }
                } label: {
                    Label("Import from Locations", systemImage: "mappin.and.ellipse")
                }
            }
        } label: {
            Image(systemName: "plus")
                .font(.system(size: 20, weight: .semibold))
                .foregroundColor(.white)
                .frame(width: 44, height: 44)
                .background(Color.blue)
                .clipShape(Circle())
        }
        .buttonStyle(.plain)
    }

    private func createTaskFromMenu() {
        guard !isCreatingSubtask else { return }
        isCreatingSubtask = true
        Task {
            _ = await viewModel.createChildTask(title: "New Task", for: task)
            isCreatingSubtask = false
        }
    }

    // MARK: - Checklist Selection Row

    private func checklistSelectionRow(_ item: Obj, index: Int) -> some View {
        let isSelected = selectedItems.contains(item.id)
        return HStack(spacing: 10) {
            Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                .font(.system(size: 20))
                .foregroundColor(isSelected ? .blue : Color(.tertiaryLabel))

            Text(item.itemText ?? item.name)
                .font(.system(size: 14, weight: .medium))
                .strikethrough(item.isCompleted)
                .foregroundColor(item.isCompleted ? .secondary : .primary)
                .lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)

            if item.isCompleted {
                Image(systemName: "checkmark")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.green)
            }
        }
        .padding(.vertical, 6)
        .padding(.horizontal, 4)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(isSelected ? Color.blue.opacity(0.08) : Color.clear)
        )
        .contentShape(Rectangle())
        .onTapGesture {
            tapSelect(item: item, index: index)
        }
        .onLongPressGesture(minimumDuration: 0.3) {
            let impact = UIImpactFeedbackGenerator(style: .medium)
            impact.impactOccurred()
            rangeSelect(to: index)
        }
    }

    // MARK: - Checklist Row (normal mode)

    private func checklistRow(_ item: Obj) -> some View {
        let isEditing = editingItemId == item.id
        let isExpanded = expandedChecklistItemId == item.id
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
                                        expandedChecklistItemId = item.id
                                        editingChecklistCommentItemId = item.id
                                        editingChecklistCommentText = item.itemComment ?? ""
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

                Menu {
                    Button {
                        itemToAssign = item
                    } label: { Label("Assign to…", systemImage: "person.badge.plus") }
                    Button {
                        DispatchQueue.main.async {
                            expandedChecklistItemId = item.id
                            editingChecklistCommentItemId = item.id
                            editingChecklistCommentText = item.itemComment ?? ""
                        }
                    } label: { Label("Comment", systemImage: "text.bubble") }
                    Button {
                        DispatchQueue.main.async {
                            showDocumentPickerForItem = item
                        }
                    } label: { Label("Attach file…", systemImage: "paperclip") }
                    Button {
                        enterSelectionMode(with: item.id)
                    } label: { Label("Select", systemImage: "checkmark.circle") }
                    Divider()
                    Button(role: .destructive) {
                        itemToDelete = item
                    } label: { Label("Delete", systemImage: "trash") }
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .font(.system(size: 18))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)

                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        if isExpanded {
                            expandedChecklistItemId = nil
                            if editingChecklistCommentItemId == item.id {
                                let text = editingChecklistCommentText.trimmingCharacters(in: .whitespacesAndNewlines)
                                let current = item.itemComment?.trimmingCharacters(in: .whitespacesAndNewlines)
                                if text != current {
                                    Task { await viewModel.updateChecklistItemComment(item, comment: text.isEmpty ? nil : text) }
                                }
                                editingChecklistCommentItemId = nil
                            }
                        } else {
                            expandedChecklistItemId = item.id
                            editingChecklistCommentItemId = item.id
                            editingChecklistCommentText = item.itemComment ?? ""
                        }
                    }
                } label: {
                    Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(isExpanded ? "Collapse details" : "Show comment and attachments")
            }
            .padding(.vertical, 6)
            .contentShape(Rectangle())

            if isExpanded {
                checklistRowExpandedDetails(item: item, attachments: attachments)
            }
        }
    }

    @ViewBuilder
    private func checklistRowExpandedDetails(item: Obj, attachments: [Obj]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Comment")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.secondary)
                    .kerning(0.5)
                TextEditor(text: editingChecklistCommentItemId == item.id ? $editingChecklistCommentText : .constant(item.itemComment ?? ""))
                    .font(.system(size: 14))
                    .scrollContentBackground(.hidden)
                    .frame(minHeight: 60, maxHeight: 100)
                    .padding(8)
                    .background(Color(.tertiarySystemGroupedBackground))
                    .cornerRadius(8)
                    .onAppear {
                        if expandedChecklistItemId == item.id && editingChecklistCommentItemId == item.id {
                            editingChecklistCommentText = item.itemComment ?? ""
                        }
                    }
                Button("Save comment") {
                    let text = editingChecklistCommentText.trimmingCharacters(in: .whitespacesAndNewlines)
                    Task { await viewModel.updateChecklistItemComment(item, comment: text.isEmpty ? nil : text) }
                    editingChecklistCommentItemId = nil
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
                        DispatchQueue.main.async {
                            showDocumentPickerForItem = item
                        }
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
                                checklistItemAttachmentChip(att)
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

    private func checklistItemAttachmentChip(_ att: Obj) -> some View {
        HStack(spacing: 6) {
            Image(systemName: checklistAttachmentFileIcon(for: att.fileType ?? ""))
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

    private func checklistAttachmentFileIcon(for fileType: String) -> String {
        let t = fileType.lowercased()
        if t.contains("image") { return "photo.fill" }
        if t.contains("pdf") { return "doc.fill" }
        if t.contains("video") { return "video.fill" }
        return "doc.fill"
    }

    // MARK: - Helpers

    private func priorityDot(_ priority: FezerTaskPriority) -> some View {
        Circle()
            .fill(dotColor(priority))
            .frame(width: 8, height: 8)
    }

    private func dotColor(_ priority: FezerTaskPriority) -> Color {
        switch priority {
        case .low: return .gray
        case .medium: return .blue
        case .high: return .orange
        case .urgent: return .red
        case .extreme: return .red
        }
    }

    // MARK: - Work Timer

    /// Stop vs Start follows `TaskWorkSessionStore` (same source as orb). `viewModel.activeSessionStart` only updates when `loadSessionState` runs and could lag behind the store after orb / coordinator / disk updates.
    private var localWorkSessionForThisTask: (start: Date, number: Int)? {
        let me = AuthManager.shared.currentUser?.id
        guard workSessionStore.isLocalWorkSessionActive(for: task.id, currentUserId: me),
              let start = workSessionStore.sessionStartedAt else { return nil }
        return (start, workSessionStore.activeSessionNumber)
    }

    @ViewBuilder
    private var workTimerBlock: some View {
        if let session = localWorkSessionForThisTask {
            HStack(alignment: .center, spacing: 12) {
                Circle()
                    .fill(.green)
                    .frame(width: 8, height: 8)
                    .overlay(
                        Circle()
                            .fill(.green.opacity(0.35))
                            .frame(width: 18, height: 18)
                            .modifier(SessionPulse())
                    )

                TimelineView(.periodic(from: .now, by: 1)) { context in
                    Text(formatElapsed(from: session.start, to: context.date))
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                        .monospacedDigit()
                }

                Spacer(minLength: 8)

                Text("Session \(session.number)")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.secondary)

                Button { showEndSession = true } label: {
                    Text("Stop")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 52, height: 52)
                        .background(Color.red, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("End session")
            }
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color.green.opacity(0.04))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(Color.green.opacity(0.12), lineWidth: 1)
                    )
            )
        } else {
            Button {
                if let otherId = workSessionStore.activeTaskId, otherId != task.id {
                    Task {
                        let spec: BlockingSessionEndSpec
                        if let obj = try? await Store.shared.object(id: otherId) {
                            let title = obj.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                                ? "Task" : obj.name
                            let notify: Bool
                            let optionalAttach: Bool
                            if let cb = obj.createdBy, let me = AuthManager.shared.currentUser?.id {
                                notify = cb != me
                                optionalAttach = cb == me
                            } else {
                                notify = false
                                optionalAttach = false
                            }
                            spec = BlockingSessionEndSpec(
                                taskId: otherId,
                                title: title,
                                submissionNotifiesCreator: notify,
                                allowOptionalCompletionAttachments: optionalAttach
                            )
                        } else {
                            spec = BlockingSessionEndSpec(
                                taskId: otherId,
                                title: "Task",
                                submissionNotifiesCreator: false,
                                allowOptionalCompletionAttachments: false
                            )
                        }
                        await MainActor.run {
                            queueStartAfterBlockingEnd = true
                            blockingSessionEndSpec = spec
                        }
                    }
                } else {
                    showStartSession = true
                }
            } label: {
                Label("Start Task", systemImage: "play.fill")
                    .font(.system(size: 15, weight: .semibold))
                    .frame(maxWidth: .infinity)
                    .frame(height: 48)
                    .foregroundColor(.white)
                    .background(Color.blue, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - Session Stats

    private var sessionStatsRow: some View {
        HStack(spacing: 4) {
            Image(systemName: "clock.arrow.circlepath")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(.secondary)
            Text("\(viewModel.completedSessions.count) session\(viewModel.completedSessions.count == 1 ? "" : "s")")
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(.secondary)
            if viewModel.totalTimeLogged > 0 {
                Text("·")
                    .foregroundStyle(.tertiary)
                Text(formatTotalTime(viewModel.totalTimeLogged))
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(.secondary)
                Text("total")
                    .font(.system(size: 13))
                    .foregroundStyle(.tertiary)
            }
        }
    }

    // MARK: - Time Formatting

    private func formatElapsed(from start: Date, to now: Date) -> String {
        let interval = max(0, now.timeIntervalSince(start))
        let h = Int(interval) / 3600
        let m = (Int(interval) % 3600) / 60
        let s = Int(interval) % 60
        if h > 0 { return String(format: "%d:%02d:%02d", h, m, s) }
        return String(format: "%02d:%02d", m, s)
    }

    private func formatTotalTime(_ interval: TimeInterval) -> String {
        let h = Int(interval) / 3600
        let m = (Int(interval) % 3600) / 60
        if h > 0 && m > 0 { return "\(h)h \(m)m" }
        if h > 0 { return "\(h)h" }
        return "\(m)m"
    }
}

// MARK: - Another task blocking session (end first, then start)

private struct BlockingSessionEndSpec: Identifiable, Hashable {
    let taskId: UUID
    let title: String
    let submissionNotifiesCreator: Bool
    let allowOptionalCompletionAttachments: Bool
    var id: UUID { taskId }
}

private struct BlockingSessionEndOverlay: View {
    let spec: BlockingSessionEndSpec
    let onSuccess: () -> Void
    let onCancel: () -> Void

    @State private var overlayPresented = true
    @State private var workDone = ""
    @State private var challenges = ""
    @State private var markTaskComplete = false
    @State private var selectedPhotos: [UIImage] = []
    @State private var selectedDocuments: [WorkSessionEndDocument] = []
    @State private var isSubmitting = false
    @State private var didSubmit = false

    var body: some View {
        TaskSessionEndOverlay(
            isPresented: $overlayPresented,
            taskTitle: spec.title,
            workDone: $workDone,
            challenges: $challenges,
            markTaskComplete: $markTaskComplete,
            selectedPhotos: $selectedPhotos,
            selectedDocuments: $selectedDocuments,
            isSubmitting: $isSubmitting,
            requirePhotoOnEnd: false,
            submissionNotifiesCreator: spec.submissionNotifiesCreator,
            allowOptionalCompletionAttachments: spec.allowOptionalCompletionAttachments,
            onEnd: { Task { await endSession() } }
        )
        .onAppear {
            workDone = ""
            challenges = ""
            markTaskComplete = false
            selectedPhotos = []
            selectedDocuments = []
            isSubmitting = false
            didSubmit = false
            overlayPresented = true
        }
        .onChange(of: overlayPresented) { _, open in
            if !open && !didSubmit { onCancel() }
        }
    }

    private func endSession() async {
        isSubmitting = true
        let photos = selectedPhotos
        let documents = selectedDocuments
        let done = workDone
        let ch = challenges
        let complete = markTaskComplete
        do {
            try await WorkSessionCoordinator.endSession(
                taskId: spec.taskId,
                workDone: done,
                challenges: ch,
                markTaskComplete: complete,
                photos: photos,
                documents: documents
            )
            await MainActor.run {
                didSubmit = true
                isSubmitting = false
                onSuccess()
            }
        } catch {
            await MainActor.run { isSubmitting = false }
        }
    }
}

// MARK: - Pulse Animation

private struct SessionPulse: ViewModifier {
    @State private var animate = false
    func body(content: Content) -> some View {
        content
            .scaleEffect(animate ? 1.6 : 1)
            .opacity(animate ? 0 : 0.6)
            .animation(.easeOut(duration: 1.5).repeatForever(autoreverses: false), value: animate)
            .onAppear { animate = true }
    }
}

