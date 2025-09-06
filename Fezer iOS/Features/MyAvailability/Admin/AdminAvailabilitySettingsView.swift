import SwiftUI

struct AdminAvailabilitySettingsView: View {
    @AppStorage("defaultAvailabilityStart") private var startSeconds: Double = 7 * 3600 // 07:00
    @AppStorage("defaultAvailabilityEnd")   private var endSeconds: Double = 15 * 3600 + 30 * 60 // 15:30
    @Environment(\.dismiss) private var dismiss
    
    private var startDate: Date {
        Date(timeIntervalSince1970: startSeconds)
    }
    private var endDate: Date {
        Date(timeIntervalSince1970: endSeconds)
    }
    
    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("Standard Workday")) {
                    DatePicker("Start", selection: Binding(
                        get: { startDate },
                        set: { startSeconds = $0.timeIntervalSince1970 }
                    ), displayedComponents: .hourAndMinute)
                    DatePicker("End", selection: Binding(
                        get: { endDate },
                        set: { endSeconds = $0.timeIntervalSince1970 }
                    ), displayedComponents: .hourAndMinute)
                }
            }
            .navigationTitle("Availability Defaults")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
    }
} 