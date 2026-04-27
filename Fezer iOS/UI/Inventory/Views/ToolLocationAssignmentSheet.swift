import SwiftUI
import CoreLocation

// MARK: - One-shot GPS for placement

private final class CurrentLocationFetcher: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published var coordinate: CLLocationCoordinate2D?
    @Published var lastError: String?

    private let manager = CLLocationManager()

    func request() {
        manager.delegate = self
        lastError = nil
        switch manager.authorizationStatus {
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
        case .authorizedAlways, .authorizedWhenInUse:
            manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
            manager.requestLocation()
        case .denied, .restricted:
            lastError = "Location access denied"
        @unknown default:
            lastError = "Location unavailable"
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        if manager.authorizationStatus == .authorizedWhenInUse || manager.authorizationStatus == .authorizedAlways {
            manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
            manager.requestLocation()
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let l = locations.last else { return }
        coordinate = l.coordinate
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        lastError = error.localizedDescription
    }
}

// MARK: - Sheet

struct ToolLocationAssignmentSheet: View {
    let tool: Tool
    let projects: [Obj]
    let onDismiss: () -> Void
    let onSaved: () -> Void

    @State private var selectedProjectId: UUID?
    @State private var customLabel = ""
    @State private var notes = ""
    @State private var isSaving = false
    @State private var errorMessage: String?
    @State private var resolvedProjects: [Obj] = []
    @StateObject private var locationFetcher = CurrentLocationFetcher()

    private var projectList: [Obj] { resolvedProjects.isEmpty ? projects : resolvedProjects }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Project (optional)", selection: $selectedProjectId) {
                        Text("None").tag(Optional<UUID>.none)
                        ForEach(projectList.filter(\.isProjectActive)) { p in
                            Text(p.name).tag(Optional(p.id))
                        }
                    }
                    .onChange(of: selectedProjectId) { _, newId in
                        guard let id = newId, let p = projectList.first(where: { $0.id == id }) else { return }
                        if customLabel.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            customLabel = Self.defaultLabel(for: p)
                        }
                    }
                } header: {
                    Text("Reference")
                } footer: {
                    Text("Choosing a project copies its map pin (if the project has one) onto this tool.")
                }

                Section {
                    TextField("Location label", text: $customLabel, axis: .vertical)
                        .lineLimit(3...8)
                    TextField("Notes (optional)", text: $notes, axis: .vertical)
                        .lineLimit(2...6)
                } header: {
                    Text("Description")
                } footer: {
                    Text("Saved as last known location and logged in activity.")
                }

                Section {
                    Button {
                        locationFetcher.request()
                    } label: {
                        Label("Use current GPS location", systemImage: "location.fill")
                    }
                    if let err = locationFetcher.lastError {
                        Text(err)
                            .font(.caption)
                            .foregroundStyle(.red)
                    }
                    if let c = locationFetcher.coordinate {
                        Text(String(format: "GPS: %.5f, %.5f", c.latitude, c.longitude))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                } header: {
                    Text("Coordinates")
                } footer: {
                    Text("Optional. If empty, the project’s pin is used when available.")
                }
            }
            .navigationTitle("Set location")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { onDismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        Task { await save() }
                    }
                    .fontWeight(.semibold)
                    .disabled(isSaving || resolvedLabel().isEmpty)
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
            .task {
                if resolvedProjects.isEmpty {
                    resolvedProjects = projects
                    if resolvedProjects.isEmpty {
                        resolvedProjects = (try? await Store.shared.projects()) ?? []
                    }
                }
            }
        }
    }

    private func resolvedLabel() -> String {
        let trimmed = customLabel.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty { return trimmed }
        if let id = selectedProjectId, let p = projectList.first(where: { $0.id == id }) {
            return Self.defaultLabel(for: p)
        }
        return ""
    }

    private static func defaultLabel(for p: Obj) -> String {
        let loc = p.meta.string("location")?.trimmingCharacters(in: .whitespacesAndNewlines)
        if let loc, !loc.isEmpty { return "\(p.name) — \(loc)" }
        return p.name
    }

    private func resolveCoordinates() async -> (Double, Double)? {
        if let c = locationFetcher.coordinate {
            return (c.latitude, c.longitude)
        }
        guard let pid = selectedProjectId, let proj = projectList.first(where: { $0.id == pid }) else { return nil }
        guard let pl = try? await Store.shared.currentLocation(objectId: proj.id) else { return nil }
        guard let la = pl.lat, let ln = pl.lng else { return nil }
        return (la, ln)
    }

    private func save() async {
        let label = resolvedLabel()
        guard !label.isEmpty else {
            errorMessage = "Enter a location label or pick a project."
            return
        }
        isSaving = true
        defer { isSaving = false }
        let coords = await resolveCoordinates()
        do {
            try await ToolService.shared.recordManualPlacement(
                for: tool,
                label: label,
                latitude: coords?.0,
                longitude: coords?.1,
                projectId: selectedProjectId,
                notes: notes.trimmingCharacters(in: .whitespacesAndNewlines).nonEmptyOrNil
            )
            onSaved()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

private extension String {
    var nonEmptyOrNil: String? {
        let t = trimmingCharacters(in: .whitespacesAndNewlines)
        return t.isEmpty ? nil : t
    }
}
