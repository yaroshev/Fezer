import SwiftUI

struct ClockInOutControlsSection: View {
    let user: User
    @ObservedObject var clockInOutManager: ClockInOutManager
    let onReturnToolsTap: () -> Void
    
    var body: some View {
        VStack(spacing: 16) {
            // Main Action Buttons
            HStack(spacing: 16) {
                // Clock In/Out Button
                Button(action: {
                    if clockInOutManager.isClockedIn {
                        clockInOutManager.startClockOutProcess()
                    } else {
                        clockInOutManager.startClockInProcess()
                    }
                }) {
                    Text(clockInOutManager.isClockedIn ? "Clock Out" : "Clock In")
                        .font(.headline)
                        .fontWeight(.semibold)
                        .foregroundColor(clockInOutManager.isClockedIn ? .red : .green)
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .background(Color.clear)
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(clockInOutManager.isClockedIn ? Color.red : Color.green, lineWidth: 2)
                        )
                        .shadow(
                            color: clockInOutManager.isClockedIn ? .red.opacity(0.3) : .green.opacity(0.3),
                            radius: 8,
                            x: 0,
                            y: 0
                        )
                }
                
                // History Button
                Button(action: {
                    clockInOutManager.showHistory = true
                }) {
                    Image(systemName: "clock.arrow.circlepath")
                        .font(.title2)
                        .foregroundColor(.blue)
                        .frame(width: 50, height: 50)
                        .background(Color.clear)
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(Color.blue, lineWidth: 2)
                        )
                        .shadow(
                            color: .blue.opacity(0.25),
                            radius: 6,
                            x: 0,
                            y: 0
                        )
                }
            }
            .padding(.horizontal)
            
            // Switch Project Button (shown when clocked in)
            if clockInOutManager.isClockedIn {
                Button(action: {
                    clockInOutManager.showSwitchProject = true
                }) {
                    HStack {
                        Text("Switch Project")
                            .font(.subheadline)
                            .fontWeight(.medium)
                        
                        Spacer()
                        
                        Image(systemName: "chevron.down")
                            .font(.subheadline)
                            .fontWeight(.medium)
                    }
                    .foregroundColor(.orange)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .padding(.horizontal, 16)
                    .background(Color.clear)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(Color.orange, lineWidth: 2)
                    )
                }
                .padding(.horizontal)
            }
        }
    }
} 