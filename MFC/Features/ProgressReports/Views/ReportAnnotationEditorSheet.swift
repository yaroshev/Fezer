import SwiftUI

/// Sheet allowing user to fill in basic report details for a single annotation.
/// Phase-1 only captures title & notes locally. DB agent will persist later.
struct ReportAnnotationEditorSheet: View {
    @Binding var annotation: ReportAnnotation

    // MARK: - Environment
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationView {
            Form {
                // MARK: - Title & Description
                Section(header: Text("Details")) {
                    TextField("Title", text: $annotation.title)
                    TextEditor(text: $annotation.notes)
                        .frame(height: 120)
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .stroke(Color.secondary.opacity(0.25))
                        )
                }

                // MARK: - Photos
                Section(header: Text("Before Photos")) {
                    // MultiPhotoPickerView now renders thumbnails internally, simplifying the layout.
                    MultiPhotoPickerView(images: $annotation.beforeImages, placeholder: "Before")
                }

                Section(header: Text("After Photos")) {
                    MultiPhotoPickerView(images: $annotation.afterImages, placeholder: "After")
                }
                 
                // MARK: - Status & Progress
                Section("Status") {
                    Picker("Status", selection: $annotation.status) {
                        ForEach(AnnotationStatus.allCases, id: \.self) { status in
                            Text(status.displayName).tag(status)
                        }
                    }

                    if annotation.status == .inProgress {
                        VStack(alignment: .leading, spacing: 8) {
                            ProgressView(value: annotation.progress, total: 100)
                                .tint(.accentColor)
                            Slider(value: $annotation.progress, in: 0...100, step: 1)
                            Text("\(Int(annotation.progress))% complete")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                }

                // Dates
                Section("Time Range") {
                    DatePicker("Start", selection: Binding(
                        get: { annotation.startDate ?? Date() },
                        set: { annotation.startDate = $0 }
                    ), displayedComponents: [.date])

                    DatePicker("Expected Finish", selection: Binding(
                        get: { annotation.expectedFinishDate ?? Date() },
                        set: { annotation.expectedFinishDate = $0 }
                    ), displayedComponents: [.date])

                    DatePicker("Finish", selection: Binding(
                        get: { annotation.finishDate ?? Date() },
                        set: { annotation.finishDate = $0 }
                    ), displayedComponents: [.date])
                }

                // Delay reason – only show when past expected finish
                if let expected = annotation.expectedFinishDate, expected < Date(), annotation.status != .complete {
                    Section(header: Text("Delay Reason")) {
                        TextEditor(text: Binding(
                            get: { annotation.delayReason },
                            set: { annotation.delayReason = $0 }
                        ))
                            .frame(height: 80)
                            .overlay(
                                RoundedRectangle(cornerRadius: 8)
                                    .stroke(Color.secondary.opacity(0.25))
                            )
                    }
                }

                // Save button
                Section {
                    Button {
                        dismiss()
                    } label: {
                        Label("Save Annotation", systemImage: "checkmark")
                            .frame(maxWidth: .infinity, alignment: .center)
                    }
                }
            }
            .navigationTitle("Annotation")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", role: .cancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
        }
    }
}

#if DEBUG
#Preview {
    ReportAnnotationEditorSheet(annotation: .constant(ReportAnnotation(tool: .pin, startPoint: .zero)))
}
#endif 