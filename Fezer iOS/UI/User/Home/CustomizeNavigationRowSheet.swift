import SwiftUI

struct CustomizeNavigationRowSheet: View {
    @Binding var boards: [HomeViewModel.Board]
    @Binding var hiddenBoards: Set<HomeViewModel.Board>

    @State private var editMode: EditMode = .active

    var body: some View {
        NavigationStack {
            List {
                Section("Visible") {
                    ForEach(boards.filter { !hiddenBoards.contains($0) }, id: \.self) { board in
                        row(for: board, isHidden: false)
                    }
                    .onMove(perform: move)
                }

                Section("Hidden") {
                    ForEach(boards.filter { hiddenBoards.contains($0) }, id: \.self) { board in
                        row(for: board, isHidden: true)
                    }
                }
            }
            .environment(\.editMode, $editMode)
            .navigationTitle("Customize")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    EditButton()
                }
            }
        }
    }

    private func row(for board: HomeViewModel.Board, isHidden: Bool) -> some View {
        HStack(spacing: 12) {
            Image(systemName: board.icon)
                .frame(width: 28)
                .foregroundColor(.primary)
            Text(board.title)
            Spacer()
            Toggle("", isOn: Binding(
                get: { !hiddenBoards.contains(board) },
                set: { newVal in
                    if newVal { hiddenBoards.remove(board) } else { hiddenBoards.insert(board) }
                }
            ))
            .labelsHidden()
        }
    }

    private func move(from source: IndexSet, to destination: Int) {
        boards.move(fromOffsets: source, toOffset: destination)
    }
}

#Preview {
    @State var boards: [HomeViewModel.Board] = HomeViewModel.Board.allCases
    @State var hidden: Set<HomeViewModel.Board> = []
    return CustomizeNavigationRowSheet(boards: $boards, hiddenBoards: $hidden)
}


