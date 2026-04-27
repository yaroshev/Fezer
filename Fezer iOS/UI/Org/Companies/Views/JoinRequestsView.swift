import SwiftUI

struct JoinRequestsView: View {
    let company: Company

    @State private var requests: [Store.AccessRequest] = []
    @State private var userCache: [UUID: User] = [:]
    @State private var isLoading = true
    @State private var selectedRequest: Store.AccessRequest?
    @State private var approveRole: OrgRole = .member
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

    private func requestRow(_ request: Store.AccessRequest) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "qrcode.viewfinder")
                .font(.title3)
                .foregroundStyle(.blue)
                .frame(width: 36)

            VStack(alignment: .leading, spacing: 4) {
                if let user = userCache[request.actor_id] {
                    Text(user.displayName)
                        .font(.subheadline.weight(.medium))
                } else {
                    Text("User")
                        .font(.subheadline.weight(.medium))
                        .redacted(reason: .placeholder)
                }

                if let message = request.payload.message, !message.isEmpty {
                    Text(message)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }

                HStack(spacing: 6) {
                    Text("QR Scan")
                        .font(.caption2)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.blue.opacity(0.1))
                        .clipShape(Capsule())

                    Text(request.occurred_at, style: .relative)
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

    private func approveSheet(_ request: Store.AccessRequest) -> some View {
        NavigationStack {
            Form {
                Section("User") {
                    if let user = userCache[request.actor_id] {
                        LabeledContent("Name", value: user.displayName)
                        LabeledContent("Email", value: user.email)
                    } else {
                        LabeledContent("ID", value: request.actor_id.uuidString.prefix(8) + "...")
                    }
                }

                Section("Assign Role") {
                    Picker("Role", selection: $approveRole) {
                        Text("Member").tag(OrgRole.member)
                        Text("Admin").tag(OrgRole.admin)
                        Text("Viewer").tag(OrgRole.viewer)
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
            async let r = Store.shared.fetchAccessRequests(orgId: company.id)
            requests = try await r

            for request in requests where userCache[request.actor_id] == nil {
                if let user = try? await Store.shared.lookupUser(request.actor_id) {
                    userCache[request.actor_id] = user
                }
            }
        } catch {
            self.error = error.localizedDescription
        }
        isLoading = false
    }

    private func approve(_ request: Store.AccessRequest) async {
        let success = (try? await Store.shared.respondAccessRequest(
            eventId: request.id,
            approved: true,
            role: approveRole
        )) ?? false
        if success {
            requests.removeAll { $0.id == request.id }
            selectedRequest = nil
        }
    }

    private func deny(_ request: Store.AccessRequest) async {
        let success = (try? await Store.shared.respondAccessRequest(
            eventId: request.id,
            approved: false
        )) ?? false
        if success {
            requests.removeAll { $0.id == request.id }
        }
    }
}
