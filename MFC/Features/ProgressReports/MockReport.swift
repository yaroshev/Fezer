import SwiftUI
import Combine

// MARK: - Mock Progress-Report Data Models

/// A lightweight mock progress-report composed of up to three blueprint pages and their annotations.
/// The structure intentionally re-uses `ReportAnnotation` and the related enum types from the
/// existing Reports Mode so that any future migration to the real backend will be seamless.
struct MockProgressReport: Identifiable {
    struct ReportPage: Identifiable {
        let id = UUID()
        let pageNumber: Int
        let title: String
        var annotations: [ReportAnnotation]
    }

    struct FinancialInfo {
        var contractValue: Double
        var amountClaimed: Double
        var amountApproved: Double
        var notes: String
    }

    // Core fields
    let id = UUID()
    let project: Project
    let createdAt: Date
    var pages: [ReportPage]
    var financialInfo: FinancialInfo? = nil

    /// Generates a very small synthetic report for the provided `project`.
    static func mock(for project: Project) -> MockProgressReport {
        // Helper that returns a couple of fake annotations – feel free to tweak.
        func sampleAnnotations() -> [ReportAnnotation] {
            var items: [ReportAnnotation] = []
            // Random rectangle
            items.append(ReportAnnotation(
                tool: .square,
                startPoint: .init(x: 40, y: 80)
            ))
            // Random circle
            items.append(ReportAnnotation(
                tool: .circle,
                startPoint: .init(x: 150, y: 200)
            ))
            // Random text note
            var note = ReportAnnotation(
                tool: .text,
                startPoint: .init(x: 60, y: 350)
            )
            note.text = "Check alignment with beam."
            items.append(note)
            return items
        }

        let pages = (1...3).map { idx in
            ReportPage(pageNumber: idx,
                       title: "Page \(idx)",
                       annotations: sampleAnnotations())
        }

        return MockProgressReport(
            project: project,
            createdAt: Date(),
            pages: pages
        )
    }
}

// MARK: - Singleton Provider

/// A simple in-memory store that lazily creates one mock report per project (only once per launch).
@MainActor
final class MockProgressReportProvider: ObservableObject {
    static let shared = MockProgressReportProvider()
    @Published private(set) var reports: [MockProgressReport] = []

    private init() {}

    func bootstrapIfNeeded(with projects: [Project]) {
        guard reports.isEmpty else { return }
        reports = projects.map { MockProgressReport.mock(for: $0) }
    }

    func reports(for project: Project) -> [MockProgressReport] {
        reports.filter { $0.project.id == project.id }
    }
}

// MARK: - Small Card Representation (to be used inside a project drop-down)

struct MockReportCard: View {
    let report: MockProgressReport

    private var formattedDate: String {
        let df = DateFormatter()
        df.dateStyle = .medium
        return df.string(from: report.createdAt)
    }

    var body: some View {
        HStack(spacing: 12) {
            // Thumbnail icon
            RoundedRectangle(cornerRadius: 8)
                .fill(Color.blue)
                .frame(width: 44, height: 44)
                .overlay(
                    Image(systemName: "doc.text.magnifyingglass")
                        .foregroundColor(.white)
                )

            VStack(alignment: .leading, spacing: 4) {
                Text("Mock Progress Report")
                    .font(.headline)
                Text(formattedDate)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            Spacer()
            Image(systemName: "chevron.right")
                .foregroundColor(Color(UIColor.tertiaryLabel))
        }
        .padding(12)
        .background(Color(UIColor.secondarySystemBackground))
        .cornerRadius(12)
    }
}

// MARK: - Detail View (full report)

struct MockReportDetailView: View {
    // MARK: Internal Models
    struct LoadedPage: Identifiable {
        let blueprint: Blueprint
        var annotations: [ReportAnnotation]
        var id: UUID { blueprint.id }
    }

    // MARK: State
    @State private var report: MockProgressReport
    @State private var selectedAnnotation: ReportAnnotation? = nil
    @State private var showFinancialEditor = false
    @State private var loadedPages: [LoadedPage] = []
    @State private var isLoadingPages = true
    @State private var currentPageIndex: Int = 0

    // Services
    @StateObject private var blueprintService = BlueprintService()

