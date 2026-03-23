import Foundation
import SwiftUI

@MainActor
final class ScannerLogic: ObservableObject {
    @Published var scannedTools: [Tool] = []
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var successMessage: String?
    @Published var userCache: [UUID: User] = [:]

    /// Set when scanning a tool the user doesn't have access to.
    /// The view layer shows a restricted-access card instead of a dead end.
    @Published var restrictedTool: ResolvedScannedTool?

    private let toolService = ToolService.shared
    private let bundleService = ToolBundleService.shared
    private let swapService = SwapRequestService.shared
    private let sharingService = ToolSharingService.shared

    let user: User
    var onSuccessfulOperation: (() -> Void)?
    var onJoinRequestSent: (() -> Void)?

    init(user: User) {
        self.user = user
    }

    // MARK: - Scanning

    func scan(qrCode rawCode: String) {
        guard !isLoading else { return }

        var code = rawCode.trimmingCharacters(in: .whitespacesAndNewlines)
        if let url = URL(string: code), let extracted = QRCodeService.extractCode(from: url) {
            code = extracted
        }
        guard !code.isEmpty else { return }

        let isBundle = code.hasPrefix("BUNDLE-")

        if !isBundle && scannedTools.contains(where: { $0.qrCode == code }) {
            errorMessage = "Already scanned"
            return
        }

        isLoading = true
        errorMessage = nil
        restrictedTool = nil

        Task {
            do {
                if isBundle {
                    try await handleBundleScan(code)
                } else if let tool = try await toolService.fetch(byQRCode: code) {
                    handleScannedTool(tool)
                } else {
                    try await handleRestrictedScan(code)
                }
            } catch {
                errorMessage = "Scan failed: \(error.localizedDescription)"
            }
            isLoading = false
        }
    }

    /// Resolves a tool the user can't normally see via RLS.
    /// Shows public metadata and offers a path to gain access.
    private func handleRestrictedScan(_ code: String) async throws {
        let resolved = try await sharingService.resolveScannedTool(qrCode: code)

        if !resolved.found {
            errorMessage = "Not found in inventory"
            return
        }

        if resolved.has_access == true, let toolId = resolved.toolUUID {
            if let tool = try await toolService.fetch(byId: toolId) {
                handleScannedTool(tool)
                return
            }
        }

        restrictedTool = resolved
    }

    /// Request to join the company that owns a restricted tool.
    func requestToJoinCompany(for resolved: ResolvedScannedTool, message: String? = nil) async {
        guard let companyId = resolved.companyUUID else { return }

        isLoading = true
        do {
            _ = try await CompanyJoinRequestService.shared.createJoinRequest(
                companyId: companyId,
                message: message ?? "I'd like access to your team's tools",
                source: .qrScan,
                sourceToolId: resolved.toolUUID
            )
            restrictedTool = nil
            successMessage = "Request sent to \(resolved.company_name ?? "the company"). You'll be notified when approved."
            onJoinRequestSent?()
        } catch {
            errorMessage = "Could not send request: \(error.localizedDescription)"
        }
        isLoading = false
    }

    func dismissRestricted() {
        restrictedTool = nil
    }

    private func handleBundleScan(_ code: String) async throws {
        guard let bundle = try await bundleService.fetch(byQRCode: code) else {
            errorMessage = "Bundle not found"
            return
        }
        let tools = try await bundleService.fetchTools(inBundle: bundle.id)
        if tools.isEmpty {
            errorMessage = "\(bundle.name) is empty"
            return
        }
        var added = 0
        for tool in tools {
            if !scannedTools.contains(where: { $0.id == tool.id }) {
                scannedTools.append(tool)
                added += 1
                if let assignedId = tool.assignedTo, userCache[assignedId] == nil {
                    Task { await cacheUser(assignedId) }
                }
            }
        }
        if added > 0 {
            successMessage = "\(bundle.name) — \(added) tool\(added == 1 ? "" : "s") added"
        } else {
            errorMessage = "All tools from \(bundle.name) already scanned"
        }
    }

    private func handleScannedTool(_ tool: Tool) {
        guard !scannedTools.contains(where: { $0.id == tool.id }) else {
            errorMessage = "Already scanned"
            return
        }
        scannedTools.append(tool)
        if let assignedId = tool.assignedTo, userCache[assignedId] == nil {
            Task { await cacheUser(assignedId) }
        }
        errorMessage = nil
    }

    // MARK: - Tool Categories

