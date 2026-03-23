import SwiftUI

// MARK: - AddProjectSheet
/// Redesigned create-project flow using the same design system as Task creation.
/// – Compact card-based layout, grouped inputs and inline phase editor.
/// – Supports client & team assignment, phases, schedule, budget.
/// – Persists project to Supabase via ProjectManager + auxiliary service calls.
struct AddProjectSheet: View {
    // Prefill and callbacks
    var initialLocation: String? = nil
    var onCreated: ((Project) -> Void)? = nil
    // MARK: – Environment & Dependencies
    @Environment(\.dismiss) private var dismiss
    @StateObject private var projectManager = ProjectManager.shared
    @StateObject private var teamManager = TeamManager.shared
    @StateObject private var userManager = UserManagementService.shared
    private let phaseService = ProjectPhaseService.shared

    // MARK: – Form State
    @State private var name: String = ""
    @State private var descriptionText: String = ""
    @State private var location: String = ""

    // Client, Team & Company
    @State private var selectedClient: UUID? = nil
    @State private var selectedTeam: UUID? = nil
    @State private var selectedCompanyId: UUID? = nil

    // Schedule
    @State private var startDate: Date = Date()
    @State private var endDate: Date = Date().addingTimeInterval(86_400) // +1 day by default

    // Budget
    @State private var budgetAmount: String = ""
    @State private var budgetUnit: String = "CAD"
    private let budgetUnits = ["CAD", "USD", "EUR"]

    // UI Colours
    private let cardBG = Color(.systemBackground)
    private let fieldBG = Color(.secondarySystemGroupedBackground)

    // Phases (local cache until project is created)
    @State private var draftPhases: [DraftPhase] = []
    @State private var phaseToEditIndex: Int? = nil
    @State private var showingPhaseEditor: Bool = false

    // Loading indicators
    @State private var isSaving: Bool = false
    @State private var availableClients: [User] = []
    @State private var availableTeams: [Team] = []
    @State private var availableCompanies: [Company] = []

