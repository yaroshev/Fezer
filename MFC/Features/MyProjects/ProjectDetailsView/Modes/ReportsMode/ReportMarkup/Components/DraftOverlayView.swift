import SwiftUI

/// Bottom slide-in overlay that shows when user chooses a report type.
/// Contains a grid of existing drafts for that type and a prominent New Draft button.
struct DraftOverlayView: View {
    let drafts: [ReportDraft]
    let onNewDraft: (ReportType) -> Void
    let onSelectDraft: (ReportDraft) -> Void
    var onEditDraft: (ReportDraft) -> Void = { _ in }
    var onDeleteDraft: (ReportDraft) -> Void = { _ in }

    // Removed grid-based layout, now using horizontal scrolls.

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(ReportType.allCases) { type in
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("\(type.displayName) Drafts")
                            .font(.headline)
                        Spacer()
                        Button {
                            onNewDraft(type)
                        } label: {
                            Image(systemName: "plus")
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundColor(.white)
                                .padding(8)
                                .background(Circle().fill(Color.blue))
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal)

                    let list = drafts.filter { $0.type == type }
                    if list.isEmpty {
                        Text("No drafts")
                            .foregroundColor(.secondary)
                            .frame(height: rowHeight, alignment: .center)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal)
                    } else {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 12) {
                                ForEach(list) { draft in
                                    DraftCardView(
                                        draft: draft,
                                        onEdit: { onEditDraft(draft) },
                                        onDelete: { onDeleteDraft(draft) }
                                    )
                                    .frame(width: 160)
                                    .onTapGesture { onSelectDraft(draft) }
                                }
                            }
                            .padding(.horizontal)
                        }
                        .frame(height: rowHeight)
                    }
                }
                .padding(.vertical, 4)
            }
        }
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color(.systemBackground))
                .ignoresSafeArea(edges: .bottom)
        )
    }

    private let rowHeight: CGFloat = 180

    // filteredDrafts removed
}

/// Modal sheet version of DraftOverlayView for grouped drafts selection and creation.
struct DraftsGroupedSheet: View {
    @Binding var isPresented: Bool
    let drafts: [ReportDraft]
    let onSelectDraft: (ReportDraft) -> Void
    let onNewDraft: (ReportType) -> Void

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    ForEach(ReportType.allCases) { type in
                        VStack(alignment: .leading, spacing: 12) {
                            HStack(alignment: .center) {
                                Text("\(type.displayName) Drafts")
                                    .font(.headline)
                                Spacer()
                                Button {
                                    onNewDraft(type)
                                } label: {
                                    Image(systemName: "plus")
                                        .font(.system(size: 22, weight: .bold))
                                        .foregroundColor(.blue)
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.horizontal, 20)

                            let list = drafts.filter { $0.type == type }
                            if list.isEmpty {
                                Text("No drafts")
                                    .foregroundColor(.secondary)
                                    .frame(height: 80, alignment: .center)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(.horizontal, 28)
                            } else {
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 16) {
                                        ForEach(list) { draft in
                                            DraftCardView(
                                                draft: draft
                                            )
                                            .frame(width: 170, height: 150)
                                            .onTapGesture {
                                                onSelectDraft(draft)
                                                isPresented = false
                                            }
                                        }
                                    }
                                    .padding(.horizontal, 20)
                                }
                                .frame(height: 160)
                            }
                        }
                    }
                }
                .padding(.vertical, 16)
            }
            .background(Color(.systemBackground).ignoresSafeArea())
            .navigationTitle("Drafts")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", role: .cancel) { isPresented = false }
                }
            }
        }
    }

    private let rowHeight: CGFloat = 180
} 