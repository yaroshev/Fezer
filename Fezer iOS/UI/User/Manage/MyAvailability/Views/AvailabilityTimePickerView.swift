import SwiftUI

struct AvailabilityTimePickerView: View {
    let availability: Availability
    let onSave: ((Date, Date), Bool) -> Void
    let onCancel: () -> Void
    
    @State private var startTime: Date
    @State private var endTime: Date
    @State private var overtime: Bool
    
    init(
        availability: Availability,
        onSave: @escaping ((Date, Date), Bool) -> Void,
        onCancel: @escaping () -> Void
    ) {
        self.availability = availability
        self.onSave = onSave
        self.onCancel = onCancel
        _startTime = State(initialValue: availability.startTime ?? Calendar.current.date(bySettingHour: 8, minute: 0, second: 0, of: Date())!)
        _endTime = State(initialValue: availability.endTime ?? Calendar.current.date(bySettingHour: 17, minute: 0, second: 0, of: Date())!)
        _overtime = State(initialValue: availability.overtime)
    }
    
    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("Availability for \(availability.displayDate)")) {
                    DatePicker("Start", selection: $startTime, displayedComponents: .hourAndMinute)
                    DatePicker("End", selection: $endTime, displayedComponents: .hourAndMinute)
                    Toggle("Overtime Available", isOn: $overtime)
                }
            }
            .navigationTitle("Set Time")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { onCancel() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        onSave((startTime, endTime), overtime)
                    }
                }
            }
        }
    }
} 