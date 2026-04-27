import SwiftUI

// MARK: - Layout

enum SearchLayout {
    case standalone
    case homeOverlay
}

// MARK: - Shared search UI

struct SearchViewContent: View {
    let user: User
    var layout: SearchLayout
    var initialQuery: String? = nil

    @ObservedObject var viewModel: SearchViewModel
    @FocusState private var isTextFieldFocused: Bool

    var body: some View {
        NavigationStack {
            ZStack {
                Color(.systemGroupedBackground)
                    .ignoresSafeArea()

                VStack(spacing: 0) {
                    if layout == .standalone {
                        searchBar
                    }

                    if viewModel.hasResults {
                        categoryFilterBar
                            .transition(.move(edge: .top).combined(with: .opacity))
                    }

                    content
                }
                .animation(.easeOut(duration: 0.25), value: viewModel.hasResults)
            }
            .navigationTitle("Search")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar(layout == .homeOverlay ? .hidden : .automatic, for: .navigationBar)
            .onAppear {
                if layout == .standalone, let q = initialQuery, !q.isEmpty {
                    viewModel.query = q
                    viewModel.executeSearch(q)
                }
            }
        }
    }

    // MARK: - Search Bar

    private var searchBar: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.body.weight(.medium))
                .foregroundStyle(.secondary)

            TextField("Search projects, teams, people...", text: $viewModel.query)
                .textFieldStyle(.plain)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .focused($isTextFieldFocused)
                .submitLabel(.search)
                .onSubmit {
                    let q = viewModel.query.trimmingCharacters(in: .whitespacesAndNewlines)
                    if q.count >= 2 { viewModel.executeSearch(q) }
                }

            if !viewModel.query.isEmpty {
                Button {
                    viewModel.clearQuery()
                    isTextFieldFocused = true
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
                .transition(.scale.combined(with: .opacity))
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .padding(.horizontal)
        .padding(.top, 4)
        .padding(.bottom, 8)
        .animation(.easeOut(duration: 0.2), value: viewModel.query.isEmpty)
    }

    // MARK: - Category Filter

    private var categoryFilterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                filterPill(
                    label: "All",
                    count: viewModel.results.totalCount,
                    isSelected: viewModel.activeFilter == nil
                ) {
                    withAnimation(.easeOut(duration: 0.2)) { viewModel.activeFilter = nil }
                }

                ForEach(viewModel.activeCategories) { category in
                    filterPill(
                        label: category.label,
                        count: viewModel.count(for: category),
                        isSelected: viewModel.activeFilter == category
                    ) {
                        withAnimation(.easeOut(duration: 0.2)) {
                            viewModel.activeFilter = viewModel.activeFilter == category ? nil : category
                        }
                    }
                }
            }
            .padding(.horizontal)
            .padding(.vertical, 6)
        }
    }

    private func filterPill(
        label: String,
        count: Int,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Text(label)
                    .font(.subheadline.weight(.medium))
                Text("\(count)")
                    .font(.caption2.weight(.semibold))
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1)
                    .background(
                        isSelected
                            ? Color.white.opacity(0.2)
                            : Color.primary.opacity(0.08),
                        in: Capsule()
                    )
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(
                isSelected ? Color.accentColor : Color(.tertiarySystemFill),
                in: Capsule()
            )
            .foregroundStyle(isSelected ? .white : .primary)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Content Switching

    @ViewBuilder
    private var content: some View {
        if viewModel.isSearching {
            loadingState
        } else if let error = viewModel.errorMessage {
            errorState(error)
        } else if viewModel.hasSearched && !viewModel.hasResults {
            emptyState
        } else if viewModel.hasResults {
            resultsList
        } else if layout == .standalone {
            idleState
        } else {
            Color.clear
        }
    }

    // MARK: - Idle (Globe + Recents)

    private var idleState: some View {
        ScrollView {
            VStack(spacing: 28) {
                OrbView(state: .idle)
                    .frame(height: 280)

                if !viewModel.recentSearches.isEmpty {
                    recentsSection
                }
            }
            .padding(.top, 8)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private var recentsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Recent")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Clear") { viewModel.clearRecents() }
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal)

            LazyVStack(spacing: 0) {
                ForEach(viewModel.recentSearches, id: \.self) { term in
                    Button {
                        viewModel.selectRecent(term)
                        isTextFieldFocused = true
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "clock.arrow.circlepath")
                                .font(.subheadline)
                                .foregroundStyle(.tertiary)
                            Text(term)
                                .font(.body)
                                .foregroundStyle(.primary)
                                .lineLimit(1)
                            Spacer()
                            Button {
                                withAnimation { viewModel.removeRecent(term) }
                            } label: {
                                Image(systemName: "xmark")
                                    .font(.caption2.weight(.medium))
                                    .foregroundStyle(.tertiary)
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                    }
                    .buttonStyle(.plain)

                    if term != viewModel.recentSearches.last {
                        Divider().padding(.leading, 48)
                    }
                }
            }
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .padding(.horizontal)
        }
    }

    // MARK: - Results

    private var resultsList: some View {
        let r = viewModel.filteredResults

        return ScrollView {
            LazyVStack(spacing: 20) {
                if !r.projects.isEmpty {
                    resultSection(title: "Projects", icon: "building.2.fill", color: .blue) {
                        ForEach(r.projects) { project in
                            NavigationLink {
                                if let p = Project(obj: project) {
                                    ProjectDetailsView(project: p)
                                        .environmentObject(ProjectDetailsMapChromeBridge.inactive)
                                } else {
                                    Text("Project unavailable")
                                        .foregroundStyle(.secondary)
                                }
                            } label: {
                                SearchResultRow(
                                    icon: "building.2.fill", color: .blue,
                                    title: project.name,
                                    subtitle: project.meta.string("location") ?? project.statusText,
                                    trailing: project.isProjectActive ? "Active" : "Inactive",
                                    trailingColor: project.isProjectActive ? .green : .secondary
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                if !r.tools.isEmpty {
                    resultSection(title: "Tools", icon: "wrench.and.screwdriver.fill", color: .orange) {
                        ForEach(r.tools) { tool in
                            NavigationLink {
                                ToolDetailView(toolId: tool.id)
                            } label: {
                                SearchResultRow(
                                    icon: "wrench.and.screwdriver.fill", color: .orange,
                                    title: tool.name,
                                    subtitle: tool.category ?? tool.displayProjectInfo,
                                    trailing: tool.itemStatus.displayName,
                                    trailingColor: statusColor(tool.itemStatus)
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                if !r.supplies.isEmpty {
                    resultSection(title: "Supplies", icon: "shippingbox.fill", color: .teal) {
                        ForEach(r.supplies) { supply in
                            SearchResultRow(
                                icon: "shippingbox.fill", color: .teal,
                                title: supply.name,
                                subtitle: supply.category ?? supply.displayProjectInfo,
                                trailing: supply.itemStatus.displayName,
                                trailingColor: statusColor(supply.itemStatus)
                            )
                        }
                    }
                }

                if !r.people.isEmpty {
                    resultSection(title: "People", icon: "person.fill", color: .indigo) {
                        ForEach(r.people) { person in
                            NavigationLink {
                                ProfileView(user: person)
                            } label: {
                                SearchResultRow(
                                    icon: "person.fill", color: .indigo,
                                    title: person.displayName,
                                    subtitle: person.position ?? person.department ?? person.email,
                                    trailing: nil,
                                    trailingColor: nil,
                                    avatarUrl: person.fullAvatarUrl
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                if !r.companies.isEmpty {
                    resultSection(title: "Companies", icon: "building.fill", color: .green) {
                        ForEach(r.companies) { company in
                            NavigationLink {
                                CompanyProfileView(companyId: company.id, initialCompany: company, autoLoad: true)
                            } label: {
                                SearchResultRow(
                                    icon: "building.fill", color: .green,
                                    title: company.name,
                                    subtitle: companySubtitle(company),
                                    trailing: company.memberCount > 0 ? "\(company.memberCount)" : nil,
                                    trailingColor: .secondary,
                                    avatarUrl: company.imageUrl
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

            }
            .padding(.vertical, 8)
        }
        .scrollDismissesKeyboard(.interactively)
        .animation(.spring(response: 0.38, dampingFraction: 0.82), value: viewModel.filteredResults.totalCount)
        .transition(.opacity.combined(with: .move(edge: .bottom)))
    }

    // MARK: - Section Builder

    private func resultSection<Content: View>(
        title: String,
        icon: String,
        color: Color,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(color)
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal)
            .padding(.bottom, 6)

            VStack(spacing: 0) {
                content()
            }
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .padding(.horizontal)
        }
    }

    // MARK: - States

    private var loadingState: some View {
        VStack(spacing: 16) {
            Spacer()
            ProgressView()
                .scaleEffect(1.1)
            Text("Searching...")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Spacer()
        }
    }

    private func errorState(_ message: String) -> some View {
        VStack(spacing: 14) {
            Spacer()
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 36))
                .foregroundStyle(.orange)
            Text("Something went wrong")
                .font(.headline)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
            Button("Try Again") {
                viewModel.executeSearch(viewModel.query)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)
            Spacer()
        }
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            Spacer()
            Image(systemName: "magnifyingglass")
                .font(.system(size: 36))
                .foregroundStyle(.tertiary)
            Text("No results")
                .font(.headline)
            Text("Try a different search term")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Spacer()
        }
    }

    // MARK: - Helpers

    private func statusColor(_ status: ItemStatus) -> Color {
        status.color
    }

    private func companySubtitle(_ company: Company) -> String {
        if let s = company.statement?.trimmingCharacters(in: .whitespacesAndNewlines), !s.isEmpty {
            return s
        }
        if company.memberCount > 0 {
            return "\(company.memberCount) members"
        }
        return "Company"
    }
}

// MARK: - Standalone (owns ViewModel)

struct SearchView: View {
    @StateObject private var viewModel = SearchViewModel()
    let user: User
    var initialQuery: String? = nil

    var body: some View {
        SearchViewContent(
            user: user,
            layout: .standalone,
            initialQuery: initialQuery,
            viewModel: viewModel
        )
    }
}

// MARK: - Result Row

private struct SearchResultRow: View {
    let icon: String
    let color: Color
    let title: String
    let subtitle: String
    let trailing: String?
    let trailingColor: Color?
    var avatarUrl: String? = nil

    var body: some View {
        HStack(spacing: 12) {
            Group {
                if let avatarUrl {
                    AsyncImageView(url: avatarUrl, size: 36, cornerRadius: 8)
                } else {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(color.opacity(0.12))
                        .frame(width: 36, height: 36)
                        .overlay {
                            Image(systemName: icon)
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(color)
                        }
                }
            }
            .frame(width: 36, height: 36)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.body.weight(.medium))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 4)

            if let trailing {
                Text(trailing)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(trailingColor ?? .secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(
                        (trailingColor ?? .secondary).opacity(0.1),
                        in: Capsule()
                    )
            }

            Image(systemName: "chevron.right")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.quaternary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .contentShape(Rectangle())
    }
}

// MARK: - Preview

#Preview {
    SearchView(user: User(
        id: UUID(),
        email: "user@example.com",
        firstName: "John",
        lastName: "Doe",
        role: .user
    ))
}
