import SwiftUI

struct ShareToolSheet: View {
    private let tools: [Tool]
    @Environment(\.dismiss) private var dismiss

    @State private var searchQuery = ""
    @State private var searchResults: [User] = []
    @State private var selectedUser: User?
    @State private var accessLevel: ToolAccessGrant.AccessLevel = .checkout
    @State private var expiresInDays: Int? = nil
    @State private var isSharing = false
    @State private var shareSummary: ShareSummary?
    @State private var existingGrants: [ToolAccessGrant] = []
    @State private var error: String?

    private let expiryOptions: [(String, Int?)] = [
        ("No expiry", nil),
        ("1 day", 1),
        ("1 week", 7),
        ("1 month", 30),
        ("3 months", 90),
    ]

    init(tool: Tool) {
        self.tools = [tool]
    }

    init(tools: [Tool]) {
        self.tools = tools
    }

    private var primaryTool: Tool? { tools.first }
    private var isBulkShare: Bool { tools.count > 1 }
    private var shareTitle: String {
        if let tool = primaryTool, tools.count == 1 {
            return "Share \(tool.name)"
        }
        return "Share \(tools.count) Tools"
    }

    private var shareButtonTitle: String {
        tools.count == 1 ? "Share Tool" : "Share \(tools.count) Tools"
    }

