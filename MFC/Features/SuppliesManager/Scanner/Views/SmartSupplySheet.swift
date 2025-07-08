import SwiftUI

struct SmartSupplySheet: View {
    @ObservedObject var logic: SupplyScannerLogic
    @Binding var sheetHeight: CGFloat
    
    let hiddenHeight: CGFloat
    let minHeight: CGFloat
    let maxHeight: CGFloat
    let screenHeight: CGFloat
    let safeAreaBottom: CGFloat
    
    private var isHidden: Bool { sheetHeight <= hiddenHeight + 20 }
    private let dragHandleHeight: CGFloat = 40
    
    var body: some View {
        VStack(spacing: 0) {
            dragHandle
            if !isHidden {
                content
            }
        }
        .frame(height: sheetHeight)
        .frame(maxWidth: .infinity)
        .background(sheetBackground)
        .clipShape(UnevenRoundedRectangle(
            topLeadingRadius: 16,
            bottomLeadingRadius: 0,
            bottomTrailingRadius: 0,
            topTrailingRadius: 16
        ))
        .gesture(dragGesture)
    }
    
    private var sheetBackground: some View {
        UnevenRoundedRectangle(
            topLeadingRadius: 16,
            bottomLeadingRadius: 0,
            bottomTrailingRadius: 0,
            topTrailingRadius: 16
        )
        .fill(Color(.systemBackground))
        .shadow(color: .black.opacity(0.15), radius: 8, x: 0, y: -4)
    }
    
    private var dragHandle: some View {
        VStack(spacing: 12) {
            Capsule()
                .fill(Color.gray.opacity(0.4))
                .frame(width: 40, height: 6)
                .padding(.top, 6)
            
            if isHidden {
                collapsedContent
            } else {
                Divider().padding(.horizontal, 20)
            }
        }
        .frame(height: isHidden ? 80 : dragHandleHeight)
        .contentShape(Rectangle())
    }
    
    private var collapsedContent: some View {
        HStack(spacing: 8) {
            if logic.scannedSupplies.isEmpty {
                Image(systemName: "qrcode.viewfinder")
                    .font(.title3)
                    .foregroundColor(.secondary)
                Text("Swipe up to scan tools")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            } else {
                HStack(spacing: 4) {
                    Image(systemName: "wrench.and.screwdriver.fill")
                        .font(.caption)
                        .foregroundColor(.orange)
                    Text("\(logic.scannedSupplies.count)")
                        .font(.headline)
                        .fontWeight(.bold)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Color.orange.opacity(0.1))
                .cornerRadius(12)
                
                VStack(alignment: .leading, spacing: 2) {
                    Text("Supplies scanned")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    
                    HStack(spacing: 8) {
                        if !logic.availableSupplies.isEmpty {
                            Text("\(logic.availableSupplies.count) available")
                                .font(.caption2)
                                .foregroundColor(.green)
                        }
                        if !logic.myCheckedOutSupplies.isEmpty {
                            Text("\(logic.myCheckedOutSupplies.count) yours")
                                .font(.caption2)
                                .foregroundColor(.blue)
                        }
                        if !logic.othersCheckedOutSupplies.isEmpty {
                            Text("\(logic.othersCheckedOutSupplies.count) in use")
                                .font(.caption2)
                                .foregroundColor(.orange)
                        }
                    }
                }
                
                Spacer()
            }
        }
        .padding(.horizontal, 20)
    }
    
    private var content: some View {
        VStack(spacing: 0) {
            header
            mainContent
        }
        .frame(height: max(0, sheetHeight - dragHandleHeight))
    }
    
