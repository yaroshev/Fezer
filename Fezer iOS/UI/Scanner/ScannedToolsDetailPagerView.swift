import SwiftUI

/// Pager to swipe between tool details when opened from scanner. Only shows tools the user scanned.
struct ScannedToolsDetailPagerView: View {
    let scannedTools: [Tool]
    let initialTool: Tool

    @State private var currentIndex: Int

    init(scannedTools: [Tool], initialTool: Tool) {
        self.scannedTools = scannedTools
        self.initialTool = initialTool
        let idx = scannedTools.firstIndex(where: { $0.id == initialTool.id }) ?? 0
        _currentIndex = State(initialValue: idx)
    }

    var body: some View {
        TabView(selection: $currentIndex) {
            ForEach(Array(scannedTools.enumerated()), id: \.element.id) { index, tool in
                ToolDetailView(toolId: tool.id, initialTool: tool, suppressNavigationTitle: true)
                    .tag(index)
            }
        }
        .tabViewStyle(.page(indexDisplayMode: .automatic))
        .indexViewStyle(.page(backgroundDisplayMode: .always))
        .navigationTitle(currentTool?.name ?? "Tool")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var currentTool: Tool? {
        guard currentIndex >= 0, currentIndex < scannedTools.count else { return nil }
        return scannedTools[currentIndex]
    }
}