    // Computed
    private var isFormValid: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty
    }

    // MARK: – Body
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    infoCard
                    companyCard
                    clientTeamCard
                    phaseCard
                    scheduleBudgetCard
                    if let error = projectManager.errorMessage {
                        errorView(error)
                    }
                }
                .padding(.top, 8)
                .background(Color(.systemGroupedBackground))
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("New Project")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", role: .cancel) { dismiss() }
                        .foregroundStyle(.red)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(action: { Task { await saveProject() } }) {
                        isSaving ? AnyView(ProgressView().scaleEffect(0.8)) : AnyView(Text("Create").fontWeight(.semibold))
                    }
                    .disabled(!isFormValid || isSaving)
                }
            }
            .task {
                await loadReferenceData()
                if let initialLocation = initialLocation, location.isEmpty {
                    location = initialLocation
                }
            }
            .sheet(isPresented: $showingPhaseEditor) {
                PhaseDraftEditor(phase: phaseToEditIndex.flatMap { draftPhases[$0] }) { newPhase, delete in
                    if delete {
                        if let idx = phaseToEditIndex { draftPhases.remove(at: idx) }
                    } else {
                        if let idx = phaseToEditIndex { draftPhases[idx] = newPhase } else { draftPhases.append(newPhase) }
                    }
                    phaseToEditIndex = nil
                }
            }
        }
    }

    // MARK: – Cards
    private var infoCard: some View {
        CardView {
            VStack(alignment: .leading, spacing: 16) {
                labeledField("Project Name", text: $name, placeholder: "Enter name")
                labeledField("Description", text: $descriptionText, placeholder: "Enter description", axis: .vertical)
                labeledField("Location", text: $location, placeholder: "Enter location")
            }
        }
    }

    private var companyCard: some View {
        CardView {
            VStack(alignment: .leading, spacing: 16) {
                pickerField(title: "Company", icon: "building.2.fill", selection: $selectedCompanyId, placeholder: "Select company (optional)", list: availableCompanies.map { ($0.id, $0.name) })
            }
        }
    }

    private var clientTeamCard: some View {
        CardView {
            VStack(alignment: .leading, spacing: 16) {
                pickerField(title: "Client", icon: "person.fill", selection: $selectedClient, placeholder: "Select client", list: availableClients.map { ($0.id, $0.displayName) })
                pickerField(title: "Team", icon: "person.3.fill", selection: $selectedTeam, placeholder: "Select team", list: availableTeams.map { ($0.id, $0.name) })
                Button {
                    Task { await createTeamAndSelect() }
                } label: {
                    Label("Create New Team", systemImage: "plus.circle.fill")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.blue)
                }
                .padding(.leading, 4)
            }
        }
    }

    private var phaseCard: some View {
        CardView {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Phases")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button {
                        phaseToEditIndex = nil
                        showingPhaseEditor = true
                    } label: {
                        Image(systemName: "plus.circle.fill").foregroundStyle(.blue)
                    }
                }
                if draftPhases.isEmpty {
                    Text("No phases added").font(.footnote).foregroundStyle(.secondary)
                } else {
                    ForEach(Array(draftPhases.enumerated()), id: \.offset) { idx, p in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(p.name).font(.body.weight(.medium))
                                if let start = p.startDate, let end = p.endDate {
                                    Text("\(dateFormatter.string(from: start)) – \(dateFormatter.string(from: end))")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            Spacer()
                            Button {
                                phaseToEditIndex = idx
                                showingPhaseEditor = true
                            } label: {
                                Image(systemName: "pencil").foregroundStyle(.blue)
                            }
                        }
                        .padding(8)
                        .background(Color(.tertiarySystemGroupedBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                }
            }
        }
    }

    // MARK: – Helpers
    private func createTeamAndSelect() async {
        let companies = (try? await CompanySupabaseService.shared.fetchCompanies()) ?? []
        guard companies.count == 1, let companyId = companies.first?.id else { return }
        guard let team = await teamManager.createTeamInstant(companyId: companyId) else { return }
        if !availableTeams.contains(where: { $0.id == team.id }) {
            availableTeams.insert(team, at: 0)
        }
        selectedTeam = team.id
    }

    private var scheduleBudgetCard: some View {
        CardView {
            VStack(alignment: .leading, spacing: 16) {
                // Schedule
                VStack(alignment: .leading, spacing: 10) {
                    Text("Start Date & End Date")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                    DatePicker("Start", selection: $startDate, displayedComponents: .date)
                        .datePickerStyle(.compact)
                        .tint(.blue)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Color(.tertiarySystemGroupedBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    DatePicker("End", selection: $endDate, displayedComponents: .date)
                        .datePickerStyle(.compact)
                        .tint(.blue)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Color(.tertiarySystemGroupedBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                // Budget
                VStack(alignment: .leading, spacing: 8) {
                    Text("Budget")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                    HStack {
                        TextField("0", text: $budgetAmount)
                            .keyboardType(.decimalPad)
                            .textFieldStyle(.plain)
                            .frame(maxWidth: .infinity)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(Color(.tertiarySystemGroupedBackground))
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                        Picker("Unit", selection: $budgetUnit) {
                            ForEach(budgetUnits, id: \.self) { Text($0) }
                        }
                        .pickerStyle(MenuPickerStyle())
                    }
                }
            }
        }
    }

    // MARK: – Helper UI Builders
    private func labeledField(_ title: String, text: Binding<String>, placeholder: String, axis: Axis = .horizontal) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)
            if axis == .vertical {
                TextField(placeholder, text: text, axis: .vertical)
                    .font(.body)
                    .textFieldStyle(.plain)
                    .lineLimit(3...6)
                    .padding(12)
                    .background(fieldBG)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            } else {
                TextField(placeholder, text: text)
                    .font(.body)
                    .textFieldStyle(.plain)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(fieldBG)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
        }
    }

    private func pickerField(title: String, icon: String, selection: Binding<UUID?>, placeholder: String, list: [(UUID, String)]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)
            Menu {
                Picker("", selection: selection) {
                    Text("None").tag(UUID?.none)
                    ForEach(list, id: \.0) { item in Text(item.1).tag(Optional(item.0)) }
                }
            } label: {
                HStack {
                    Image(systemName: icon).foregroundStyle(Color.accentColor)
                    Text(selection.wrappedValue.flatMap { id in list.first { $0.0 == id }?.1 } ?? placeholder)
                        .foregroundStyle(selection.wrappedValue == nil ? .secondary : .primary)
                    Spacer()
                    Image(systemName: "chevron.up.chevron.down").font(.caption).foregroundStyle(.secondary)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(fieldBG)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
        }
    }

    private func CardView<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        content()
            .padding()
            .background(cardBG)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .padding(.horizontal)
    }

    private func errorView(_ message: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill").foregroundColor(.red)
            Text(message)
                .font(.callout)
                .foregroundColor(.red)
        }
        .padding()
        .background(Color.red.opacity(0.1))
        .cornerRadius(8)
        .padding(.horizontal)
    }

    // MARK: – Data Loading
    private func loadReferenceData() async {
        isSaving = true
        async let usersLoad: Void = {
            do {
                let users = try await userManager.fetchAllUsers()
                availableClients = users.filter { $0.role == .user }
            } catch {
                print("AddProjectSheet – failed to load users: \(error)")
            }
        }()
        async let teamsLoad: Void = {
            do {
                let teams = try await teamManager.fetchAllTeams()
                availableTeams = teams
            } catch {
                print("AddProjectSheet – failed to load teams: \(error)")
            }
        }()
        async let companiesLoad: Void = {
            do {
                availableCompanies = try await CompanySupabaseService.shared.fetchCompanies()
            } catch {
                print("AddProjectSheet – failed to load companies: \(error)")
            }
        }()
        _ = await (usersLoad, teamsLoad, companiesLoad)
        isSaving = false
    }

    // MARK: – Saving
    private func saveProject() async {
        guard isFormValid else { return }
        isSaving = true
        let projectId = UUID()
        // Basic project object
        let project = Project(
            id: projectId,
            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            description: descriptionText.isEmpty ? nil : descriptionText.trimmed,
            location: location.isEmpty ? nil : location.trimmed,
            assignedManagerId: nil, // Manager assignment remains separate
            companyId: selectedCompanyId,
            isActive: true
        )
        let success = await projectManager.createProject(project)
        if success {
            // Team assignment
            if let teamId = selectedTeam {
                _ = await teamManager.assignTeamToProject(teamId: teamId, projectId: projectId)
            }
            // Phases creation
            for phase in draftPhases {
                do {
                    let livePhase = ProjectPhase(projectId: projectId, name: phase.name, startDate: phase.startDate, endDate: phase.endDate, description: phase.description)
                    try await phaseService.createPhase(livePhase)
                } catch {
                    print("Failed to create phase \(phase.name): \(error)")
                }
            }
            onCreated?(project)
            dismiss()
        }
        isSaving = false
    }

    // MARK: – Helpers
    private var dateFormatter: DateFormatter {
        let f = DateFormatter()
        f.dateStyle = .medium
        return f
    }

    // DraftPhase helper struct used before we have a project ID
    struct DraftPhase: Identifiable, Equatable {
        let id: UUID = UUID()
        var name: String
        var startDate: Date? = nil
        var endDate: Date? = nil
        var description: String? = nil
    }
}