    var availableTools: [Tool] { scannedTools.filter { $0.status == .available } }
    var myTools: [Tool] { scannedTools.filter { $0.status == .checkedOut && $0.assignedTo == user.id } }
    var othersTools: [Tool] { scannedTools.filter { $0.status == .checkedOut && $0.assignedTo != user.id } }
    var brokenTools: [Tool] { scannedTools.filter { $0.status == .maintenance } }

    // MARK: - Actions

    func takeAvailable() {
        let tools = availableTools
        guard !tools.isEmpty else { return }
        Task { await performOperation(tools: tools, operation: .checkout) }
    }

    func returnMine() {
        let tools = myTools
        guard !tools.isEmpty else { return }
        Task { await performOperation(tools: tools, operation: .checkin) }
    }

    func requestSwap() {
        let tools = othersTools
        guard !tools.isEmpty else { return }
        let byHolder = Dictionary(grouping: tools) { $0.assignedTo! }
        Task { await performSwapRequest(byHolder) }
    }

    func removeTool(_ tool: Tool) {
        scannedTools.removeAll { $0.id == tool.id }
        if scannedTools.isEmpty { errorMessage = nil; successMessage = nil }
    }

    func clearAll() {
        scannedTools.removeAll()
        errorMessage = nil
        successMessage = nil
    }

    // MARK: - Display Helpers

    func statusDisplay(for tool: Tool) -> String {
        switch tool.status {
        case .available: return "Available"
        case .checkedOut:
            guard let assignedTo = tool.assignedTo else { return "Checked out" }
            return assignedTo == user.id ? "Checked out by you" : "Used by \(userDisplay(for: assignedTo))"
        case .maintenance: return "Damaged"
        case .lost: return "Missing"
        case .low: return "Low Stock"
        }
    }

    func userDisplay(for userId: UUID) -> String {
        if userId == user.id { return "You" }
        return userCache[userId]?.displayName ?? "Unknown User"
    }

    // MARK: - Private

    private enum Operation {
        case checkout, checkin
        var label: String { self == .checkout ? "check out" : "return" }
    }

    private func performOperation(tools: [Tool], operation: Operation) async {
        guard !isLoading else { return }
        isLoading = true
        errorMessage = nil
        successMessage = nil

        do {
            let message: String
            switch operation {
            case .checkout:
                let result = try await toolService.batchCheckOut(tools, to: user.id, notes: "Checked out via scanner")
                message = result.message
            case .checkin:
                let result = try await toolService.batchCheckIn(tools, by: user.id, notes: "Returned via scanner")
                message = result.message
            }

            clearAll()
            successMessage = message
            onSuccessfulOperation?()

            DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
                self?.successMessage = nil
            }
        } catch {
            errorMessage = "Failed to \(operation.label): \(error.localizedDescription)"
        }

        isLoading = false
    }

    private func performSwapRequest(_ byHolder: [UUID: [Tool]]) async {
        guard !isLoading else { return }
        isLoading = true
        errorMessage = nil
        successMessage = nil

        do {
            var count = 0
            for (holderId, tools) in byHolder {
                _ = try await swapService.createSwapRequest(
                    requesterId: user.id,
                    currentHolderId: holderId,
                    toolIds: tools.map(\.id),
                    message: "Requesting to swap \(tools.count) tool(s)"
                )
                count += tools.count
            }
            clearAll()
            successMessage = "Swap request sent for \(count) tool(s). You'll be notified when approved."
            onSuccessfulOperation?()
        } catch {
            errorMessage = "Failed to create swap request: \(error.localizedDescription)"
        }

        isLoading = false
    }

    private func cacheUser(_ userId: UUID) async {
        do {
            let response = try await SupabaseService.shared.supabaseClient
                .from("users")
                .select("id, email, first_name, last_name, role")
                .eq("id", value: userId.uuidString)
                .single()
                .execute()
            if let data = try? JSONDecoder().decode(UserLookupResponse.self, from: response.data) {
                userCache[userId] = User(
                    id: UUID(uuidString: data.id) ?? userId,
                    email: data.email,
                    firstName: data.first_name,
                    lastName: data.last_name,
                    role: User.UserRole(rawValue: data.role) ?? .user
                )
                return
            }
        } catch { }
        userCache[userId] = User(id: userId, email: "unknown@example.com", firstName: nil, lastName: nil, role: .user)
    }
}

typealias UniversalScannerLogic = ScannerLogic

// MARK: - User Lookup

struct UserLookupResponse: Codable {
    let id: String
    let email: String
    let first_name: String?
    let last_name: String?
    let role: String
}

// Keep old names available
typealias UserResponse = UserLookupResponse
typealias UniversalScannerUserResponse = UserLookupResponse
