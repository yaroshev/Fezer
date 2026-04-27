import Foundation
import SwiftUI

struct StorageInspectorView: View {
    @State private var report = AppStorageReport.empty
    @State private var isScanning = false
    @State private var errorMessage: String?
    @State private var clearingBucketId: String?
    @State private var isClearingAllCaches = false
    @State private var showClearAllConfirm = false

    var body: some View {
        List {
            Section {
                HStack {
                    Label("Tracked app data", systemImage: "internaldrive")
                    Spacer()
                    if isScanning {
                        ProgressView()
                    } else {
                        Text(AppStorageReport.format(report.trackedBytes))
                            .foregroundStyle(.secondary)
                    }
                }
            } footer: {
                Text("This scans the app sandbox on this device. iOS Settings can include additional system accounting, but these rows show the files we control.")
            }

            Section {
                Button(role: .destructive) {
                    showClearAllConfirm = true
                } label: {
                    HStack {
                        Label("Clear Cache", systemImage: "trash")
                        Spacer()
                        if isClearingAllCaches {
                            ProgressView()
                        }
                    }
                }
                .disabled(isScanning || isClearingAllCaches)
            } footer: {
                Text("Clears temporary files, rebuildable caches, and URL responses. Persistent app data stays intact.")
            }

            Section {
                ForEach(report.sandboxBuckets) { bucket in
                    NavigationLink {
                        StorageBucketDetailView(
                            bucket: bucket,
                            clearingBucketId: $clearingBucketId,
                            onClear: clearBucket
                        )
                    } label: {
                        StorageBucketRow(bucket: bucket)
                    }
                }
            } header: {
                Text("Sandbox")
            }

            Section {
                ForEach(report.knownCaches) { bucket in
                    NavigationLink {
                        StorageBucketDetailView(
                            bucket: bucket,
                            clearingBucketId: $clearingBucketId,
                            onClear: clearBucket
                        )
                    } label: {
                        StorageBucketRow(bucket: bucket)
                    }
                }
            } header: {
                Text("Known heavy caches")
            } footer: {
                Text("Blueprint and attachment files can be re-downloaded from Supabase after clearing.")
            }
        }
        .navigationTitle("App Storage")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    Task { await scanStorage() }
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .disabled(isScanning)
            }
        }
        .task {
            if report.isEmpty {
                await scanStorage()
            }
        }
        .refreshable {
            await scanStorage()
        }
        .alert("Storage scan failed", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "Could not inspect app storage.")
        }
        .confirmationDialog("Clear cache?", isPresented: $showClearAllConfirm, titleVisibility: .visible) {
            Button("Clear Cache", role: .destructive) {
                Task { await clearAllCaches() }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This removes local temporary and cached files only. Server data and app records stay untouched.")
        }
    }

    @MainActor
    private func scanStorage() async {
        isScanning = true
        errorMessage = nil
        defer { isScanning = false }

        do {
            report = try await AppStorageScanner.scan()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    @MainActor
    private func clearBucket(_ bucket: AppStorageBucket) async {
        guard bucket.isClearable, clearingBucketId == nil else { return }
        clearingBucketId = bucket.id
        defer { clearingBucketId = nil }

        do {
            try await AppStorageScanner.clear(bucket)
            await scanStorage()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    @MainActor
    private func clearAllCaches() async {
        guard !isClearingAllCaches else { return }
        isClearingAllCaches = true
        defer { isClearingAllCaches = false }

        do {
            try await AppStorageScanner.clearRebuildableCaches()
            await scanStorage()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

private struct StorageBucketRow: View {
    let bucket: AppStorageBucket

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: bucket.systemImage)
                .foregroundStyle(bucket.tint.color)
                .frame(width: 24)
            VStack(alignment: .leading, spacing: 3) {
                Text(bucket.name)
                Text(bucket.detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 3) {
                Text(AppStorageReport.format(bucket.totalBytes))
                    .font(.subheadline.weight(.semibold))
                Text("\(bucket.fileCount) files")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

private struct StorageBucketDetailView: View {
    let bucket: AppStorageBucket
    @Binding var clearingBucketId: String?
    let onClear: (AppStorageBucket) async -> Void

    @State private var showClearConfirm = false

    var body: some View {
        List {
            Section {
                LabeledContent("Size", value: AppStorageReport.format(bucket.totalBytes))
                LabeledContent("Files", value: "\(bucket.fileCount)")
                if let path = bucket.displayPath {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Path")
                            .foregroundStyle(.secondary)
                        Text(path)
                            .font(.caption.monospaced())
                            .textSelection(.enabled)
                    }
                }
            }

            Section {
                if bucket.largestFiles.isEmpty {
                    Text("No files found.")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(bucket.largestFiles) { file in
                        VStack(alignment: .leading, spacing: 5) {
                            HStack {
                                Text(file.name)
                                    .font(.subheadline.weight(.medium))
                                    .lineLimit(1)
                                Spacer()
                                Text(AppStorageReport.format(file.sizeBytes))
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.secondary)
                            }
                            Text(file.relativePath)
                                .font(.caption.monospaced())
                                .foregroundStyle(.secondary)
                                .lineLimit(3)
                                .textSelection(.enabled)
                            if let modifiedAt = file.modifiedAt {
                                Text("Modified \(modifiedAt.formatted(date: .abbreviated, time: .shortened))")
                                    .font(.caption2)
                                    .foregroundStyle(.tertiary)
                            }
                        }
                        .padding(.vertical, 3)
                    }
                }
            } header: {
                Text("Largest files")
            } footer: {
                Text("Showing the largest \(bucket.largestFiles.count) files in this bucket.")
            }
        }
        .navigationTitle(bucket.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if bucket.isClearable {
                ToolbarItem(placement: .primaryAction) {
                    Button(role: .destructive) {
                        showClearConfirm = true
                    } label: {
                        if clearingBucketId == bucket.id {
                            ProgressView()
                        } else {
                            Text("Clear")
                        }
                    }
                    .disabled(clearingBucketId != nil)
                }
            }
        }
        .confirmationDialog("Clear \(bucket.name)?", isPresented: $showClearConfirm, titleVisibility: .visible) {
            Button("Clear cache", role: .destructive) {
                Task { await onClear(bucket) }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This removes local cached files only. Server data stays in Supabase.")
        }
    }
}

private struct AppStorageReport: Sendable {
    var sandboxBuckets: [AppStorageBucket]
    var knownCaches: [AppStorageBucket]

    static let empty = AppStorageReport(sandboxBuckets: [], knownCaches: [])

    var isEmpty: Bool {
        sandboxBuckets.isEmpty && knownCaches.isEmpty
    }

    var trackedBytes: Int64 {
        sandboxBuckets.reduce(0) { $0 + $1.totalBytes }
    }

    static func format(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }
}

private struct AppStorageBucket: Identifiable, Sendable {
    let id: String
    let name: String
    let detail: String
    let url: URL?
    let displayPath: String?
    let systemImage: String
    let tint: AppStorageTint
    let totalBytes: Int64
    let fileCount: Int
    let largestFiles: [AppStorageFile]
    let clearMode: ClearMode?

    var isClearable: Bool {
        clearMode != nil
    }

    enum ClearMode: Sendable {
        case directoryContents
        case urlCache
    }
}

private enum AppStorageTint: Sendable {
    case blue
    case gray
    case green
    case indigo
    case orange
    case purple

    var color: Color {
        switch self {
        case .blue: return .blue
        case .gray: return .gray
        case .green: return .green
        case .indigo: return .indigo
        case .orange: return .orange
        case .purple: return .purple
        }
    }
}

private struct AppStorageFile: Identifiable, Sendable {
    let id: String
    let name: String
    let relativePath: String
    let sizeBytes: Int64
    let modifiedAt: Date?
}

private enum AppStorageScanner {
    static func scan() async throws -> AppStorageReport {
        try await Task.detached(priority: .utility) {
            let fileManager = FileManager.default
            let documents = fileManager.urls(for: .documentDirectory, in: .userDomainMask).first
            let appSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            let caches = fileManager.urls(for: .cachesDirectory, in: .userDomainMask).first
            let temporary = fileManager.temporaryDirectory

            let sandboxBuckets = try [
                bucket(
                    id: "documents",
                    name: "Documents",
                    detail: "User-visible and imported files.",
                    url: documents,
                    image: "doc.text",
                    tint: .blue,
                    clearMode: nil
                ),
                bucket(
                    id: "application-support",
                    name: "Application Support",
                    detail: "Persistent app data and local support files.",
                    url: appSupport,
                    image: "shippingbox",
                    tint: .orange,
                    clearMode: nil
                ),
                bucket(
                    id: "caches",
                    name: "Caches",
                    detail: "Rebuildable cached files.",
                    url: caches,
                    image: "externaldrive",
                    tint: .purple,
                    clearMode: .directoryContents
                ),
                bucket(
                    id: "temporary",
                    name: "Temporary",
                    detail: "Files iOS may purge.",
                    url: temporary,
                    image: "clock.arrow.circlepath",
                    tint: .gray,
                    clearMode: .directoryContents
                )
            ].compactMap { $0 }

            let knownCaches = try [
                bucket(
                    id: "project-blueprint-cache",
                    name: "Project blueprint cache",
                    detail: "Downloaded project drawings and PDFs.",
                    url: caches?.appendingPathComponent("project_files", isDirectory: true),
                    image: "map",
                    tint: .blue,
                    clearMode: .directoryContents
                ),
                bucket(
                    id: "location-blueprint-cache",
                    name: "Location blueprint cache",
                    detail: "Downloaded location floor plans.",
                    url: appSupport?
                        .appendingPathComponent("Fezer/storage/blueprint-files", isDirectory: true),
                    image: "location.viewfinder",
                    tint: .orange,
                    clearMode: .directoryContents
                ),
                bucket(
                    id: "attachment-preview-cache",
                    name: "Attachment previews",
                    detail: "Generated thumbnails for task attachments.",
                    url: caches?.appendingPathComponent("AttachmentPreviews", isDirectory: true),
                    image: "photo.on.rectangle",
                    tint: .green,
                    clearMode: .directoryContents
                ),
                urlCacheBucket()
            ].compactMap { $0 }

            return AppStorageReport(sandboxBuckets: sandboxBuckets, knownCaches: knownCaches)
        }.value
    }

    static func clear(_ bucket: AppStorageBucket) async throws {
        try await Task.detached(priority: .utility) {
            switch bucket.clearMode {
            case .directoryContents:
                guard let url = bucket.url else { return }
                try removeContents(of: url)
            case .urlCache:
                URLCache.shared.removeAllCachedResponses()
            case nil:
                return
            }
        }.value
    }

    static func clearRebuildableCaches() async throws {
        try await Task.detached(priority: .utility) {
            let fileManager = FileManager.default
            URLCache.shared.removeAllCachedResponses()

            if let caches = fileManager.urls(for: .cachesDirectory, in: .userDomainMask).first {
                try removeContents(of: caches)
            }
            try removeContents(of: fileManager.temporaryDirectory)
        }.value
    }

    private static func urlCacheBucket() -> AppStorageBucket {
        AppStorageBucket(
            id: "url-cache",
            name: "URL response cache",
            detail: "Apple URLCache responses. Size is included under Caches.",
            url: nil,
            displayPath: nil,
            systemImage: "network",
            tint: .indigo,
            totalBytes: Int64(URLCache.shared.currentDiskUsage),
            fileCount: 0,
            largestFiles: [],
            clearMode: .urlCache
        )
    }

    private static func bucket(
        id: String,
        name: String,
        detail: String,
        url: URL?,
        image: String,
        tint: AppStorageTint,
        clearMode: AppStorageBucket.ClearMode?
    ) throws -> AppStorageBucket? {
        guard let url else { return nil }
        let scan = try scanDirectory(url)
        return AppStorageBucket(
            id: id,
            name: name,
            detail: detail,
            url: url,
            displayPath: url.path,
            systemImage: image,
            tint: tint,
            totalBytes: scan.totalBytes,
            fileCount: scan.fileCount,
            largestFiles: scan.largestFiles,
            clearMode: clearMode
        )
    }

    private static func scanDirectory(_ root: URL) throws -> (totalBytes: Int64, fileCount: Int, largestFiles: [AppStorageFile]) {
        let fileManager = FileManager.default
        guard fileManager.fileExists(atPath: root.path) else {
            return (0, 0, [])
        }

        let keys: Set<URLResourceKey> = [
            .isDirectoryKey,
            .isRegularFileKey,
            .fileAllocatedSizeKey,
            .totalFileAllocatedSizeKey,
            .contentModificationDateKey
        ]

        var totalBytes: Int64 = 0
        var fileCount = 0
        var files: [AppStorageFile] = []

        if let enumerator = fileManager.enumerator(
            at: root,
            includingPropertiesForKeys: Array(keys),
            options: [.skipsPackageDescendants]
        ) {
            for case let fileURL as URL in enumerator {
                let values = try? fileURL.resourceValues(forKeys: keys)
                guard values?.isDirectory != true else { continue }
                let size = Int64(values?.totalFileAllocatedSize ?? values?.fileAllocatedSize ?? 0)
                totalBytes += size
                fileCount += 1

                guard size > 0 else { continue }
                files.append(AppStorageFile(
                    id: fileURL.path,
                    name: fileURL.lastPathComponent,
                    relativePath: relativePath(for: fileURL, under: root),
                    sizeBytes: size,
                    modifiedAt: values?.contentModificationDate
                ))
            }
        }

        let largest = files
            .sorted { $0.sizeBytes > $1.sizeBytes }
            .prefix(100)

        return (totalBytes, fileCount, Array(largest))
    }

    private static func removeContents(of directory: URL) throws {
        let fileManager = FileManager.default
        guard fileManager.fileExists(atPath: directory.path) else { return }
        let contents = try fileManager.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: []
        )
        for url in contents {
            if shouldPreserveOpenSystemCache(at: url) {
                continue
            }
            do {
                try fileManager.removeItem(at: url)
            } catch {
                let isDirectory = (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
                if isDirectory {
                    // Some OS-created cache/temp containers cannot be removed as directories,
                    // but their contents are still deletable. Clear inside and keep going.
                    try? removeContents(of: url)
                }
            }
        }
    }

    private static func shouldPreserveOpenSystemCache(at url: URL) -> Bool {
        let name = url.lastPathComponent
        let bundleCacheDirectory = Bundle.main.bundleIdentifier ?? "com.fezerapp"
        if name == bundleCacheDirectory {
            return true
        }
        return name == "Cache.db" || name == "Cache.db-wal" || name == "Cache.db-shm"
    }

    private static func relativePath(for fileURL: URL, under root: URL) -> String {
        let rootPath = root.standardizedFileURL.path
        let filePath = fileURL.standardizedFileURL.path
        guard filePath.hasPrefix(rootPath) else { return fileURL.lastPathComponent }
        let start = filePath.index(filePath.startIndex, offsetBy: rootPath.count)
        return String(filePath[start...]).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
    }
}
