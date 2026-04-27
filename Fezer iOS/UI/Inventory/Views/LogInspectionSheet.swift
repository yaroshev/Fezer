import SwiftUI
import UIKit

struct LogInspectionSheet: View {
    let tool: Tool
    let template: ToolInspectionTemplate
    var initialDraft: InspectionDraft?
    var showToolHeader = true
    var onSubmitted: () -> Void
    var onDismiss: () -> Void

    @State private var state: [String: InspectionFieldValue] = [:]
    @State private var photos: [UIImage] = []
    @State private var showPhotoSourceDialog = false
    @State private var showPhotoPicker = false
    @State private var imagePickerSourceType: UIImagePickerController.SourceType = .photoLibrary
    @State private var nextInspectionDue: Date
    @State private var enableReminder = true
    @State private var isSubmitting = false
    @State private var isSavingDraft = false
    @State private var didSubmit = false
    @State private var errorMessage: String?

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

    init(
        tool: Tool,
        template: ToolInspectionTemplate,
        initialDraft: InspectionDraft? = nil,
        showToolHeader: Bool = false,
        onSubmitted: @escaping () -> Void,
        onDismiss: @escaping () -> Void
    ) {
        self.tool = tool
        self.template = template
        self.initialDraft = initialDraft
        self.showToolHeader = showToolHeader
        self.onSubmitted = onSubmitted
        self.onDismiss = onDismiss
        let defaultDue = Calendar.current.date(byAdding: .day, value: template.defaultReminderDays, to: Date()) ?? Date()
        let due = initialDraft?.nextInspectionDue ?? defaultDue
        _nextInspectionDue = State(initialValue: due)
    }

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
                VStack(spacing: 24) {
                    if showToolHeader {
                        toolHeader
                    }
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
                .padding(.horizontal, 16)
                .padding(.top, 16)
                .padding(.bottom, 100)
            }
            .background(Color(.systemGroupedBackground))
            .safeAreaInset(edge: .bottom) {
                submitBar
            }
            .navigationTitle(tool.name)
            .navigationBarTitleDisplayMode(.inline)
            .alert("Error", isPresented: Binding<Bool>(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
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
                    photos.append(contentsOf: images)
                    showPhotoPicker = false
                }
            }
            .onAppear { loadInitialDraftIfNeeded() }
            .onDisappear { if !didSubmit { onDismiss() } }
    }

    // MARK: - Tool Header

    private var toolHeader: some View {
        HStack(spacing: 14) {
            ToolAvatarView(tool: tool, size: 52)
            VStack(alignment: .leading, spacing: 4) {
                Text(tool.name)
                    .font(.headline)
                    .fontWeight(.semibold)
                Text("Inspection")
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

    // MARK: - Condition Picker

    private func conditionSection(field: InspectionFieldDefinition, options: [String]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("How's this tool?")
                .font(.headline)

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
        let icon: String = style.icon
        let color: Color = style.color

        return Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            withAnimation(.snappy(duration: 0.2)) {
                state[field.id.uuidString] = .text(option)
            }
        } label: {
            VStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 26, weight: .semibold))
                Text(option)
                    .font(.subheadline.weight(.medium))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 20)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(isSelected ? color.opacity(0.15) : Color(.secondarySystemGroupedBackground))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(isSelected ? color : Color(.separator).opacity(0.3), lineWidth: isSelected ? 2.5 : 0.5)
            )
            .foregroundStyle(isSelected ? color : Color.secondary)
        }
        .buttonStyle(.plain)
    }

    private func conditionStyle(for option: String) -> (icon: String, color: Color) {
        switch option.lowercased() {
        case "good", "excellent", "great":
            return ("checkmark.circle.fill", .green)
        case "fair", "acceptable", "ok", "okay":
            return ("exclamationmark.triangle.fill", .orange)
        case "poor", "bad", "damaged":
            return ("xmark.circle.fill", .red)
        case "needs repair", "repair", "broken":
            return ("wrench.and.screwdriver", .purple)
        default:
            return ("circle.fill", .blue)
        }
    }

    // MARK: - Notes

    private func notesSection(field: InspectionFieldDefinition) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Notes")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)

            TextField("Any observations…", text: Binding<String>(
                get: { state[field.id.uuidString]?.asText ?? "" },
                set: { state[field.id.uuidString] = .text($0) }
            ), axis: .vertical)
            .lineLimit(3...6)
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color(.secondarySystemGroupedBackground))
            )
        }
    }

    // MARK: - Photos

    private var photosSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Photos")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    addPhotoButton

                    ForEach(photos.indices, id: \.self) { i in
                        photoThumbnail(at: i)
                    }
                }
            }
        }
    }

    private var addPhotoButton: some View {
        Button { showPhotoSourceDialog = true } label: {
            VStack(spacing: 6) {
                Image(systemName: "camera.fill")
                    .font(.title2)
                Text("Add")
                    .font(.caption2.weight(.medium))
            }
            .foregroundStyle(.blue)
            .frame(width: 80, height: 80)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color.blue.opacity(0.08))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(Color.blue.opacity(0.25), style: StrokeStyle(lineWidth: 1.5, dash: [6]))
            )
        }
        .buttonStyle(.plain)
    }

    private func photoThumbnail(at index: Int) -> some View {
        Image(uiImage: photos[index])
            .resizable()
            .aspectRatio(contentMode: .fill)
            .frame(width: 80, height: 80)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(alignment: .topTrailing) {
                Button {
                    let idx = index
                    withAnimation { _ = photos.remove(at: idx) }
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.body)
                        .foregroundStyle(.white)
                        .shadow(radius: 2)
                }
                .padding(4)
            }
    }

    // MARK: - Custom Fields

    private var customFieldsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Additional Details")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)

            VStack(spacing: 0) {
                ForEach(Array(additionalFields.enumerated()), id: \.element.id) { index, field in
                    if index > 0 {
                        Divider().padding(.leading, 16)
                    }
                    fieldInput(field)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                }
            }
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color(.secondarySystemGroupedBackground))
            )
        }
    }

    @ViewBuilder
    private func fieldInput(_ field: InspectionFieldDefinition) -> some View {
        switch field.type {
        case .text:
            VStack(alignment: .leading, spacing: 4) {
                Text(field.label)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                TextField(field.label, text: Binding<String>(
                    get: { state[field.id.uuidString]?.asText ?? "" },
                    set: { state[field.id.uuidString] = .text($0) }
                ))
                .textInputAutocapitalization(.sentences)
            }
        case .number:
            VStack(alignment: .leading, spacing: 4) {
                Text(field.label)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                TextField(field.label, text: Binding<String>(
                    get: {
                        guard let n = state[field.id.uuidString]?.asNumber else { return "" }
                        return n.truncatingRemainder(dividingBy: 1) == 0 ? "\(Int(n))" : "\(n)"
                    },
                    set: {
                        if let d = Double($0) {
                            state[field.id.uuidString] = .number(d)
                        } else if $0.isEmpty {
                            state.removeValue(forKey: field.id.uuidString)
                        }
                    }
                ))
                .keyboardType(.decimalPad)
            }
        case .dropdown:
            if let opts = field.options, !opts.isEmpty {
                Picker(field.label, selection: Binding<String>(
                    get: { state[field.id.uuidString]?.asText ?? "" },
                    set: { state[field.id.uuidString] = .text($0) }
                )) {
                    Text("Select…").tag("")
                    ForEach(opts, id: \.self) { opt in
                        Text(opt).tag(opt)
                    }
                }
            } else {
                VStack(alignment: .leading, spacing: 4) {
                    Text(field.label)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    TextField(field.label, text: Binding<String>(
                        get: { state[field.id.uuidString]?.asText ?? "" },
                        set: { state[field.id.uuidString] = .text($0) }
                    ))
                }
            }
        case .photo:
            EmptyView()
        }
    }

    // MARK: - Reminder

    private var reminderSection: some View {
        VStack(spacing: 0) {
            HStack {
                Label("Remind me", systemImage: "bell.fill")
                    .font(.subheadline)
                Spacer()
                Toggle("", isOn: $enableReminder)
                    .labelsHidden()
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
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        )
    }

    // MARK: - Submit Bar

    private var submitBar: some View {
        VStack(spacing: 0) {
            Divider()
            HStack(spacing: 12) {
                Button {
                    saveDraft()
                } label: {
                    Group {
                        if isSavingDraft {
                            ProgressView()
                                .controlSize(.small)
                                .tint(.primary)
                        } else {
                            Text("Save")
                                .font(.body.weight(.medium))
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                }
                .buttonStyle(.bordered)
                .disabled(isSavingDraft)

                Button {
                    Task { await submit() }
                } label: {
                    Group {
                        if isSubmitting {
                            ProgressView()
                                .tint(.white)
                        } else {
                            Text("Submit")
                                .font(.body.weight(.semibold))
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                }
                .buttonStyle(.borderedProminent)
                .disabled(isSubmitting || !isValid)
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 8)
        }
        .background(.ultraThinMaterial)
    }

    // MARK: - Validation

    private var isValid: Bool {
        for f in template.fields where f.required {
            switch f.type {
            case .text, .dropdown:
                if (state[f.id.uuidString]?.asText ?? "").trimmingCharacters(in: .whitespaces).isEmpty {
                    return false
                }
            case .number:
                if state[f.id.uuidString]?.asNumber == nil {
                    return false
                }
            case .photo:
                break
            }
        }
        return true
    }

    // MARK: - Draft

    private func loadInitialDraftIfNeeded() {
        guard let draft = initialDraft ?? InspectionDraftStore.shared.draft(for: tool.id) else { return }
        state = draft.state
        nextInspectionDue = draft.nextInspectionDue
        enableReminder = draft.enableReminder
        photos = draft.photoData.compactMap { UIImage(data: $0) }
    }

    private func saveDraft() {
        isSavingDraft = true
        defer { isSavingDraft = false }
        let photoData = photos.compactMap { $0.jpegData(compressionQuality: 0.85) }
        let draft = InspectionDraft(
            toolId: tool.id,
            toolName: tool.name,
            templateId: template.id,
            state: state,
            photoData: photoData,
            nextInspectionDue: nextInspectionDue,
            enableReminder: enableReminder
        )
        InspectionDraftStore.shared.save(draft)
    }

    // MARK: - Submit

    private func submit() async {
        guard let userId = await MainActor.run(body: { AuthManager.shared.currentUser?.id }) else {
            errorMessage = "You must be signed in"
            return
        }
        isSubmitting = true
        defer { isSubmitting = false }
        do {
            var photoUrls: [String] = []
            for (i, img) in photos.enumerated() {
                let url = try await ToolInspectionService.shared.uploadInspectionPhoto(toolId: tool.id, image: img, index: i)
                photoUrls.append(url)
            }
            let inspection = ToolInspection(
                toolId: tool.id,
                templateId: template.id,
                performedBy: userId,
                state: state,
                photoUrls: photoUrls,
                nextInspectionDue: enableReminder ? nextInspectionDue : nil
            )
            let created = try await ToolInspectionService.shared.submitInspection(inspection)
            if enableReminder {
                let due = created.nextInspectionDue ?? nextInspectionDue
                _ = await InspectionReminderService.shared.scheduleReminder(
                    inspectionId: created.id,
                    toolId: tool.id,
                    toolName: tool.name,
                    dueDate: due
                )
            }
            InspectionDraftStore.shared.remove(toolId: tool.id)
            didSubmit = true
            onSubmitted()
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
