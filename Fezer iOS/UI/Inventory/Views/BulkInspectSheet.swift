import SwiftUI
import UIKit

struct BulkInspectSheet: View {
    let selectedIds: Set<UUID>
    let tools: [Tool]
    var onDone: () -> Void

    private static let conditionOptions = ["Good", "Fair", "Poor", "Needs Repair"]

    @State private var selectedCondition: String?
    @State private var notes = ""
    @State private var photos: [UIImage] = []
    @State private var enableReminder = false
    @State private var nextInspectionDue = Calendar.current.date(byAdding: .day, value: 30, to: Date()) ?? Date()

    @State private var isSubmitting = false
    @State private var progressCurrent = 0
    @State private var progressTotal = 0
    @State private var errorMessage: String?

    @State private var showPhotoSourceDialog = false
    @State private var showPhotoPicker = false
    @State private var imagePickerSourceType: UIImagePickerController.SourceType = .photoLibrary

    @Environment(\.dismiss) private var dismiss

    private var selectedTools: [Tool] {
        tools.filter { selectedIds.contains($0.id) }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    conditionSection
                    notesSection
                    photosSection
                    reminderSection
                }
                .padding(.horizontal, 16)
                .padding(.top, 16)
                .padding(.bottom, 100)
            }
            .background(Color(.systemGroupedBackground))
            .safeAreaInset(edge: .bottom) { submitBar }
            .navigationTitle("Inspect \(selectedIds.count) Tools")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .alert("Error", isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) { errorMessage = nil }
            } message: {
                Text(errorMessage ?? "")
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
        }
    }

    // MARK: - Condition

    private var conditionSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Condition")
                .font(.headline)
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                ForEach(Self.conditionOptions, id: \.self) { option in
                    conditionCard(option)
                }
            }
        }
    }

    private func conditionCard(_ option: String) -> some View {
        let isSelected = selectedCondition == option
        let style = conditionStyle(for: option)
        return Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            withAnimation(.snappy(duration: 0.2)) {
                selectedCondition = option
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
        case "good": return ("checkmark.circle.fill", .green)
        case "fair": return ("exclamationmark.triangle.fill", .orange)
        case "poor": return ("xmark.circle.fill", .red)
        case "needs repair": return ("wrench.and.screwdriver", .purple)
        default: return ("circle.fill", .blue)
        }
    }

    // MARK: - Notes

    private var notesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Notes")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)
            TextField("Any observations…", text: $notes, axis: .vertical)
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
                    Button { showPhotoSourceDialog = true } label: {
                        VStack(spacing: 6) {
                            Image(systemName: "camera.fill").font(.title2)
                            Text("Add").font(.caption2.weight(.medium))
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

                    ForEach(photos.indices, id: \.self) { i in
                        Image(uiImage: photos[i])
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .frame(width: 80, height: 80)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .overlay(alignment: .topTrailing) {
                                Button {
                                    withAnimation { _ = photos.remove(at: i) }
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

    // MARK: - Reminder

    private var reminderSection: some View {
        VStack(spacing: 0) {
            HStack {
                Label("Remind me", systemImage: "bell.fill")
                    .font(.subheadline)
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
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        )
    }

    // MARK: - Submit Bar

    private var submitBar: some View {
        VStack(spacing: 0) {
            Divider()
            VStack(spacing: 8) {
                if isSubmitting {
                    ProgressView(value: Double(progressCurrent), total: Double(max(progressTotal, 1)))
                        .tint(.accentColor)
                    Text("Inspecting \(progressCurrent) of \(progressTotal)…")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Button {
                    Task { await submitInspections() }
                } label: {
                    Group {
                        if isSubmitting {
                            ProgressView().tint(.white)
                        } else {
                            Text("Submit for \(selectedIds.count) Tools")
                                .font(.body.weight(.semibold))
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                }
                .buttonStyle(.borderedProminent)
                .disabled(isSubmitting || selectedCondition == nil)
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 8)
        }
        .background(.ultraThinMaterial)
    }

    // MARK: - Submit

    private func submitInspections() async {
        guard let condition = selectedCondition else { return }
        guard let userId = await MainActor.run(body: { AuthManager.shared.currentUser?.id }) else {
            errorMessage = "You must be signed in"
            return
        }

        let targets = selectedTools
        isSubmitting = true
        progressTotal = targets.count
        progressCurrent = 0

        let inspectionService = ToolInspectionService.shared

        do {
            var sharedPhotoUrls: [String] = []

            for (toolIndex, tool) in targets.enumerated() {
                let template = try await inspectionService.fetchOrCreateDefaultTemplate(
                    forTool: tool.id, toolName: tool.name
                )

                if toolIndex == 0 && !photos.isEmpty {
                    for (i, img) in photos.enumerated() {
                        let url = try await inspectionService.uploadInspectionPhoto(
                            toolId: tool.id, image: img, index: i
                        )
                        sharedPhotoUrls.append(url)
                    }
                }

                var state: [String: InspectionFieldValue] = [:]
                if let condField = template.fields.first(where: {
                    $0.type == .dropdown && $0.label.localizedCaseInsensitiveContains("condition")
                }) {
                    state[condField.id.uuidString] = .text(condition)
                }
                if !notes.isEmpty,
                   let notesField = template.fields.first(where: {
                       $0.type == .text && (
                           $0.label.localizedCaseInsensitiveContains("note") ||
                           $0.label.localizedCaseInsensitiveContains("comment")
                       )
                   }) {
                    state[notesField.id.uuidString] = .text(notes)
                }

                let inspection = ToolInspection(
                    toolId: tool.id,
                    templateId: template.id,
                    performedBy: userId,
                    state: state,
                    photoUrls: sharedPhotoUrls,
                    nextInspectionDue: enableReminder ? nextInspectionDue : nil
                )
                let created = try await inspectionService.submitInspection(inspection)

                if enableReminder {
                    let due = created.nextInspectionDue ?? nextInspectionDue
                    _ = await InspectionReminderService.shared.scheduleReminder(
                        inspectionId: created.id,
                        toolId: tool.id,
                        toolName: tool.name,
                        dueDate: due
                    )
                }

                await MainActor.run { progressCurrent += 1 }
            }

            NotificationCenter.default.post(name: NotificationNames.toolsInventoryChanged, object: nil)
            onDone()
        } catch {
            await MainActor.run {
                errorMessage = error.localizedDescription
                isSubmitting = false
            }
        }
    }
}
