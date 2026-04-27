import Foundation

/// Coalesces background notebook writes so a burst of keystrokes only triggers one disk write.
/// `save()` runs the JSON encode + atomic write on a utility queue; the freshest snapshot wins.
final class ScratchpadSaveCoalescer: @unchecked Sendable {
    private let lock = NSLock()
    private var counter: UInt64 = 0

    func nextToken() -> UInt64 {
        lock.lock()
        defer { lock.unlock() }
        counter &+= 1
        return counter
    }

    func isStale(_ token: UInt64) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return token < counter
    }
}

/// Local-first multi-page scratchpad with optional server sync (`ObjectRecord` type `note`).
@MainActor
final class ScratchpadStore: ObservableObject {
    @Published private(set) var pages: [ScratchpadPage]
    @Published private(set) var activePageIndex: Int
    @Published private(set) var isSyncing = false
    @Published private(set) var lastSyncError: String?
    @Published private(set) var isPushPending = false
    /// After a note deep link syncs and selects a page, active tab flips clipboard on and clears this flag.
    @Published var pendingOpenClipboardForDeepLink = false
    /// Page IDs currently being structurised; UI uses this to drive the orb `.waiting` state and edge glow.
    @Published private(set) var structurisingPageIds: Set<UUID> = []
    /// Last structurise failure (user-visible string) for the active page.
    @Published var lastStructuriseError: String?

    private let documentKey = "fezer.home.scratchpad.document.v2"
    private let legacyLinesKey = "fezer.home.scratchpad.lines.v1"
    private let fileManager = FileManager.default

    private struct StorageIdentity: Equatable {
        let userId: UUID
        let orgId: UUID

        var fileSlug: String {
            "\(userId.uuidString)-\(orgId.uuidString)"
        }
    }

    private var storageIdentity: StorageIdentity?
    private var syncUserId: UUID?
    private var syncOrgId: UUID?
    private var pushDebounceTasks: [UUID: Task<Void, Never>] = [:]
    private var pendingPushPageIds: Set<UUID> = []
    /// In-flight `createNote` / `updateNoteContent` for a local page; prevents concurrent first-push races.
    private var pushInFlight: Set<UUID> = []
    /// If a push was skipped because another for the same page was in flight, re-run when the first finishes.
    private var pushRequeue: Set<UUID> = []
    private var livePollTask: Task<Void, Never>?
    /// When `true`, live-polls the active page for remote changes every few seconds.
    private(set) var isLivePollingActive = false
    /// Wall-clock timestamp of the last user mutation; live polling skips pulls within
    /// `pullEditQuietWindow` of an edit so a remote refresh never wipes typing in flight.
    private var lastEditTimestamp: Date?
    private let pullEditQuietWindow: TimeInterval = 2.5
    /// Background queue + coalescer for `save()`. JSON-encoding the notebook + atomic file write
    /// on the main thread on every keystroke caused user-visible typing stutters.
    private let saveQueue = DispatchQueue(label: "fezer.scratchpad.save", qos: .utility)
    private let saveCoalescer = ScratchpadSaveCoalescer()

    var lines: [ScratchpadLine] {
        guard pages.indices.contains(activePageIndex) else { return [] }
        return pages[activePageIndex].lines
    }

    var activePageCanEdit: Bool {
        guard pages.indices.contains(activePageIndex) else { return true }
        return pages[activePageIndex].canEdit
    }

    var activePageIsSharedViewer: Bool {
        guard pages.indices.contains(activePageIndex) else { return false }
        return pages[activePageIndex].isShared
    }

    var activePageCanShare: Bool {
        guard pages.indices.contains(activePageIndex),
              pages[activePageIndex].remoteId != nil,
              let userId = syncUserId
        else { return false }
        return pages[activePageIndex].createdBy == userId
    }

    var activePageDisplayTitle: String {
        guard pages.indices.contains(activePageIndex) else { return "Page" }
        return pages[activePageIndex].displayTitle(pageNumber: activePageIndex + 1)
    }

    var activePageTitleForEditing: String {
        guard pages.indices.contains(activePageIndex) else { return "" }
        return pages[activePageIndex].title
    }

    var activePageIsDirty: Bool {
        guard pages.indices.contains(activePageIndex) else { return false }
        return pages[activePageIndex].isDirty
    }

    /// `remoteId` of the current page, when it exists on the server.
    var activePageRemoteId: UUID? {
        guard pages.indices.contains(activePageIndex) else { return nil }
        return pages[activePageIndex].remoteId
    }

    /// `true` if the active page has a stored alternate version (e.g. pre-structurise snapshot).
    var activePageHasAlternateVersion: Bool {
        guard pages.indices.contains(activePageIndex) else { return false }
        return pages[activePageIndex].hasAlternateVersion
    }

    /// `0` = current; `1` = saved alternate. Always `0` if there is no alternate.
    var activePageVersionIndex: Int {
        guard pages.indices.contains(activePageIndex) else { return 0 }
        return pages[activePageIndex].versionIndex
    }

