import SwiftUI

struct HomeTopBarView: View {
    let user: User
    @ObservedObject var viewModel: HomeViewModel
    let onCreateNew: () -> Void

    @Namespace private var boardSelectionNamespace

    var body: some View {
        HStack(spacing: 10) {
            Button(action: { viewModel.showScoreSheet = true }) {
                Text("82")
                    .font(.headline)
                    .monospacedDigit()
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(
                        Capsule()
                            .fill(Color(.systemGray6))
                    )
            }
            .buttonStyle(.plain)
            Rectangle()
                .fill(Color.primary.opacity(0.08))
                .frame(width: 1, height: 28)
            boardSwitcher
                .frame(maxWidth: .infinity, alignment: .leading)
            Rectangle()
                .fill(Color.primary.opacity(0.08))
                .frame(width: 1, height: 28)
            HStack(spacing: 8) {
                Button(action: { onCreateNew(); UIImpactFeedbackGenerator(style: .soft).impactOccurred() }) {
                    Image(systemName: "plus")
                        .font(.headline)
                        .foregroundColor(.blue)
                        .frame(width: 32, height: 32)
                }
                .buttonStyle(.plain)
                Button(action: { viewModel.showCustomize = true; UIImpactFeedbackGenerator(style: .soft).impactOccurred() }) {
                    Image(systemName: "slider.horizontal.3")
                        .font(.headline)
                        .foregroundColor(.blue)
                        .frame(width: 32, height: 32)
                }
                .buttonStyle(.plain)
                NavigationLink(destination: SettingsView(user: user)) {
                    Image(systemName: "gearshape")
                        .font(.headline)
                        .foregroundColor(.blue)
                        .frame(width: 32, height: 32)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(Color.primary.opacity(0.06), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.08), radius: 12, x: 0, y: 6)
        .padding(.horizontal, 8)
        .padding(.top, 6)
    }

    private var boardSwitcher: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(viewModel.visibleBoards, id: \.self) { board in
                        Button {
                            withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                                viewModel.selectedBoard = board
                            }
                            UIImpactFeedbackGenerator(style: .soft).impactOccurred()
                        } label: {
                            ZStack {
                                if viewModel.selectedBoard == board {
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .fill(Color.blue)
                                        .matchedGeometryEffect(id: "boardSelectionBg", in: boardSelectionNamespace)
                                } else {
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .fill(Color(.systemGray6))
                                }
                                Image(systemName: board.icon)
                                    .font(.headline)
                                    .foregroundColor(viewModel.selectedBoard == board ? .white : .primary)
                            }
                            .frame(width: 42, height: 42)
                        }
                        .buttonStyle(.plain)
                        .id(board)
                    }
                }
            }
            .onAppear { proxy.scrollTo(viewModel.selectedBoard, anchor: .center) }
            .onChange(of: viewModel.selectedBoard) { _, _ in
                withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                    proxy.scrollTo(viewModel.selectedBoard, anchor: .center)
                }
            }
        }
    }
}


