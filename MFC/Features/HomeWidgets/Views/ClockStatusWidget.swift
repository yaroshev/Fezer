import SwiftUI

struct ClockStatusWidget: View {
    @ObservedObject var clockInOutManager: ClockInOutManager
    let title: String
    @State private var currentTime = Date()
    
    init(clockInOutManager: ClockInOutManager, title: String = "Clock Status") {
        self.clockInOutManager = clockInOutManager
        self.title = title
    }
    
    var body: some View {
        VStack(spacing: 12) {
            // Header
            HStack {
                Image(systemName: clockInOutManager.isClockedIn ? "clock.fill" : "clock")
                    .font(.title2)
                    .foregroundColor(clockInOutManager.isClockedIn ? .green : .gray)
                
                Text(title)
                    .font(.headline)
                    .fontWeight(.semibold)
                
                Spacer()
            }
            
            // Content
            VStack(spacing: 8) {
                if clockInOutManager.isClockedIn {
                    // Show live timer
                    Text(timeWorked)
                        .font(.title2)
                        .fontWeight(.bold)
                        .foregroundColor(.green)
                    
                    if let project = clockInOutManager.currentProject {
                        Text(project.name)
                            .font(.caption)
                            .fontWeight(.medium)
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                    }
                } else {
                    Text("Not Clocked In")
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.gray)
                    
                    Text("Tap to clock in")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, minHeight: 120)
        .background(Color(.systemBackground))
        .cornerRadius(16)
        .shadow(color: .black.opacity(0.1), radius: 4, x: 0, y: 2)
        .onTapGesture {
            if !clockInOutManager.isClockedIn {
                clockInOutManager.startClockInProcess()
            }
        }
        .onAppear {
            // Start timer for live updates
            Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { _ in
                currentTime = Date()
            }
        }
    }
    
    private var timeWorked: String {
        guard let startTime = clockInOutManager.clockInTime else {
            return "00:00:00"
        }
        
        let interval = currentTime.timeIntervalSince(startTime)
        let absInterval = abs(interval)
        let hours = Int(absInterval) / 3600
        let minutes = Int(absInterval) % 3600 / 60
        let seconds = Int(absInterval) % 60
        
        return String(format: "%02d:%02d:%02d", hours, minutes, seconds)
    }
}

struct ClockStatusWidget_Previews: PreviewProvider {
    static var previews: some View {
        VStack(spacing: 20) {
            ClockStatusWidget(clockInOutManager: ClockInOutManager.shared)
            ClockStatusWidget(clockInOutManager: ClockInOutManager.shared, title: "My Clock")
        }
        .padding()
        .background(Color(.systemGray6))
    }
} 