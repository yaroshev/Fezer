import SwiftUI
import UIKit

/// Gallery-style swipe through inspections for multiple tools. Per-tool templates, persistent drafts, Save / Submit this / Submit all.
struct BulkInspectionGallerySheet: View {
    let tools: [Tool]
    var onDone: () -> Void

    @State private var items: [GalleryItem] = []
    @State private var currentIndex = 0
    @State private var isLoading = true
    @State private var errorMessage: String?
    @State private var isSubmitting = false
    @State private var isSavingDraft = false
    @State private var submitProgress = (current: 0, total: 0)
    @State private var showPhotoSourceDialog = false
    @State private var showPhotoPicker = false
    @State private var imagePickerSourceType: UIImagePickerController.SourceType = .photoLibrary

    @Environment(\.dismiss) private var dismiss

    private struct GalleryItem: Identifiable {
        let tool: Tool
        let template: ToolInspectionTemplate
        var state: [String: InspectionFieldValue]
        var photos: [UIImage]
        var nextInspectionDue: Date
        var enableReminder: Bool
        var id: UUID { tool.id }
    }

    var body: some View {
        Group {
                if isLoading {
                    ProgressView("Loading…")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if items.isEmpty {
                    ContentUnavailableView("No Tools", systemImage: "wrench.and.screwdriver", description: Text("No tools to inspect."))
                } else {
                    TabView(selection: $currentIndex) {
                        ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                            inspectionPage(for: item, index: index)
                                .tag(index)
                        }
                    }
                    .tabViewStyle(.page(indexDisplayMode: .automatic))
                    .indexViewStyle(.page(backgroundDisplayMode: .always))
                }
            }
            .background(Color(.systemGroupedBackground))
            .safeAreaInset(edge: .bottom) {
                if !items.isEmpty { actionBar }
            }
            .navigationTitle("Inspect \(items.count) Tools")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") {
                        onDone()
                        dismiss()
                    }
                }
            }
            .onDisappear { onDone() }
            .alert("Error", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
                Button("OK", role: .cancel) { errorMessage = nil }
            } message: {
                Text(errorMessage ?? "Unknown error")
            }
            .confirmationDialog("Add Photos", isPresented: $showPhotoSourceDialog, titleVisibility: .hidden) {
                Button("Photo Library") {
                    imagePickerSourceType = .photoLibrary
                    showPhotoPicker = true
                }
                if UIImagePickerController.isSourceTypeAvailable(.camera) {
                    Button("Camera") {
                        imagePickerSourceType = .camera
                        showPhotoPicker = true
                    }
                }
                Button("Cancel", role: .cancel) {}
            }
            .sheet(isPresented: $showPhotoPicker) {
                MultiImagePicker(sourceType: imagePickerSourceType) { images in
                    if currentIndex < items.count {
                        items[currentIndex].photos.append(contentsOf: images)
                    }
                    showPhotoPicker = false
                }
            }
            .task { await loadTemplates() }
    }

    @ViewBuilder
    private func inspectionPage(for item: GalleryItem, index: Int) -> some View {
        let binding = bindingForIndex(index)
        ScrollView {
            VStack(spacing: 24) {
                toolHeader(tool: item.tool, index: index)
                InspectionFormContent(
                    template: item.template,
                    state: binding.state,
                    photos: binding.photos,
                    nextInspectionDue: binding.nextInspectionDue,
                    enableReminder: binding.enableReminder,
                    showPhotoSourceDialog: $showPhotoSourceDialog
                )
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)
            .padding(.bottom, 100)
        }
    }

    private func toolHeader(tool: Tool, index: Int) -> some View {
        HStack(spacing: 14) {
            ToolAvatarView(tool: tool, size: 52)
            VStack(alignment: .leading, spacing: 4) {
                Text(tool.name)
                    .font(.headline)
                    .fontWeight(.semibold)
                Text("\(index + 1) of \(items.count)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        )
    }

    private func bindingForIndex(_ index: Int) -> (
        state: Binding<[String: InspectionFieldValue]>,
        photos: Binding<[UIImage]>,
        nextInspectionDue: Binding<Date>,
        enableReminder: Binding<Bool>
    ) {
        (
            state: Binding(
                get: { items.indices.contains(index) ? items[index].state : [:] },
                set: { val in
                    guard index < items.count else { return }
                    var copy = items[index]
                    copy.state = val
                    items[index] = copy
                }
            ),
            photos: Binding(
                get: { items.indices.contains(index) ? items[index].photos : [] },
                set: { val in
                    guard index < items.count else { return }
                    var copy = items[index]
                    copy.photos = val
                    items[index] = copy
                }
            ),
            nextInspectionDue: Binding(
                get: { items.indices.contains(index) ? items[index].nextInspectionDue : Date() },
                set: { val in
                    guard index < items.count else { return }
                    var copy = items[index]
                    copy.nextInspectionDue = val
                    items[index] = copy
                }
            ),
            enableReminder: Binding(
                get: { items.indices.contains(index) ? items[index].enableReminder : true },
                set: { val in
                    guard index < items.count else { return }
                    var copy = items[index]
                    copy.enableReminder = val
                    items[index] = copy
                }
            )
        )
    }

    private var actionBar: some View {
        VStack(spacing: 0) {
            Divider()
            if isSubmitting {
                ProgressView(value: Double(submitProgress.current), total: Double(max(submitProgress.total, 1)))
                    .tint(.accentColor)
                Text("Submitting \(submitProgress.current) of \(submitProgress.total)…")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            HStack(spacing: 12) {
                Button {
                    saveCurrentDraft()
                } label: {
                    Group {
                        if isSavingDraft {
                            ProgressView().controlSize(.small).tint(.primary)
                        } else {
                            Text("Save")
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                }
                .buttonStyle(.bordered)
                .disabled(isSavingDraft || isSubmitting)

                Button {
                    Task { await submitCurrent() }
                } label: {
                    Group {
                        if isSubmitting && submitProgress.total == 1 {
                            ProgressView().tint(.white)
                        } else {
                            Text("Submit this")
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                }
                .buttonStyle(.borderedProminent)
                .disabled(!isCurrentValid || isSubmitting)

                if items.count > 1 {
                    Button {
                        Task { await submitAll() }
                    } label: {
                        Text("Submit all")
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(!hasAnyValid || isSubmitting)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 8)
        }
        .background(.ultraThinMaterial)
    }

    private var isCurrentValid: Bool {
        guard currentIndex < items.count else { return false }
        return isValid(items[currentIndex])
    }

    private var hasAnyValid: Bool {
        items.contains { isValid($0) }
    }

    private func isValid(_ item: GalleryItem) -> Bool {
        for f in item.template.fields where f.required {
            switch f.type {
            case .text, .dropdown:
                if (item.state[f.id.uuidString]?.asText ?? "").trimmingCharacters(in: .whitespaces).isEmpty {
                    return false
                }
            case .number:
                if item.state[f.id.uuidString]?.asNumber == nil { return false }
            case .photo:
                break
            }
        }
        return true
    }

    private func saveCurrentDraft() {
        guard currentIndex < items.count else { return }
        isSavingDraft = true
        defer { isSavingDraft = false }
        let item = items[currentIndex]
        let photoData = item.photos.compactMap { $0.jpegData(compressionQuality: 0.85) }
        let draft = InspectionDraft(
            toolId: item.tool.id,
            toolName: item.tool.name,
            templateId: item.template.id,
            state: item.state,
            photoData: photoData,
            nextInspectionDue: item.nextInspectionDue,
            enableReminder: item.enableReminder
        )
        InspectionDraftStore.shared.save(draft)
    }

    private func loadTemplates() async {
        isLoading = true
        defer { isLoading = false }
        let service = ToolInspectionService.shared
        let draftStore = InspectionDraftStore.shared
        var loaded: [GalleryItem] = []
        for tool in tools {
            do {
                let template = try await service.fetchOrCreateDefaultTemplate(forTool: tool.id, toolName: tool.name)
                let draft = draftStore.draft(for: tool.id)
                let defaultDue = Calendar.current.date(byAdding: .day, value: template.defaultReminderDays, to: Date()) ?? Date()
                loaded.append(GalleryItem(
                    tool: tool,
                    template: template,
                    state: draft?.state ?? [:],
                    photos: (draft?.photoData).flatMap { $0.compactMap { UIImage(data: $0) } } ?? [],
                    nextInspectionDue: draft?.nextInspectionDue ?? defaultDue,
                    enableReminder: draft?.enableReminder ?? true
                ))
            } catch {
                await MainActor.run { errorMessage = "Failed to load: \(error.localizedDescription)" }
                return
            }
        }
        await MainActor.run { items = loaded }
    }

    private func submitCurrent() async {
        guard currentIndex < items.count else { return }
        let item = items[currentIndex]
        guard isValid(item) else { return }
        isSubmitting = true
        submitProgress = (1, 1)
        defer { isSubmitting = false }
        do {
            try await submitOne(item)
            InspectionDraftStore.shared.remove(toolId: item.tool.id)
            await MainActor.run {
                items.removeAll { $0.tool.id == item.tool.id }
                if items.isEmpty {
                    NotificationCenter.default.post(name: NotificationNames.toolsInventoryChanged, object: nil)
                    onDone()
                    dismiss()
                } else {
                    currentIndex = min(currentIndex, items.count - 1)
                }
            }
        } catch {
            await MainActor.run { errorMessage = error.localizedDescription }
        }
    }

    private func submitAll() async {
        let toSubmit = items.filter { isValid($0) }
        guard !toSubmit.isEmpty else { return }
        isSubmitting = true
        submitProgress = (0, toSubmit.count)
        defer { isSubmitting = false }
        do {
            for (i, item) in toSubmit.enumerated() {
                try await submitOne(item)
                InspectionDraftStore.shared.remove(toolId: item.tool.id)
                await MainActor.run {
                    submitProgress = (i + 1, toSubmit.count)
                    items.removeAll { $0.tool.id == item.tool.id }
                }
            }
            await MainActor.run {
                currentIndex = min(currentIndex, items.count - 1)
                NotificationCenter.default.post(name: NotificationNames.toolsInventoryChanged, object: nil)
                onDone()
                dismiss()
            }
        } catch {
            await MainActor.run { errorMessage = error.localizedDescription }
        }
    }

    private func submitOne(_ item: GalleryItem) async throws {
        guard let userId = await MainActor.run(body: { AuthManager.shared.currentUser?.id }) else {
            throw NSError(domain: "BulkInspection", code: -1, userInfo: [NSLocalizedDescriptionKey: "You must be signed in"])
        }
        var photoUrls: [String] = []
        for (i, img) in item.photos.enumerated() {
            let url = try await ToolInspectionService.shared.uploadInspectionPhoto(toolId: item.tool.id, image: img, index: i)
            photoUrls.append(url)
        }
        let inspection = ToolInspection(
            toolId: item.tool.id,
            templateId: item.template.id,
            performedBy: userId,
            state: item.state,
            photoUrls: photoUrls,
            nextInspectionDue: item.enableReminder ? item.nextInspectionDue : nil
        )
        let created = try await ToolInspectionService.shared.submitInspection(inspection)
        if item.enableReminder {
            let due = created.nextInspectionDue ?? item.nextInspectionDue
            _ = await InspectionReminderService.shared.scheduleReminder(
                inspectionId: created.id,
                toolId: item.tool.id,
                toolName: item.tool.name,
                dueDate: due
            )
        }
    }
}

// MARK: - Inspection Form Content (shared form body)

struct InspectionFormContent: View {
    let template: ToolInspectionTemplate
    @Binding var state: [String: InspectionFieldValue]
    @Binding var photos: [UIImage]
    @Binding var nextInspectionDue: Date
    @Binding var enableReminder: Bool
    @Binding var showPhotoSourceDialog: Bool

    private var conditionField: InspectionFieldDefinition? {
        template.fields.first { $0.type == .dropdown && $0.label.localizedCaseInsensitiveContains("condition") }
    }
    private var notesField: InspectionFieldDefinition? {
        template.fields.first { field in
            field.type == .text && (
                field.label.localizedCaseInsensitiveContains("note") ||
                field.label.localizedCaseInsensitiveContains("comment") ||
                field.label.localizedCaseInsensitiveContains("observation")
            )
        }
    }
    private var additionalFields: [InspectionFieldDefinition] {
        template.fields.filter { field in
            field.id != conditionField?.id && field.id != notesField?.id && field.type != .photo
        }
    }
    private var selectedCondition: String? {
        guard let field = conditionField else { return nil }
        return state[field.id.uuidString]?.asText
    }

    var body: some View {
        VStack(spacing: 24) {
            if let field = conditionField, let options = field.options, !options.isEmpty {
                conditionSection(field: field, options: options)
            }
            if let field = notesField {
                notesSection(field: field)
            }
            photosSection
            if !additionalFields.isEmpty {
                customFieldsSection
            }
            reminderSection
        }
    }

    private func conditionSection(field: InspectionFieldDefinition, options: [String]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("How's this tool?").font(.headline)
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                ForEach(options, id: \.self) { option in
                    conditionCard(option: option, field: field)
                }
            }
        }
    }

    private func conditionCard(option: String, field: InspectionFieldDefinition) -> some View {
        let isSelected = selectedCondition == option
        let style = conditionStyle(for: option)
        return Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            withAnimation(.snappy(duration: 0.2)) {
                state[field.id.uuidString] = .text(option)
            }
        } label: {
            VStack(spacing: 8) {
                Image(systemName: style.icon)
                    .font(.system(size: 26, weight: .semibold))
                Text(option)
                    .font(.subheadline.weight(.medium))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 20)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(isSelected ? style.color.opacity(0.15) : Color(.secondarySystemGroupedBackground))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(isSelected ? style.color : Color(.separator).opacity(0.3), lineWidth: isSelected ? 2.5 : 0.5)
            )
            .foregroundStyle(isSelected ? style.color : Color.secondary)
        }
        .buttonStyle(.plain)
    }

    private func conditionStyle(for option: String) -> (icon: String, color: Color) {
        switch option.lowercased() {
        case "good", "excellent", "great": return ("checkmark.circle.fill", .green)
        case "fair", "acceptable", "ok", "okay": return ("exclamationmark.triangle.fill", .orange)
        case "poor", "bad", "damaged": return ("xmark.circle.fill", .red)
        case "needs repair", "repair", "broken": return ("wrench.and.screwdriver", .purple)
        default: return ("circle.fill", .blue)
        }
    }

    private func notesSection(field: InspectionFieldDefinition) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Notes").font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
            TextField("Any observations…", text: Binding(
                get: { state[field.id.uuidString]?.asText ?? "" },
                set: { state[field.id.uuidString] = .text($0) }
            ), axis: .vertical)
            .lineLimit(3...6)
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color(.secondarySystemGroupedBackground)))
        }
    }

    private var photosSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Photos").font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    Button { showPhotoSourceDialog = true } label: {
                        VStack(spacing: 6) {
                            Image(systemName: "camera.fill").font(.title2)
                            Text("Add").font(.caption2.weight(.medium))
                        }
                        .foregroundStyle(.blue)
                        .frame(width: 80, height: 80)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.blue.opacity(0.08)))
                        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Color.blue.opacity(0.25), style: StrokeStyle(lineWidth: 1.5, dash: [6])))
                    }
                    .buttonStyle(.plain)
                    ForEach(photos.indices, id: \.self) { i in
                        Image(uiImage: photos[i])
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .frame(width: 80, height: 80)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .overlay(alignment: .topTrailing) {
                                Button {
                                    photos.remove(at: i)
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .font(.body)
                                        .foregroundStyle(.white)
                                        .shadow(radius: 2)
                                }
                                .padding(4)
                            }
                    }
                }
            }
        }
    }

    private var customFieldsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Additional Details").font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
            VStack(spacing: 0) {
                ForEach(Array(additionalFields.enumerated()), id: \.element.id) { index, field in
                    if index > 0 { Divider().padding(.leading, 16) }
                    fieldInput(field)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                }
            }
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color(.secondarySystemGroupedBackground)))
        }
    }

    @ViewBuilder
    private func fieldInput(_ field: InspectionFieldDefinition) -> some View {
        switch field.type {
        case .text:
            VStack(alignment: .leading, spacing: 4) {
                Text(field.label).font(.caption).foregroundStyle(.secondary)
                TextField(field.label, text: Binding(
                    get: { state[field.id.uuidString]?.asText ?? "" },
                    set: { state[field.id.uuidString] = .text($0) }
                ))
                .textInputAutocapitalization(.sentences)
            }
        case .number:
            VStack(alignment: .leading, spacing: 4) {
                Text(field.label).font(.caption).foregroundStyle(.secondary)
                TextField(field.label, text: Binding(
                    get: {
                        guard let n = state[field.id.uuidString]?.asNumber else { return "" }
                        return n.truncatingRemainder(dividingBy: 1) == 0 ? "\(Int(n))" : "\(n)"
                    },
                    set: {
                        if let d = Double($0) { state[field.id.uuidString] = .number(d) }
                        else if $0.isEmpty { state.removeValue(forKey: field.id.uuidString) }
                    }
                ))
                .keyboardType(.decimalPad)
            }
        case .dropdown:
            if let opts = field.options, !opts.isEmpty {
                Picker(field.label, selection: Binding(
                    get: { state[field.id.uuidString]?.asText ?? "" },
                    set: { state[field.id.uuidString] = .text($0) }
                )) {
                    Text("Select…").tag("")
                    ForEach(opts, id: \.self) { opt in Text(opt).tag(opt) }
                }
            } else {
                VStack(alignment: .leading, spacing: 4) {
                    Text(field.label).font(.caption).foregroundStyle(.secondary)
                    TextField(field.label, text: Binding(
                        get: { state[field.id.uuidString]?.asText ?? "" },
                        set: { state[field.id.uuidString] = .text($0) }
                    ))
                }
            }
        case .photo:
            EmptyView()
        }
    }

    private var reminderSection: some View {
        VStack(spacing: 0) {
            HStack {
                Label("Remind me", systemImage: "bell.fill").font(.subheadline)
                Spacer()
                Toggle("", isOn: $enableReminder).labelsHidden()
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            if enableReminder {
                Divider().padding(.leading, 16)
                DatePicker("Next inspection", selection: $nextInspectionDue, in: Date()..., displayedComponents: .date)
                    .datePickerStyle(.compact)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
            }
        }
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color(.secondarySystemGroupedBackground)))
    }
}
