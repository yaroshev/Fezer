import SwiftUI

struct ScannerSheet: View {
    @ObservedObject var logic: ScannerLogic
    @Binding var sheetHeight: CGFloat
    @Binding var inspectionGalleryDestination: ScannerInspectionDestination?
    var onToolTapped: (Tool) -> Void = { _ in }

    let hiddenHeight: CGFloat
    let minHeight: CGFloat
    let maxHeight: CGFloat

    @State private var dragStart: CGFloat?

    var body: some View {
        VStack(spacing: 0) {
            grabBar
            Divider().padding(.horizontal, 20)
            scrollContent
        }
        .frame(height: maxHeight, alignment: .top)
        .frame(maxWidth: .infinity)
        .background(
            UnevenRoundedRectangle(topLeadingRadius: 16, bottomLeadingRadius: 0, bottomTrailingRadius: 0, topTrailingRadius: 16)
                .fill(Color(.systemBackground))
                .shadow(color: .black.opacity(0.15), radius: 8, x: 0, y: -4)
        )
        .clipShape(UnevenRoundedRectangle(topLeadingRadius: 16, bottomLeadingRadius: 0, bottomTrailingRadius: 0, topTrailingRadius: 16))
        .offset(y: maxHeight - sheetHeight)
        .gesture(dragGesture)
    }

    // MARK: - Grab Bar

