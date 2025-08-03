/// AnnotationSheet.swift
/// --------------------
/// SwiftUI sheet presented when user taps annotation button on a shape.
/// Hosts text field / rich text editor bound to `AnnotationModel`.
/// Uses `AnnotationManager` to save changes.

import SwiftUI

struct AnnotationSheet: View {
    let annotation: AnnotationModel
    @State private var text: String
    @Environment(\.dismiss) private var dismiss

    init(annotation: AnnotationModel) {
        self.annotation = annotation
        _text = State(initialValue: annotation.text)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Annotation")
                .font(.headline)
            TextEditor(text: $text)
                .frame(minHeight: 150)
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.gray.opacity(0.3)))
            Spacer()
            HStack {
                Button("Delete") {
                    AnnotationManager.shared.delete(annotationId: annotation.id)
                    dismiss()
                }
                .tint(.red)
                Spacer()
                Button("Save") {
                    AnnotationManager.shared.update(annotationId: annotation.id, text: text)
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding()
    }
} 