import SwiftUI

struct CompanyInviteSheet: View {
    let company: Company
    @Environment(\.dismiss) private var dismiss

    @State private var selectedType: CompanyInvitation.InviteType = .link
    @State private var selectedRole = "member"
    @State private var email = ""
    @State private var selectedTeamId: UUID?
    @State private var maxUses: Int? = nil
    @State private var expiresInDays = 7
    @State private var teams: [Team] = []
    @State private var isCreating = false
    @State private var createdInvitation: CompanyInvitation?
    @State private var error: String?

    private let roles = ["member", "admin", "viewer"]

    var body: some View {
        NavigationStack {
            Form {
                if let invitation = createdInvitation {
                    successSection(invitation)
                } else {
                    configSection
                }
            }
            .navigationTitle("Invite to \(company.name)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
            .task { await loadTeams() }
        }
    }

    // MARK: - Config

    private var configSection: some View {
        Group {
            Section("Invite Method") {
                Picker("Method", selection: $selectedType) {
                    ForEach(CompanyInvitation.InviteType.allCases, id: \.self) { type in
                        Label(type.displayName, systemImage: type.icon).tag(type)
                    }
                }
                .pickerStyle(.segmented)

                if selectedType == .email {
                    TextField("Email address", text: $email)
                        .keyboardType(.emailAddress)
                        .textContentType(.emailAddress)
                        .autocapitalization(.none)
                }
            }

            Section("Role") {
                Picker("Role", selection: $selectedRole) {
                    Text("Member").tag("member")
                    Text("Admin").tag("admin")
                    Text("Viewer").tag("viewer")
                }
            }

            if !teams.isEmpty {
                Section("Team (Optional)") {
                    Picker("Auto-join team", selection: $selectedTeamId) {
                        Text("None").tag(nil as UUID?)
                        ForEach(teams) { team in
                            Text(team.name).tag(team.id as UUID?)
                        }
                    }
                }
            }

            Section("Options") {
                Picker("Expires in", selection: $expiresInDays) {
                    Text("1 day").tag(1)
                    Text("7 days").tag(7)
                    Text("30 days").tag(30)
                    Text("90 days").tag(90)
                }

                if selectedType != .email {
                    Toggle("Unlimited uses", isOn: Binding(
                        get: { maxUses == nil },
                        set: { maxUses = $0 ? nil : 1 }
                    ))
                }
            }

            Section {
                Button(action: createInvitation) {
                    HStack {
                        if isCreating {
                            ProgressView().tint(.white)
                        }
                        Text("Create Invitation")
                            .fontWeight(.semibold)
                    }
                    .frame(maxWidth: .infinity)
                }
                .disabled(isCreating || (selectedType == .email && email.isEmpty))
            }

            if let error {
                Section {
                    Text(error).foregroundStyle(.red).font(.caption)
                }
            }
        }
    }

    // MARK: - Success

    private func successSection(_ invitation: CompanyInvitation) -> some View {
        Section {
            VStack(spacing: 20) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 48))
                    .foregroundStyle(.green)

                Text("Invitation Created")
                    .font(.title3.weight(.semibold))

                VStack(spacing: 8) {
                    Text("Share this link:")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    Text(invitation.shareURL.absoluteString)
                        .font(.caption.monospaced())
                        .padding(12)
                        .background(Color(.tertiarySystemBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                        .textSelection(.enabled)
                }

                HStack(spacing: 12) {
                    ShareLink(item: invitation.shareURL) {
                        Label("Share", systemImage: "square.and.arrow.up")
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                            .background(Color.accentColor)
                            .foregroundStyle(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                    }

                    Button {
                        UIPasteboard.general.string = invitation.shareURL.absoluteString
                    } label: {
                        Label("Copy", systemImage: "doc.on.doc")
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                            .background(Color(.tertiarySystemBackground))
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                    }
                }

                if invitation.expiresAt > Date() {
                    Text("Expires \(invitation.expiresAt, style: .relative)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.vertical, 8)
        }
    }

    // MARK: - Actions

    private func createInvitation() {
        isCreating = true
        error = nil
        Task {
            do {
                createdInvitation = try await CompanyInvitationService.shared.createInvitation(
                    companyId: company.id,
                    inviteType: selectedType,
                    email: selectedType == .email ? email : nil,
                    role: selectedRole,
                    teamId: selectedTeamId,
                    maxUses: selectedType == .email ? 1 : maxUses,
                    expiresInDays: expiresInDays
                )
            } catch {
                self.error = error.localizedDescription
            }
            isCreating = false
        }
    }

    private func loadTeams() async {
        do {
            teams = try await TeamSupabaseService.shared.fetchTeams(for: company.id)
        } catch { }
    }
}
