import SwiftUI

struct TabbedHomeContainerView: View {
    let user: User
    @StateObject private var tabManager = HomeTabManager()

    private var hasMultipleTabs: Bool { tabManager.tabs.count > 1 }

    var body: some View {
        ZStack(alignment: .top) {
            VStack(spacing: 0) {
                ZStack {
                    ForEach(tabManager.tabs) { tab in
                        let tabId = tab.id
                        NavigationStack {
                            HomeDashboardView(user: user)
                        }
                        .environment(\.updateTabInfo, { title, icon in
                            tabManager.updateTitle(title, for: tabId)
                            tabManager.updateIcon(icon, for: tabId)
                        })
                        .opacity(tabId == tabManager.activeTabId ? 1 : 0)
                        .allowsHitTesting(tabId == tabManager.activeTabId && !tabManager.showingGrid)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                if hasMultipleTabs {
                    bottomStripSection
                }
            }

            if tabManager.showingGrid {
                HomeTabGridView(tabManager: tabManager)
                    .transition(.opacity.combined(with: .scale(scale: 0.95)))
                    .zIndex(999)
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.85), value: tabManager.showingGrid)
        .animation(.spring(response: 0.35, dampingFraction: 0.85), value: tabManager.stripExpanded)
        .animation(.spring(response: 0.35, dampingFraction: 0.85), value: hasMultipleTabs)
        .environmentObject(tabManager)
    }

    // MARK: - Bottom Strip

    @ViewBuilder
    private var bottomStripSection: some View {
        if tabManager.stripExpanded {
            VStack(spacing: 0) {
                Divider()
                HomeTabStripView(tabManager: tabManager)
                    .padding(.vertical, 4)
            }
            .background(Color(.systemGroupedBackground))
            .transition(.move(edge: .bottom).combined(with: .opacity))
        } else {
            collapsedStripHandle
                .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }

    private var collapsedStripHandle: some View {
        Button {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                tabManager.stripExpanded = true
            }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: "chevron.up")
                    .font(.system(size: 9, weight: .bold))
                Text("\(tabManager.tabs.count) Tabs")
                    .font(.system(size: 13, weight: .semibold))
            }
            .foregroundColor(.secondary)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(
                Capsule()
                    .fill(Color(.secondarySystemGroupedBackground))
            )
            .overlay(
                Capsule()
                    .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
        .background(Color(.systemGroupedBackground))
    }
}
