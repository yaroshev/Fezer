//
//  PushTokenSyncService.swift
//  Fezer
//

import Auth
import Foundation
import Supabase
import UIKit
import UserNotifications

/// Manages APNs device token registration in `api.device_tokens`.
///
/// - Supports multiple devices per user (each device gets its own row).
/// - Tracks sandbox vs production per token so the Edge Function sends to the correct APNs host.
/// - Falls back to `user_metadata.apns_device_token` for backwards compat during migration.
@MainActor
final class PushTokenSyncService {
    static let shared = PushTokenSyncService()

    private let client = SupabaseService.shared.supabaseClient
    private var lastSyncedHex: String?

    private init() {}

    func registerForRemoteNotifications() {
        Task {
            let center = UNUserNotificationCenter.current()
            let settings = await center.notificationSettings()
            switch settings.authorizationStatus {
            case .notDetermined:
                let granted = (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
                if granted { UIApplication.shared.registerForRemoteNotifications() }
            case .authorized, .provisional, .ephemeral:
                UIApplication.shared.registerForRemoteNotifications()
            default:
                debugLog("PushTokenSyncService: notification permission denied")
            }
        }
    }

    func unregisterFromRemoteNotifications() {
        UIApplication.shared.unregisterForRemoteNotifications()
    }

    /// Upserts the device token into `api.device_tokens` and legacy `user_metadata`.
    func syncDeviceTokenToAuth(_ deviceToken: Data) async {
        do {
            _ = try await client.auth.session
        } catch {
            debugLog("PushTokenSyncService: skip sync — no session")
            return
        }

        let hex = deviceToken.map { String(format: "%02x", $0) }.joined()
        guard !hex.isEmpty else { return }

        if hex == lastSyncedHex { return }

        let environment = Self.currentAPNsEnvironment

        do {
            try await client.schema("api").from("device_tokens")
                .upsert([
                    "user_id": client.auth.currentUser?.id.uuidString ?? "",
                    "token": hex,
                    "platform": "ios",
                    "environment": environment,
                    "is_active": "true",
                    "last_used_at": ISO8601DateFormatter().string(from: Date())
                ] as [String: String],
                onConflict: "user_id,token")
                .execute()
            lastSyncedHex = hex
            debugLog("PushTokenSyncService: token upserted (\(environment))")
        } catch {
            debugLog("PushTokenSyncService: device_tokens upsert failed: \(error)")
        }

        // Legacy path — keep user_metadata in sync during migration
        do {
            try await client.auth.update(
                user: UserAttributes(data: ["apns_device_token": .string(hex)])
            )
        } catch {
            debugLog("PushTokenSyncService: legacy metadata update failed: \(error)")
        }
    }

    /// Deactivates this device's token and clears legacy metadata. Call **before** `signOut()`.
    func clearDeviceTokenFromAuth() async {
        do {
            _ = try await client.auth.session
        } catch { return }

        if let hex = lastSyncedHex {
            do {
                try await client.schema("api").from("device_tokens")
                    .update(["is_active": "false"] as [String: String])
                    .eq("token", value: hex)
                    .execute()
            } catch {
                debugLog("PushTokenSyncService: deactivate token failed: \(error)")
            }
        }

        do {
            try await client.auth.update(
                user: UserAttributes(data: ["apns_device_token": .null])
            )
        } catch {
            debugLog("PushTokenSyncService: legacy metadata clear failed: \(error)")
        }

        lastSyncedHex = nil
    }

    // MARK: - APNs Environment Detection

    /// Returns `"sandbox"` for debug/Xcode builds, `"production"` for TestFlight/App Store.
    static var currentAPNsEnvironment: String {
        #if DEBUG
        return "sandbox"
        #else
        if let url = Bundle.main.appStoreReceiptURL,
           url.lastPathComponent == "sandboxReceipt" {
            return "sandbox"
        }
        return "production"
        #endif
    }
}
