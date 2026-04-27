//
//  FezerApp.swift
//  Fezer
//

import SwiftUI

@main
struct FezerApp: App {
    @UIApplicationDelegateAdaptor(FezerAppDelegate.self) private var appDelegate
    @StateObject private var authManager = AuthManager.shared
    @StateObject private var scanCoordinator = ScanDeepLinkCoordinator()
    @StateObject private var pendingDeepLinks = PendingDeepLinkState()

    init() {
        let mem = 64 * 1024 * 1024 // 64 MB
        let disk = 512 * 1024 * 1024 // 512 MB
        URLCache.shared = URLCache(memoryCapacity: mem, diskCapacity: disk, directory: nil)
    }

    var body: some Scene {
        WindowGroup {
            FezerRootView()
                .environmentObject(authManager)
                .environmentObject(scanCoordinator)
                .environmentObject(pendingDeepLinks)
        }
    }
}