    /// `true` while a structurise AI request is in flight for the active page.
    var isStructurisingActivePage: Bool {
        guard pages.indices.contains(activePageIndex) else { return false }
        return structurisingPageIds.contains(pages[activePageIndex].id)
    }

    private static func legacyDocumentFileURL(fileManager: FileManager = .default) -> URL {
        fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
            .appendingPathComponent("Scratchpad", isDirectory: true)
            .appendingPathComponent("notebook-v2.json")
    }

    private static func documentFileURL(for identity: StorageIdentity, fileManager: FileManager = .default) -> URL {
        fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
            .appendingPathComponent("Scratchpad", isDirectory: true)
            .appendingPathComponent("notebook-v2-\(identity.fileSlug).json")
    }

    init() {
        pages = [ScratchpadPage()]
        activePageIndex = 0
    }

    func setSyncContext(userId: UUID?, orgId: UUID?) {
        let nextIdentity: StorageIdentity?
        if let userId, let orgId {
            nextIdentity = StorageIdentity(userId: userId, orgId: orgId)
        } else {
            nextIdentity = nil
        }

        guard nextIdentity != storageIdentity else {
            syncUserId = userId
            syncOrgId = orgId
            return
        }

        cancelAllPendingSync()
        stopLivePolling()
        storageIdentity = nextIdentity
        syncUserId = userId
        syncOrgId = orgId

        guard let identity = nextIdentity else {
            pages = [ScratchpadPage()]
            activePageIndex = 0
            return
        }
        loadNotebook(for: identity)
    }

    /// Pulls `visibleNotes` and merges. Call after sign-in and when workspace org changes.
    func syncWithServer(userId: UUID, orgId: UUID) async {
        setSyncContext(userId: userId, orgId: orgId)
        isSyncing = true
        lastSyncError = nil
        defer {
            isSyncing = false
            // Push any dirty pages that were deferred while syncing.
            scheduleSyncForAllDirtyPages()
        }
        do {
            let remote = try await Store.shared.visibleNotes(userId: userId, orgId: orgId)
            var canEditMap: [UUID: Bool] = [:]
            for o in remote {
                if o.createdBy == userId {
                    canEditMap[o.id] = true
                } else if let e = try? await Store.shared.edges(
                    subjectId: userId, targetId: o.id, predicate: .grantedAccess, activeOnly: true
                ).first {
                    canEditMap[o.id] = e.collaboratorCanEdit
                } else {
                    canEditMap[o.id] = false
                }
            }
            mergeRemoteNotes(remote, userId: userId, orgId: orgId, canEditMap: canEditMap)
            save()
        } catch {
            lastSyncError = Self.sanitizedError(error)
            #if DEBUG
            print("[ScratchpadStore] syncWithServer: \(error)")
            #endif
        }
    }

    private func mergeRemoteNotes(
        _ remote: [Obj],
        userId: UUID,
        orgId: UUID,
        canEditMap: [UUID: Bool]
    ) {
        var consumed = Set<UUID>()
        var next: [ScratchpadPage] = []

        for page in pages {
            if let rid = page.remoteId, let o = remote.first(where: { $0.id == rid }) {
                consumed.insert(rid)
                if page.isDirty {
                    next.append(page)
                } else {
                    let canEdit = canEditMap[rid] ?? (o.createdBy == userId)
                    // Preserve the local pre-structurise snapshot — it's a local-only convenience and
                    // the remote pull doesn't carry it. Wiping it would lose the user's "revert" target.
                    next.append(ScratchpadPage(
                        id: page.id,
                        title: o.name,
                        lines: self.linesForNote(o),
                        remoteId: rid,
                        isDirty: false,
                        orgId: o.orgId,
                        createdBy: o.createdBy,
                        isShared: o.createdBy != userId,
                        canEdit: canEdit,
                        alternateVersionLines: page.alternateVersionLines,
                        versionIndex: page.versionIndex
                    ))
                }
            } else if page.remoteId != nil {
                // Synced to this org previously but missing from the result. Treat as
                // remotely archived/deleted — drop locally. We deliberately do NOT
                // null out remoteId + mark dirty, because that re-creates the note as
                // a brand-new server row on the next push and produces unbounded
                // duplicates (especially across workspace switches or when the
                // visibleNotes limit is exceeded).
                continue
            } else {
                next.append(page)
            }
        }

        for o in remote where !consumed.contains(o.id) {
            let canEdit = canEditMap[o.id] ?? (o.createdBy == userId)
            next.append(ScratchpadPage(
                id: o.id,
                title: o.name,
                lines: self.linesForNote(o),
                remoteId: o.id,
                isDirty: false,
                orgId: o.orgId,
                createdBy: o.createdBy,
                isShared: o.createdBy != userId,
                canEdit: canEdit
            ))
        }

        // Deduplicate: if multiple local pages point to the same remote note, keep only the first.
        var seenRemoteIds = Set<UUID>()
        next = next.filter { page in
            guard let rid = page.remoteId else { return true }
            if seenRemoteIds.contains(rid) { return false }
            seenRemoteIds.insert(rid)
            return true
        }

        if next.isEmpty { next = [ScratchpadPage()] }
        let normalized = Self.normalizePages(next)
        pages = normalized
        activePageIndex = min(activePageIndex, normalized.count - 1)
    }

