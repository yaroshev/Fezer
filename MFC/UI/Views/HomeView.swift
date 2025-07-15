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
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text("Madness")
                        .font(.custom("aAsianNinja", size: 32))
                        .foregroundColor(.primary)
                }
            }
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
                TaskListView()
            }
            .onAppear {
                // Check for active session when home view appears
                Task {
                    await clockInOutManager.refreshActiveSession()
                }
                
                // ========== FONT DEBUGGING ==========
                print("🔍 FONT DEBUG START")
                
                // 1. List ALL available font families
                print("📝 Available font families:")
                for family in UIFont.familyNames.sorted() {
                    print("   Family: \(family)")
                    let fonts = UIFont.fontNames(forFamilyName: family)
                    for font in fonts {
                        print("     ↳ \(font)")
                        if font.lowercased().contains("ninja") || font.lowercased().contains("asian") {
                            print("       *** NINJA FONT FOUND! ***")
                        }
                    }
                }
                
                // 2. Try different font name variations
                let testNames = ["aAsianNinja", "a Asian Ninja", "Asian Ninja", "AsianNinja"]
                for name in testNames {
                    let font = UIFont(name: name, size: 24)
                    print("🧪 UIFont(name: \"\(name)\") → \(font != nil ? "✅ SUCCESS" : "❌ FAILED")")
                    if let font = font {
                        print("   Real name: \(font.fontName), Family: \(font.familyName)")
                    }
                }
                
                // 3. Check bundle resources
                let bundle = Bundle.main
                let fontPath = bundle.path(forResource: "aAsianNinja", ofType: "ttf")
                print("📦 Font in bundle: \(fontPath != nil ? "✅ FOUND" : "❌ MISSING")")
                if let path = fontPath {
                    print("   Path: \(path)")
                }
                
                // 4. List bundle resources containing "ninja"
                let allPaths = bundle.paths(forResourcesOfType: nil, inDirectory: nil)
                let ninjaPaths = allPaths.filter { $0.lowercased().contains("ninja") }
                print("🥷 Ninja files in bundle: \(ninjaPaths)")
                
                // 5. ADVANCED: Try to register and discover the font name
                if let fontPath = bundle.path(forResource: "aAsianNinja", ofType: "ttf"),
                   let fontData = NSData(contentsOfFile: fontPath),
                   let dataProvider = CGDataProvider(data: fontData),
                   let cgFont = CGFont(dataProvider) {
                    
                    // Try to get the font name
                    if let fontName = cgFont.postScriptName {
                        print("🎯 DISCOVERED FONT NAME: \(fontName)")
                        let discoveredFont = UIFont(name: String(fontName), size: 24)
                        print("🧪 UIFont(name: \"\(fontName)\") → \(discoveredFont != nil ? "✅ SUCCESS" : "❌ FAILED")")
                        
                        // Try to register the font manually
                        var error: Unmanaged<CFError>?
                        if CTFontManagerRegisterGraphicsFont(cgFont, &error) {
                            print("✅ Font registered successfully!")
                        } else {
                            if let error = error?.takeRetainedValue() {
                                print("❌ Font registration failed: \(error)")
                            }
                        }
                    } else {
                        print("❌ Could not get PostScript name from font")
                    }
                } else {
                    print("❌ Could not create CGFont from file")
                }
                
                print("🔍 FONT DEBUG END")
                // ========================================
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