import SwiftUI
import Supabase
import UniformTypeIdentifiers

struct ProfileCredentialsSection: View {
    let userId: UUID
    let isEditable: Bool
    let orgScopeId: UUID?

    @StateObject private var viewModel = ProfileCredentialsViewModel()
    @State private var showDocumentImporter = false

    private var loadKey: String {
        "\(userId.uuidString)-\(orgScopeId?.uuidString ?? "all")"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            header

            content
                .profileCardStyle()
        }
        .padding(.horizontal, 20)
        .task(id: loadKey) {
            await viewModel.load(userId: userId, orgScopeId: orgScopeId)
        }
        .fileImporter(
            isPresented: $showDocumentImporter,
            allowedContentTypes: [.item],
            allowsMultipleSelection: false
        ) { result in
            guard isEditable else { return }
            switch result {
            case .success(let urls):
                guard let url = urls.first else { return }
                Task { await viewModel.addCredential(from: url, userId: userId, orgScopeId: orgScopeId) }
            case .failure(let error):
                viewModel.errorMessage = error.localizedDescription
            }
        }
        .alert("Credential", isPresented: Binding(
            get: { viewModel.errorMessage != nil },
            set: { if !$0 { viewModel.errorMessage = nil } }
        )) {
            Button("OK") { viewModel.errorMessage = nil }
        } message: {
            Text(viewModel.errorMessage ?? "")
        }
    }

    private var header: some View {
        HStack(spacing: 10) {
            Text("Credentials")
                .font(.subheadline)
                .fontWeight(.semibold)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)
            Spacer(minLength: 0)
            if isEditable {
                Button {
                    showDocumentImporter = true
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundStyle(.blue)
                        .frame(width: 32, height: 32)
                }
                .buttonStyle(.plain)
                .disabled(viewModel.isUploading)
                .accessibilityLabel("Add credential")
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        ZStack {
            if viewModel.isLoading {
                ProgressView()
                    .frame(maxWidth: .infinity, minHeight: 140)
            } else if viewModel.credentials.isEmpty {
                emptyState
                    .frame(maxWidth: .infinity, minHeight: 140)
            } else {
                HorizontalScrollView {
                    HStack(alignment: .top, spacing: 16) {
                        ForEach(viewModel.credentials) { credential in
                            ProfileCredentialDocumentCard(credential: credential) {
                                Task { await viewModel.open(credential) }
                            }
                        }
                        if isEditable {
                            addDocumentCard
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                }
                .frame(height: 140)
            }

            if viewModel.isUploading {
                Color.black.opacity(0.08)
                ProgressView()
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            Image(systemName: "doc.text")
                .font(.system(size: 28, weight: .medium))
                .foregroundStyle(.secondary)
            Text(isEditable ? "Add your first credential" : "No credentials available")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            if isEditable {
                Button("Add Credential") {
                    showDocumentImporter = true
                }
                .font(.subheadline.weight(.medium))
                .buttonStyle(.plain)
                .foregroundStyle(.blue)
            }
        }
        .padding(16)
    }

    private var addDocumentCard: some View {
        Button {
            showDocumentImporter = true
        } label: {
            VStack(alignment: .center, spacing: 8) {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color(.secondarySystemBackground))
                    .frame(width: 140, height: 90)
                    .overlay {
                        Image(systemName: "plus")
                            .font(.system(size: 24, weight: .semibold))
                            .foregroundStyle(.blue)
                    }
                Text("Add")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.blue)
                    .lineLimit(1)
            }
            .frame(width: 140, alignment: .top)
        }
        .buttonStyle(.plain)
        .disabled(viewModel.isUploading)
    }
}

@MainActor
final class ProfileCredentialsViewModel: ObservableObject {
    @Published private(set) var credentials: [ProfileCredentialDocument] = []
    @Published private(set) var isLoading = false
    @Published private(set) var isUploading = false
    @Published var errorMessage: String?

    func load(userId: UUID, orgScopeId: UUID?) async {
        isLoading = true
        defer { isLoading = false }
        do {
            let rows = try await Store.shared.profileCredentials(userId: userId, orgScopeId: orgScopeId)
            credentials = rows.map(ProfileCredentialDocument.init(object:))
        } catch {
            credentials = []
            errorMessage = "Couldn't load credentials: \(error.localizedDescription)"
        }
    }

    func addCredential(from url: URL, userId: UUID, orgScopeId: UUID?) async {
        isUploading = true
        defer { isUploading = false }

        let didAccess = url.startAccessingSecurityScopedResource()
        defer {
            if didAccess { url.stopAccessingSecurityScopedResource() }
        }

        do {
            let data = try Data(contentsOf: url)
            let fileName = url.lastPathComponent.replacingOccurrences(of: "/", with: "_")
            let fileExtension = url.pathExtension.lowercased()
            let fileType = UTType(filenameExtension: fileExtension)?.preferredMIMEType ?? fileExtension
            let title = url.deletingPathExtension().lastPathComponent
            let uniqueName = "\(UUID().uuidString)_\(fileName)"
            let path = "users/\(userId.uuidString)/\(uniqueName)"
            let orgId = try await resolvedOrgId(orgScopeId: orgScopeId)
            guard let currentUser = AuthManager.shared.currentUser else {
                throw ProfileCredentialError.notAuthenticated
            }

            try await SupabaseService.shared.supabaseClient.storage
                .from("credentials")
                .upload(path, data: data, options: FileOptions(
                    cacheControl: StorageCacheControl.immutableOneYear,
                    upsert: false
                ))

            let created = try await Store.shared.createProfileCredential(
                userId: userId,
                orgId: orgId,
                title: title.isEmpty ? fileName : title,
                filePath: path,
                fileName: fileName,
                fileType: fileType,
                fileSize: data.count,
                createdBy: currentUser.id
            )
            credentials.insert(ProfileCredentialDocument(object: created), at: 0)
        } catch {
            errorMessage = "Couldn't add credential: \(error.localizedDescription)"
        }
    }

    func open(_ credential: ProfileCredentialDocument) async {
        guard let url = await credential.bestURL() else {
            errorMessage = "Couldn't open this credential."
            return
        }
        await UIApplication.shared.open(url)
    }

    private func resolvedOrgId(orgScopeId: UUID?) async throws -> UUID {
        if let orgScopeId { return orgScopeId }
        if let orgId = try? await ProfileContextStore.shared.resolvedWorkspaceOrgId() {
            return orgId
        }
        return try await Store.shared.ensurePersonalOrgId()
    }
}

struct ProfileCredentialDocument: Identifiable, Equatable {
    let object: Obj

    var id: UUID { object.id }
    var title: String { object.name }
    var filePath: String? { object.filePath }
    var fileName: String { object.fileName ?? object.name }
    var fileType: String { object.fileType ?? "" }
    var storageBucket: String { object.meta.string("storage_bucket") ?? "credentials" }
    var issuingOrganization: String? { object.meta.string("issuing_organization") }
    var expiryDate: Date? { Self.date(from: object.meta.string("expiry_date")) ?? object.meta.date("expiry_date") }

    var isExpired: Bool {
        guard let expiryDate else { return false }
        return expiryDate < Calendar.current.startOfDay(for: Date())
    }

    var isExpiringSoon: Bool {
        guard let expiryDate, !isExpired else { return false }
        let soon = Calendar.current.date(byAdding: .day, value: 30, to: Date()) ?? Date()
        return expiryDate <= soon
    }

    var statusColor: Color {
        if isExpired { return .red }
        if isExpiringSoon { return .orange }
        return .green
    }

    var fallbackIcon: String {
        let lower = fileType.lowercased()
        if lower.contains("pdf") { return "doc.richtext.fill" }
        if lower.contains("image") || ["jpg", "jpeg", "png", "gif", "tiff", "bmp", "heic", "heif"].contains(lower) {
            return "photo.fill"
        }
        return "doc.text.fill"
    }

    func bestURL(expiresIn: Int = 3600) async -> URL? {
        guard let filePath else { return nil }
        let bucket = SupabaseService.shared.supabaseClient.storage.from(storageBucket)
        if let signed = try? await bucket.createSignedURL(path: filePath, expiresIn: expiresIn) {
            return signed
        }
        return try? bucket.getPublicURL(path: filePath)
    }

    private static func date(from raw: String?) -> Date? {
        guard let raw, !raw.isEmpty else { return nil }
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.date(from: raw)
    }
}

private struct ProfileCredentialDocumentCard: View {
    let credential: ProfileCredentialDocument
    let onTap: () -> Void

    @State private var thumbnail: UIImage?
    @State private var isLoadingThumbnail = false

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 8) {
                preview
                Text(credential.title)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                if let org = credential.issuingOrganization, !org.isEmpty {
                    Text(org)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .frame(width: 140, alignment: .topLeading)
        }
        .buttonStyle(.plain)
        .task(id: credential.id) {
            await loadThumbnail()
        }
    }

    private var preview: some View {
        RoundedRectangle(cornerRadius: 10, style: .continuous)
            .fill(Color(.secondarySystemBackground))
            .frame(width: 140, height: 90)
            .overlay {
                if isLoadingThumbnail {
                    ProgressView()
                        .controlSize(.small)
                } else if let thumbnail {
                    Image(uiImage: thumbnail)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 140, height: 90)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .clipped()
                } else {
                    Image(systemName: credential.fallbackIcon)
                        .font(.system(size: 24, weight: .semibold))
                        .foregroundStyle(.blue)
                }
            }
            .overlay(alignment: .topTrailing) {
                if credential.expiryDate != nil {
                    Circle()
                        .fill(credential.statusColor)
                        .frame(width: 8, height: 8)
                        .padding(5)
                }
            }
    }

    private func loadThumbnail() async {
        guard credential.filePath != nil else { return }
        isLoadingThumbnail = true
        defer { isLoadingThumbnail = false }
        let url = await credential.bestURL()
        thumbnail = await AttachmentPreviewCache.shared.thumbnail(
            for: credential.object,
            previewURL: url,
            targetSize: CGSize(width: 140, height: 90)
        )
    }
}

private enum ProfileCredentialError: LocalizedError {
    case notAuthenticated

    var errorDescription: String? {
        switch self {
        case .notAuthenticated:
            return "You need to be signed in to add credentials."
        }
    }
}
