/// AnnotationSheet.swift
/// --------------------
/// SwiftUI sheet presented when user taps annotation button on a shape.
/// Hosts text field / rich text editor bound to `AnnotationModel`.
/// Uses `AnnotationManager` to save changes.

import SwiftUI
import PhotosUI
import UniformTypeIdentifiers
import UIKit

struct AnnotationSheet: View {
    // Original annotation passed from caller
    let annotation: AnnotationModel

    @Environment(\.dismiss) private var dismiss

    // MARK: - Local editable copies
    @State private var title: String = ""
    @State private var description: String = ""
    @State private var startDate: Date = Date()
    @State private var expectedEndDate: Date = Date()
    @State private var endDate: Date? = nil
    @State private var delayReason: String = ""
    @State private var status: AnnotationModel.Status = .scheduled
    @State private var progress: Double = 0

    // Attachments (for demo purposes we store the picked images only in-memory)
    @State private var beforeItems: [PhotosPickerItem] = []
    @State private var afterItems: [PhotosPickerItem] = []
    @State private var beforeImages: [UIImage] = []
    @State private var afterImages: [UIImage] = []

    @State private var documentUrls: [URL] = []
    @State private var showDocumentPicker: Bool = false

    // MARK: - Init
    init(annotation: AnnotationModel) {
        self.annotation = annotation
        _title = State(initialValue: annotation.title ?? "")
        _description = State(initialValue: annotation.description ?? annotation.text)
        _startDate = State(initialValue: annotation.startDate ?? Date())
        _expectedEndDate = State(initialValue: annotation.expectedEndDate ?? Date())
        _endDate = State(initialValue: annotation.endDate)
        _delayReason = State(initialValue: annotation.delayReason ?? "")
        _status = State(initialValue: annotation.status)
        _progress = State(initialValue: annotation.progress)
    }

