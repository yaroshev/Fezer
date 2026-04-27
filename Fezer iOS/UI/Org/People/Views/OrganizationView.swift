import SwiftUI

struct OrganizationView: View {
    enum Tab: String, CaseIterable {
        case company = "Company"
        case people = "People"
    }

    @State private var selectedTab: Tab = .company
    @State private var searchText = ""
    @State private var addCompanyTrigger = false
    @State private var isPlusPressed = false
    @Namespace private var tabNamespace
    @StateObject private var viewModel = OrganizationViewModel()
    @Environment(\.dismiss) private var dismiss

    private let toolbarControlSize: CGFloat = 44

    var body: some View {
        VStack(spacing: 0) {
            tabSwitcher
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(Color(.systemGroupedBackground))

            Group {
                switch selectedTab {
                case .company:
                    OrganizationCompanyView(viewModel: viewModel, searchText: $searchText)
                case .people:
                    OrganizationPeopleView(viewModel: viewModel, searchText: $searchText)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(Color(.systemGroupedBackground))
        .navigationBarBackButtonHidden(true)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                backButton
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            HStack(spacing: 10) {
                floatingSearchPill
                    .frame(maxWidth: 360)
                    .layoutPriority(1)
                if selectedTab != .people {
                    addFAB
                }
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 8)
            .background(Color(.systemGroupedBackground).ignoresSafeArea(edges: .bottom))
        }
        .onChange(of: selectedTab) { _, _ in
            searchText = ""
        }
        .onChange(of: addCompanyTrigger) { _, v in
            if v { Task { await viewModel.quickCreateCompany(); addCompanyTrigger = false } }
        }
        .alert("Error", isPresented: Binding(
            get: { viewModel.errorMessage != nil },
            set: { if !$0 { viewModel.errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) { viewModel.errorMessage = nil }
        } message: {
            if let msg = viewModel.errorMessage { Text(msg) }
        }
    }

    private var backButton: some View {
        Button {
            dismiss()
        } label: {
            Image(systemName: "chevron.left")
                .font(.system(size: 18, weight: .semibold))
                .foregroundColor(.primary)
                .frame(width: toolbarControlSize, height: toolbarControlSize)
                .background(Circle().fill(Color(.secondarySystemGroupedBackground)))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
    }

    private var tabSwitcher: some View {
        ZStack {
            Capsule(style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))

            Capsule(style: .continuous)
                .fill(Color.blue)
                .matchedGeometryEffect(id: selectedTab, in: tabNamespace, properties: .frame, isSource: false)

            HStack(spacing: 0) {
                ForEach(Tab.allCases, id: \.self) { tab in
                    Button {
                        withAnimation(.interactiveSpring(response: 0.32, dampingFraction: 0.86, blendDuration: 0.2)) {
                            selectedTab = tab
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: tabIcon(for: tab))
                                .font(.system(size: 14, weight: .medium))
                            Text(tab.rawValue)
                                .font(.system(size: 15, weight: .semibold))
                        }
                        .foregroundColor(selectedTab == tab ? .white : .primary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 40)
                        .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .matchedGeometryEffect(id: tab, in: tabNamespace, properties: .frame, isSource: true)
                }
            }
        }
        .padding(4)
        .frame(maxWidth: .infinity)
        .frame(height: 48)
    }

    private func tabIcon(for tab: Tab) -> String {
        switch tab {
        case .company: return "building.2"
        case .people: return "person.2"
        }
    }

    private var floatingSearchPill: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(.secondary)
            TextField("Search \(selectedTab.rawValue.lowercased())…", text: $searchText)
                .font(.system(size: 16, weight: .medium))
                .textInputAutocapitalization(.never)
                .disableAutocorrection(true)
            if !searchText.isEmpty {
                Button { searchText = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(.horizontal, 16)
        .frame(height: 56)
        .background(Capsule(style: .continuous).fill(Color(.secondarySystemGroupedBackground)))
        .overlay(Capsule(style: .continuous).stroke(Color(.separator).opacity(0.6), lineWidth: 1))
        .shadow(color: Color.black.opacity(0.1), radius: 8, x: 0, y: 4)
    }

    private var addFAB: some View {
        let handleTap = {
            switch selectedTab {
            case .company: addCompanyTrigger = true
            case .people: break
            }
        }
        return Image(systemName: "plus")
            .font(.system(size: 22, weight: .bold))
            .foregroundColor(.white)
            .frame(width: 56, height: 56)
            .background(Color.blue)
            .clipShape(Circle())
            .shadow(color: Color.black.opacity(0.2), radius: 10, x: 0, y: 6)
            .scaleEffect(isPlusPressed ? 0.92 : 1)
            .animation(.snappy(duration: 0.18), value: isPlusPressed)
            .contentShape(Circle())
            .onTapGesture(perform: handleTap)
            .onLongPressGesture(minimumDuration: 0.35, maximumDistance: 80, pressing: { pressing in
                isPlusPressed = pressing
            }, perform: {})
            .accessibilityLabel("Add \(selectedTab.rawValue)")
            .accessibilityAddTraits(.isButton)
    }
}
