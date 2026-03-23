import SwiftUI

struct JoinRequestsView: View {
    let company: Company

    @State private var requests: [CompanyJoinRequest] = []
    @State private var teams: [Team] = []
    @State private var isLoading = true
    @State private var selectedRequest: CompanyJoinRequest?
    @State private var approveRole = "member"
    @State private var approveTeamId: UUID?
    @State private var error: String?

    var body: some View {
        Group {
            if isLoading {
                ProgressView()
            } else if requests.isEmpty {
                ContentUnavailableView(
                    "No Pending Requests",
                    systemImage: "person.badge.clock",
                    description: Text("Join requests from new users will appear here.")
                )
            } else {
                List {
                    ForEach(requests) { request in
                        requestRow(request)
                    }
                }
            }
        }
        .navigationTitle("Join Requests")
        .task { await load() }
        .sheet(item: $selectedRequest) { request in
            approveSheet(request)
        }
    }

    // MARK: - Row

    private func requestRow(_ request: CompanyJoinRequest) -> some View {
        HStack(spacing: 12) {
            Image(systemName: request.source.icon)
                .font(.title3)
                .foregroundStyle(.blue)
                .frame(width: 36)

            VStack(alignment: .leading, spacing: 4) {
                Text(request.userName ?? request.userEmail ?? "Unknown")
                    .font(.subheadline.weight(.medium))

                if let message = request.message {
                    Text(message)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }

                HStack(spacing: 6) {
                    Text(request.source.displayName)
                        .font(.caption2)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.blue.opacity(0.1))
                        .clipShape(Capsule())

                    Text(request.createdAt, style: .relative)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            HStack(spacing: 8) {
                Button {
                    selectedRequest = request
                } label: {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.title2)
                        .foregroundStyle(.green)
                }

                Button {
                    Task { await deny(request) }
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title2)
                        .foregroundStyle(.red)
                }
            }
            .buttonStyle(.plain)
        }
        .padding(.vertical, 4)
    }

    // MARK: - Approve Sheet

    private func approveSheet(_ request: CompanyJoinRequest) -> some View {
        NavigationStack {
            Form {
                Section("User") {
                    LabeledContent("Name", value: request.userName ?? "Unknown")
                    if let email = request.userEmail {
                        LabeledContent("Email", value: email)
                    }
                }

                Section("Assign Role") {
                    Picker("Role", selection: $approveRole) {
                        Text("Member").tag("member")
                        Text("Admin").tag("admin")
                        Text("Viewer").tag("viewer")
                    }
                }

                if !teams.isEmpty {
                    Section("Assign Team (Optional)") {
                        Picker("Team", selection: $approveTeamId) {
                            Text("None").tag(nil as UUID?)
                            ForEach(teams) { team in
                                Text(team.name).tag(team.id as UUID?)
                            }
                        }
                    }
                }

                Section {
                    Button("Approve") {
                        Task { await approve(request) }
                    }
                    .fontWeight(.semibold)
                }
            }
            .navigationTitle("Approve Request")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { selectedRequest = nil }
                }
            }
        }
        .presentationDetents([.medium])
    }

    // MARK: - Actions

    private func load() async {
        isLoading = true
        do {
            async let r = CompanyJoinRequestService.shared.fetchPendingRequests(for: company.id)
            async let t = TeamSupabaseService.shared.fetchTeams(for: company.id)
            requests = try await r
            teams = (try? await t) ?? []
        } catch {
            self.error = error.localizedDescription
        }
        isLoading = false
    }

    private func approve(_ request: CompanyJoinRequest) async {
        let result = try? await CompanyJoinRequestService.shared.approve(
            requestId: request.id,
            role: approveRole,
            teamId: approveTeamId
        )
        if result?.success == true {
            requests.removeAll { $0.id == request.id }
            selectedRequest = nil
        }
    }

    private func deny(_ request: CompanyJoinRequest) async {
        let result = try? await CompanyJoinRequestService.shared.deny(requestId: request.id)
        if result?.success == true {
            requests.removeAll { $0.id == request.id }
        }
    }
}
