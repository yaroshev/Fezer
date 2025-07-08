import SwiftUI

struct SupplyScannerView: View {
    let user: User
    @StateObject private var logic: SupplyScannerLogic
    @StateObject private var notificationService = NotificationService.shared
    @State private var sheetHeight: CGFloat = 0
    @State private var unreadCount = 0
    @State private var showingSwapRequests = false
    
    // Sheet heights from bottom of screen
    private let hiddenSheetHeight: CGFloat = 140
    private var minSheetHeight: CGFloat { 
        UIScreen.main.bounds.height * 0.33 
    }
    private var maxSheetHeight: CGFloat { 
        UIScreen.main.bounds.height * 0.85 
    }
    
    init(user: User) {
        self.user = user
        self._logic = StateObject(wrappedValue: SupplyScannerLogic(user: user))
    }
    
    var body: some View {
        GeometryReader { geometry in
            ZStack {
                // Static camera view
                SupplyQRCameraView { qrCode in
                    logic.scanSupply(qrCode: qrCode)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipped()
                
                // Overlay sheet on top
                VStack {
                    Spacer()
                    overlaySheet(geometry: geometry)
                }
            }
        }
        .onAppear {
            sheetHeight = minSheetHeight
            setupLogicCallbacks()
            loadUnreadCount()
        }
        .navigationTitle("Supplies")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarItems(trailing: swapRequestButton)
        .background(Color(.systemBackground))
        .sheet(isPresented: $showingSwapRequests) {
            SupplySwapRequestView(user: user)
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
        SmartSupplySheet(
            logic: logic,
            sheetHeight: $sheetHeight,
            hiddenHeight: hiddenSheetHeight,
            minHeight: minSheetHeight,
            maxHeight: maxSheetHeight,
            screenHeight: geometry.size.height,
            safeAreaBottom: geometry.safeAreaInsets.bottom
        )
    }
    
    private func setupLogicCallbacks() {
        logic.onSuccessfulOperation = {
            withAnimation(.spring(response: 0.6, dampingFraction: 0.8)) {
                sheetHeight = minSheetHeight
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
                print("Failed to load unread count: \(error)")
            }
        }
    }
} 
