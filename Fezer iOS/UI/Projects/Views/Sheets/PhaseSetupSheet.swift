import SwiftUI
import UniformTypeIdentifiers

// MARK: - NewPhaseSheet
/// Modern, card-based UI for creating or editing a project phase.
/// Includes: details, schedule, budget, blueprint management, task shortcut & teams.
struct NewPhaseSheet: View {
    enum Mode { case create, edit(ProjectPhase) }

    // MARK: Dependencies
    @Environment(\.dismiss) private var dismiss
    private let project: Project
    private let mode: Mode
    private let phaseService: ProjectPhaseService
    @StateObject private var blueprintService = BlueprintService()

    // MARK: Form Fields
    @State private var name = ""
    @State private var descriptionText = ""
    @State private var startDate: Date = Date()
    @State private var endDate: Date = Date().addingTimeInterval(86_400)
    @State private var budgetAmount = ""
    @State private var budgetUnit = "CAD"
    private let budgetUnits = ["CAD", "USD", "EUR"]

    // Blueprints
    @State private var showAddBlueprint = false

    // State
    @State private var isSaving = false
    @State private var errorMessage: String? = nil

    // MARK: Init
    @MainActor init(project: Project, mode: Mode) {
        self.init(project: project, mode: mode, phaseService: ProjectPhaseService.shared)
    }

    @MainActor init(project: Project, mode: Mode, phaseService: ProjectPhaseService) {
        self.project = project
        self.mode = mode
        self.phaseService = phaseService
        if case let .edit(phase) = mode {
            _name = State(initialValue: phase.name)
            _descriptionText = State(initialValue: phase.description ?? "")
            _startDate = State(initialValue: phase.startDate ?? Date())
            _endDate = State(initialValue: phase.endDate ?? Date().addingTimeInterval(86_400))
        }
    }

    // MARK: Body
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 24) {
                    detailsCard
                    scheduleBudgetCard
                    blueprintCard
                    taskCard
                    if let error = errorMessage { errorView(error) }
                }
                .padding(.top, 8)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle(modeTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel", role: .cancel) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(action: { Task { await save() } }) {
                        isSaving ? AnyView(ProgressView()) : AnyView(Text("Save").fontWeight(.semibold))
                    }.disabled(name.trimmed.isEmpty || isSaving)
                }
            }
            .task { await loadReferenceData() }
            .sheet(isPresented: $showAddBlueprint) {
                // AddBlueprintSheet handles its own navigation
                AddBlueprintSheet(project: project, blueprintService: blueprintService, currentPhase: currentPhase)
            }
        }
    }

    // MARK: Cards
    private var detailsCard: some View { Card {
        labeledField("Phase Name", text: $name, placeholder: "Enter name")
        labeledField("Description", text: $descriptionText, placeholder: "Enter description", axis: .vertical)
    } }

    private var scheduleBudgetCard: some View { Card {
        DatePicker("Start Date", selection: $startDate, displayedComponents: .date)
            .datePickerStyle(.compact)
        DatePicker("End Date", selection: $endDate, displayedComponents: .date)
            .datePickerStyle(.compact)
        HStack {
            TextField("Budget", text: $budgetAmount)
                .keyboardType(.decimalPad)
                .padding(10).background(fieldBG).cornerRadius(8)
            Picker("Unit", selection: $budgetUnit) { ForEach(budgetUnits, id: \.self) { Text($0) } }
                .pickerStyle(MenuPickerStyle())
        }
    } }

    private var blueprintCard: some View { Card {
        HStack {
            Text("Blueprints").font(.subheadline).foregroundColor(.secondary)
            Spacer()
            Button { showAddBlueprint = true } label: { Label("Add", systemImage: "plus.circle.fill") }
        }
        if blueprintService.availableBlueprints.isEmpty {
            Text("No blueprints in this phase yet").font(.footnote).foregroundColor(.secondary)
        } else {
            ForEach(blueprintService.availableBlueprints.prefix(3)) { bp in
                HStack { Image(systemName: "doc"); Text(bp.name); Spacer() }
                    .padding(6).background(fieldBG).cornerRadius(6)
            }
            if blueprintService.availableBlueprints.count > 3 {
                Text("+ \(blueprintService.availableBlueprints.count - 3) more").font(.caption).foregroundColor(.secondary)
            }
        }
    } }

    private var taskCard: some View { Card {
        HStack {
            Text("Tasks").font(.subheadline).foregroundColor(.secondary)
            Spacer()
            Button { /* TODO: navigate to tasks list */ } label: { Label("Manage", systemImage: "arrow.right") }
        }
        Text("Integrate task list in future update").font(.footnote).foregroundColor(.secondary)
    } }

    // MARK: Saving
    private func save() async {
        isSaving = true
        do {
            let orgId: UUID
            if let c = project.companyId {
                orgId = c
            } else {
                orgId = try await Store.shared.ensurePersonalOrgId()
            }
            switch mode {
            case .create:
                let phase = ProjectPhase(projectId: project.id, name: name.trimmed, startDate: startDate, endDate: endDate, description: descriptionText.trimmedIfNotEmpty)
                try await Store.shared.insertProjectPhase(phase, orgId: orgId, createdBy: nil)
            case .edit(let existing):
                var updated = existing
                updated.name = name
                updated.startDate = startDate
                updated.endDate = endDate
                updated.description = descriptionText
                updated.updatedAt = Date()
                if let obj = try await Store.shared.object(id: existing.id), obj.isProjectPhase {
                    try await Store.shared.updateProjectPhase(updated)
                } else {
                    try await phaseService.updatePhase(updated)
                }
            }
            // TODO: Persist budget & team assignments when backend supports them.
            isSaving = false; dismiss()
        } catch { errorMessage = error.localizedDescription; isSaving = false }
    }

    // MARK: Helpers
    private var fieldBG: Color { Color(.secondarySystemGroupedBackground) }
    private func labeledField(_ title: String, text: Binding<String>, placeholder: String, axis: Axis = .horizontal) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.subheadline).foregroundColor(.secondary)
            if axis == .vertical {
                TextField(placeholder, text: text, axis: .vertical)
                    .padding(10).background(fieldBG).cornerRadius(8).lineLimit(3...6)
            } else {
                TextField(placeholder, text: text).padding(10).background(fieldBG).cornerRadius(8)
            }
        }
    }

    private func Card<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 16, content: content)
            .padding().background(Color(.systemBackground)).cornerRadius(12).shadow(color: .black.opacity(0.05), radius: 1, y: 1).padding(.horizontal)
    }

    private func errorView(_ msg: String) -> some View { HStack { Image(systemName: "exclamationmark.triangle.fill"); Text(msg) }.padding().background(Color.red.opacity(0.1)).cornerRadius(8).padding(.horizontal) }

    private var modeTitle: String { switch mode { case .create: return "New Phase"; case .edit: return "Edit Phase" } }
    private var currentPhase: ProjectPhase? { if case let .edit(p) = mode { return p } else { return nil } }

    private func loadReferenceData() async {
        if let phase = currentPhase {
            await blueprintService.loadBlueprints(for: project.id, phaseId: phase.id)
        }
    }
}

// String trim helpers in Core/Extensions/String+Trim.swift 