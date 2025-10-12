import Foundation
import SwiftUI

final class HomeViewModel: ObservableObject {
    enum Board: Hashable, CaseIterable {
        case myBoard, myProject, myTeam, myReports, inventory, commandCenter

        var title: String {
            switch self {
            case .myBoard: return "My Board"
            case .myProject: return "Command Center"
            case .myTeam: return "My Human Resources"
            case .myReports: return "My Reports"
            case .inventory: return "Inventory"
            case .commandCenter: return "Navigation"
            }
        }

        var icon: String {
            switch self {
            case .myBoard: return "person.fill"
            case .myProject: return "map.fill"
            case .myTeam: return "person.3.fill"
            case .myReports: return "doc.text.fill"
            case .inventory: return "shippingbox"
            case .commandCenter: return "square.grid.2x2.fill"
            }
        }
    }

    @Published var selectedBoard: Board = .myBoard
    @Published var allBoards: [Board] = Board.allCases
    @Published var hiddenBoards: Set<Board> = []
    @Published var showCustomize: Bool = false
    @Published var showScoreSheet: Bool = false
    // Inline Tasks state for My Board
    @Published var inlineTaskType: TaskListView.TaskType = .current

    var visibleBoards: [Board] { allBoards.filter { !hiddenBoards.contains($0) } }

    func ensureSelectionVisible() {
        if hiddenBoards.contains(selectedBoard), let firstVisible = visibleBoards.first {
            selectedBoard = firstVisible
        }
    }
}


