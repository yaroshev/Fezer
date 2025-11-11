import SwiftUI

// MARK: - Project Filter Sheet
struct ProjectFilterSheet: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var projectManager = ProjectManager.shared
    @State private var locationSearchText: String = ""
    
    private var availableLocations: [String] {
        Array(Set(projectManager.projects.compactMap { $0.location }.filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }))
            .sorted()
    }
    private var filteredLocationSuggestions: [String] {
        let base = availableLocations.filter { !projectManager.selectedLocations.contains($0) }
        guard !locationSearchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return base }
        return base.filter { $0.localizedCaseInsensitiveContains(locationSearchText) }
    }
    
    var body: some View {
        NavigationView {
            Form {
                // Quick filters
                Section(header: Label("Quick Filters", systemImage: "bolt.fill")) {
                    HStack(spacing: 12) {
                        filterPill(title: "Active", isSelected: projectManager.filterStatus == .activeOnly) {
                            projectManager.filterStatus = .activeOnly
                        }
                        filterPill(title: "Inactive", isSelected: projectManager.filterStatus == .inactiveOnly) {
                            projectManager.filterStatus = .inactiveOnly
                        }
                        filterPill(title: "Unassigned", isSelected: projectManager.showOnlyUnassigned) {
                            projectManager.showOnlyUnassigned.toggle()
                        }
                    }
                    .padding(.vertical, 4)
                }
                
                Section(header: Label("Status", systemImage: "line.3.horizontal.decrease.circle.fill")) {
                    Picker("Show", selection: $projectManager.filterStatus) {
                        ForEach(ProjectStatusFilter.allCases) { status in
                            Text(status.title).tag(status)
                        }
                    }
                    .pickerStyle(.segmented)
                    Toggle("Fetch inactive from server", isOn: $projectManager.includeInactive)
                        .toggleStyle(SwitchToggleStyle(tint: .blue))
                        .font(.subheadline)
                }
                
                Section(header: Label("Assignment", systemImage: "person.crop.circle.badge.questionmark")) {
                    Toggle("Unassigned only", isOn: $projectManager.showOnlyUnassigned)
                        .toggleStyle(SwitchToggleStyle(tint: .blue))
                }
                
                Section(header: Label("Locations", systemImage: "mappin.and.ellipse")) {
                    // Selected chips
                    if !projectManager.selectedLocations.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(Array(projectManager.selectedLocations).sorted(), id: \.self) { loc in
                                    HStack(spacing: 6) {
                                        Text(loc).font(.footnote)
                                        Button(action: { projectManager.selectedLocations.remove(loc) }) {
                                            Image(systemName: "xmark.circle.fill").font(.footnote)
                                        }
                                    }
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(Color.blue.opacity(0.12))
                                    .foregroundColor(.blue)
                                    .clipShape(Capsule())
                                }
                            }
                        }
                    }
                    // Search field
                    TextField("Search locations", text: $locationSearchText)
                    // Suggestions
                    if !filteredLocationSuggestions.isEmpty {
                        ForEach(filteredLocationSuggestions, id: \.self) { suggestion in
                            Button {
                                projectManager.selectedLocations.insert(suggestion)
                                // Ensure legacy single selection cleared
                                projectManager.selectedLocation = nil
                            } label: {
                                HStack {
                                    Image(systemName: "plus.circle").foregroundColor(.blue)
                                    Text(suggestion)
                                    Spacer()
                                }
                            }
                        }
                    } else {
                        Text("No locations found").foregroundColor(.secondary)
                    }
                    // Actions
                    if !projectManager.selectedLocations.isEmpty || !(projectManager.selectedLocation ?? "").isEmpty {
                        Button("Clear all locations", role: .destructive) {
                            projectManager.selectedLocations.removeAll()
                            projectManager.selectedLocation = nil
                            locationSearchText = ""
                        }
                    }
                }
            }
            .navigationTitle("Filters")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Reset", role: .destructive) { resetFilters() }
                        .foregroundStyle(.red)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Apply") { applyAndDismiss() }
                        .fontWeight(.semibold)
                }
            }
        }
    }
    
    private func resetFilters() {
        projectManager.filterStatus = .all
        projectManager.showOnlyUnassigned = false
        projectManager.selectedLocation = nil
    }
    
    private func applyAndDismiss() {
        let desiredInclude = (projectManager.filterStatus != .activeOnly)
        let includeChanged = desiredInclude != projectManager.includeInactive
        projectManager.includeInactive = desiredInclude
        if includeChanged {
            Task {
                if projectManager.searchText.isEmpty {
                    await projectManager.loadProjects()
                } else {
                    await projectManager.searchProjects()
                }
                dismiss()
            }
        } else {
            dismiss()
        }
    }

    // MARK: - UI Helpers
    private func filterPill(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline)
                .fontWeight(.medium)
                .foregroundColor(isSelected ? .white : .blue)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(isSelected ? Color.blue : Color.blue.opacity(0.12))
                .clipShape(Capsule())
        }
        .buttonStyle(PlainButtonStyle())
    }
}