    init(report: MockProgressReport) {
        _report = State(initialValue: report)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Header
            Text("Progress Report – \(report.project.name)")
                .font(.title2)
                .fontWeight(.bold)
                .padding([.top, .horizontal])

            if isLoadingPages {
                Spacer()
                ProgressView()
                Spacer()
            } else {
                // Horizontal gallery using TabView with paging style.
                TabView(selection: $currentPageIndex) {
                    ForEach(Array(loadedPages.enumerated()), id: \.offset) { index, page in
                        BlueprintGalleryPageView(page: page) { tapped in
                            selectedAnnotation = tapped
                        }
                        .tag(index)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .automatic))
                .frame(maxHeight: 500) // Limit height for gallery

                // Financial section (Admin-only demo)
                if isCurrentUserAdmin {
                    financialSection
                        .padding()
                }
            }
        }
        .navigationTitle("Progress Report")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await loadPagesIfNeeded()
        }
        .sheet(item: $selectedAnnotation) { item in
            MockAnnotationDetailSheet(annotation: item)
        }
        .sheet(isPresented: $showFinancialEditor) {
            FinancialInfoEditor(financialInfo: $report.financialInfo)
        }
    }

    // MARK: Load real blueprint pages
    @MainActor
    private func loadPagesIfNeeded() async {
        guard loadedPages.isEmpty else { return }
        isLoadingPages = true
        // 1. Fetch blueprints for the project
        await blueprintService.loadBlueprints(for: report.project.id)
        let all = blueprintService.availableBlueprints.filter { $0.isImage || $0.isPDF }
        let sample = Array(all.prefix(3)) // up to 3 pages

        // 2. Build LoadedPage items with random annotations bound to blueprintId
        loadedPages = sample.map { bp in
            let anns = generateAnnotations(for: bp.id)
            return LoadedPage(blueprint: bp, annotations: anns)
        }
        isLoadingPages = false
    }

    /// Generates a few sample annotations for a blueprint id
    private func generateAnnotations(for blueprintId: UUID) -> [ReportAnnotation] {
        var arr: [ReportAnnotation] = []
        // rectangle
        var rect = ReportAnnotation(tool: .square, startPoint: .init(x: 40, y: 80))
        rect.blueprintId = blueprintId
        arr.append(rect)
        // circle
        var circ = ReportAnnotation(tool: .circle, startPoint: .init(x: 150, y: 200))
        circ.blueprintId = blueprintId
        arr.append(circ)
        // text
        var txt = ReportAnnotation(tool: .text, startPoint: .init(x: 90, y: 320))
        txt.text = "Check alignment"
        txt.blueprintId = blueprintId
        arr.append(txt)
        return arr
    }

    // Simulated role check
    private var isCurrentUserAdmin: Bool { true }

    // MARK: Financial section remains unchanged
    @ViewBuilder
    private var financialSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Financial Information")
                    .font(.headline)
                Spacer()
                Button(report.financialInfo == nil ? "Add" : "Edit") {
                    showFinancialEditor.toggle()
                }
            }

            if let info = report.financialInfo {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Contract: $\(info.contractValue, specifier: "%.2f")")
                    Text("Claimed: $\(info.amountClaimed, specifier: "%.2f")")
                    Text("Approved: $\(info.amountApproved, specifier: "%.2f")")
                    if !info.notes.isEmpty {
                        Text("Notes: \(info.notes)")
                    }
                }
                .font(.subheadline)
            }
        }
        .padding()
        .background(Color(UIColor.systemGray6))
        .cornerRadius(12)
    }
}

// MARK: - Blueprint Gallery Page View

private struct BlueprintGalleryPageView: View {
    let page: MockReportDetailView.LoadedPage
    let onAnnotationTap: (ReportAnnotation) -> Void

    @State private var imageURL: URL?
    private let blueprintService = BlueprintService()

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(page.blueprint.displayName)
                .font(.headline)
                .padding(.horizontal)