    private var header: some View {
        VStack(spacing: 12) {
            HStack {
                Text("Scanned Supplies")
                    .font(.headline)
                    .fontWeight(.semibold)
                
                Spacer()
                
                if !logic.scannedSupplies.isEmpty {
                    Text("\(logic.scannedSupplies.count) tools")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
            }
            
            // Clock-in status warning
            if !ClockInOutManager.shared.isClockedIn {
                HStack(spacing: 8) {
                    Image(systemName: "clock.badge.exclamationmark")
                        .font(.caption)
                        .foregroundColor(.orange)
                    
                    Text("You must be clocked in to check out tools")
                        .font(.caption)
                        .foregroundColor(.orange)
                    
                    Spacer()
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Color.orange.opacity(0.1))
                .cornerRadius(8)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
    }
    
    private var mainContent: some View {
        ScrollView {
            if logic.isLoading {
                ProgressView("Scanning...")
                    .frame(maxWidth: .infinity, minHeight: 100)
            } else if logic.scannedSupplies.isEmpty {
                VStack(spacing: 16) {
                    Image(systemName: "qrcode.viewfinder")
                        .font(.system(size: 50))
                        .foregroundColor(.secondary)
                    Text("Scan QR codes to add tools")
                        .font(.subheadline)
                        .foregroundColor(.primary)
                }
                .frame(maxWidth: .infinity, minHeight: 100)
            } else {
                LazyVStack(spacing: 20) {
                    if !logic.availableSupplies.isEmpty {
                        let isClockedIn = ClockInOutManager.shared.isClockedIn
                        toolSection(
                            title: "Available Supplies (\(logic.availableSupplies.count))",
                            tools: logic.availableSupplies,
                            color: .green,
                            buttonText: isClockedIn ? "Take \(logic.availableSupplies.count) Supplies" : "Clock In to Take Supplies",
                            action: logic.takeAvailableSupplies,
                            isDisabled: !isClockedIn
                        )
                    }
                    
                    if !logic.myCheckedOutSupplies.isEmpty {
                        toolSection(
                            title: "My Supplies (\(logic.myCheckedOutSupplies.count))",
                            tools: logic.myCheckedOutSupplies,
                            color: .blue,
                            buttonText: "Return \(logic.myCheckedOutSupplies.count) Supplies",
                            action: logic.returnMySupplies,
                            isDisabled: false
                        )
                    }
                    
                    if !logic.othersCheckedOutSupplies.isEmpty {
                        toolSection(
                            title: "In Use by Others (\(logic.othersCheckedOutSupplies.count))",
                            tools: logic.othersCheckedOutSupplies,
                            color: .orange,
                            buttonText: "Request Swap for \(logic.othersCheckedOutSupplies.count) Supplies",
                            action: logic.requestSupplySwap,
                            isDisabled: false
                        )
                    }
                    
                    if !logic.brokenSupplies.isEmpty {
                        toolSection(
                            title: "Broken Supplies (\(logic.brokenSupplies.count))",
                            tools: logic.brokenSupplies,
                            color: .red,
                            buttonText: "Report Issues (\(logic.brokenSupplies.count) Supplies)",
                            action: { logic.errorMessage = "Broken tool reporting coming soon" },
                            isDisabled: false
                        )
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
            }
            
            if let errorMessage = logic.errorMessage {
                HStack {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundColor(.red)
                    Text(errorMessage)
                        .font(.caption)
                        .foregroundColor(.red)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(Color.red.opacity(0.1))
                .cornerRadius(8)
                .padding(.horizontal, 20)
                .padding(.bottom, 16)
            }
        }
    }
    
    private func toolSection(title: String, tools: [Supply], color: Color, buttonText: String, action: @escaping () -> Void, isDisabled: Bool) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.subheadline)
                .fontWeight(.semibold)
                .foregroundColor(color)
            
            VStack(spacing: 8) {
                ForEach(tools) { tool in
                    ScannedSupplyRow(tool: tool, logic: logic) {
                        logic.removeSupply(tool)
                    }
                }
            }
            
            Button(action: action) {
                HStack {
                    Image(systemName: color == .green ? "hand.raised.fill" : 
                                    color == .blue ? "arrow.down.circle.fill" :
                                    color == .orange ? "arrow.triangle.swap" : "exclamationmark.triangle.fill")
                    Text(buttonText)
                        .fontWeight(.semibold)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 48)
                .background(isDisabled ? Color.gray : color)
                .foregroundColor(.white)
                .cornerRadius(12)
            }
            .disabled(isDisabled || logic.isLoading)
        }
    }
    
    private var dragGesture: some Gesture {
        DragGesture()
            .onChanged { value in
                let newHeight = sheetHeight - value.translation.height
                sheetHeight = max(hiddenHeight, min(maxHeight, newHeight))
            }
            .onEnded { value in
                let velocity = value.predictedEndTranslation.height
                snapToPosition(velocity: velocity)
            }
    }
    
    private func snapToPosition(velocity: CGFloat) {
        withAnimation(.spring(response: 0.6, dampingFraction: 0.8)) {
            if velocity < -50 {
                sheetHeight = maxHeight
            } else if velocity > 50 {
                sheetHeight = sheetHeight > minHeight ? minHeight : hiddenHeight
            } else {
                let distances = [
                    abs(sheetHeight - hiddenHeight),
                    abs(sheetHeight - minHeight),
                    abs(sheetHeight - maxHeight)
                ]
                
                if let minIndex = distances.firstIndex(of: distances.min()!) {
                    switch minIndex {
                    case 0: sheetHeight = hiddenHeight
                    case 1: sheetHeight = minHeight
                    case 2: sheetHeight = maxHeight
                    default: sheetHeight = minHeight
                    }
                }
            }
        }
    }
} 