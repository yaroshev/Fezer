import SwiftUI

struct HomeTabStripView: View {
    @ObservedObject var tabManager: HomeTabManager
    @Namespace private var tabNamespace

    var body: some View {
        HStack(spacing: 10) {
            gridButton
            tabScrollArea
            Spacer(minLength: 0)
            collapseButton
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
    }

    // MARK: - Scrollable Tab Pills

    private var tabScrollArea: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(tabManager.tabs) { tab in
                        tabPill(tab)
                            .id(tab.id)
                    }
                }
            }
            .onChange(of: tabManager.activeTabId) { _, _ in
                withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                    proxy.scrollTo(tabManager.activeTabId, anchor: .center)
                }
            }
        }
    }

    // MARK: - Single Tab Pill

    @ViewBuilder
    private func tabPill(_ tab: HomeTab) -> some View {
        let isActive = tab.id == tabManager.activeTabId

        Button {
            tabManager.switchTo(tab.id)
        } label: {
            HStack(spacing: 7) {
                Image(systemName: tab.icon)
                    .font(.system(size: 13, weight: .semibold))

                Text(tab.title)
                    .font(.system(size: 15, weight: isActive ? .semibold : .medium))
                    .lineLimit(1)

                if tabManager.tabs.count > 1 {
                    Button {
                        tabManager.closeTab(tab.id)
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundColor(isActive ? .white.opacity(0.7) : Color(.systemGray))
                            .frame(width: 22, height: 22)
                            .background(
                                Circle()
                                    .fill(isActive ? Color.white.opacity(0.2) : Color(.systemGray5))
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .foregroundColor(isActive ? .white : .primary)
            .background(
                ZStack {
                    if isActive {
                        Capsule()
                            .fill(Color.blue)
                            .matchedGeometryEffect(id: "activeTab", in: tabNamespace)
                    } else {
                        Capsule()
                            .fill(Color(.secondarySystemGroupedBackground))
                    }
                }
            )
            .overlay(
                Capsule()
                    .strokeBorder(isActive ? Color.clear : Color.primary.opacity(0.08), lineWidth: 1)
            )
            .animation(.spring(response: 0.3, dampingFraction: 0.85), value: tabManager.activeTabId)
        }
        .buttonStyle(.plain)
        .frame(maxWidth: 160)
        .contextMenu {
            if tabManager.tabs.count > 1 {
                Button(role: .destructive) {
                    tabManager.closeTab(tab.id)
                } label: {
                    Label("Close Tab", systemImage: "xmark")
                }

                Button(role: .destructive) {
                    tabManager.closeAllExcept(tab.id)
                } label: {
                    Label("Close Other Tabs", systemImage: "xmark.square")
                }

                Divider()
            }

            Button {
                tabManager.addTab()
            } label: {
                Label("New Tab", systemImage: "plus")
            }
        }
    }

    // MARK: - Grid Button (shows tab count, Safari-style)

    private var gridButton: some View {
        Button {
            tabManager.enterGrid()
        } label: {
            Text("\(tabManager.tabs.count)")
                .font(.system(size: 14, weight: .bold))
                .monospacedDigit()
                .foregroundColor(.primary)
                .frame(width: 34, height: 34)
                .background(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(Color(.secondarySystemGroupedBackground))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.2), lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Collapse Button

    private var collapseButton: some View {
        Button {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                tabManager.stripExpanded = false
            }
        } label: {
            Image(systemName: "chevron.down")
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(.secondary)
                .frame(width: 34, height: 34)
                .background(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(Color(.secondarySystemGroupedBackground))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
    }
}
