import SwiftUI

struct HomeTabGridView: View {
    @ObservedObject var tabManager: HomeTabManager
    @State private var dragOffsets: [UUID: CGFloat] = [:]

    private let columns = [
        GridItem(.flexible(), spacing: 14),
        GridItem(.flexible(), spacing: 14)
    ]

    var body: some View {
        ZStack {
            Rectangle()
                .fill(.ultraThinMaterial)
                .ignoresSafeArea()

            VStack(spacing: 0) {
                headerBar

                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVGrid(columns: columns, spacing: 14) {
                            ForEach(tabManager.tabs) { tab in
                                tabCard(tab)
                                    .id(tab.id)
                                    .transition(.asymmetric(
                                        insertion: .scale(scale: 0.8).combined(with: .opacity),
                                        removal: .move(edge: .leading).combined(with: .opacity)
                                    ))
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 8)
                        .padding(.bottom, 120)
                    }
                    .onAppear {
                        proxy.scrollTo(tabManager.activeTabId, anchor: .center)
                    }
                }

                Spacer(minLength: 0)

                bottomToolbar
            }
        }
    }

    // MARK: - Header

    private var headerBar: some View {
        HStack {
            Text("\(tabManager.tabs.count) Tab\(tabManager.tabs.count == 1 ? "" : "s")")
                .font(.system(size: 20, weight: .bold))

            Spacer()

            Button {
                tabManager.exitGrid()
            } label: {
                Text("Done")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(.blue)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 20)
        .padding(.top, 20)
        .padding(.bottom, 12)
    }

    // MARK: - Tab Card

    @ViewBuilder
    private func tabCard(_ tab: HomeTab) -> some View {
        let isActive = tab.id == tabManager.activeTabId
        let offset = dragOffsets[tab.id] ?? 0

        VStack(spacing: 0) {
            // Title bar
            HStack(spacing: 6) {
                Image(systemName: tab.icon)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(isActive ? .blue : .secondary)

                Text(tab.title)
                    .font(.system(size: 13, weight: .semibold))
                    .lineLimit(1)
                    .foregroundColor(.primary)

                Spacer()

                if tabManager.tabs.count > 1 {
                    Button {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                            tabManager.closeTab(tab.id)
                            dragOffsets[tab.id] = nil
                        }
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundColor(.secondary)
                            .frame(width: 20, height: 20)
                            .background(
                                Circle()
                                    .fill(Color(.systemGray5))
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(Color(.secondarySystemGroupedBackground))

            // Content preview
            Group {
                if let snapshot = tab.snapshot {
                    Image(uiImage: snapshot)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(height: 180)
                        .clipped()
                } else {
                    Rectangle()
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color(.tertiarySystemGroupedBackground),
                                    Color(.systemGroupedBackground)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .frame(height: 180)
                        .overlay(
                            VStack(spacing: 8) {
                                Image(systemName: tab.icon)
                                    .font(.system(size: 32, weight: .ultraLight))
                                    .foregroundColor(Color(.systemGray3))
                                Text(tab.title)
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundColor(Color(.systemGray2))
                            }
                        )
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(isActive ? Color.blue : Color.clear, lineWidth: 2.5)
        )
        .shadow(color: .black.opacity(isActive ? 0.12 : 0.06), radius: isActive ? 8 : 4, x: 0, y: 2)
        .scaleEffect(isActive ? 1.03 : 1.0)
        .offset(x: offset)
        .opacity(1.0 - min(abs(offset) / CGFloat(250), 0.8))
        .gesture(
            DragGesture(minimumDistance: 20)
                .onChanged { value in
                    guard tabManager.tabs.count > 1 else { return }
                    dragOffsets[tab.id] = value.translation.width
                }
                .onEnded { value in
                    guard tabManager.tabs.count > 1 else { return }
                    if abs(value.translation.width) > 100 {
                        let direction: CGFloat = value.translation.width > 0 ? 500 : -500
                        withAnimation(.easeOut(duration: 0.2)) {
                            dragOffsets[tab.id] = direction
                        }
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                                tabManager.closeTab(tab.id)
                                dragOffsets[tab.id] = nil
                            }
                        }
                    } else {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                            dragOffsets[tab.id] = 0
                        }
                    }
                }
        )
        .onTapGesture {
            tabManager.switchTo(tab.id)
        }
        .contextMenu {
            Button {
                tabManager.switchTo(tab.id)
            } label: {
                Label("Open Tab", systemImage: "arrow.up.left.and.arrow.down.right")
            }

            if tabManager.tabs.count > 1 {
                Divider()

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
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.85), value: isActive)
    }

    // MARK: - Bottom Toolbar

    private var bottomToolbar: some View {
        HStack {
            if tabManager.tabs.count > 1 {
                Button(role: .destructive) {
                    tabManager.closeAll()
                } label: {
                    Text("Close All")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundColor(.red)
                }
                .buttonStyle(.plain)
            }

            Spacer()

            Button {
                tabManager.addTab()
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundColor(.blue)
                    .frame(width: 44, height: 44)
                    .background(
                        Circle()
                            .fill(Color(.secondarySystemGroupedBackground))
                    )
                    .overlay(
                        Circle()
                            .strokeBorder(Color.primary.opacity(0.12), lineWidth: 1)
                    )
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 20)
    }
}