    private func linesForNote(_ o: Obj) -> [ScratchpadLine] {
        let raw = o.noteLines
        return raw.isEmpty ? [ScratchpadLine()] : raw
    }

    func selectPage(at index: Int) {
        guard pages.indices.contains(index), index != activePageIndex else { return }
        activePageIndex = index
        save()
        scheduleSyncForPage(at: index)
    }

    @discardableResult
    func selectPageForRemoteNoteIfPresent(id: UUID) -> Bool {
        guard let idx = pages.firstIndex(where: { $0.remoteId == id }) else { return false }
        selectPage(at: idx)
        return true
    }

    /// Pulls notes, selects the page for `noteId`, and signals the active home tab to show the clipboard.
    func deliverSharedNoteDeepLink(userId: UUID, orgId: UUID, noteId: UUID) async {
        await syncWithServer(userId: userId, orgId: orgId)
        if selectPageForRemoteNoteIfPresent(id: noteId) {
            pendingOpenClipboardForDeepLink = true
        }
    }

    func acknowledgeDeepLinkOpenClipboard() {
        pendingOpenClipboardForDeepLink = false
    }

    func setPageTitle(at index: Int, title: String) {
        guard pages.indices.contains(index), pages[index].canEdit else { return }
        var next = pages
        next[index].title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        next[index].isDirty = true
        pages = next
        lastEditTimestamp = Date()
        save()
        scheduleSyncForPage(at: index)
    }

    func setActivePageTitle(_ title: String) {
        setPageTitle(at: activePageIndex, title: title)
    }

    func newPage() {
        if pages.indices.contains(activePageIndex), !pages[activePageIndex].canEdit { return }
        var next = pages
        next.append(ScratchpadPage())
        pages = next
        activePageIndex = next.count - 1
        save()
        scheduleSyncForActivePage()
    }

    func deletePage(at index: Int) {
        guard pages.indices.contains(index), !pages[index].isShared else { return }
        let removed = pages[index]
        cancelPendingSync(forPageId: removed.id)
        if let remote = removed.remoteId {
            Task {
                try? await Store.shared.archiveNote(noteId: remote)
            }
        }
        var next = pages
        next.remove(at: index)
        if next.isEmpty { next = [ScratchpadPage()] }
        pages = next
        if activePageIndex >= next.count {
            activePageIndex = next.count - 1
        } else if index < activePageIndex {
            activePageIndex -= 1
        }
        save()
    }

    /// Delete multiple pages at once. Indices that are out of bounds are ignored.
    /// At least one page always remains; deleting every local page leaves a fresh blank page.
    func deletePages(at indices: Set<Int>) {
        let valid = indices.filter { pages.indices.contains($0) && !pages[$0].isShared }
        guard !valid.isEmpty else { return }
        for idx in valid {
            cancelPendingSync(forPageId: pages[idx].id)
            if let remote = pages[idx].remoteId {
                Task { try? await Store.shared.archiveNote(noteId: remote) }
            }
        }
        let oldActiveId = pages.indices.contains(activePageIndex) ? pages[activePageIndex].id : nil
        var next = pages.enumerated().filter { !valid.contains($0.offset) }.map(\.element)
        if next.isEmpty { next = [ScratchpadPage()] }
        pages = next
        if let oldId = oldActiveId, let newIdx = next.firstIndex(where: { $0.id == oldId }) {
            activePageIndex = newIdx
        } else {
            activePageIndex = min(activePageIndex, next.count - 1)
        }
        save()
    }

    /// Closes the server share for a note that was shared **with** the current user, then drops it from the local clipboard. The owner’s note and other collaborators are unchanged.
    func removeSharedPageFromClipboard(at index: Int) async {
        guard pages.indices.contains(index), pages[index].isShared, let noteId = pages[index].remoteId,
              let userId = syncUserId, syncOrgId != nil
        else { return }
        do {
            try await Store.shared.leaveSharedNote(userId: userId, noteId: noteId)
            let removed = pages[index]
            cancelPendingSync(forPageId: removed.id)
            let oldActiveId = pages.indices.contains(activePageIndex) ? pages[activePageIndex].id : nil
            var next = pages
            next.remove(at: index)
            if next.isEmpty { next = [ScratchpadPage()] }
            pages = next
            if let oldId = oldActiveId, let newIdx = next.firstIndex(where: { $0.id == oldId }) {
                activePageIndex = newIdx
            } else {
                activePageIndex = min(activePageIndex, next.count - 1)
            }
            lastSyncError = nil
            save()
        } catch {
            lastSyncError = Self.sanitizedError(error)
            #if DEBUG
            print("[ScratchpadStore] removeSharedPageFromClipboard: \(error)")
            #endif
        }
    }

