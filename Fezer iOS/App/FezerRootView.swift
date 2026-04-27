//
//  FezerRootView.swift
//  Fezer
//

import SwiftUI
import UIKit

struct FezerRootView: View {
    @EnvironmentObject private var authManager: AuthManager
    @EnvironmentObject private var scanCoordinator: ScanDeepLinkCoordinator
    @EnvironmentObject private var pendingDeepLinks: PendingDeepLinkState

    var body: some View {
        Group {
            if authManager.isRestoringSession {
                SessionRestorationView()
            } else if authManager.isAuthenticated {
                authManager.routeToUserView()
            } else {
                WelcomeView()
            }
        }
        .sheet(isPresented: Binding(
            get: { pendingDeepLinks.pendingInviteToken != nil },
            set: { if !$0 { pendingDeepLinks.clearInvite() } }
        )) {
            if let token = pendingDeepLinks.pendingInviteToken {
                TaskInvitePromptView(token: token)
            }
        }
        // Task deep links / push: `TabbedHomeContainerView` → `OrbViewModel` (Plan + action card); see `UserTabView` comment
        .sheet(isPresented: Binding(
            get: { pendingDeepLinks.pendingCompanyJoinToken != nil },
            set: { if !$0 { pendingDeepLinks.clearCompanyJoin() } }
        )) {
            if let token = pendingDeepLinks.pendingCompanyJoinToken {
                CompanyJoinPromptView(token: token) { pendingDeepLinks.clearCompanyJoin() }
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
        .alert("Account Deactivated", isPresented: Binding(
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
            pendingDeepLinks.restoreFromUserDefaults()
            applyPendingNotificationDeepLinks()
            pendingDeepLinks.consumePendingToolScanIfLoggedIn(
                currentUser: authManager.currentUser,
                scanCoordinator: scanCoordinator
            )
        }
        .onReceive(NotificationCenter.default.publisher(for: NotificationNames.remoteNotificationOpened)) { note in
            guard authManager.isAuthenticated,
                  let result = note.userInfo?["deepLink"] as? FezerDeepLinkResult else { return }
            FezerAppDelegate.discardPendingDeepLink(result)
            pendingDeepLinks.apply(result, currentUser: authManager.currentUser, scanCoordinator: scanCoordinator)
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
            applyPendingNotificationDeepLinks()
        }
        .onChange(of: authManager.isAuthenticated) { _, isAuth in
            if isAuth {
                applyPendingNotificationDeepLinks()
                pendingDeepLinks.consumePendingToolScanIfLoggedIn(
                    currentUser: authManager.currentUser,
                    scanCoordinator: scanCoordinator
                )
            }
        }
    }

    private func handleDeepLink(_ url: URL) {
        guard let result = FezerDeepLinkRouter.parse(url) else { return }
        pendingDeepLinks.apply(result, currentUser: authManager.currentUser, scanCoordinator: scanCoordinator)
    }

    private func applyPendingNotificationDeepLinks() {
        guard authManager.isAuthenticated else { return }
        for result in FezerAppDelegate.consumePendingDeepLinks() {
            pendingDeepLinks.apply(result, currentUser: authManager.currentUser, scanCoordinator: scanCoordinator)
        }
    }
}