            ZStack {
                if let url = imageURL {
                    AsyncImage(url: url) { phase in
                        switch phase {
                        case .success(let img):
                            img.resizable().aspectRatio(contentMode: .fit)
                        case .failure(_):
                            placeholder
                        case .empty:
                            placeholder
                        @unknown default:
                            placeholder
                        }
                    }
                } else {
                    placeholder
                }

                // Annotation overlays
                ForEach(page.annotations) { annotation in
                    AnnotationShape(annotation: annotation)
                        .stroke(annotation.color, lineWidth: annotation.strokeWidth)
                        .onTapGesture {
                            onAnnotationTap(annotation)
                        }
                }
            }
            .frame(maxWidth: .infinity)
            .background(Color(UIColor.secondarySystemBackground))
            .cornerRadius(8)
            .padding(.horizontal)
        }
        .task {
            await loadImage()
        }
    }

    @ViewBuilder
    private var placeholder: some View {
        Rectangle()
            .fill(Color(UIColor.secondarySystemBackground))
            .aspectRatio(3/4, contentMode: .fit)
            .overlay(ProgressView())
    }

    private func loadImage() async {
        do {
            let url = try await blueprintService.getSignedURL(for: page.blueprint)
            await MainActor.run { self.imageURL = url }
        } catch {
            print("❌ Could not load blueprint image: \(error)")
        }
    }
}

// MARK: - Annotation Shape Renderer

private struct AnnotationShape: Shape {
    var annotation: ReportAnnotation

    func path(in rect: CGRect) -> Path {
        var path = Path()
        // Using very simplified shapes and positions scaled to rect.
        let size = rect.size
        let start = CGPoint(x: (annotation.startPoint.x.truncatingRemainder(dividingBy: size.width)),
                            y: (annotation.startPoint.y.truncatingRemainder(dividingBy: size.height)))
        let width: CGFloat = 60
        let height: CGFloat = 60

        switch annotation.tool {
        case .square:
            path.addRect(CGRect(origin: start, size: CGSize(width: width, height: height)))
        case .circle:
            path.addEllipse(in: CGRect(origin: start, size: CGSize(width: width, height: height)))
        case .line:
            path.move(to: start)
            path.addLine(to: CGPoint(x: start.x + width, y: start.y))
        default:
            // Fallback simple point
            path.addEllipse(in: CGRect(origin: start, size: CGSize(width: 8, height: 8)))
        }
        return path
    }
}

// MARK: - Mock Annotation Detail Sheet

private struct MockAnnotationDetailSheet: View {
    let annotation: ReportAnnotation

    var body: some View {
        NavigationView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Annotation Details")
                    .font(.title3)
                    .fontWeight(.semibold)

                Text("Tool: \(annotation.tool.title)")
                if !annotation.text.isEmpty {
                    Text("Note: \(annotation.text)")
                }
                Text("Created At: \(annotation.createdAt.formatted(date: .abbreviated, time: .shortened))")
                Spacer()
            }
            .padding()
            .navigationTitle("Annotation")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }

    @Environment(\.dismiss) private var dismiss
}

// MARK: - Financial Info Editor

private struct FinancialInfoEditor: View {
    @Binding var financialInfo: MockProgressReport.FinancialInfo?
    @Environment(\.dismiss) private var dismiss

    @State private var contractValue: String = ""
    @State private var claimed: String = ""
    @State private var approved: String = ""
    @State private var notes: String = ""

    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("Amounts")) {
                    TextField("Contract Value", text: $contractValue)
                        .keyboardType(.decimalPad)
                    TextField("Amount Claimed", text: $claimed)
                        .keyboardType(.decimalPad)
                    TextField("Amount Approved", text: $approved)
                        .keyboardType(.decimalPad)
                }

                Section(header: Text("Notes")) {
                    TextField("Optional notes…", text: $notes, axis: .vertical)
                        .lineLimit(3...5)
                }
            }
            .navigationTitle("Financial Info")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        financialInfo = .init(
                            contractValue: Double(contractValue) ?? 0,
                            amountClaimed: Double(claimed) ?? 0,
                            amountApproved: Double(approved) ?? 0,
                            notes: notes
                        )
                        dismiss()
                    }
                }
            }
            .onAppear {
                if let existing = financialInfo {
                    contractValue = String(existing.contractValue)
                    claimed = String(existing.amountClaimed)
                    approved = String(existing.amountApproved)
                    notes = existing.notes
                }
            }
        }
    }
} 