    /// Drops a remote-backed note from local state after the server archived/deleted it.
    /// Keeps a blank page if this was the last page, and never clears `remoteId` in a way that could republish it.
    private func removeRemotePageFromClipboard(noteId: UUID) {
        guard let index = pages.firstIndex(where: { $0.remoteId == noteId }) else { return }
        let removed = pages[index]
        cancelPendingSync(forPageId: removed.id)
        let oldActiveId = pages.indices.contains(activePageIndex) ? pages[activePageIndex].id : nil
        var next = pages
        next.remove(at: index)
        if next.isEmpty { next = [ScratchpadPage()] }
        pages = next
        if let oldActiveId, oldActiveId != removed.id,
           let newIndex = next.firstIndex(where: { $0.id == oldActiveId }) {
            activePageIndex = newIndex
        } else {
            activePageIndex = min(max(0, activePageIndex), next.count - 1)
        }
        lastSyncError = nil
        save()
    }

    func lines(forPageIndex index: Int) -> [ScratchpadLine] {
        guard pages.indices.contains(index) else { return [] }
        return pages[index].lines
    }

    /// Lines visible on `pageIndex`, with descendants of any collapsed ancestor hidden.
    /// The editor renders this; the underlying `lines` array is unchanged so toggle is reversible.
    func visibleLines(forPageIndex index: Int) -> [ScratchpadLine] {
        guard pages.indices.contains(index) else { return [] }
        return Self.applyCollapse(to: pages[index].lines)
    }

    static func applyCollapse(to lines: [ScratchpadLine]) -> [ScratchpadLine] {
        guard lines.contains(where: { $0.isCollapsed }) else { return lines }
        var out: [ScratchpadLine] = []
        out.reserveCapacity(lines.count)
        var skipUntilIndex = -1
        for (i, line) in lines.enumerated() {
            if i < skipUntilIndex { continue }
            out.append(line)
            if line.isCollapsed {
                let range = ScratchpadLine.descendantRange(lines: lines, lineIndex: i)
                skipUntilIndex = range.upperBound
            }
        }
        return out
    }

    func toggleCollapsed(id: UUID, pageIndex: Int? = nil) {
        let p = pageIndex ?? activePageIndex
        guard let i = lineIndex(id: id, pageIndex: p) else { return }
        guard pages[p].canEdit else { return }
        guard ScratchpadLine.hasChildren(lines: pages[p].lines, lineIndex: i) else { return }
        mutateLines(at: p) { lines in
            lines[i].isCollapsed.toggle()
        }
    }

    func lineIndex(id: UUID, pageIndex: Int? = nil) -> Int? {
        let p = pageIndex ?? activePageIndex
        guard pages.indices.contains(p) else { return nil }
        return pages[p].lines.firstIndex { $0.id == id }
    }

    func updateText(id: UUID, text: String, pageIndex: Int? = nil) {
        let p = pageIndex ?? activePageIndex
        guard let i = lineIndex(id: id, pageIndex: p) else { return }
        guard pages[p].canEdit else { return }
        mutateLines(at: p) { lines in
            lines[i].text = text
        }
    }

    func toggleDone(id: UUID, pageIndex: Int? = nil) {
        let p = pageIndex ?? activePageIndex
        guard let i = lineIndex(id: id, pageIndex: p) else { return }
        guard pages[p].canEdit, pages[p].lines[i].listStyle == .todo else { return }
        mutateLines(at: p) { lines in
            lines[i].isDone.toggle()
        }
    }

    func setLineListStyle(id: UUID, style: ScratchpadListStyle, pageIndex: Int? = nil) {
        let p = pageIndex ?? activePageIndex
        guard let i = lineIndex(id: id, pageIndex: p) else { return }
        guard pages[p].canEdit else { return }
        mutateLines(at: p) { lines in
            lines[i].listStyle = style
            if style != .todo {
                lines[i].isDone = false
            }
            if style == .divider {
                lines[i].text = ""
            }
            // Headings live at depth 0 — collapsing/visual hierarchy is handled by heading rank.
            if style.isHeading {
                lines[i].depth = 0
            }
        }
    }

    func setLineIsTodo(id: UUID, isTodo: Bool, pageIndex: Int? = nil) {
        setLineListStyle(id: id, style: isTodo ? .todo : .bullet, pageIndex: pageIndex)
    }

    func removeLine(id: UUID, pageIndex: Int? = nil) {
        let p = pageIndex ?? activePageIndex
        guard pages[p].canEdit else { return }
        mutateLines(at: p) { lines in
            lines.removeAll { $0.id == id }
            if lines.isEmpty {
                lines = [ScratchpadLine()]
            }
        }
    }

    func clearAll() {
        guard pages[activePageIndex].canEdit else { return }
        mutateActiveLines { lines in
            lines = [ScratchpadLine()]
        }
        // A clean slate also drops the structurise snapshot — there is nothing left to "revert to".
        clearAlternateVersion(pageIndex: activePageIndex)
    }

    // MARK: - Structurise (AI) versioning

