import SwiftUI

// MARK: - Home Access: Bulk Create Tasks Sheet
// Minimal UI: quantity + base title + priority (+ optional due date).
// Status is derived from the currently selected tab in `TasksView`.
struct BulkCreateTasksSheet: View {
    struct Config {
        let quantity: Int
        let baseTitle: String
        let priority: FezerTaskPriority
        let dueDate: Date?
    }

    let initialStatus: FezerTaskStatus
    let onCreate: (Config) -> Void

    @Environment(\.dismiss) private var dismiss

    @State private var quantity: Int = 5
    @State private var baseTitle: String = "New Task"
    @State private var priority: FezerTaskPriority = .medium
    @State private var setDueDate: Bool = false
    @State private var dueDate: Date = Date()

    var body: some View {
        NavigationStack {
            Form {
                Section("Quantity") {
                    Stepper(value: $quantity, in: 1...25, step: 1) {
                        Text("\(quantity) tasks")
                    }
                }

                Section("Title") {
                    TextField("Base title", text: $baseTitle)
                        .textInputAutocapitalization(.sentences)
                }

                Section("Priority") {
                    Picker("Priority", selection: $priority) {
                        ForEach(FezerTaskPriority.allCases, id: \.self) { p in
                            Text(p.displayName).tag(p)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                Section("Due Date (Optional)") {
                    Toggle("Set due date", isOn: $setDueDate)
                    DatePicker(
                        "Due",
                        selection: $dueDate,
                        displayedComponents: [.date, .hourAndMinute]
                    )
                    .datePickerStyle(.compact)
                    .disabled(!setDueDate)
                }
            }
            .navigationTitle("Bulk Add")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Create") {
                        let trimmed = baseTitle.trimmingCharacters(in: .whitespacesAndNewlines)
                        let safe = trimmed.isEmpty ? "New Task" : trimmed

                        onCreate(
                            Config(
                                quantity: quantity,
                                baseTitle: safe,
                                priority: priority,
                                dueDate: setDueDate ? dueDate : nil
                            )
                        )
                        dismiss()
                    }
                    .disabled(baseTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
        .presentationDetents([.medium])
    }
}

