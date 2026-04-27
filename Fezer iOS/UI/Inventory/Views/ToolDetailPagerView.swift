import SwiftUI
import CoreImage.CIFilterBuiltins

struct InspectionSheetItem: Identifiable, Hashable {
    let id = UUID()
    let tool: Tool
    let template: ToolInspectionTemplate

    func hash(into hasher: inout Hasher) { hasher.combine(id) }
    static func == (lhs: InspectionSheetItem, rhs: InspectionSheetItem) -> Bool { lhs.id == rhs.id }
}

/// Horizontal pager for tool details using ScrollView with view-aligned paging.
/// Uses iOS 17+ scrollTargetBehavior for crisp page snapping without TabView's
/// nested scroll gesture conflicts (Form vs. page swipe).
struct ToolDetailPagerView: View {
    let tools: [Tool]
    let startingId: UUID
    var isArchiveMode: Bool = false
    var onDelete: ((UUID) -> Void)?
    var onUpdate: (() -> Void)?

    @State private var scrollPosition: UUID?
    @State private var showQRViewer = false
    @State private var inspectionSheetItem: InspectionSheetItem?
    @State private var showAllHistory = false
    @State private var historyToolId: UUID?
    @State private var inspectionTemplate: ToolInspectionTemplate?
    @State private var isStartingInspection = false
    @State private var showingProjectPicker = false
    @State private var pendingProject: Obj?
    @State private var errorMessage: String?
    @State private var projects: [Obj] = []

    private var currentTool: Tool? {
        guard let id = scrollPosition else { return nil }
        return tools.first { $0.id == id }
    }

    init(tools: [Tool], startingId: UUID, isArchiveMode: Bool = false, onDelete: ((UUID) -> Void)? = nil, onUpdate: (() -> Void)? = nil) {
        self.tools = tools
        self.startingId = startingId
        self.isArchiveMode = isArchiveMode
        self.onDelete = onDelete
        self.onUpdate = onUpdate
        let initialId = tools.first(where: { $0.id == startingId })?.id ?? tools.first?.id
        _scrollPosition = State(initialValue: initialId)
    }

    @ViewBuilder
    var body: some View {
        if tools.isEmpty {
            Color.clear
        } else {
            // Explicit size: `containerRelativeFrame` here could size pages to the window and draw
            // the form under the nav bar; geometry matches the navigation content area (like Search).
            GeometryReader { geo in
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 0) {
                    ForEach(tools) { tool in
                        ToolDetailView(
                            toolId: tool.id,
                            initialTool: tool,
                            autoLoad: false,
                            suppressNavigationTitle: true,
                            onDelete: onDelete,
                            onUpdate: onUpdate,
                            isArchiveMode: isArchiveMode
                        )
                        .frame(width: geo.size.width, height: geo.size.height)
                        .id(tool.id)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.viewAligned)
            .ignoresSafeArea(.keyboard)
            .scrollPosition(id: $scrollPosition)
        }
        .navigationTitle("Details")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                if let tool = currentTool {
                    Menu {
                        Button { printToolQRCode(tool) } label: {
                            Label("Print QR Code", systemImage: "printer")
                        }
                        Button {
                            historyToolId = tool.id
                            showAllHistory = true
                        } label: {
                            Label("History", systemImage: "clock")
                        }
                        Button {
                            Task { await startInspection(tool) }
                        } label: {
                            Label("Inspect", systemImage: "checkmark.shield")
                        }
                        pagerReassignMenu(tool)
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }
            }
        }
        .sheet(isPresented: $showAllHistory, onDismiss: { historyToolId = nil }) {
            ToolHistoryView(forTool: historyToolId ?? (currentTool?.id ?? startingId))
        }
        .navigationDestination(item: $inspectionSheetItem) { item in
            LogInspectionSheet(tool: item.tool, template: item.template, onSubmitted: {
                inspectionSheetItem = nil
                onUpdate?()
            }, onDismiss: { inspectionSheetItem = nil })
        }
        .alert("Change Project", isPresented: $showingProjectPicker) {
            Button("Cancel", role: .cancel) { pendingProject = nil }
            Button("Confirm") { Task { await updateProject() } }
        } message: {
            Text(pendingProject != nil
                 ? "Reassign this tool to \(pendingProject!.name)?"
                 : "Remove this tool from its current project?")
        }
        .task {
            if projects.isEmpty { projects = (try? await Store.shared.projects()) ?? [] }
        }
        }
    }

    private func pagerReassignMenu(_ tool: Tool) -> some View {
        Menu {
            Button {
                pendingProject = nil
                showingProjectPicker = true
            } label: {
                Label("No Project", systemImage: "xmark.circle")
                if tool.projectName == nil { Image(systemName: "checkmark") }
            }
            let activeProjects = projects.filter(\.isProjectActive)
            if !activeProjects.isEmpty {
                Divider()
                ForEach(activeProjects) { project in
                    Button {
                        pendingProject = project
                        showingProjectPicker = true
                    } label: {
                        Text(project.name)
                        if tool.projectName == project.name { Image(systemName: "checkmark") }
                    }
                }
            }
        } label: {
            Label("Reassign", systemImage: "arrow.triangle.swap")
        }
    }

    private func startInspection(_ tool: Tool) async {
        isStartingInspection = true
        defer { isStartingInspection = false }
        do {
            let template = try await ToolInspectionService.shared.fetchOrCreateDefaultTemplate(forTool: tool.id, toolName: tool.name)
            await MainActor.run {
                inspectionTemplate = template
                inspectionSheetItem = InspectionSheetItem(tool: tool, template: template)
            }
        } catch {
            errorMessage = "Failed to prepare inspection: \(error.localizedDescription)"
        }
    }

    private func updateProject() async {
        guard var tool = currentTool else { return }
        tool.projectId = pendingProject?.id
        tool.projectName = pendingProject?.name
        tool.projectLocation = pendingProject?.meta.string("location")
        do {
            _ = try await ToolService.shared.update(tool)
            pendingProject = nil
            onUpdate?()
        } catch {
            errorMessage = "Failed to update project: \(error.localizedDescription)"
        }
    }

    private func printToolQRCode(_ tool: Tool) {
        let qrString = tool.qrCode ?? "TOOL-\(tool.id.uuidString.prefix(8))"
        guard let data = qrString.data(using: .ascii),
              let filter = CIFilter(name: "CIQRCodeGenerator") else { return }
        filter.setValue(data, forKey: "inputMessage")
        guard let output = filter.outputImage?.transformed(by: CGAffineTransform(scaleX: 10, y: 10)),
              let cgImage = CIContext().createCGImage(output, from: output.extent) else { return }
        let printInfo = UIPrintInfo(dictionary: nil)
        printInfo.jobName = "QR Code – \(tool.name)"
        printInfo.outputType = .photo
        let controller = UIPrintInteractionController.shared
        controller.printInfo = printInfo
        controller.printingItem = UIImage(cgImage: cgImage)
        controller.present(animated: true)
    }
}
