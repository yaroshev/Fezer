import SwiftUI

struct AttendanceSheet: View {
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationView {
            VStack(alignment: .leading, spacing: 20) {
                // Header Stats
                HStack(spacing: 20) {
                    StatBox(title: "Present", value: "12", color: .green)
                    StatBox(title: "Expected", value: "15", color: .blue)
                    StatBox(title: "Absent", value: "3", color: .red)
                }
                .padding(.top, 10)
                
                // Supervisor Info
                VStack(alignment: .leading, spacing: 12) {
                    Text("Supervisor")
                        .font(.headline)
                        .fontWeight(.semibold)
                    
                    HStack {
                        Circle()
                            .fill(Color.blue)
                            .frame(width: 40, height: 40)
                            .overlay(
                                Text("SW")
                                    .font(.subheadline)
                                    .fontWeight(.bold)
                                    .foregroundColor(.white)
                            )
                        
                        VStack(alignment: .leading) {
                            Text("Sarah Wilson")
                                .font(.subheadline)
                                .fontWeight(.medium)
                            Text("Project Manager")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        
                        Spacer()
                    }
                    .padding()
                    .background(Color(.systemGray6))
                    .cornerRadius(12)
                }
                
                // Teams
                VStack(alignment: .leading, spacing: 12) {
                    Text("Active Teams")
                        .font(.headline)
                        .fontWeight(.semibold)
                    
                    VStack(spacing: 8) {
                        TeamRow(name: "Electrical Team", members: 5, present: 4)
                        TeamRow(name: "Plumbing Team", members: 4, present: 4)
                        TeamRow(name: "General Construction", members: 6, present: 4)
                    }
                }
                
                Spacer()
            }
            .padding(20)
            .navigationTitle("Attendance Details")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}

struct StatBox: View {
    let title: String
    let value: String
    let color: Color
    
    var body: some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.title2)
                .fontWeight(.bold)
                .foregroundColor(color)
            Text(title)
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(Color(.systemGray6))
        .cornerRadius(12)
    }
}

struct TeamRow: View {
    let name: String
    let members: Int
    let present: Int
    
    var body: some View {
        HStack {
            VStack(alignment: .leading) {
                Text(name)
                    .font(.subheadline)
                    .fontWeight(.medium)
                Text("\(present)/\(members) present")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
            
            Circle()
                .fill(present == members ? Color.green : Color.orange)
                .frame(width: 8, height: 8)
        }
        .padding()
        .background(Color(.systemBackground))
        .cornerRadius(8)
    }
} 