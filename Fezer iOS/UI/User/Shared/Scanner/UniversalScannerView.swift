import SwiftUI

struct ScannerInspectionDestination: Identifiable, Hashable {
    let id = UUID()
    let tools: [Tool]

    static func == (lhs: ScannerInspectionDestination, rhs: ScannerInspectionDestination) -> Bool {
        lhs.id == rhs.id
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
}

struct ScannedToolsDetailDestination: Identifiable, Hashable {
    let id = UUID()
    let tools: [Tool]
    let selectedTool: Tool

    static func == (lhs: ScannedToolsDetailDestination, rhs: ScannedToolsDetailDestination) -> Bool {
        lhs.id == rhs.id
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
}

struct ScannerView: View {
    let user: User
    var initialScanCode: String? = nil

    @StateObject private var logic: ScannerLogic
    @StateObject private var swapService = SwapRequestService.shared

    @State private var sheetHeight: CGFloat = 0
    @State private var currentGeometry: GeometryProxy?
    @State private var pendingSwapRequestCount = 0
    @State private var showingSwapRequests = false
    @State private var inspectionGalleryDestination: ScannerInspectionDestination?
    @State private var toolDetailDestination: ScannedToolsDetailDestination?

    private let hiddenSheetHeight: CGFloat = 140
    private func minSheetHeight(for geo: GeometryProxy) -> CGFloat { geo.size.height * 0.33 }
    private func maxSheetHeight(for geo: GeometryProxy) -> CGFloat { geo.size.height * 0.85 }

    init(user: User, initialScanCode: String? = nil) {
        self.user = user
        self.initialScanCode = initialScanCode
        self._logic = StateObject(wrappedValue: ScannerLogic(user: user))
    }

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                QRCameraView { qrCode in
                    logic.scan(qrCode: qrCode)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipped()

                VStack {
                    Spacer()
                    ScannerSheet(
                        logic: logic,
                        sheetHeight: $sheetHeight,
                        inspectionGalleryDestination: $inspectionGalleryDestination,
                        onToolTapped: { tool in
                            toolDetailDestination = ScannedToolsDetailDestination(tools: logic.scannedTools, selectedTool: tool)
                        },
                        hiddenHeight: hiddenSheetHeight,
                        minHeight: minSheetHeight(for: geometry),
                        maxHeight: maxSheetHeight(for: geometry),
                        screenHeight: geometry.size.height,
                        safeAreaBottom: geometry.safeAreaInsets.bottom
                    )
                    .onAppear {
                        currentGeometry = geometry
                        if sheetHeight == 0 { sheetHeight = minSheetHeight(for: geometry) }
                    }
                }
            }
        }
        .onAppear {
            logic.onSuccessfulOperation = {
                if let geo = currentGeometry {
                    withAnimation(.spring(response: 0.6, dampingFraction: 0.8)) {
                        sheetHeight = minSheetHeight(for: geo)
                    }
                }
            }
            if let code = initialScanCode, !code.isEmpty {
                logic.scan(qrCode: code)
            }
            loadPendingSwapRequestCount()
        }
        .navigationTitle("Scanner")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                swapRequestsButton
            }
        }
        .sheet(isPresented: $showingSwapRequests, onDismiss: { loadPendingSwapRequestCount() }) {
            SwapRequestsHubView(user: user)
        }
        .navigationDestination(item: $inspectionGalleryDestination) { dest in
            BulkInspectionGallerySheet(tools: dest.tools) {
                inspectionGalleryDestination = nil
            }
        }
        .navigationDestination(item: $toolDetailDestination) { dest in
            ScannedToolsDetailPagerView(scannedTools: dest.tools, initialTool: dest.selectedTool)
        }
    }

    private var swapRequestsButton: some View {
        Button { showingSwapRequests = true } label: {
            ZStack {
                Image(systemName: "arrow.triangle.swap").font(.title3)
                if pendingSwapRequestCount > 0 {
                    Text("\(pendingSwapRequestCount)")
                        .font(.caption2).fontWeight(.bold)
                        .foregroundColor(.white)
                        .frame(minWidth: 16, minHeight: 16)
                        .background(Color.red)
                        .clipShape(Circle())
                        .offset(x: 10, y: -10)
                }
            }
        }
    }

    private func loadPendingSwapRequestCount() {
        Task {
            if let requests = try? await swapService.fetchPendingSwapRequests(for: user.id) {
                await MainActor.run { pendingSwapRequestCount = requests.count }
            }
        }
    }
}

typealias UniversalScannerView = ScannerView
