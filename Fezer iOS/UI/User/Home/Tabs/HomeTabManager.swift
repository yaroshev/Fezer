import SwiftUI
import UIKit

// MARK: - Tab Model

struct HomeTab: Identifiable, Equatable {
    let id: UUID
    var title: String
    var icon: String
    var snapshot: UIImage?
    let createdAt: Date

    init(title: String = "Home", icon: String = "house.fill") {
        self.id = UUID()
        self.title = title
        self.icon = icon
        self.snapshot = nil
        self.createdAt = Date()
    }

    static func == (lhs: HomeTab, rhs: HomeTab) -> Bool {
        lhs.id == rhs.id && lhs.title == rhs.title && lhs.icon == rhs.icon
    }
}

// MARK: - Environment Key for Tab Title Updates

private struct TabInfoUpdateKey: EnvironmentKey {
    static let defaultValue: ((String, String) -> Void)? = nil
}

extension EnvironmentValues {
    var updateTabInfo: ((String, String) -> Void)? {
        get { self[TabInfoUpdateKey.self] }
        set { self[TabInfoUpdateKey.self] = newValue }
    }
}

// MARK: - Tab Title Tracker Modifier

struct TabTitleTracker: ViewModifier {
    let title: String
    let icon: String
    @Environment(\.updateTabInfo) var updateTabInfo

    func body(content: Content) -> some View {
        content.onAppear {
            updateTabInfo?(title, icon)
        }
    }
}

extension View {
    func tracksTabTitle(_ title: String, icon: String) -> some View {
        modifier(TabTitleTracker(title: title, icon: icon))
    }
}

// MARK: - Tab Manager

@MainActor
final class HomeTabManager: ObservableObject {
    static let maxTabs = 12

    @Published var tabs: [HomeTab]
    @Published var activeTabId: UUID
    @Published var showingGrid: Bool = false
    @Published var stripExpanded: Bool = false

    init() {
        let firstTab = HomeTab()
        self.tabs = [firstTab]
        self.activeTabId = firstTab.id
    }

    var activeTab: HomeTab? {
        tabs.first { $0.id == activeTabId }
    }

    var activeTabIndex: Int {
        tabs.firstIndex { $0.id == activeTabId } ?? 0
    }

    // MARK: - Tab Actions

    func addTab() {
        guard tabs.count < Self.maxTabs else { return }
        captureSnapshot()
        let newTab = HomeTab()
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
            tabs.append(newTab)
            activeTabId = newTab.id
            showingGrid = false
            stripExpanded = true
        }
    }

    func closeTab(_ id: UUID) {
        guard tabs.count > 1 else { return }
        guard let index = tabs.firstIndex(where: { $0.id == id }) else { return }
        let wasActive = id == activeTabId
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
            tabs.remove(at: index)
            if wasActive {
                let newIndex = min(index, tabs.count - 1)
                activeTabId = tabs[newIndex].id
            }
            if tabs.count <= 1 { stripExpanded = false }
        }
    }

    func switchTo(_ id: UUID) {
        guard id != activeTabId else { return }
        guard tabs.contains(where: { $0.id == id }) else { return }
        captureSnapshot()
        UISelectionFeedbackGenerator().selectionChanged()
        withAnimation(.spring(response: 0.3, dampingFraction: 0.88)) {
            activeTabId = id
            showingGrid = false
        }
    }

    func updateTitle(_ title: String, for tabId: UUID) {
        guard let index = tabs.firstIndex(where: { $0.id == tabId }) else { return }
        if tabs[index].title != title {
            tabs[index].title = title
        }
    }

    func updateIcon(_ icon: String, for tabId: UUID) {
        guard let index = tabs.firstIndex(where: { $0.id == tabId }) else { return }
        if tabs[index].icon != icon {
            tabs[index].icon = icon
        }
    }

    func closeAllExcept(_ id: UUID) {
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
            tabs.removeAll { $0.id != id }
            activeTabId = id
            stripExpanded = false
        }
    }

    func closeAll() {
        let newTab = HomeTab()
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
            tabs = [newTab]
            activeTabId = newTab.id
            stripExpanded = false
        }
    }

    func goToPreviousTab() {
        let index = activeTabIndex
        guard index > 0 else { return }
        switchTo(tabs[index - 1].id)
    }

    func goToNextTab() {
        let index = activeTabIndex
        guard index < tabs.count - 1 else { return }
        switchTo(tabs[index + 1].id)
    }

    func enterGrid() {
        captureSnapshot()
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) {
            showingGrid = true
        }
    }

    func exitGrid() {
        withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
            showingGrid = false
        }
    }

    // MARK: - Snapshot Capture

    private func captureSnapshot() {
        guard let window = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .flatMap({ $0.windows })
            .first(where: { $0.isKeyWindow }) else { return }

        let renderer = UIGraphicsImageRenderer(size: window.bounds.size)
        let fullImage = renderer.image { _ in
            window.drawHierarchy(in: window.bounds, afterScreenUpdates: false)
        }

        let maxDim: CGFloat = 400
        let scale = min(maxDim / fullImage.size.width, maxDim / fullImage.size.height, 1.0)
        let targetImage: UIImage
        if scale < 1 {
            let newSize = CGSize(width: fullImage.size.width * scale, height: fullImage.size.height * scale)
            let smallRenderer = UIGraphicsImageRenderer(size: newSize)
            targetImage = smallRenderer.image { _ in
                fullImage.draw(in: CGRect(origin: .zero, size: newSize))
            }
        } else {
            targetImage = fullImage
        }

        if let idx = tabs.firstIndex(where: { $0.id == activeTabId }) {
            tabs[idx].snapshot = targetImage
        }
    }
}
