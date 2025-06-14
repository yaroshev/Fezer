import SwiftUI

struct TaskDetailSheet: View {
    let taskNumber: Int
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationView {
            VStack(alignment: .leading, spacing: 20) {
                // Task Header
                VStack(alignment: .leading, spacing: 8) {
                    Text("Task #\(taskNumber)")
                        .font(.title)
                        .fontWeight(.bold)
                    
                    Text("Electrical Installation - Kitchen Area")
                        .font(.headline)
                        .foregroundColor(.secondary)
                }
                
                // Task Details
                VStack(alignment: .leading, spacing: 16) {
                    TaskDetailRow(label: "Assigned To", value: "John Smith, Mike Johnson")
                    TaskDetailRow(label: "Assigned By", value: "Sarah Wilson (Project Manager)")
                    TaskDetailRow(label: "Tools Required", value: "Drill, Wire strippers, Multimeter")
                    TaskDetailRow(label: "Timeline", value: "Started: Nov 15 | Due: Nov 20")
                    TaskDetailRow(label: "Status", value: "In Progress (60% complete)")
                }
                
                Spacer()
            }
            .padding(20)
            .navigationTitle("Task Details")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}

struct TaskDetailRow: View {
    let label: String
    let value: String
    
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.subheadline)
                .fontWeight(.semibold)
                .foregroundColor(.secondary)
            Text(value)
                .font(.body)
        }
    }
} 