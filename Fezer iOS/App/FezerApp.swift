//
//  FezerApp.swift
//  Fezer
//

import SwiftUI

@main
struct FezerApp: App {
    @StateObject private var authManager = AuthManager.shared
    @StateObject private var scanCoordinator = ScanDeepLinkCoordinator()
    @State private var pendingInviteToken: String? = nil
    @State private var pendingTaskId: UUID? = nil
    @State private var pendingCompanyJoinToken: String? = nil
    
    init() {
        // Increase HTTP cache for image-heavy views to reduce egress and speed up gallery
        let mem = 64 * 1024 * 1024 // 64 MB
        let disk = 512 * 1024 * 1024 // 512 MB
        URLCache.shared = URLCache(memoryCapacity: mem, diskCapacity: disk, directory: nil)
    }
    
    var body: some Scene {
        WindowGroup {
            Group {
                if authManager.isRestoringSession {
                    // Show loading screen while checking for existing session
                    SessionRestorationView()
                } else if authManager.isAuthenticated {
                    authManager.routeToUserView()
                } else {
                    WelcomeView()
                }
            }
            .sheet(isPresented: .init(
                get: { pendingInviteToken != nil },
                set: { if $0 == false { pendingInviteToken = nil; UserDefaults.standard.removeObject(forKey: "pendingInviteToken") } }
            )) {
                if let token = pendingInviteToken {
                    TaskInvitePromptView(token: token)
                }
            }
            .sheet(isPresented: .init(
                get: { pendingTaskId != nil },
                set: { if $0 == false { pendingTaskId = nil; UserDefaults.standard.removeObject(forKey: "pendingTaskId") } }
            )) {
                if let id = pendingTaskId {
                    TaskDeepLinkLoaderView(taskId: id) { pendingTaskId = nil }
                }
            }
            .sheet(isPresented: .init(
                get: { pendingCompanyJoinToken != nil },
                set: { if $0 == false { pendingCompanyJoinToken = nil; UserDefaults.standard.removeObject(forKey: "pendingCompanyJoinToken") } }
            )) {
                if let token = pendingCompanyJoinToken {
                    CompanyJoinPromptView(token: token) { pendingCompanyJoinToken = nil }
                }
            }
            .environmentObject(scanCoordinator)
            .onOpenURL { url in
                #if DEBUG
                print("[DeepLink] onOpenURL: \(url.absoluteString)")
                #endif
                handleDeepLink(url)
            }
            .onContinueUserActivity(NSUserActivityTypeBrowsingWeb) { activity in
                if let url = activity.webpageURL {
                    #if DEBUG
                    print("[DeepLink] onContinueUserActivity: \(url.absoluteString)")
                    #endif
                    handleDeepLink(url)
                }
            }
            .alert("Account Deactivated", isPresented: .init(
                get: { authManager.pendingReactivation != nil },
                set: { if !$0 { Task { await authManager.cancelReactivation() } } }
            )) {
                Button("Reactivate Account") {
                    Task { await authManager.reactivateAccount() }
                }
                Button("Cancel", role: .cancel) {
                    Task { await authManager.cancelReactivation() }
                }
            } message: {
                if let deactivatedAt = authManager.pendingReactivation?.deactivatedAt {
                    let daysLeft = max(0, 30 - Calendar.current.dateComponents([.day], from: deactivatedAt, to: Date()).day!)
                    Text("Your account was deactivated. You have \(daysLeft) days to reactivate before your data is permanently deleted.")
                } else {
                    Text("Your account has been deactivated. Reactivate to regain access.")
                }
            }
            .task {
                if let saved = UserDefaults.standard.string(forKey: "pendingInviteToken"), !saved.isEmpty {
                    pendingInviteToken = saved
                }
                if let savedTask = UserDefaults.standard.string(forKey: "pendingTaskId"), let id = UUID(uuidString: savedTask) {
                    pendingTaskId = id
                }
                if let savedJoin = UserDefaults.standard.string(forKey: "pendingCompanyJoinToken"), !savedJoin.isEmpty {
                    pendingCompanyJoinToken = savedJoin
                }
                if let saved = UserDefaults.standard.string(forKey: "pendingToolScanCode"), !saved.isEmpty,
                   authManager.currentUser != nil {
                    UserDefaults.standard.removeObject(forKey: "pendingToolScanCode")
                    scanCoordinator.presentScanner(withCode: saved)
                }
            }
            .onChange(of: authManager.isAuthenticated) { _, isAuth in
                if isAuth, let saved = UserDefaults.standard.string(forKey: "pendingToolScanCode"), !saved.isEmpty {
                    UserDefaults.standard.removeObject(forKey: "pendingToolScanCode")
                    scanCoordinator.presentScanner(withCode: saved)
                }
            }
        }
    }
}