    var body: some View {
        NavigationStack {
            Form {
                if let summary = shareSummary {
                    summarySection(summary)
                } else {
                    shareFormSections
                }

                if !isBulkShare && !existingGrants.isEmpty {
                    existingGrantsSection
                }
            }
            .navigationTitle(shareTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
            .task {
                guard !isBulkShare else { return }
                await loadGrants()
            }
        }
    }

    // MARK: - Form

    @ViewBuilder
    private var shareFormSections: some View {
        if isBulkShare {
            Section("Selected Tools") {
                ForEach(Array(tools.prefix(5)), id: \.id) { tool in
                    Text(tool.name)
                }
                if tools.count > 5 {
                    Text("+\(tools.count - 5) more")
                        .foregroundStyle(.secondary)
                }
            }
        }

        Section("Share With") {
            TextField("Search by name or email", text: $searchQuery)
                .autocapitalization(.none)
                .onChange(of: searchQuery) { _, newValue in
                    Task { await searchUsers(query: newValue) }
                }

            if !searchResults.isEmpty {
                ForEach(searchResults) { user in
                    Button {
                        selectedUser = user
                        searchQuery = user.displayName
                        searchResults = []
                    } label: {
                        HStack {
                            VStack(alignment: .leading) {
                                Text(user.displayName)
                                    .font(.subheadline)
                                    .foregroundStyle(.primary)
                                Text(user.email)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            if selectedUser?.id == user.id {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(.green)
                            }
                        }
                    }
                }
            }
        }

        Section("Access Level") {
            ForEach(ToolAccessGrant.AccessLevel.allCases) { level in
                HStack {
                    Image(systemName: level.icon)
                        .foregroundStyle(accessLevel == level ? .blue : .secondary)
                        .frame(width: 24)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(level.displayName)
                            .font(.subheadline.weight(accessLevel == level ? .semibold : .regular))
                        Text(level.subtitle)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    if accessLevel == level {
                        Image(systemName: "checkmark").foregroundStyle(.blue)
                    }
                }
                .contentShape(Rectangle())
                .onTapGesture { accessLevel = level }
            }
        }

        Section("Duration") {
            ForEach(expiryOptions, id: \.0) { label, days in
                HStack {
                    Text(label)
                    Spacer()
                    if expiresInDays == days {
                        Image(systemName: "checkmark").foregroundStyle(.blue)
                    }
                }
                .contentShape(Rectangle())
                .onTapGesture { expiresInDays = days }
            }
        }

        Section {
            Button(action: share) {
                HStack {
                    if isSharing { ProgressView().tint(.white) }
                    Text(shareButtonTitle).fontWeight(.semibold)
                }
                .frame(maxWidth: .infinity)
            }
            .disabled(selectedUser == nil || isSharing)
        }

        if let error {
            Section {
                Text(error).foregroundStyle(.red).font(.caption)
            }
        }
    }

    // MARK: - Success

    @ViewBuilder
    private func summarySection(_ summary: ShareSummary) -> some View {
        Section {
            VStack(spacing: 16) {
                Image(systemName: summary.iconName)
                    .font(.system(size: 44))
                    .foregroundStyle(summary.tint)
                Text(summary.title)
                    .font(.title3.weight(.semibold))
                Text(summary.message)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
        }

        if !summary.failures.isEmpty {
            Section(summary.successCount > 0 ? "Not Shared" : "Failed") {
                ForEach(summary.failures) { failure in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(failure.toolName)
                            .font(.subheadline.weight(.semibold))
                        Text(failure.message)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    // MARK: - Existing Grants

    private var existingGrantsSection: some View {
        Section("Currently Shared With") {
            ForEach(existingGrants) { grant in
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(grant.grantedToName ?? "User")
                            .font(.subheadline)
                        HStack(spacing: 4) {
                            Text(grant.accessLevel.displayName)
                                .font(.caption2)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.blue.opacity(0.1))
                                .clipShape(Capsule())

                            if grant.isExpired {
                                Text("Expired")
                                    .font(.caption2)
                                    .foregroundStyle(.red)
                            } else if let exp = grant.expiresAt {
                                Text("Expires \(exp, style: .relative)")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    Spacer()
                    Button {
                        Task { await revoke(grant) }
                    } label: {
                        Text("Revoke")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.red)
                    }
                }
            }
        }
    }

    // MARK: - Actions

    private func share() {
        guard let user = selectedUser else { return }
        isSharing = true
        error = nil
        shareSummary = nil
        Task {
            var successes: [String] = []
            var failures: [ShareFailure] = []

            for tool in tools {
                do {
                    let result = try await ToolSharingService.shared.shareTool(
                        toolId: tool.id,
                        userId: user.id,
                        accessLevel: accessLevel,
                        expiresInDays: expiresInDays
                    )

                    if result.success {
                        successes.append(result.tool_name ?? tool.name)
                    } else {
                        failures.append(
                            ShareFailure(
                                toolName: tool.name,
                                message: result.error ?? "Share failed"
                            )
                        )
                    }
                } catch {
                    failures.append(
                        ShareFailure(
                            toolName: tool.name,
                            message: error.localizedDescription
                        )
                    )
                }
            }

            if !isBulkShare, !successes.isEmpty {
                await loadGrants()
            }

            let summary = ShareSummary(
                successfulToolNames: successes,
                failures: failures,
                totalCount: tools.count
            )

            if summary.successCount == 0 {
                error = failures.first?.message ?? "Share failed"
            }

            shareSummary = summary
            isSharing = false
        }
    }

    private func searchUsers(query: String) async {
        guard query.count >= 2 else {
            searchResults = []
            return
        }
        let results = await SearchService.shared.search(query: query, limit: 10)
        searchResults = results.people
    }

    private func loadGrants() async {
        guard let tool = primaryTool else {
            existingGrants = []
            return
        }
        existingGrants = (try? await ToolSharingService.shared.fetchGrantsForTool(tool.id)) ?? []
    }

    private func revoke(_ grant: ToolAccessGrant) async {
        try? await ToolSharingService.shared.revokeGrant(grant.id)
        await loadGrants()
    }
}

private struct ShareFailure: Identifiable {
    let id = UUID()
    let toolName: String
    let message: String
}

private struct ShareSummary {
    let successfulToolNames: [String]
    let failures: [ShareFailure]
    let totalCount: Int

    var successCount: Int { successfulToolNames.count }

    var iconName: String {
        if successCount == totalCount {
            return "checkmark.circle.fill"
        } else if successCount > 0 {
            return "exclamationmark.triangle.fill"
        } else {
            return "xmark.circle.fill"
        }
    }

    var tint: Color {
        if successCount == totalCount {
            return .green
        } else if successCount > 0 {
            return .orange
        } else {
            return .red
        }
    }

    var title: String {
        if totalCount == 1 {
            return successCount == 1 ? "Tool Shared" : "Share Failed"
        }
        if successCount == totalCount {
            return "Tools Shared"
        } else if successCount > 0 {
            return "Partially Shared"
        } else {
            return "Share Failed"
        }
    }

    var message: String {
        if totalCount == 1 {
            if successCount == 1 {
                return "\(successfulToolNames.first ?? "The tool") has been shared successfully."
            }
            return "The selected tool could not be shared."
        }
        if successCount == totalCount {
            return "\(successCount) tools have been shared successfully."
        } else if successCount > 0 {
            return "\(successCount) of \(totalCount) tools were shared successfully."
        } else {
            return "None of the selected tools could be shared."
        }
    }
}
