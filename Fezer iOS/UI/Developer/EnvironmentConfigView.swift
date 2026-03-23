import SwiftUI

struct EnvironmentConfigView: View {
    @State private var sessionState: SessionState = .loading

    private enum SessionState {
        case loading
        case loaded(userId: String, email: String, role: String)
        case none
    }

    private var appVersion: String { Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "—" }
    private var buildNumber: String { Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "—" }
    private var bundleId: String { Bundle.main.bundleIdentifier ?? "—" }
    private var deviceModel: String { UIDevice.current.model }
    private var deviceName: String { UIDevice.current.name }
    private var systemVersion: String { UIDevice.current.systemVersion }
    private var idiom: String { UIDevice.current.userInterfaceIdiom == .pad ? "iPad" : "iPhone" }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                appSection
                backendSection
                deviceSection
                sessionSection
                Spacer(minLength: 40)
            }
            .padding(.horizontal, 16)
            .padding(.top, 10)
        }
        .navigationTitle("Environment")
        .navigationBarTitleDisplayMode(.inline)
        .task { await loadSession() }
    }

    // MARK: - Sections

    private var appSection: some View {
        configCard(title: "App", icon: "app.fill", color: .blue) {
            row(label: "Version", value: appVersion)
            divider
            row(label: "Build", value: buildNumber)
            divider
            row(label: "Bundle ID", value: bundleId, monospaced: true, copyable: true)
            divider
            rowBadge(label: "Environment", value: "Production", color: .orange)
        }
    }

    private var backendSection: some View {
        configCard(title: "Backend", icon: "server.rack", color: .indigo) {
            row(label: "Provider", value: "Supabase")
            divider
            row(label: "Project Ref", value: "bpnwodgubpmhhkpoygip", monospaced: true, copyable: true)
            divider
            row(label: "Host", value: "bpnwodgubpmhhkpoygip.supabase.co", monospaced: true, copyable: true)
            divider
            rowBadge(label: "Status", value: "Live", color: .green)
        }
    }

    private var deviceSection: some View {
        configCard(title: "Device", icon: "iphone", color: .green) {
            row(label: "Model", value: deviceModel)
            divider
            row(label: "Name", value: deviceName)
            divider
            row(label: "iOS", value: systemVersion)
            divider
            row(label: "Idiom", value: idiom)
        }
    }

    private var sessionSection: some View {
        configCard(title: "Session", icon: "person.badge.key.fill", color: .purple) {
            switch sessionState {
            case .loading:
                HStack {
                    Spacer()
                    ProgressView()
                    Spacer()
                }
                .padding(.vertical, 12)

            case .loaded(let userId, let email, let role):
                row(label: "User ID", value: userId, monospaced: true, copyable: true)
                divider
                row(label: "Email", value: email, copyable: true)
                divider
                row(label: "Role", value: role)
                divider
                rowBadge(label: "Auth", value: "Active", color: .green)

            case .none:
                Text("No active session")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 12)
            }
        }
    }

    // MARK: - Reusable Components

    private func configCard<Content: View>(
        title: String,
        icon: String,
        color: Color,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(color)
                Text(title.uppercased())
                    .font(.system(.caption2, design: .rounded))
                    .fontWeight(.bold)
                    .foregroundStyle(.secondary)
                    .tracking(0.8)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)

            Divider().padding(.horizontal, 14)

            content()
        }
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private func row(label: String, value: String, monospaced: Bool = false, copyable: Bool = false) -> some View {
        HStack(spacing: 12) {
            Text(label)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .frame(width: 100, alignment: .leading)

            Spacer()

            Text(value)
                .font(monospaced ? .system(.caption, design: .monospaced) : .subheadline)
                .foregroundStyle(.primary)
                .lineLimit(1)
                .truncationMode(.middle)
                .multilineTextAlignment(.trailing)

            if copyable {
                Button {
                    UIPasteboard.general.string = value
                } label: {
                    Image(systemName: "doc.on.doc")
                        .font(.system(size: 12))
                        .foregroundStyle(Color(.tertiaryLabel))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    private func rowBadge(label: String, value: String, color: Color) -> some View {
        HStack {
            Text(label)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .frame(width: 100, alignment: .leading)
            Spacer()
            Text(value)
                .font(.caption)
                .fontWeight(.semibold)
                .foregroundStyle(.white)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(color, in: Capsule())
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    private var divider: some View {
        Divider().padding(.horizontal, 14)
    }

    // MARK: - Data Loading

    private func loadSession() async {
        do {
            let session = try await SupabaseService.shared.supabaseClient.auth.session
            let role = session.user.role ?? "authenticated"
            sessionState = .loaded(
                userId: session.user.id.uuidString,
                email: session.user.email ?? "—",
                role: role
            )
        } catch {
            sessionState = .none
        }
    }
}

#Preview {
    NavigationView { EnvironmentConfigView() }
}
