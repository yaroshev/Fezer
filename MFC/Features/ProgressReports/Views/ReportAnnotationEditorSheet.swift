import SwiftUI

/// Sheet allowing user to fill in basic report details for a single annotation.
/// Phase-1 only captures title & notes locally. DB agent will persist later.
struct ReportAnnotationEditorSheet: View {
    @Binding var annotation: ReportAnnotation
    /// Called when the user taps the Delete button. Should remove the annotation from the parent collection.
    var onDelete: (() -> Void)? = nil

    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("Details")) {
                    TextField("Title", text: $annotation.title)
                    TextEditor(text: $annotation.notes)
                        .frame(height: 120)
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .stroke(Color.secondary.opacity(0.25))
                        )
                }
 
                // Before / After images
                Section(header: Text("Photos")) {
                    HStack {
                        PhotoPickerView(image: Binding(
                            get: { annotation.beforeImage },
                            set: { annotation.beforeImage = $0 }
                        ), placeholder: "Before")
                        PhotoPickerView(image: Binding(
                            get: { annotation.afterImage },
                            set: { annotation.afterImage = $0 }
                        ), placeholder: "After")
                    }
                }

                // Document attachments (basic URL picker)
                Section("Attachments") {
                    AttachmentPickerView(urls: Binding(
                        get: { annotation.attachments },
                        set: { annotation.attachments = $0 }
                    ))
                }

                // Progress slider
                Section("Progress") {
                    VStack(alignment: .leading) {
                        Slider(value: $annotation.progress, in: 0...100, step: 1)
                        Text("\(Int(annotation.progress))% complete")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }

                // Dates
                Section("Dates") {
                    DatePicker("Start", selection: Binding(
                        get: { annotation.startDate ?? Date() },
                        set: { annotation.startDate = $0 }
                    ), displayedComponents: [.date])

                    DatePicker("Finish", selection: Binding(
                        get: { annotation.finishDate ?? Date() },
                        set: { annotation.finishDate = $0 }
                    ), displayedComponents: [.date])

                    DatePicker("Expected Finish", selection: Binding(
                        get: { annotation.expectedFinishDate ?? Date() },
                        set: { annotation.expectedFinishDate = $0 }
                    ), displayedComponents: [.date])
                }

                // Delay reason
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

                // Danger Zone – Delete annotation
                if onDelete != nil {
                    Section {
                        Button(role: .destructive) {
                            onDelete?()
                            dismiss()
                        } label: {
                            Label("Delete Annotation", systemImage: "trash")
                                .frame(maxWidth: .infinity, alignment: .center)
                        }
                    }
                }
            }
            .navigationTitle("Edit Report")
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