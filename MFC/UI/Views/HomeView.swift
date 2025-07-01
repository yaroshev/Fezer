import SwiftUI

struct HomeView: View {
    let user: User
    @Binding var selectedTab: Int
    @StateObject private var clockInOutManager = ClockInOutManager.shared
    @State private var showingTaskManagement = false
    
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
                    },
                    onTaskWidgetTap: {
                        // Show task management screen
                        showingTaskManagement = true
                    },
                    onSuppliesWidgetTap: {
                        // Supplies widget handles its own presentation
                        // No navigation needed - it shows a sheet
                    }
                )
                .padding(.top, 20)
                
                Spacer()
                
                // Clock In/Out Controls at the bottom
                ClockInOutControlsSection(
                    user: user,
                    clockInOutManager: clockInOutManager,
                    onReturnToolsTap: {
                        // Navigate to tools tab for returning tools
                        selectedTab = 1
                    }
                )
                .padding(.bottom, 20)
            }
            .navigationTitle("Welcome, \(user.displayName)")
            .navigationBarTitleDisplayMode(.large)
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
            .sheet(isPresented: $showingTaskManagement) {
                TaskListView(user: user)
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