import SwiftUI

struct HomeView: View {
    let user: User
    @Binding var selectedTab: Int
    @StateObject private var clockInOutManager = ClockInOutManager.shared
    
    var body: some View {
        NavigationView {
            VStack {
                // Widgets Section at the top
                HomeWidgetsContainer(
                    user: user,
                    clockInOutManager: clockInOutManager,
                    onToolsWidgetTap: {
                        // Navigate to tools tab
                        selectedTab = 1
                    },
                    onReturnToolsTap: {
                        // Navigate to tools tab for returning tools
                        selectedTab = 1
                    }
                )
                .padding(.top, 20)
                
                Spacer()
                
                // Clock In/Out Controls at the bottom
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
                .padding(.bottom, 40)
            }
            .navigationTitle("Home")
            .sheet(isPresented: $clockInOutManager.showClockInFlow) {
                ClockInFlowView(user: user)
            }
            .sheet(isPresented: $clockInOutManager.showClockOutFlow) {
                ClockOutFlowView(user: user)
            }
            .sheet(isPresented: $clockInOutManager.showHistory) {
                HistoryView(user: user)
            }
            .sheet(isPresented: $clockInOutManager.showSwitchProject) {
                SwitchProjectView(user: user)
            }
            .sheet(isPresented: $clockInOutManager.showToolReturnWarning) {
                ToolReturnWarningView(onReturnToolsTap: {
                    // Navigate to tools tab for returning tools
                    selectedTab = 1
                })
            }
            .onAppear {
                // Check for active session when home view appears
                Task {
                    await clockInOutManager.refreshActiveSession()
                }
            }
        }
    }
    
    private func formatTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
}

// Keep the original TimerView for backward compatibility if needed elsewhere
struct TimerView: View {
    let startTime: Date
    @State private var currentTime = Date()
    
    var body: some View {
        VStack {
            Text("Time Worked")
                .font(.headline)
                .foregroundColor(.secondary)
            
            Text(timeWorked)
                .font(.largeTitle)
                .fontWeight(.bold)
                .foregroundColor(.primary)
        }
        .onAppear {
            Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { _ in
                currentTime = Date()
            }
        }
    }
    
    private var timeWorked: String {
        let interval = currentTime.timeIntervalSince(startTime)
        
        // Ensure we always show positive time
        let absInterval = abs(interval)
        let hours = Int(absInterval) / 3600
        let minutes = Int(absInterval) % 3600 / 60
        let seconds = Int(absInterval) % 60
        
        return String(format: "%02d:%02d:%02d", hours, minutes, seconds)
    }
}

struct HomeView_Previews: PreviewProvider {
    static var previews: some View {
        HomeView(
            user: User(
                id: UUID(),
                email: "user@example.com",
                firstName: "John",
                lastName: "Doe",
                role: .client
            ),
            selectedTab: .constant(0)
        )
    }
} 