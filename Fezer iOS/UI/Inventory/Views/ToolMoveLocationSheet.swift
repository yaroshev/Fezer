import SwiftUI
import UIKit

/// Guided flow for confirming a move / planning placement (v2: `api.location` + `location_recorded` events).
struct ToolMoveLocationSheet: View {
    let tool: Tool
    let physicalLocation: LocationRecord?
    let plannedLocation: LocationRecord?
    let projects: [Obj]
    let onDismiss: () -> Void
    let onSaved: () -> Void

    @State private var phase: MovePhase = .presence
    @State private var locationNameOverride = ""
    @State private var exactNote = ""
    @State private var evidenceImage: UIImage?
    @State private var showingImageSource = false
    @State private var showingImagePicker = false
    @State private var imagePickerSourceType: UIImagePickerController.SourceType = .photoLibrary
    @State private var hasNeededBy = false
    @State private var neededBy = Date().addingTimeInterval(86400)
    @State private var assigneeWho = ""
    @State private var recordAs: MoveRecordKind = .planned
    @State private var isSaving = false
    @State private var errorMessage: String?

    private enum MovePhase {
        case nameInput
        case presence
        case documentExact
        case scheduleMove
    }

    private enum MoveRecordKind: String, CaseIterable, Identifiable {
        case planned
        case current
        var id: String { rawValue }
        var title: String {
            switch self {
            case .planned: "Intended placement"
            case .current: "Current location pin"
            }
        }
    }

    private var referenceLabel: String {
        let o = locationNameOverride.trimmingCharacters(in: .whitespacesAndNewlines)
        if !o.isEmpty { return o }
        if let l = physicalLocation?.label?.trimmingCharacters(in: .whitespacesAndNewlines), !l.isEmpty { return l }
        if let l = plannedLocation?.label?.trimmingCharacters(in: .whitespacesAndNewlines), !l.isEmpty { return l }
        if let pl = tool.projectLocation?.trimmingCharacters(in: .whitespacesAndNewlines), !pl.isEmpty { return pl }
        return tool.name
    }

    private var hasReferenceHint: Bool {
        if let l = physicalLocation?.label?.trimmingCharacters(in: .whitespacesAndNewlines), !l.isEmpty { return true }
        if let l = plannedLocation?.label?.trimmingCharacters(in: .whitespacesAndNewlines), !l.isEmpty { return true }
        if let l = tool.projectLocation?.trimmingCharacters(in: .whitespacesAndNewlines), !l.isEmpty { return true }
        return false
    }