    /// Snapshot the active page's current `lines` into the alternate slot, then replace `lines`
    /// with the structured AI output. Caller must already be on the main actor.
    /// No-op if the page can't be edited.
    @discardableResult
    func applyStructuriseResult(_ structured: [ScratchpadLine], pageIndex: Int? = nil) -> Bool {
        let p = pageIndex ?? activePageIndex
        guard pages.indices.contains(p), pages[p].canEdit else { return false }
        let normalizedStructured = structured.isEmpty ? [ScratchpadLine()] : Self.uniquingLineIDs(structured)
        var next = pages
        // Snapshot the *current* user content (whatever it is right now) as the alternate.
        next[p].alternateVersionLines = next[p].lines
        next[p].lines = normalizedStructured
        next[p].versionIndex = 0
        next[p].isDirty = true
        pages = next
        save()
        scheduleSyncForPage(at: p)
        return true
    }

    /// Toggle the visible content between current and the saved alternate version.
    /// No-op if there's no alternate, or the page can't be edited.
    func toggleVersion(pageIndex: Int? = nil) {
        let p = pageIndex ?? activePageIndex
        guard pages.indices.contains(p), pages[p].canEdit else { return }
        guard let alt = pages[p].alternateVersionLines else { return }
        var next = pages
        let cur = next[p].lines
        next[p].lines = alt
        next[p].alternateVersionLines = cur
        next[p].versionIndex = (next[p].versionIndex == 0) ? 1 : 0
        next[p].isDirty = true
        pages = next
        save()
        scheduleSyncForPage(at: p)
    }

    /// Delete the version that is *currently visible* on screen. The saved alternate (the one the
    /// user is NOT currently looking at) is promoted to be the only/current content, and the
    /// alternate slot is cleared. After this call there is no longer a version to toggle to.
    /// No-op if the page can't be edited or there is no alternate version stored.
    @discardableResult
    func discardCurrentVersion(pageIndex: Int? = nil) -> Bool {
        let p = pageIndex ?? activePageIndex
        guard pages.indices.contains(p), pages[p].canEdit else { return false }
        guard let alt = pages[p].alternateVersionLines else { return false }
        var next = pages
        next[p].lines = alt.isEmpty ? [ScratchpadLine()] : alt
        next[p].alternateVersionLines = nil
        next[p].versionIndex = 0
        next[p].isDirty = true
        pages = next
        save()
        scheduleSyncForPage(at: p)
        return true
    }

    /// Drop the saved alternate version (used when the page is cleared / reset).
    func clearAlternateVersion(pageIndex: Int? = nil) {
        let p = pageIndex ?? activePageIndex
        guard pages.indices.contains(p), pages[p].alternateVersionLines != nil else { return }
        var next = pages
        next[p].alternateVersionLines = nil
        next[p].versionIndex = 0
        pages = next
        save()
    }

    /// Mark a page as currently being structurised (drives orb `.waiting` + edge glow).
    func setStructurising(pageId: UUID, _ on: Bool) {
        if on {
            structurisingPageIds.insert(pageId)
        } else {
            structurisingPageIds.remove(pageId)
        }
    }

    @discardableResult
    func appendLine(
        afterId: UUID?,
        listStyle: ScratchpadListStyle,
        text: String = "",
        pageIndex: Int? = nil
    ) -> UUID {
        let p = pageIndex ?? activePageIndex
        guard pages[p].canEdit else { return pages[p].lines.first?.id ?? UUID() }
        let style = listStyle == .divider ? .bullet : listStyle
        let new = ScratchpadLine(
            text: text,
            depth: insertionDepth(afterId: afterId, pageIndex: p),
            listStyle: style,
            isDone: false
        )
        mutateLines(at: p) { lines in
            if let afterId, let idx = lines.firstIndex(where: { $0.id == afterId }) {
                let parent = lines[idx]
                // When the source row is collapsed, drop the new row past its hidden children
                // so the newly-focused line is actually visible to the user.
                let insertAt: Int
                if parent.isCollapsed,
                   ScratchpadLine.hasChildren(lines: lines, lineIndex: idx) {
                    let range = ScratchpadLine.descendantRange(lines: lines, lineIndex: idx)
                    insertAt = range.upperBound
                } else {
                    insertAt = idx + 1
                }
                lines.insert(new, at: insertAt)
            } else {
                lines.append(new)
            }
        }
        return new.id
    }

    func indentLine(id: UUID, pageIndex: Int? = nil) {
        let p = pageIndex ?? activePageIndex
        guard let i = lineIndex(id: id, pageIndex: p) else { return }
        guard pages[p].canEdit, pages[p].lines[i].depth < ScratchpadLine.maxDepth else { return }
        mutateLines(at: p) { lines in
            lines[i].depth += 1
        }
    }

    func outdentLine(id: UUID, pageIndex: Int? = nil) {
        let p = pageIndex ?? activePageIndex
        guard let i = lineIndex(id: id, pageIndex: p) else { return }
        guard pages[p].canEdit, pages[p].lines[i].depth > 0 else { return }
        mutateLines(at: p) { lines in
            lines[i].depth -= 1
        }
    }

    func moveLineUp(id: UUID, pageIndex: Int? = nil) {
        let p = pageIndex ?? activePageIndex
        guard let i = lineIndex(id: id, pageIndex: p), i > 0, pages[p].canEdit else { return }
        mutateLines(at: p) { lines in
            lines.swapAt(i, i - 1)
        }
    }

