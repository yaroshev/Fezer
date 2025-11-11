import SwiftUI

struct ToolScannerView: View {
    let user: User
    @StateObject private var logic: ToolScannerLogic
    @StateObject private var notificationService = NotificationService.shared
    @State private var sheetHeight: CGFloat = 0
    @State private var currentGeometry: GeometryProxy?
    @State private var unreadCount = 0
    @State private var showingSwapRequests = false
    
    // Sheet heights from bottom of screen
    private let hiddenSheetHeight: CGFloat = 140
    private func minSheetHeight(for geometry: GeometryProxy) -> CGFloat {
        geometry.size.height * 0.33
    }
    private func maxSheetHeight(for geometry: GeometryProxy) -> CGFloat {
        geometry.size.height * 0.85
    }
    
    init(user: User) {
        self.user = user
        self._logic = StateObject(wrappedValue: ToolScannerLogic(user: user))
    }
    
    var body: some View {
        GeometryReader { geometry in
            ZStack {
                // Static camera view
                QRCameraView { qrCode in
                    logic.scanTool(qrCode: qrCode)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipped()
                
                // Overlay sheet on top
                VStack {
                    Spacer()
                    overlaySheet(geometry: geometry)
                        .onAppear {
                            currentGeometry = geometry
                            if sheetHeight == 0 {
                                sheetHeight = minSheetHeight(for: geometry)
                            }
                        }
                }
            }
        }
        .onAppear {
            // Will be set properly when geometry is available
            setupLogicCallbacks()
            loadUnreadCount()
        }
        .navigationTitle("Tools")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarItems(trailing: swapRequestButton)
        .background(Color(.systemBackground))
        .sheet(isPresented: $showingSwapRequests) {
            SwapRequestView(user: user)
        }
    }
    
    private var swapRequestButton: some View {
        Button(action: {
            showingSwapRequests = true
        }) {
            ZStack {
                Image(systemName: "arrow.triangle.swap")
                    .font(.title2)
                
                if unreadCount > 0 {
                    Text("\(unreadCount)")
                        .font(.caption2)
                        .fontWeight(.bold)
                        .foregroundColor(.white)
                        .frame(minWidth: 16, minHeight: 16)
                        .background(Color.red)
                        .clipShape(Circle())
                        .offset(x: 12, y: -12)
                }
            }
        }
    }
    
    private func overlaySheet(geometry: GeometryProxy) -> some View {
        SmartToolSheet(
            logic: logic,
            sheetHeight: $sheetHeight,
            hiddenHeight: hiddenSheetHeight,
            minHeight: minSheetHeight(for: geometry),
            maxHeight: maxSheetHeight(for: geometry),
            screenHeight: geometry.size.height,
            safeAreaBottom: geometry.safeAreaInsets.bottom
        )
    }
    
    private func setupLogicCallbacks() {
        logic.onSuccessfulOperation = {
            if let geometry = currentGeometry {
                withAnimation(.spring(response: 0.6, dampingFraction: 0.8)) {
                    sheetHeight = minSheetHeight(for: geometry)
                }
            }
        }
    }
    
    private func loadUnreadCount() {
        Task {
            do {
                let count = try await notificationService.getUnreadCount(for: user.id)
                await MainActor.run {
                    unreadCount = count
                }
            } catch {
                #if DEBUG
                print("Failed to load unread count: \(error)")
                #endif
            }
        }
    }
} 