    var body: some View {
        NavigationStack {
            Form {
                switch phase {
                case .nameInput:
                    Section {
                        TextField("Location name or address", text: $locationNameOverride, axis: .vertical)
                            .lineLimit(2...4)
                    } header: {
                        Text("Where")
                    } footer: {
                        Text("Describe the place this move is about.")
                    }
                case .presence:
                    Section {
                        if !referenceLabel.isEmpty {
                            LabeledContent("Reference", value: referenceLabel)
                        }
                        Button("Yes — it’s already there") {
                            phase = .documentExact
                        }
                        Button("No — not there yet") {
                            phase = .scheduleMove
                        }
                    } header: {
                        Text("At this location?")
                    } footer: {
                        Text("We use your last physical pin and any planned placement as context.")
                    }
                case .documentExact:
                    Section {
                        TextField("Exact spot (shelf, bay, room…)", text: $exactNote, axis: .vertical)
                            .lineLimit(3...8)
                        if let img = evidenceImage {
                            Image(uiImage: img)
                                .resizable()
                                .scaledToFit()
                                .frame(maxHeight: 200)
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                            Button("Remove photo", role: .destructive) { evidenceImage = nil }
                        } else {
                            Button {
                                showingImageSource = true
                            } label: {
                                Label("Add photo", systemImage: "camera.fill")
                            }
                        }
                    } header: {
                        Text("Document the exact spot")
                    } footer: {
                        Text("Add a short note and/or a photo so the next person can find it.")
                    }
                case .scheduleMove:
                    Section {
                        Toggle("Needs to be there by", isOn: $hasNeededBy)
                        if hasNeededBy {
                            DatePicker("By", selection: $neededBy, displayedComponents: [.date, .hourAndMinute])
                        }
                        TextField("Who should move it? (optional)", text: $assigneeWho)
                    } header: {
                        Text("Planning")
                    }
                    Section {
                        Picker("Save as", selection: $recordAs) {
                            ForEach(MoveRecordKind.allCases) { k in
                                Text(k.title).tag(k)
                            }
                        }
                        .pickerStyle(.segmented)
                    } footer: {
                        Text("Intended placement is a plan only. Current location pin updates the map as last known placement.")
                    }
                }
            }
            .navigationTitle(phase == .presence ? "Move" : navigationTitleForPhase)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { onDismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    if phase == .nameInput {
                        Button("Continue") { advanceFromNameInput() }
                            .fontWeight(.semibold)
                    } else if phase == .documentExact {
                        Button("Save") { Task { await saveDocumentExact() } }
                            .fontWeight(.semibold)
                            .disabled(isSaving)
                    } else if phase == .scheduleMove {
                        Button("Save") { Task { await saveSchedule() } }
                            .fontWeight(.semibold)
                            .disabled(isSaving)
                    }
                }
            }
            .onAppear {
                phase = hasReferenceHint ? .presence : .nameInput
            }
            .alert("Error", isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) { errorMessage = nil }
            } message: {
                Text(errorMessage ?? "")
            }
            .confirmationDialog("Photo", isPresented: $showingImageSource) {
                Button("Camera") {
                    imagePickerSourceType = .camera
                    showingImagePicker = true
                }
                Button("Photo Library") {
                    imagePickerSourceType = .photoLibrary
                    showingImagePicker = true
                }
                Button("Cancel", role: .cancel) {}
            }
            .sheet(isPresented: $showingImagePicker) {
                ProfileImagePicker(selectedImage: $evidenceImage, sourceType: imagePickerSourceType)
            }
        }
    }

    private var navigationTitleForPhase: String {
        switch phase {
        case .nameInput: "Move"
        case .presence: "Move"
        case .documentExact: "Exact spot"
        case .scheduleMove: "Plan move"
        }
    }

    private func advanceFromNameInput() {
        let t = locationNameOverride.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else {
            errorMessage = "Enter a location name."
            return
        }
        phase = .presence
    }

    private func coordsForReference() async -> (Double, Double)? {
        if let la = physicalLocation?.lat, let ln = physicalLocation?.lng { return (la, ln) }
        if let la = plannedLocation?.lat, let ln = plannedLocation?.lng { return (la, ln) }
        guard let pid = tool.projectId, let proj = projects.first(where: { $0.id == pid }) else { return nil }
        guard let pl = try? await Store.shared.currentLocation(objectId: proj.id),
              let la = pl.lat, let ln = pl.lng else { return nil }
        return (la, ln)
    }

    private func saveDocumentExact() async {
        let note = exactNote.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !note.isEmpty || evidenceImage != nil else {
            errorMessage = "Add a note or a photo."
            return
        }
        guard !referenceLabel.isEmpty else {
            errorMessage = "Missing location reference."
            return
        }
        isSaving = true
        defer { isSaving = false }
        do {
            var photoURL: String?
            if let img = evidenceImage {
                photoURL = try await ToolService.shared.uploadPlacementEvidencePhoto(img, for: tool.id)
            }
            let coords = await coordsForReference()
            let combined: String? = {
                if note.isEmpty { return photoURL != nil ? "Photo of exact placement" : nil }
                return note
            }()
            try await ToolService.shared.recordManualPlacement(
                for: tool,
                label: referenceLabel,
                latitude: coords?.0,
                longitude: coords?.1,
                projectId: tool.projectId,
                notes: combined,
                evidencePhotoURL: photoURL,
                placementContext: "move_confirm"
            )
            onSaved()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func saveSchedule() async {
        guard !referenceLabel.isEmpty else {
            errorMessage = "Missing location reference."
            return
        }
        isSaving = true
        defer { isSaving = false }
        do {
            let coords = await coordsForReference()
            let by = hasNeededBy ? neededBy : nil
            let who = assigneeWho.trimmingCharacters(in: .whitespacesAndNewlines)
            let assigneePart = who.isEmpty ? nil : who
            switch recordAs {
            case .planned:
                try await ToolService.shared.recordPlannedPlacement(
                    for: tool,
                    label: referenceLabel,
                    latitude: coords?.0,
                    longitude: coords?.1,
                    projectId: tool.projectId,
                    neededBy: by,
                    assigneeNote: assigneePart,
                    notes: nil
                )
            case .current:
                var lines: [String] = []
                if let by {
                    lines.append("Target by: \(Formatters.dateMedium.string(from: by))")
                }
                if let assigneePart {
                    lines.append("Assigned to: \(assigneePart)")
                }
                let notes = lines.isEmpty ? nil : lines.joined(separator: "\n")
                try await ToolService.shared.recordManualPlacement(
                    for: tool,
                    label: referenceLabel,
                    latitude: coords?.0,
                    longitude: coords?.1,
                    projectId: tool.projectId,
                    notes: notes,
                    evidencePhotoURL: nil,
                    placementContext: "move_scheduled_current"
                )
            }
            onSaved()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