    func moveLineDown(id: UUID, pageIndex: Int? = nil) {
        let p = pageIndex ?? activePageIndex
        guard let i = lineIndex(id: id, pageIndex: p),
              i < pages[p].lines.count - 1,
              pages[p].canEdit
        else { return }
        mutateLines(at: p) { lines in
            lines.swapAt(i, i + 1)
        }
    }

    // MARK: - Sync push

    private func scheduleSyncForActivePage() {
        scheduleSyncForPage(at: activePageIndex)
    }

    private func scheduleSyncForAllDirtyPages() {
        for index in pages.indices where pages[index].isDirty && pages[index].canEdit {
            scheduleSyncForPage(at: index)
        }
    }

    private func scheduleSyncForPage(at index: Int) {
        guard !isSyncing else { return }
        guard let orgId = syncOrgId, let userId = syncUserId else { return }
        guard pages.indices.contains(index) else { return }
        let page = pages[index]
        guard page.isDirty, page.canEdit else { return }
        let pageId = page.id
        // Only the debounce `sleep` is cancelled on the next edit. The actual
        // `createNote` / `update` must not be — cancelling mid-flight left remote rows
        // without a persisted `remoteId` here, so every subsequent push called `createNote` again.
        pushDebounceTasks[pageId]?.cancel()
        pendingPushPageIds.insert(pageId)
        refreshPushPendingState()
        let uid = userId
        let oid = orgId
        pushDebounceTasks[pageId] = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 500_000_000)
            guard let self else { return }
            self.pushDebounceTasks[pageId] = nil
            if Task.isCancelled { return }
            // Unstructured continuation: a newer debounce cancels the sleep above, not this commit.
            Task { @MainActor [weak self] in
                await self?.commitPageToServerIfNeeded(pageId: pageId, userId: uid, orgId: oid)
            }
        }
    }

    /// One serialized attempt to push a page; if another commit is already running for that page, requeues.
    private func commitPageToServerIfNeeded(pageId: UUID, userId: UUID, orgId: UUID) async {
        if pushInFlight.contains(pageId) {
            pushRequeue.insert(pageId)
            return
        }
        pushInFlight.insert(pageId)
        defer {
            pushInFlight.remove(pageId)
            if pushRequeue.remove(pageId) != nil, let i = pages.firstIndex(where: { $0.id == pageId }) {
                scheduleSyncForPage(at: i)
            }
        }
        await pushPageIfNeeded(pageId: pageId, userId: userId, orgId: orgId)
    }

    private func pushPageIfNeeded(pageId: UUID, userId: UUID, orgId: UUID) async {
        defer {
            pendingPushPageIds.remove(pageId)
            refreshPushPendingState()
        }
        guard let index = pages.firstIndex(where: { $0.id == pageId }) else { return }
        guard syncUserId == userId, syncOrgId == orgId else { return }
        let page = pages[index]
        guard page.isDirty, page.canEdit else { return }
        // Never push a page that belongs to a different org context. Without this
        // guard a workspace switch would re-create every previous-org page in the
        // new org and snowball into thousands of duplicates.
        if let pageOrg = page.orgId, pageOrg != orgId, page.remoteId == nil { return }
        let pushedTitle = page.title
        let pushedLines = page.lines
        let serverTitle = serverTitleForPage(page, pageIndex: index)
        do {
            var newRemoteId: UUID?
            if let remote = page.remoteId {
                try await Store.shared.updateNoteContent(
                    noteId: remote,
                    title: serverTitle,
                    lines: pushedLines,
                    by: userId
                )
            } else {
                let created = try await Store.shared.createNote(
                    title: serverTitle,
                    orgId: orgId,
                    lines: pushedLines,
                    createdBy: userId
                )
                newRemoteId = created.id
            }

            // Re-resolve the page after the await — the user could have edited or
            // reordered things during the network roundtrip. We must NOT replace
            // `pages[index]` with our pre-await snapshot or those edits get lost
            // (this was the "I can't reliably type" + "saving doesn't stick" bug).
            guard syncUserId == userId, syncOrgId == orgId else { return }
            guard let nowIndex = pages.firstIndex(where: { $0.id == pageId }) else { return }
            var current = pages[nowIndex]
            if let rid = newRemoteId, current.remoteId == nil {
                current.remoteId = rid
                current.orgId = orgId
                current.createdBy = userId
                current.isShared = false
            }
            let unchanged = current.lines == pushedLines && current.title == pushedTitle
            if unchanged {
                current.isDirty = false
            }
            var next = pages
            next[nowIndex] = current
            pages = next
            save()
            if !unchanged {
                // Edits arrived during the push — schedule a follow-up commit so the
                // freshest state lands on the server.
                scheduleSyncForPage(at: nowIndex)
            }
        } catch {
            lastSyncError = Self.sanitizedError(error)
            #if DEBUG
            print("[ScratchpadStore] push failed: \(error)")
            #endif
        }
    }

    // MARK: - Live polling (real-time collaboration)

    /// Start polling the active page for remote changes. Call when the clipboard becomes visible.
    func startLivePolling() {
        guard !isLivePollingActive else { return }
        isLivePollingActive = true
        livePollTask?.cancel()
        livePollTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 5_000_000_000)
                guard !Task.isCancelled else { break }
                await self?.pullActivePageIfNeeded()
            }
        }
    }

    /// Stop polling. Call when the clipboard is hidden.
    func stopLivePolling() {
        isLivePollingActive = false
        livePollTask?.cancel()
        livePollTask = nil
    }

    /// Fetches the latest server version of the active page and merges if the page is not dirty locally.
    private func pullActivePageIfNeeded() async {
        let index = activePageIndex
        guard pages.indices.contains(index) else { return }
        let page = pages[index]
        let pageId = page.id
        // Pre-await guards: skip when there's nothing to pull or we're mid-edit.
        guard let remoteId = page.remoteId,
              !page.isDirty,
              !pendingPushPageIds.contains(pageId),
              !pushInFlight.contains(pageId)
        else { return }
        if let last = lastEditTimestamp,
           Date().timeIntervalSince(last) < pullEditQuietWindow {
            return
        }
        do {
            guard let obj = try await Store.shared.object(id: remoteId),
                  obj.isNote,
                  obj.status != V2ObjectStatus.archived.rawValue else {
                removeRemotePageFromClipboard(noteId: remoteId)
                return
            }
            let remoteLines = obj.noteLines
            let remoteTitle = obj.name
            // RE-VERIFY after the await — pages may have moved, the user may have started
            // typing, or a push may now be queued. Without this re-check the live poller
            // races user input and erases freshly typed characters.
            guard let nowIndex = pages.firstIndex(where: { $0.id == pageId }) else { return }
            let current = pages[nowIndex]
            guard current.remoteId == remoteId,
                  !current.isDirty,
                  !pendingPushPageIds.contains(pageId),
                  !pushInFlight.contains(pageId)
            else { return }
            if let last = lastEditTimestamp,
               Date().timeIntervalSince(last) < pullEditQuietWindow {
                return
            }
            let titleChanged = remoteTitle != current.title
            let linesChanged = remoteLines != current.lines
            guard titleChanged || linesChanged else { return }
            var next = pages
            if linesChanged {
                let incoming = remoteLines.isEmpty ? [ScratchpadLine()] : remoteLines
                next[nowIndex].lines = Self.uniquingLineIDs(incoming)
            }
            if titleChanged {
                next[nowIndex].title = remoteTitle
            }
            next[nowIndex].isDirty = false
            pages = next
            save()
        } catch {
            #if DEBUG
            print("[ScratchpadStore] livePoll pull failed: \(error)")
            #endif
        }
    }

    private func serverTitleForPage(_ page: ScratchpadPage, pageIndex: Int) -> String {
        let t = page.title.trimmingCharacters(in: .whitespacesAndNewlines)
        if !t.isEmpty { return t }
        return "Page \(pageIndex + 1)"
    }

    private func insertionDepth(afterId: UUID?, pageIndex: Int) -> Int {
        guard let afterId, let idx = lineIndex(id: afterId, pageIndex: pageIndex) else {
            return 0
        }
        let d = pages[pageIndex].lines[idx].depth
        return min(max(d, 0), ScratchpadLine.maxDepth)
    }

    private func mutateActiveLines(_ body: (inout [ScratchpadLine]) -> Void) {
        mutateLines(at: activePageIndex, body)
    }

    private func mutateLines(at pageIndex: Int, _ body: (inout [ScratchpadLine]) -> Void) {
        guard pages.indices.contains(pageIndex) else { return }
        guard pages[pageIndex].canEdit else { return }
        var nextPages = pages
        body(&nextPages[pageIndex].lines)
        nextPages[pageIndex].isDirty = true
        pages = nextPages
        lastEditTimestamp = Date()
        save()
        scheduleSyncForPage(at: pageIndex)
    }

    private func cancelPendingSync(forPageId pageId: UUID) {
        pushDebounceTasks[pageId]?.cancel()
        pushDebounceTasks[pageId] = nil
        pushRequeue.remove(pageId)
        pendingPushPageIds.remove(pageId)
        refreshPushPendingState()
    }

    private func cancelAllPendingSync() {
        for task in pushDebounceTasks.values {
            task.cancel()
        }
        pushDebounceTasks.removeAll()
        pendingPushPageIds.removeAll()
        pushInFlight.removeAll()
        pushRequeue.removeAll()
        refreshPushPendingState()
    }

    private func refreshPushPendingState() {
        isPushPending = !pendingPushPageIds.isEmpty
    }

    /// Persist the notebook off the main thread. A coalescer drops obsolete writes so a flurry
    /// of edits collapses into a single disk write — keeps typing snappy regardless of size.
    private func save() {
        guard let storageIdentity else { return }
        let token = saveCoalescer.nextToken()
        let coalescer = saveCoalescer
        let doc = ScratchpadNotebook(pages: pages, activePageIndex: activePageIndex)
        let fileURL = Self.documentFileURL(for: storageIdentity, fileManager: fileManager)
        saveQueue.async {
            if coalescer.isStale(token) { return }
            do {
                let data = try JSONEncoder().encode(doc)
                try FileManager.default.createDirectory(
                    at: fileURL.deletingLastPathComponent(),
                    withIntermediateDirectories: true
                )
                try data.write(to: fileURL, options: .atomic)
            } catch {
                #if DEBUG
                print("[ScratchpadStore] save failed: \(error)")
                #endif
            }
        }
    }

    private func loadNotebook(for identity: StorageIdentity) {
        let fileURL = Self.documentFileURL(for: identity, fileManager: fileManager)
        let legacyFileURL = Self.legacyDocumentFileURL(fileManager: fileManager)
        let userDefaultsDocument = Self.loadDocument(key: documentKey)
        let doc = Self.loadDocument(fileURL: fileURL)
            ?? Self.migratedLegacyDocument(
                fileURL: legacyFileURL,
                userDefaultsDocument: userDefaultsDocument,
                userId: identity.userId,
                orgId: identity.orgId
            )

        if let doc {
            let didCreateFromLegacy = Self.loadDocument(fileURL: fileURL) == nil
            let normalized = Self.normalizePages(doc.pages)
            pages = normalized
            activePageIndex = min(doc.activePageIndex, max(0, normalized.count - 1))
            if normalized != doc.pages || didCreateFromLegacy {
                save()
            }
            if didCreateFromLegacy {
                try? fileManager.removeItem(at: legacyFileURL)
            }
            UserDefaults.standard.removeObject(forKey: documentKey)
            UserDefaults.standard.removeObject(forKey: legacyLinesKey)
            return
        }

        if let legacy = Self.loadLegacyLines(key: legacyLinesKey) {
            let raw = legacy.isEmpty ? [ScratchpadLine()] : legacy
            pages = [ScratchpadPage(lines: Self.uniquingLineIDs(raw))]
            activePageIndex = 0
            save()
            UserDefaults.standard.removeObject(forKey: legacyLinesKey)
            return
        }

        pages = [ScratchpadPage()]
        activePageIndex = 0
        save()
    }

    private static func migratedLegacyDocument(
        fileURL: URL,
        userDefaultsDocument: ScratchpadNotebook?,
        userId: UUID,
        orgId: UUID
    ) -> ScratchpadNotebook? {
        guard let legacy = loadDocument(fileURL: fileURL) ?? userDefaultsDocument else { return nil }
        let pages = legacy.pages.filter { page in
            if page.remoteId == nil, page.createdBy == nil, page.orgId == nil {
                return true
            }
            if page.createdBy == userId { return page.orgId == nil || page.orgId == orgId }
            return false
        }
        guard !pages.isEmpty else { return nil }
        return ScratchpadNotebook(
            pages: pages,
            activePageIndex: min(legacy.activePageIndex, max(0, pages.count - 1))
        )
    }

    private static func loadDocument(fileURL: URL) -> ScratchpadNotebook? {
        guard let data = try? Data(contentsOf: fileURL) else { return nil }
        return try? JSONDecoder().decode(ScratchpadNotebook.self, from: data)
    }

    private static func loadDocument(key: String) -> ScratchpadNotebook? {
        guard let data = UserDefaults.standard.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(ScratchpadNotebook.self, from: data)
    }

    private static func loadLegacyLines(key: String) -> [ScratchpadLine]? {
        guard let data = UserDefaults.standard.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode([ScratchpadLine].self, from: data)
    }

    // MARK: - Identity (SwiftUI ForEach / TabView need stable unique ids)

    /// Reassigns UUIDs for duplicate `ScratchpadLine` rows (can happen with bad server JSON or legacy data).
    private static func uniquingLineIDs(_ lines: [ScratchpadLine]) -> [ScratchpadLine] {
        var seen = Set<UUID>()
        var out: [ScratchpadLine] = []
        out.reserveCapacity(lines.count)
        for var line in lines {
            if seen.insert(line.id).inserted {
                out.append(line)
            } else {
                repeat { line.id = UUID() } while seen.contains(line.id)
                seen.insert(line.id)
                out.append(line)
            }
        }
        return out
    }

    /// Ensures each page has a distinct `id` and that line ids are unique within the page.
    private static func normalizePages(_ pages: [ScratchpadPage]) -> [ScratchpadPage] {
        var seenPage = Set<UUID>()
        return pages.map { page in
            var p = page
            if !seenPage.insert(p.id).inserted {
                repeat { p.id = UUID() } while seenPage.contains(p.id)
                seenPage.insert(p.id)
            }
            p.lines = uniquingLineIDs(p.lines)
            return p
        }
    }

    /// Returns a short, user-friendly error string; strips raw HTML bodies (e.g. 502 gateway pages).
    private static func sanitizedError(_ error: Error) -> String {
        let desc = error.localizedDescription
        if desc.contains("<!DOCTYPE") || desc.contains("<html") || desc.count > 200 {
            return "Sync failed — check your connection"
        }
        return desc
    }
}
