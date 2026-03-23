import SwiftUI

struct DeveloperView: View {
    let user: User
    @EnvironmentObject private var scanCoordinator: ScanDeepLinkCoordinator
    @State private var selectedTab = 0

    var body: some View {
        TabView(selection: $selectedTab) {
            DeveloperHomeTab(user: user)
                .tabItem { Label("Home", systemImage: "hammer.fill") }
                .tag(0)
            DeveloperToolsTab(user: user)
                .tabItem { Label("Tools", systemImage: "wrench.and.screwdriver") }
                .tag(1)
            DeveloperDiagnosticsTab()
                .tabItem { Label("Diagnostics", systemImage: "waveform.path.ecg") }
                .tag(2)
            ProfileView(user: user)
                .tabItem { Label("Profile", systemImage: "person.fill") }
                .tag(3)
        }
        .fullScreenCover(item: Binding(
            get: { scanCoordinator.scannerDestination },
            set: { scanCoordinator.scannerDestination = $0 }
        )) { dest in
            ScannerView(user: user, initialScanCode: dest.code)
                .onDisappear { scanCoordinator.clear() }
        }
    }
}

// MARK: - Developer Home
struct DeveloperHomeTab: View {
    let user: User
    @State private var confirmSignOut = false
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 24) {
                    // Header
                    VStack(spacing: 8) {
                        Text("Developer Dashboard")
                            .font(.largeTitle)
                            .fontWeight(.bold)
                        Text("Build, test, and debug Fezer")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    .padding(.top, 20)
                    
                    // Quick Links
                    VStack(spacing: 12) {
                        DeveloperFeatureRow(
                            title: "API Explorer",
                            description: "Query any table live against Supabase",
                            icon: "network",
                            destination: AnyView(APIExplorerView())
                        )
                        DeveloperFeatureRow(
                            title: "System Cortex",
                            description: "Live pulse, data explorer, query engine, anomaly scanner",
                            icon: "brain.head.profile",
                            destination: AnyView(SystemCortexView())
                        )
                        DeveloperFeatureRow(
                            title: "DB Diagnostics",
                            description: "Check tables, policies, RLS, and data integrity",
                            icon: "stethoscope",
                            destination: AnyView(DatabaseDiagnosticsView())
                        )
                        DeveloperFeatureRow(
                            title: "Environment",
                            description: "App info, backend config, and active session",
                            icon: "gear",
                            destination: AnyView(EnvironmentConfigView())
                        )
                    }
                    .padding(.horizontal, 20)
                    
                    Spacer(minLength: 40)
                }
            }
            .navigationTitle("Developer")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Sign Out") { confirmSignOut = true }
                }
            }
            .alert("Sign Out?", isPresented: $confirmSignOut) {
                Button("Cancel", role: .cancel) {}
                Button("Sign Out", role: .destructive) {
                    Task { await AuthManager.shared.signOut() }
                }
            } message: {
                Text("You will return to the login screen.")
            }
        }
    }
}

// MARK: - Developer Tools
struct DeveloperToolsTab: View {
    let user: User
    
    var body: some View {
        NavigationView {
            List {
                Section("Environment") {
                    NavigationLink(destination: EnvironmentConfigView()) {
                        Label("Environment Config", systemImage: "gear")
                    }
                }
                Section("Data") {
                    NavigationLink(destination: APIExplorerView()) {
                        Label("API Explorer", systemImage: "network")
                    }
                    NavigationLink(destination: DatabaseDiagnosticsView()) {
                        Label("DB Diagnostics", systemImage: "stethoscope")
                    }
                }
            }
            .navigationTitle("Tools")
        }
    }
}

// MARK: - Diagnostics
struct DeveloperDiagnosticsTab: View {
    @State private var logs: [String] = []
    @State private var isCollecting = false
    
    var body: some View {
        NavigationView {
            VStack(spacing: 12) {
                HStack {
                    Text("Runtime Logs")
                        .font(.headline)
                    Spacer()
                    Button(isCollecting ? "Stop" : "Collect") {
                        isCollecting.toggle()
                    }
                    .buttonStyle(.bordered)
                }
                .padding(.horizontal)
                
                List(logs, id: \.self) { line in
                    Text(line)
                        .font(.system(.caption, design: .monospaced))
                }
            }
            .navigationTitle("Diagnostics")
        }
    }
}

// MARK: - Reusable Row
struct DeveloperFeatureRow: View {
    let title: String
    let description: String
    let icon: String
    let destination: AnyView
    
    var body: some View {
        NavigationLink(destination: destination) {
            HStack(spacing: 16) {
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.indigo)
                    .frame(width: 50, height: 50)
                    .overlay(
                        Image(systemName: icon)
                            .foregroundColor(.white)
                            .font(.system(size: 24, weight: .medium))
                    )
                
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.headline)
                        .fontWeight(.semibold)
                        .foregroundColor(.primary)
                    Text(description)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .foregroundColor(Color(UIColor.tertiaryLabel))
                    .font(.system(size: 14, weight: .medium))
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
            .background(Color(.systemGray6))
            .cornerRadius(16)
        }
        .buttonStyle(PlainButtonStyle())
    }
}


struct DeveloperView_Previews: PreviewProvider {
    static var previews: some View {
        DeveloperView(user: User(
            id: UUID(),
            email: "dev@example.com",
            firstName: "Dev",
            lastName: "User",
            role: .developer
        ))
        .environmentObject(ScanDeepLinkCoordinator())
    }
}