// MARK: - PhaseDraftEditor
/// Inline sheet for creating / editing draft phases (local only)
fileprivate struct PhaseDraftEditor: View {
    var phase: AddProjectSheet.DraftPhase?
    var onComplete: (AddProjectSheet.DraftPhase, Bool) -> Void // Bool = delete?
    @Environment(\.dismiss) private var dismiss

    @State private var name: String = ""
    @State private var start: Date? = nil
    @State private var end: Date? = nil
    @State private var descriptionText: String = ""

    init(phase: AddProjectSheet.DraftPhase?, onSave: @escaping (AddProjectSheet.DraftPhase, Bool) -> Void) {
        self.phase = phase
        self.onComplete = onSave
        _name = State(initialValue: phase?.name ?? "")
        _start = State(initialValue: phase?.startDate)
        _end = State(initialValue: phase?.endDate)
        _descriptionText = State(initialValue: phase?.description ?? "")
    }

    var body: some View {
        NavigationView {
            Form {
                Section("Details") {
                    TextField("Phase name", text: $name)
                    DatePicker("Start", selection: Binding(get: { start ?? Date() }, set: { start = $0 }), displayedComponents: .date)
                    DatePicker("End", selection: Binding(get: { end ?? Date() }, set: { end = $0 }), displayedComponents: .date)
                }
                Section("Description") {
                    TextEditor(text: $descriptionText).frame(minHeight: 120)
                }
                if phase != nil {
                    Section {
                        Button(role: .destructive) { submit(delete: true) } label: {
                            HStack { Spacer(); Text("Delete Phase"); Spacer() }
                        }
                    }
                }
            }
            .navigationTitle(phase == nil ? "New Phase" : "Edit Phase")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { submit() }.disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }

    private func submit(delete: Bool = false) {
        var ph = phase ?? AddProjectSheet.DraftPhase(name: name)
        ph.name = name
        ph.startDate = start
        ph.endDate = end
        ph.description = descriptionText
        onComplete(ph, delete)
        dismiss()
    }
}

// String trim helpers moved to Core/Extensions/String+Trim.swift 
