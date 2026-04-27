import SwiftUI

struct TabbedHomeContainerView: View {
    let user: User
    @EnvironmentObject private var pendingDeepLinks: PendingDeepLinkState
    @EnvironmentObject private var tabManager: HomeTabManager
    @EnvironmentObject private var profileStore: ProfileContextStore
    @State private var showLocationsMapPerTab: [UUID: Bool] = [:]

    @StateObject private var searchViewModel = SearchViewModel()
    @StateObject private var mapProjectChrome = ProjectDetailsMapChromeBridge(mapScoped: true)
    @StateObject private var scratchpadStore = ScratchpadStore()
    @StateObject private var orbViewModel: OrbViewModel
    @State private var homeMapDisplayMode: HomeMapDisplayMode = .map
    @State private var mapFabExpanded = false

    init(user: User) {
        self.user = user
        _orbViewModel = StateObject(wrappedValue: OrbViewModel(user: user))
    }

    private func mapBinding(for tabId: UUID) -> Binding<Bool> {
        Binding(
            get: { showLocationsMapPerTab[tabId] ?? false },
            set: { showLocationsMapPerTab[tabId] = $0 }
        )
    }

    var body: some View {
        ZStack {
            Color(.systemGroupedBackground)
                .ignoresSafeArea()

            ForEach(tabManager.tabs) { tab in
                let tabId = tab.id

                NavigationStack {
                    HomeView(
                        user: user,
                        homeTabId: tabId,
                        showLocationsMap: mapBinding(for: tabId),
                        searchViewModel: searchViewModel,
                        orbViewModel: orbViewModel,
                        projectDetailsChrome: mapProjectChrome,
                        homeMapDisplayMode: $homeMapDisplayMode,
                        mapFabExpanded: $mapFabExpanded
                    )
                }
                .environmentObject(searchViewModel)
                .environmentObject(scratchpadStore)
                .environmentObject(orbViewModel)
                .environment(\.updateTabInfo, { title, icon in
                    tabManager.updateTitle(title, for: tabId)
                    tabManager.updateIcon(icon, for: tabId)
                })
                .opacity(tabId == tabManager.activeTabId ? 1 : 0)
                .allowsHitTesting(tabId == tabManager.activeTabId && !tabManager.showingGrid)
            }
        }
        .onChange(of: pendingDeepLinks.pendingTaskId) { _, taskId in
            guard let taskId else { return }
            let openPerms = pendingDeepLinks.pendingTaskOpenParticipantPermissions
            pendingDeepLinks.clearTask()
            Task { await orbViewModel.handleDeliveredTaskDeepLink(id: taskId, openParticipantPermissions: openPerms) }
        }
        .onAppear {
            if let taskId = pendingDeepLinks.pendingTaskId {
                let openPerms = pendingDeepLinks.pendingTaskOpenParticipantPermissions
                pendingDeepLinks.clearTask()
                Task { await orbViewModel.handleDeliveredTaskDeepLink(id: taskId, openParticipantPermissions: openPerms) }
            }
        }
        .sheet(item: $orbViewModel.participantPermissionsTaskSheet) { item in
            TaskDeepLinkLoaderView(
                taskId: item.id,
                openParticipantPermissionsOnAppear: true,
                onDismiss: { orbViewModel.participantPermissionsTaskSheet = nil }
            )
        }
        .onReceive(NotificationCenter.default.publisher(for: NotificationNames.openSharedNote)) { output in
            let id: UUID? = {
                if let u = output.userInfo?["noteId"] as? UUID { return u }
                if let s = output.userInfo?["noteId"] as? String { return UUID(uuidString: s) }
                return nil
            }()
            guard let id else { return }
            Task { await openSharedNoteFromDeepLink(noteId: id) }
        }
        .onReceive(NotificationCenter.default.publisher(for: NotificationNames.noteShareAccessChanged)) { _ in
            Task { await syncScratchpadForNoteAccessChange() }
        }
        .onReceive(NotificationCenter.default.publisher(for: NotificationNames.notesRealtimeChanged)) { _ in
            Task { await syncScratchpadForNoteAccessChange() }
        }
    }

    private func openSharedNoteFromDeepLink(noteId: UUID) async {
        do {
            if let note = try await Store.shared.object(id: noteId), note.isNote {
                _ = await profileStore.switchToWorkspaceOrgIfAvailable(note.orgId)
            }
            let orgId = try await profileStore.resolvedWorkspaceOrgId()
            await scratchpadStore.deliverSharedNoteDeepLink(
                userId: user.id,
                orgId: orgId,
                noteId: noteId
            )
        } catch {
            #if DEBUG
            print("[TabbedHomeContainerView] openSharedNote: \(error)")
            #endif
        }
    }

    private func syncScratchpadForNoteAccessChange() async {
        do {
            let orgId = try await profileStore.resolvedWorkspaceOrgId()
            await scratchpadStore.syncWithServer(userId: user.id, orgId: orgId)
        } catch {
            #if DEBUG
            print("[TabbedHomeContainerView] sync note access: \(error)")
            #endif
        }
    }
}
