import SwiftUI

/// Sheet to create or edit a tool inspection template (custom form fields).
struct InspectionFormBuilderSheet: View {
    let tool: Tool
    var existingTemplate: ToolInspectionTemplate?
    var onSaved: () -> Void
    var onDismiss: () -> Void

    @State private var name: String
    @State private var fields: [InspectionFieldDefinition]
    @State private var defaultReminderDays: Int
    @State private var isSaving = false
    @State private var errorMessage: String?
    @State private var showAddField = false
    @State private var editingField: InspectionFieldDefinition?

    init(tool: Tool, existingTemplate: ToolInspectionTemplate? = nil, onSaved: @escaping () -> Void, onDismiss: @escaping () -> Void) {
        self.tool = tool
        self.existingTemplate = existingTemplate
        self.onSaved = onSaved
        self.onDismiss = onDismiss
        _name = State(initialValue: existingTemplate?.name ?? "\(tool.name) Inspection")
        _fields = State(initialValue: existingTemplate?.fields ?? [])
        _defaultReminderDays = State(initialValue: existingTemplate?.defaultReminderDays ?? 30)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Form Name", text: $name)
                        .textInputAutocapitalization(.words)
                    Stepper(value: $defaultReminderDays, in: 1...365, step: 7) {
                        HStack {
                            Text("Default Reminder")
                            Spacer()
                            Text("\(defaultReminderDays) days")
                                .foregroundStyle(.secondary)
                        }
                    }
                } header: {
                    Text("Form Settings")
                }

                Section {
                    ForEach(fields) { field in
                        fieldRow(field)
                    }
                    .onDelete(perform: deleteFields)
                    Button {
                        addField()
                    } label: {
                        Label("Add Field", systemImage: "plus.circle.fill")
                            .foregroundStyle(Color.accentColor)
                    }
                } header: {
                    Text("Fields")
                } footer: {
                    Text("Add text, number, photo, or dropdown fields to capture inspection data.")
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Inspection Form")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { onDismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        Task { await save() }
                    }
                    .disabled(isSaving || name.trimmingCharacters(in: .whitespaces).isEmpty)
                    .fontWeight(.semibold)
                }
            }
            .alert("Error", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
                Button("OK", role: .cancel) { errorMessage = nil }
            } message: {
                Text(errorMessage ?? "Unknown error")
            }
            .sheet(item: $editingField) { field in
                FieldEditorSheet(field: field) { updated in
                    if let idx = fields.firstIndex(where: { $0.id == updated.id }) {
                        fields[idx] = updated
                    }
                    editingField = nil
                } onDismiss: {
                    editingField = nil
                }
            }
        }
    }

    private func fieldRow(_ field: InspectionFieldDefinition) -> some View {
        Button {
            editingField = field
        } label: {
            HStack(spacing: 12) {
                Image(systemName: field.type.icon)
                    .font(.system(size: 15))
                    .foregroundStyle(.secondary)
                    .frame(width: 28, height: 28)
                    .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Color(.tertiarySystemFill)))
                VStack(alignment: .leading, spacing: 2) {
                    Text(field.label)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.primary)
                    Text(field.type.displayName + (field.required ? " • Required" : ""))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.vertical, 4)
        }
        .buttonStyle(.plain)
    }

    private func addField() {
        let newField = InspectionFieldDefinition(type: .text, label: "New Field", required: false)
        fields.append(newField)
        editingField = newField
    }

    private func deleteFields(at offsets: IndexSet) {
        fields.remove(atOffsets: offsets)
    }

    private func save() async {
        guard let userId = await MainActor.run(body: { AuthManager.shared.currentUser?.id }) else {
            errorMessage = "You must be signed in"
            return
        }
        isSaving = true
        defer { isSaving = false }
        do {
            if var existing = existingTemplate {
                existing.name = name.trimmingCharacters(in: .whitespaces)
                existing.fields = fields
                existing.defaultReminderDays = defaultReminderDays
                _ = try await ToolInspectionService.shared.updateTemplate(existing)
            } else {
                let template = ToolInspectionTemplate(
                    toolId: tool.id,
                    createdBy: userId,
                    name: name.trimmingCharacters(in: .whitespaces),
                    fields: fields,
                    defaultReminderDays: defaultReminderDays
                )
                _ = try await ToolInspectionService.shared.createTemplate(template)
            }
            onSaved()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

// MARK: - Field Editor Sheet

private struct FieldEditorSheet: View {
    let field: InspectionFieldDefinition
    var onSave: (InspectionFieldDefinition) -> Void
    var onDismiss: () -> Void

    @State private var label: String
    @State private var type: InspectionFieldType
    @State private var required: Bool
    @State private var optionsText: String

    init(field: InspectionFieldDefinition, onSave: @escaping (InspectionFieldDefinition) -> Void, onDismiss: @escaping () -> Void) {
        self.field = field
        self.onSave = onSave
        self.onDismiss = onDismiss
        _label = State(initialValue: field.label)
        _type = State(initialValue: field.type)
        _required = State(initialValue: field.required)
        _optionsText = State(initialValue: (field.options ?? []).joined(separator: ", "))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Label", text: $label)
                    Picker("Type", selection: $type) {
                        ForEach(InspectionFieldType.allCases, id: \.self) { t in
                            Label(t.displayName, systemImage: t.icon).tag(t)
                        }
                    }
                    Toggle("Required", isOn: $required)
                    if type == .dropdown {
                        TextField("Options (comma-separated)", text: $optionsText)
                            .textInputAutocapitalization(.never)
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Edit Field")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { onDismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        var updated = field
                        updated.label = label.trimmingCharacters(in: .whitespaces)
                        updated.type = type
                        updated.required = required
                        updated.options = type == .dropdown
                            ? optionsText.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
                            : nil
                        onSave(updated)
                    }
                    .fontWeight(.semibold)
                    .disabled(label.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }
}
