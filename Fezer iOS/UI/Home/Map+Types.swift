import SwiftUI

/// Map vs list of pins on the locations map (toolbar list control lives in `OrbContainerView` when embedded from Home).
enum HomeMapDisplayMode: String, CaseIterable {
    case map = "Map"
    case list = "List"

    var icon: String {
        switch self {
        case .map: return "map"
        case .list: return "list.bullet"
        }
    }
}

enum CreationSheet: String, Identifiable {
    case menu, project, team, report, user
    var id: String { rawValue }
}

/// Connects the home **map** FAB to `MyProjectsView` (embedded list): incrementing the counter means “create a row under the current umbrella now.”
@MainActor
final class MapUmbrellaListBridge: ObservableObject {
    @Published private(set) var createFromFABCount: Int = 0
    /// `MapScreen` sets this to refresh map pins when the umbrella list creates a project.
    var onAfterUmbrellaProjectInserted: (() -> Void)?

    func requestCreateFromFAB() {
        createFromFABCount &+= 1
    }
}

struct MapScreen_Previews: PreviewProvider {
    static var previews: some View {
        MapScreenPreviewHost()
            .environmentObject(HomeTabManager())
            .environmentObject(ProfileContextStore.shared)
    }
}

private struct MapScreenPreviewHost: View {
    @StateObject private var searchViewModel = SearchViewModel()
    @StateObject private var projectDetailsChrome = ProjectDetailsMapChromeBridge(mapScoped: true)
    @StateObject private var orbViewModel: OrbViewModel
    @StateObject private var homeMapKitBridge = HomeMapKitBridge()
    @State private var homeMapDisplayMode: HomeMapDisplayMode = .map
    @State private var mapFabExpanded = false
    @State private var isSearchMode = false
    @FocusState private var queryFocused: Bool

    init() {
        let u = User(
            id: UUID(),
            email: "user@example.com",
            firstName: "John",
            lastName: "Doe",
            role: .user
        )
        _orbViewModel = StateObject(wrappedValue: OrbViewModel(user: u))
    }

    private var previewUser: User {
        User(
            id: UUID(),
            email: "user@example.com",
            firstName: "John",
            lastName: "Doe",
            role: .user
        )
    }

    var body: some View {
        MapScreen(
            user: previewUser,
            selectedTab: .constant(0),
            searchViewModel: searchViewModel,
            projectDetailsChrome: projectDetailsChrome,
            orbViewModel: orbViewModel,
            homeMapDisplayMode: $homeMapDisplayMode,
            mapFabExpanded: $mapFabExpanded,
            isSearchMode: $isSearchMode,
            isQueryFieldFocused: $queryFocused,
            isLoadingMapPins: .constant(false),
            embeddedInHome: false
        )
        .environmentObject(homeMapKitBridge)
        .environmentObject(InventoryViewPresenter())
        .environmentObject(MapUmbrellaListBridge())
    }
}