    // MARK: - Body
    var body: some View {
        NavigationStack {
            Form {
                // Title & Description
                Section(header: Text("Details")) {
                    TextField("Title", text: $title)
                        .textContentType(.none)
                    TextEditor(text: $description)
                        .frame(minHeight: 100)
                }

                // Dates
                Section(header: Text("Dates")) {
                    DatePicker("Start Date", selection: $startDate, displayedComponents: .date)
                    DatePicker("Expected End", selection: $expectedEndDate, displayedComponents: .date)
                    DatePicker("End Date", selection: Binding(get: {
                        endDate ?? expectedEndDate
                    }, set: { newValue in
                        endDate = newValue
                    }), displayedComponents: .date)

                    if isDelayed {
                        TextField("Reason for delay", text: $delayReason)
                            .textContentType(.none)
                            .foregroundColor(.red)
                    }
                }

                // Media
                Section(header: Text("Photos")) {
                    VStack(alignment: .leading, spacing: 8) {
                        PhotosPicker(selection: $beforeItems, matching: .images, photoLibrary: .shared()) {
                            Label("Add Before Photos", systemImage: "plus")
                        }
                        if !beforeImages.isEmpty {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack {
                                    ForEach(beforeImages.indices, id: \.self) { idx in
                                        ZStack(alignment: .topTrailing) {
                                            Image(uiImage: beforeImages[idx])
                                                .resizable()
                                                .scaledToFill()
                                                .frame(width: 70, height: 70)
                                                .clipShape(RoundedRectangle(cornerRadius: 6))
                                            Button {
                                                beforeImages.remove(at: idx)
                                            } label: {
                                                Image(systemName: "xmark.circle.fill")
                                                    .foregroundColor(.white)
                                                    .background(Color.black.opacity(0.6).clipShape(Circle()))
                                            }
                                            .offset(x: 6, y: -6)
                                        }
                                    }
                                }
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        PhotosPicker(selection: $afterItems, matching: .images, photoLibrary: .shared()) {
                            Label("Add After Photos", systemImage: "plus")
                        }
                        if !afterImages.isEmpty {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack {
                                    ForEach(afterImages.indices, id: \.self) { idx in
                                        ZStack(alignment: .topTrailing) {
                                            Image(uiImage: afterImages[idx])
                                                .resizable()
                                                .scaledToFill()
                                                .frame(width: 70, height: 70)
                                                .clipShape(RoundedRectangle(cornerRadius: 6))
                                            Button {
                                                afterImages.remove(at: idx)
                                            } label: {
                                                Image(systemName: "xmark.circle.fill")
                                                    .foregroundColor(.white)
                                                    .background(Color.black.opacity(0.6).clipShape(Circle()))
                                            }
                                            .offset(x: 6, y: -6)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                Section(header: Text("Attachments")) {
                    Button {
                        showDocumentPicker = true
                    } label: {
                        Label("Add Document", systemImage: "doc.badge.plus")
                    }
                    if !documentUrls.isEmpty {
                        ForEach(documentUrls, id: \.self) { url in
                            HStack {
                                Text(url.lastPathComponent)
                                Spacer()
                                Button(role: .destructive) {
                                    documentUrls.removeAll { $0 == url }
                                } label: {
                                    Image(systemName: "trash")
                                }
                            }
                        }
                    }
                }

                // Status & Progress
                Section(header: Text("Status")) {
                    Picker("Status", selection: $status) {
                        ForEach(AnnotationModel.Status.allCases, id: \.self) { s in
                            Text(label(for: s)).tag(s)
                        }
                    }
                    .pickerStyle(.segmented)

                    if status == .inProgress {
                        VStack(alignment: .leading) {
                            Text("Progress: \(Int(progress * 100))%")
                                .font(.subheadline)
                            Slider(value: $progress, in: 0...1)
                        }
                    }
                }

                Section {
                    Button(role: .destructive) {
                        AnnotationManager.shared.delete(annotationId: annotation.id)
                        DraftManager.shared.removePin(id: annotation.shapeId)
                        dismiss()
                    } label: {
                        HStack {
                            Spacer()
                            Text("Delete Annotation")
                                .foregroundColor(.red)
                            Spacer()
                        }
                    }
                }
            }
            .navigationTitle("Annotation")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .bold()
                }
            }
        }
        .presentationDetents([.medium, .large])
        .fileImporter(isPresented: $showDocumentPicker, allowedContentTypes: [UTType.data], allowsMultipleSelection: true) { result in
            switch result {
            case .success(let urls):
                documentUrls.append(contentsOf: urls)
            case .failure(let error):
                print("Document picker error: \(error.localizedDescription)")
            }
        }
        .onChange(of: beforeItems) { _, newItems in
            loadImages(from: newItems, addingToBefore: true)
        }
        .onChange(of: afterItems) { _, newItems in
            loadImages(from: newItems, addingToBefore: false)
        }
    }

    // MARK: - Helpers
    private var isDelayed: Bool {
        if let end = endDate {
            return end > expectedEndDate
        }
        return false
    }

    private func label(for status: AnnotationModel.Status) -> String {
        switch status {
        case .scheduled: return "Scheduled"
        case .inProgress: return "In Progress"
        case .complete: return "Complete"
        }
    }

    private func save() {
        var updated = annotation
        updated.title = title
        updated.description = description
        updated.text = description // keep legacy synced
        updated.startDate = startDate
        updated.expectedEndDate = expectedEndDate
        updated.endDate = endDate
        updated.delayReason = isDelayed ? delayReason : nil
        updated.status = status
        updated.progress = progress
        updated.updatedAt = Date()

        AnnotationManager.shared.update(annotation: updated)
        dismiss()
    }

    private func loadImages(from items: [PhotosPickerItem], addingToBefore: Bool) {
        for item in items {
            Task {
                if let data = try? await item.loadTransferable(type: Data.self),
                   let uiImage = UIImage(data: data) {
                    await MainActor.run {
                        if addingToBefore {
                            beforeImages.append(uiImage)
                        } else {
                            afterImages.append(uiImage)
                        }
                    }
                }
            }
        }
    }
} 