    private var grabBar: some View {
        VStack(spacing: 8) {
            Capsule()
                .fill(Color.gray.opacity(0.4))
                .frame(width: 40, height: 5)
            Text(grabBarLabel)
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding(.top, 10)
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
    }

    private var grabBarLabel: String {
        if logic.scannedTools.isEmpty { return "Scan a QR code" }
        return "\(logic.scannedTools.count) item\(logic.scannedTools.count == 1 ? "" : "s") scanned"
    }

    // MARK: - Content

    private var scrollContent: some View {
        ScrollView {
            VStack(spacing: 0) {
                header
                mainBody
                messageBar
            }
        }
    }

    private var header: some View {
        HStack {
            Text("Scanned Items").font(.headline).fontWeight(.semibold)
            Spacer()
            if !logic.scannedTools.isEmpty {
                HStack(spacing: 12) {
                    Button {
                        inspectionGalleryDestination = ScannerInspectionDestination(tools: logic.scannedTools)
                    } label: {
                        Label("Inspect all", systemImage: "checkmark.shield")
                            .font(.subheadline.weight(.medium))
                    }
                    Text("\(logic.scannedTools.count) total")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
    }

    @ViewBuilder
    private var mainBody: some View {
        if logic.isLoading {
            ProgressView("Scanning...")
                .frame(maxWidth: .infinity, minHeight: 100)
                .padding(.horizontal, 20)
        } else if let restricted = logic.restrictedTool {
            RestrictedToolCardView(
                resolved: restricted,
                onRequestJoin: {
                    Task { await logic.requestToJoinCompany(for: restricted) }
                },
                onDismiss: { logic.dismissRestricted() }
            )
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
        } else if logic.scannedTools.isEmpty {
            VStack(spacing: 16) {
                Image(systemName: "qrcode.viewfinder")
                    .font(.system(size: 50))
                    .foregroundColor(.secondary)
                Text("Scan any tool QR code")
                    .font(.subheadline)
                    .foregroundColor(.primary)
            }
            .frame(maxWidth: .infinity, minHeight: 120)
            .padding(.horizontal, 20)
        } else {
            LazyVStack(spacing: 22) { toolsBlock }
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
        }
    }

    @ViewBuilder
    private var messageBar: some View {
        if let success = logic.successMessage {
            HStack {
                Image(systemName: "checkmark.circle.fill").foregroundColor(.green)
                Text(success).font(.caption).foregroundColor(.green)
            }
            .padding(.horizontal, 16).padding(.vertical, 8)
            .background(Color.green.opacity(0.1)).cornerRadius(8)
            .padding(.horizontal, 20).padding(.bottom, 16)
        }

        if let error = logic.errorMessage {
            HStack {
                Image(systemName: "exclamationmark.triangle.fill").foregroundColor(.red)
                Text(error).font(.caption).foregroundColor(.red)
            }
            .padding(.horizontal, 16).padding(.vertical, 8)
            .background(Color.red.opacity(0.1)).cornerRadius(8)
            .padding(.horizontal, 20).padding(.bottom, 16)
        }
    }

    // MARK: - Tools Block

    private var toolsBlock: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Image(systemName: "wrench.and.screwdriver.fill").foregroundColor(.orange)
                Text("Tools (\(logic.scannedTools.count))").font(.subheadline).fontWeight(.semibold)
                Spacer()
            }

            if !logic.availableTools.isEmpty {
                toolSection(
                    title: "Available (\(logic.availableTools.count))",
                    tools: logic.availableTools, color: .green,
                    buttonText: "Take \(logic.availableTools.count) Tools",
                    action: logic.takeAvailable, isDisabled: false
                )
            }
            if !logic.myTools.isEmpty {
                toolSection(
                    title: "Mine (\(logic.myTools.count))",
                    tools: logic.myTools, color: .orange,
                    buttonText: "Return \(logic.myTools.count) Tools",
                    action: logic.returnMine, isDisabled: false
                )
            }
            if !logic.othersTools.isEmpty {
                toolSection(
                    title: "In Use (\(logic.othersTools.count))",
                    tools: logic.othersTools, color: .orange,
                    buttonText: "Request Swap (\(logic.othersTools.count))",
                    action: logic.requestSwap, isDisabled: false
                )
            }
            if !logic.brokenTools.isEmpty {
                toolSection(
                    title: "Damaged (\(logic.brokenTools.count))",
                    tools: logic.brokenTools, color: Color(red: 0.9, green: 0.55, blue: 0.1),
                    buttonText: "Inspect \(logic.brokenTools.count) Damaged",
                    action: {
                        inspectionGalleryDestination = ScannerInspectionDestination(tools: logic.brokenTools)
                    },
                    isDisabled: false
                )
            }
        }
    }

    private func toolSection(
        title: String, tools: [Tool], color: Color,
        buttonText: String, action: @escaping () -> Void, isDisabled: Bool
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.caption).fontWeight(.semibold).foregroundColor(color)
            VStack(spacing: 8) {
                ForEach(tools) { tool in
                    ScannedToolRow(tool: tool, logic: logic, onTap: { onToolTapped(tool) }) { logic.removeTool(tool) }
                }
            }
            Button(action: action) {
                HStack {
                    Image(systemName: sectionIcon(color))
                    Text(buttonText).fontWeight(.semibold)
                }
                .frame(maxWidth: .infinity).frame(height: 48)
                .background(isDisabled ? Color.gray : color)
                .foregroundColor(.white).cornerRadius(12)
            }
            .disabled(isDisabled || logic.isLoading)
        }
    }

    private func sectionIcon(_ color: Color) -> String {
        switch color {
        case .green: return "hand.raised.fill"
        case .blue: return "arrow.down.circle.fill"
        case .orange: return "arrow.triangle.swap"
        default: return "exclamationmark.triangle.fill"
        }
    }

    // MARK: - Drag

    private var dragGesture: some Gesture {
        DragGesture(minimumDistance: 5)
            .onChanged { value in
                if dragStart == nil { dragStart = sheetHeight }
                let proposed = (dragStart ?? sheetHeight) - value.translation.height
                sheetHeight = max(hiddenHeight, min(maxHeight, proposed))
            }
            .onEnded { value in
                let velocity = value.predictedEndTranslation.height - value.translation.height
                snapToDetent(velocity: velocity)
                dragStart = nil
            }
    }

    private func snapToDetent(velocity: CGFloat) {
        let detents = [hiddenHeight, minHeight, maxHeight]
        let target: CGFloat
        if velocity > 200 {
            target = detents.filter { $0 < sheetHeight }.max() ?? hiddenHeight
        } else if velocity < -200 {
            target = detents.filter { $0 > sheetHeight }.min() ?? maxHeight
        } else {
            target = detents.min(by: { abs($0 - sheetHeight) < abs($1 - sheetHeight) }) ?? minHeight
        }
        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
            sheetHeight = target
        }
    }
}

typealias SmartUniversalScannerSheet = ScannerSheet