private extension FezerApp {
    func handleDeepLink(_ url: URL) {
        if let token = extractCompanyJoinToken(from: url) {
            pendingCompanyJoinToken = token
            UserDefaults.standard.set(token, forKey: "pendingCompanyJoinToken")
        } else if let token = extractInviteToken(from: url) {
            pendingInviteToken = token
            UserDefaults.standard.set(token, forKey: "pendingInviteToken")
        } else if let taskId = extractTaskId(from: url) {
            pendingTaskId = taskId
            UserDefaults.standard.set(taskId.uuidString, forKey: "pendingTaskId")
        } else if let code = QRCodeService.extractCode(from: url) {
            UserDefaults.standard.set(code, forKey: "pendingToolScanCode")
            if authManager.currentUser != nil {
                scanCoordinator.presentScanner(withCode: code)
            }
        }
    }

    func extractCompanyJoinToken(from url: URL) -> String? {
        if url.scheme?.hasPrefix("me.fezer") == true, url.host == "join" {
            return url.pathComponents.filter { $0 != "/" }.first
        }
        if let host = url.host, host.contains("fezer.app") {
            let parts = url.pathComponents
            if let idx = parts.firstIndex(of: "join"), parts.indices.contains(idx + 1) {
                return parts[idx + 1]
            }
        }
        return nil
    }

    func extractInviteToken(from url: URL) -> String? {
        // Support custom scheme: me.fezer://invite/<token>
        if url.scheme?.hasPrefix("me.fezer") == true {
            if url.host == "invite" {
                let parts = url.pathComponents.filter { $0 != "/" }
                return parts.first
            }
        }
        // Support universal links: https://fezer.app/invite/<token>
        if let host = url.host, host.contains("fezer.app") {
            let parts = url.pathComponents
            if let inviteIdx = parts.firstIndex(of: "invite"), parts.indices.contains(inviteIdx + 1) {
                return parts[inviteIdx + 1]
            }
            if let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems,
               let token = items.first(where: { $0.name == "token" })?.value, !token.isEmpty {
                return token
            }
        }
        return nil
    }

    func extractTaskId(from url: URL) -> UUID? {
        if url.scheme?.hasPrefix("me.fezer") == true {
            if url.host == "tasks" {
                let parts = url.pathComponents.filter { $0 != "/" }
                return parts.first.flatMap { UUID(uuidString: $0) }
            }
        }
        if let host = url.host, host.contains("fezer.app") {
            let parts = url.pathComponents
            if let idx = parts.firstIndex(of: "tasks"), parts.indices.contains(idx + 1) {
                return UUID(uuidString: parts[idx + 1])
            }
        }
        return nil
    }
}

// MARK: - Task Deep Link Loader
struct TaskDeepLinkLoaderView: View {
    let taskId: UUID
    var onDismiss: () -> Void
    @State private var task: TaskDetailed?
    @State private var isLoading = true
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationView {
            Group {
                if isLoading {
                    ProgressView("Loading task…").padding()
                } else if let task = task {
                    TaskDetailSheet(task: task) { onDismiss() }
                } else {
                    VStack(spacing: 12) {
                        Image(systemName: "exclamationmark.triangle").foregroundColor(.orange)
                        Text("Task not found or no access").foregroundColor(.secondary)
                        Button("Close") { onDismiss() }
                    }.padding()
                }
            }
            .navigationTitle("Task")
            .navigationBarTitleDisplayMode(.inline)
        }
        .task { await load() }
    }
    
    private func load() async {
        defer { isLoading = false }
        // Require authentication to resolve access via shared view
        guard let user = AuthManager.shared.currentUser else {
            task = nil
            return
        }
        // First, try the shared view (RLS-safe for collaborators)
        if let sharedTask = try? await TaskShareService.shared.fetchSharedTask(taskId: taskId, userId: user.id) {
            task = sharedTask
            return
        }
        // If not found via shared view, we likely have no access; do not query tasks_detailed to avoid RLS error
        task = nil
    }
}

struct SessionRestorationView: View {
    @Environment(\.colorScheme) var colorScheme
    
    var body: some View {
        GeometryReader { geometry in
            ZStack {
                Color(UIColor.systemBackground)
                    .ignoresSafeArea(.all)
                
                VStack(spacing: 0) {
                    Spacer(minLength: 60)
                    
                    // Logo - Better sized and positioned
                    Image("Logo")
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(maxWidth: min(geometry.size.width * 0.9, 600))
                        .padding(.horizontal, 20)
                    
                    Spacer(minLength: 80)
                    
                    // Loading indicator at bottom
                    VStack(spacing: 20) {
                        ProgressView()
                            .scaleEffect(1.5)
                        
                        Text("Loading...")
                            .font(.headline)
                            .foregroundColor(.secondary)
                    }
                    .padding(.bottom, 60)
                }
            }
        }
    }
} 
