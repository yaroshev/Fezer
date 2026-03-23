import SwiftUI
import UniformTypeIdentifiers

// MARK: - Unified Tool Addition View
struct UnifiedToolAdditionView: View {
    @Environment(\.dismiss) private var dismiss
    let onSave: ([Tool], [[UUID]]) async -> Void

    @StateObject private var projectManager = ProjectManager.shared
    @StateObject private var categoryService = ToolCategoryService.shared
    @StateObject private var tagService = ToolTagService.shared
    @State private var pendingTools: [PendingTool] = [PendingTool()]
    @State private var addToCompanyId: UUID?
    @State private var myCompanies: [Company] = []
    @State private var isSaving = false
    @State private var errorMessage: String?
    @State private var showingError = false
    @State private var showingImportPicker = false
    @State private var showingInfo = false
    
    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                // Header
                headerSection

                // Add to picker
                addToSection

                // Actions Row
                actionsRow
                
                // Tools List
                ScrollView {
                    LazyVStack(spacing: 16) {
                        ForEach(pendingTools.indices, id: \.self) { index in
                            ToolFormCard(
                                tool: $pendingTools[index],
                                index: index,
                                canDelete: pendingTools.count > 1,
                                categoryService: categoryService,
                                tagService: tagService,
                                onDelete: { deleteTool(at: index) }
                            )
                        }
                        
                        // (Add Tool is in the actions row)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 20)
                }
                
                // Bottom Action Bar
                if validToolsCount > 0 {
                    bottomActionBar
                }
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Add Tools")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                    .disabled(isSaving)
                }
            }
            .task {
                if projectManager.projects.isEmpty { await projectManager.loadProjects() }
                await categoryService.refresh()
                await tagService.refresh()
                myCompanies = (try? await CompanySupabaseService.shared.fetchMyCompanies()) ?? []
            }
            .alert("Error", isPresented: $showingError) {
                Button("OK") {
                    errorMessage = nil
                }
            } message: {
                if let errorMessage = errorMessage {
                    Text(errorMessage)
                }
            }
            .fileImporter(
                isPresented: $showingImportPicker,
                allowedContentTypes: [
                    UTType(filenameExtension: "csv"),
                    UTType(filenameExtension: "xlsx")
                ].compactMap { $0 },
                allowsMultipleSelection: false
            ) { result in
                handleImport(result)
            }
            .sheet(isPresented: $showingInfo) {
                NavigationView {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 16) {
                            Text("How to add tools")
                                .font(.title3)
                                .fontWeight(.semibold)

                            CalloutBox(
                                icon: "lightbulb",
                                title: "Quick start",
                                message: "To add many at once, use Bulk Import. To add one, tap Add Tool. When you’re done, tap Add Tools to save."
                            )

                            InstructionCard(icon: "doc.badge.plus", title: "Bulk import (CSV)") {
                                VStack(alignment: .leading, spacing: 8) {
                                    BulletRow("Make a simple spreadsheet in Excel or Google Sheets.")
                                    BulletRow("Put a header row at the top.")
                                    BulletRow("Required column: name")
                                    BulletRow("Optional: serialNumber, purchasePrice, qrCode, status, project, projectLocation")
                                    BulletRow("Export the sheet as CSV, then tap Bulk Import.")
                                    Divider().padding(.vertical, 4)
                                    Text("Allowed statuses:")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                    HStack(spacing: 8) {
                                        TagView(text: "Available")
                                        TagView(text: "In Use")
                                        TagView(text: "Maintenance")
                                        TagView(text: "Missing")
                                    }
                                    .padding(.bottom, 6)
                                    Text("We’ll try to match 'project' by name. 'projectLocation' helps if names are similar.")
                                        .font(.footnote)
                                        .foregroundColor(.secondary)
                                    Text("Example header:")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                    Text("name,serialNumber,purchasePrice,qrCode,status,project,projectLocation")
                                        .font(.system(.body, design: .monospaced))
                                        .foregroundColor(.secondary)
                                        .padding(8)
                                        .background(Color(.secondarySystemGroupedBackground))
                                        .cornerRadius(8)
                                }
                            }

                            InstructionCard(icon: "wrench.and.screwdriver", title: "Add tool (manual)") {
                                VStack(alignment: .leading, spacing: 8) {
                                    BulletRow("Tap Add Tool to add a new tool form.")
                                    BulletRow("Fill in at least the name. The rest is optional.")
                                    BulletRow("Add more tools by tapping Add Tool again.")
                                    BulletRow("When ready, tap Add Tools to save.")
                                }
                            }
                        }
                        .padding()
                    }
                    .navigationTitle("Instructions")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .navigationBarTrailing) {
                            Button("Done") { showingInfo = false }
                        }
                    }
                }
            }
        }
    }
    
    // MARK: - View Components
    
    private var addToSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Add to")
                .font(.subheadline.weight(.medium))
                .foregroundColor(.secondary)
            Menu {
                Button {
                    addToCompanyId = nil
                } label: {
                    HStack {
                        Image(systemName: "person.fill")
                        Text("My tools")
                        if addToCompanyId == nil { Image(systemName: "checkmark") }
                    }
                }
                if !myCompanies.isEmpty {
                    Divider()
                    ForEach(myCompanies) { company in
                        Button {
                            addToCompanyId = company.id
                        } label: {
                            HStack {
                                Image(systemName: "building.2")
                                Text(company.name)
                                if addToCompanyId == company.id { Image(systemName: "checkmark") }
                            }
                        }
                    }
                }
            } label: {
                HStack {
                    Image(systemName: addToCompanyId == nil ? "person.fill" : "building.2")
                        .foregroundColor(.blue)
                    Text(addToCompanyId == nil ? "My tools" : (myCompanies.first { $0.id == addToCompanyId }?.name ?? "Company"))
                        .font(.subheadline)
                        .foregroundColor(.primary)
                    Spacer()
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .padding(12)
                .background(Color(.secondarySystemGroupedBackground))
                .cornerRadius(10)
            }
            .buttonStyle(PlainButtonStyle())
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
    }

    private var headerSection: some View {
        VStack(spacing: 12) {
            HStack {
                Image(systemName: "plus.circle.fill")
                    .font(.system(size: 40))
                    .foregroundColor(.blue)
                
                VStack(alignment: .leading, spacing: 4) {
                    Text("Add Tools to Inventory")
                        .font(.title2)
                        .fontWeight(.bold)
                        .foregroundColor(.primary)
                    
                    Text("Add one or multiple tools at once")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)
            
            // Progress Indicator
            HStack {
                Text("\(validToolsCount) of \(pendingTools.count) tools ready")
                    .font(.caption)
                    .foregroundColor(.secondary)
                
                Spacer()
                
                if validToolsCount > 0 {
                    Text("Total Value: \(totalValue)")
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundColor(.green)
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 8)
        }
        .background(Color(.systemBackground))
        .shadow(color: .black.opacity(0.05), radius: 1, x: 0, y: 1)
    }
    
    private var actionsRow: some View {
        HStack(spacing: 12) {
            // Bulk Import
            Button {
                showingImportPicker = true
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "tray.and.arrow.down.fill")
                        .font(.subheadline)
                    Text("Bulk Import")
                        .font(.subheadline)
                        .fontWeight(.semibold)
                }
                .foregroundColor(.blue)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(Color.blue.opacity(0.08))
                .cornerRadius(12)
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Color.blue.opacity(0.25), lineWidth: 1)
                )
            }
            .buttonStyle(PlainButtonStyle())

            // Add Tool
            Button {
                addAnotherTool()
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "plus.circle")
                        .font(.subheadline)
                    Text("Add Tool")
                        .font(.subheadline)
                        .fontWeight(.semibold)
                }
                .foregroundColor(.blue)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(Color.blue.opacity(0.08))
                .cornerRadius(12)
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Color.blue.opacity(0.25), lineWidth: 1)
                )
            }
            .buttonStyle(PlainButtonStyle())

            // Info
            Button {
                showingInfo = true
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "info.circle")
                        .font(.subheadline)
                    Text("Info")
                        .font(.subheadline)
                        .fontWeight(.semibold)
                }
                .foregroundColor(.blue)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(Color.blue.opacity(0.08))
                .cornerRadius(12)
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Color.blue.opacity(0.25), lineWidth: 1)
                )
            }
            .buttonStyle(PlainButtonStyle())
        }
        .padding(.horizontal, 20)
        .padding(.top, 12)
    }
    
    private var bottomActionBar: some View {
        VStack(spacing: 12) {
            if validToolsCount > 0 {
                Button {
                    Task {
                        await saveAllTools()
                    }
                } label: {
                    HStack {
                        if isSaving {
                            ProgressView()
                                .progressViewStyle(CircularProgressViewStyle(tint: .white))
                                .scaleEffect(0.8)
                        } else {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.title3)
                        }
                        
                        Text(isSaving ? "Adding Tools..." : "Add \(validToolsCount) Tool\(validToolsCount == 1 ? "" : "s")")
                            .font(.headline)
                            .fontWeight(.semibold)
                    }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 56)
                    .background(Color.blue)
                    .cornerRadius(16)
                }
                .disabled(isSaving)
                .buttonStyle(PlainButtonStyle())
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
        .background(Color(.systemBackground))
        .shadow(color: .black.opacity(0.1), radius: 4, x: 0, y: -2)
    }
    
    // MARK: - Computed Properties
    
    private var validToolsCount: Int {
        pendingTools.filter { $0.isValid }.count
    }
    
    private var totalValue: String {
        let total = pendingTools
            .filter { $0.isValid }
            .compactMap { Double($0.purchasePrice) }
            .reduce(0, +)
        return String(format: "$%.2f", total)
    }
    
    // MARK: - Actions
    
    private var bulkImportButton: some View {
        Button {
            showingImportPicker = true
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "tray.and.arrow.down.fill")
                    .font(.title3)
                    .foregroundColor(.blue)
                Text("Import CSV/Excel")
                    .font(.headline)
                    .foregroundColor(.blue)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(Color.blue.opacity(0.08))
            .cornerRadius(12)
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(Color.blue.opacity(0.25), lineWidth: 1)
            )
            .padding(.horizontal, 20)
            .padding(.top, 12)
        }
        .buttonStyle(PlainButtonStyle())
    }

    private func handleImport(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            guard let url = urls.first else { return }
            let ext = url.pathExtension.lowercased()
            if ext == "csv" {
                importFromCSV(url)
            } else if ext == "xlsx" {
                errorMessage = "Excel (.xlsx) import is not yet supported. Please export your sheet as CSV and try again."
                showingError = true
            } else {
                errorMessage = "Unsupported file type. Please select a .csv or .xlsx file."
                showingError = true
            }
        case .failure(let error):
            errorMessage = "File selection failed: \(error.localizedDescription)"
            showingError = true
        }
    }

    private func importFromCSV(_ url: URL) {
        let started = url.startAccessingSecurityScopedResource()
        defer { if started { url.stopAccessingSecurityScopedResource() } }
        do {
            let data = try Data(contentsOf: url)
            guard let content = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .ascii) else {
                errorMessage = "Unable to read CSV file encoding."
                showingError = true
                return
            }
            let rows = parseCSV(content: content)
            guard let header = rows.first, rows.count > 1 else {
                errorMessage = "CSV appears empty or has no header row."
                showingError = true
                return
            }
            let headers = header.map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
            let nameIdx = headers.firstIndex(of: "name")
            let serialIdx = headers.firstIndex(of: "serialnumber") ?? headers.firstIndex(of: "serial_number")
            let priceIdx = headers.firstIndex(of: "purchaseprice") ?? headers.firstIndex(of: "purchase_price")
            let qrIdx = headers.firstIndex(of: "qrcode") ?? headers.firstIndex(of: "qr_code")
            let statusIdx = headers.firstIndex(of: "status")
            let projectNameIdx = headers.firstIndex(of: "project") ?? headers.firstIndex(of: "projectname")
            let projectLocationIdx = headers.firstIndex(of: "projectlocation") ?? headers.firstIndex(of: "project_location")

            var imported: [PendingTool] = []
            for row in rows.dropFirst() {
                let get: (Int?) -> String = { idx in
                    guard let i = idx, i < row.count else { return "" }
                    return row[i].trimmingCharacters(in: .whitespacesAndNewlines)
                }
                let rawName = get(nameIdx)
                if rawName.isEmpty { continue }
                var pending = PendingTool()
                pending.name = rawName
                pending.serialNumber = get(serialIdx)
                let rawPrice = get(priceIdx)
                pending.purchasePrice = normalizePrice(rawPrice)
                pending.qrCode = get(qrIdx)
                let rawStatus = get(statusIdx).lowercased()
                if let mappedStatus = ToolStatus.allCases.first(where: { $0.rawValue.lowercased() == rawStatus || $0.displayName.lowercased() == rawStatus }) {
                    pending.status = mappedStatus == .low ? .available : mappedStatus
                }
                // Project matching by name (best-effort)
                let projectName = get(projectNameIdx)
                if !projectName.isEmpty {
                    let maybeProject = projectManager.projects.first { $0.name.caseInsensitiveCompare(projectName) == .orderedSame }
                    pending.selectedProject = maybeProject
                }
                // If location provided and project not matched, try by location substring
                if pending.selectedProject == nil {
                    let projectLocation = get(projectLocationIdx)
                    if !projectLocation.isEmpty {
                        let maybeByLocation = projectManager.projects.first { ($0.location ?? "").localizedCaseInsensitiveContains(projectLocation) }
                        pending.selectedProject = maybeByLocation
                    }
                }
                imported.append(pending)
            }
            if imported.isEmpty {
                errorMessage = "No valid rows found in CSV. Ensure it has a header with at least a 'name' column."
                showingError = true
                return
            }
            withAnimation(.easeInOut(duration: 0.2)) {
                pendingTools.append(contentsOf: imported)
            }
        } catch {
            errorMessage = "Failed to read CSV: \(error.localizedDescription)"
            showingError = true
        }
    }

    private func parseCSV(content: String) -> [[String]] {
        var rows: [[String]] = []
        var currentRow: [String] = []
        var currentField = ""
        var insideQuotes = false

        func endField() {
            currentRow.append(currentField)
            currentField = ""
        }
        func endRow() {
            rows.append(currentRow)
            currentRow = []
        }

        for char in content {
            if char == "\"" { // quote
                insideQuotes.toggle()
            } else if char == "," && !insideQuotes {
                endField()
            } else if (char == "\n" || char == "\r") && !insideQuotes {
                if !currentField.isEmpty || !currentRow.isEmpty {
                    endField()
                    endRow()
                }
            } else {
                currentField.append(char)
            }
        }
        if !currentField.isEmpty || !currentRow.isEmpty {
            endField()
            endRow()
        }
        // Remove any empty trailing rows
        return rows.filter { !$0.joined().trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }

    private func normalizePrice(_ raw: String) -> String {
        let cleaned = raw.replacingOccurrences(of: "$", with: "").replacingOccurrences(of: ",", with: "").trimmingCharacters(in: .whitespacesAndNewlines)
        if Double(cleaned) != nil { return cleaned }
        return ""
    }

    private func addAnotherTool() {
        withAnimation(.easeInOut(duration: 0.3)) {
            pendingTools.append(PendingTool())
        }
    }
    
    private func deleteTool(at index: Int) {
        guard pendingTools.count > 1 else { return }
        
        withAnimation(.easeInOut(duration: 0.3)) {
            pendingTools.remove(at: index)
        }
    }
    
    private func saveAllTools() async {
        isSaving = true
        errorMessage = nil
        
        let validTools = pendingTools.filter { $0.isValid }
        
        guard !validTools.isEmpty else {
            errorMessage = "Please add at least one valid tool"
            showingError = true
            isSaving = false
            return
        }
        
        let tools = validTools.map { pendingTool in
            Tool(
                name: pendingTool.name,
                qrCode: pendingTool.qrCode.isEmpty ? nil : pendingTool.qrCode,
                status: pendingTool.status,
                category: pendingTool.selectedCategory?.name, categoryId: pendingTool.selectedCategory?.id,
                tagNames: pendingTool.selectedTags.map(\.name).sorted(),
                purchasePrice: Double(pendingTool.purchasePrice),
                serialNumber: pendingTool.serialNumber.isEmpty ? nil : pendingTool.serialNumber,
                projectId: pendingTool.selectedProject?.id,
                projectName: pendingTool.selectedProject?.name,
                projectLocation: pendingTool.selectedProject?.location,
                companyId: addToCompanyId,
                createdBy: nil
            )
        }
        let tagIdsPerIndex = validTools.map { Array($0.selectedTags).map(\.id) }
        await onSave(tools, tagIdsPerIndex)
        
        isSaving = false
        dismiss()
    }
}

// MARK: - Pending Tool Model
struct PendingTool {
    var name: String = ""
    var selectedCategory: ToolCategory?
    var selectedTags: Set<ToolTag> = []
    var serialNumber: String = ""
    var purchasePrice: String = ""
    var qrCode: String = ""
    var status: ToolStatus = .available
    var selectedProject: Project?

    var isValid: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}

// MARK: - Tool Form Card
struct ToolFormCard: View {
    @Binding var tool: PendingTool
    let index: Int
    let canDelete: Bool
    @ObservedObject var categoryService: ToolCategoryService
    @ObservedObject var tagService: ToolTagService
    let onDelete: () -> Void

    @StateObject private var projectManager = ProjectManager.shared
    @State private var isExpanded = true
    
    var body: some View {
        VStack(spacing: 0) {
            // Card Header
            cardHeader
            
            // Form Content (expandable)
            if isExpanded {
                formContent
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(.systemBackground))
                .shadow(color: .black.opacity(0.05), radius: 4, x: 0, y: 2)
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(tool.isValid ? Color.green.opacity(0.3) : Color(.systemGray4), lineWidth: 1)
                )
        )
    }
    
    private var cardHeader: some View {
        HStack(spacing: 12) {
            // Status Indicator
            Circle()
                .fill(tool.isValid ? Color.green : Color(.systemGray4))
                .frame(width: 12, height: 12)
            
            // Tool Info
            VStack(alignment: .leading, spacing: 2) {
                Text(tool.name.isEmpty ? "Tool #\(index + 1)" : tool.name)
                    .font(.headline)
                    .fontWeight(.semibold)
                    .foregroundColor(.primary)
                
            }
            
            Spacer()
            
            // Actions
            HStack(spacing: 8) {
                // Delete Button
                if canDelete {
                    Button {
                        onDelete()
                    } label: {
                        Image(systemName: "trash")
                            .font(.subheadline)
                            .foregroundColor(.red)
                            .frame(width: 32, height: 32)
                            .background(Color.red.opacity(0.1))
                            .cornerRadius(8)
                    }
                    .buttonStyle(PlainButtonStyle())
                }
                
                // Expand/Collapse Button
                Button {
                    withAnimation(.easeInOut(duration: 0.3)) {
                        isExpanded.toggle()
                    }
                } label: {
                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .font(.subheadline)
                        .foregroundColor(.blue)
                        .frame(width: 32, height: 32)
                        .background(Color.blue.opacity(0.1))
                        .cornerRadius(8)
                }
                .buttonStyle(PlainButtonStyle())
            }
        }
        .padding(16)
    }
    
    private var formContent: some View {
        VStack(spacing: 16) {
            Divider()
                .padding(.horizontal, 16)
            
            VStack(spacing: 16) {
                // Basic Information
                VStack(alignment: .leading, spacing: 12) {
                    ToolFormSectionHeader(title: "Basic Information")
                    
                    VStack(spacing: 12) {
                        FormField(title: "Tool Name", text: $tool.name, placeholder: "Enter tool name", isRequired: true)
                        CategoryPickerView(selectedCategory: $tool.selectedCategory, categoryService: categoryService)
                        TagsPickerView(selectedTags: $tool.selectedTags, tagService: tagService)
                        FormField(title: "Serial Number", text: $tool.serialNumber, placeholder: "Optional")
                        FormField(title: "QR Code", text: $tool.qrCode, placeholder: "Auto-generated if empty")
                    }
                }
                
                // Project Assignment
                VStack(alignment: .leading, spacing: 12) {
                    ToolFormSectionHeader(title: "Project Assignment")
                    
                    Menu {
                        Button("No Project") {
                            tool.selectedProject = nil
                        }
                        
                        if !projectManager.projects.filter({ $0.isActive }).isEmpty {
                            Divider()
                            
                            ForEach(projectManager.projects.filter { $0.isActive }) { project in
                                Button {
                                    tool.selectedProject = project
                                } label: {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(project.name)
                                        if let location = project.location {
                                            Text(location)
                                                .font(.caption)
                                                .foregroundColor(.secondary)
                                        }
                                    }
                                }
                            }
                        }
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Project")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                
                                Text(tool.selectedProject?.name ?? "No Project")
                                    .font(.subheadline)
                                    .foregroundColor(.primary)
                            }
                            
                            Spacer()
                            
                            Image(systemName: "chevron.up.chevron.down")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        .padding(12)
                        .background(Color(.secondarySystemGroupedBackground))
                        .cornerRadius(8)
                    }
                    .buttonStyle(PlainButtonStyle())
                }
                
                // Additional Details
                VStack(alignment: .leading, spacing: 12) {
                    ToolFormSectionHeader(title: "Additional Details")
                    
                    VStack(spacing: 12) {
                        FormField(title: "Purchase Price", text: $tool.purchasePrice, placeholder: "$0.00", keyboardType: .decimalPad)
                        
                        // Status Picker
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Status")
                                .font(.caption)
                                .foregroundColor(.secondary)
                            
                            Menu {
                                ForEach(ToolStatus.toolRelevant, id: \.self) { status in
                                    Button {
                                        tool.status = status
                                    } label: {
                                        HStack {
                                            Text(status.displayName)
                                            if tool.status == status {
                                                Spacer()
                                                Image(systemName: "checkmark")
                                            }
                                        }
                                    }
                                }
                            } label: {
                                HStack {
                                    Text(tool.status.displayName)
                                        .font(.subheadline)
                                        .foregroundColor(.primary)
                                    
                                    Spacer()
                                    
                                    Image(systemName: "chevron.up.chevron.down")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                                .padding(12)
                                .background(Color(.secondarySystemGroupedBackground))
                                .cornerRadius(8)
                            }
                            .buttonStyle(PlainButtonStyle())
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 16)
        }
    }
}

// MARK: - Supporting Views

struct ToolFormSectionHeader: View {
    let title: String
    
    var body: some View {
        Text(title)
            .font(.subheadline)
            .fontWeight(.semibold)
            .foregroundColor(.primary)
    }
}

struct FormField: View {
    let title: String
    @Binding var text: String
    let placeholder: String
    var isRequired: Bool = false
    var keyboardType: UIKeyboardType = .default
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title)
                    .font(.caption)
                    .foregroundColor(.secondary)
                
                if isRequired {
                    Text("*")
                        .font(.caption)
                        .foregroundColor(.red)
                }
            }
            
            TextField(placeholder, text: $text)
                .textFieldStyle(PlainTextFieldStyle())
                .padding(12)
                .background(Color(.secondarySystemGroupedBackground))
                .cornerRadius(8)
                .keyboardType(keyboardType)
        }
    }
} 

// MARK: - Instruction Sheet Components
struct InstructionCard<Content: View>: View {
    let icon: String
    let title: String
    let content: () -> Content
    
    init(icon: String, title: String, @ViewBuilder content: @escaping () -> Content) {
        self.icon = icon
        self.title = title
        self.content = content
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .foregroundColor(.blue)
                Text(title)
                    .font(.headline)
                    .foregroundColor(.primary)
            }
            content()
        }
        .padding(16)
        .background(Color(.systemBackground))
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.05), radius: 2, x: 0, y: 1)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color(.separator).opacity(0.2), lineWidth: 1)
        )
    }
}

struct BulletRow: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Text("•")
                .foregroundColor(.secondary)
            Text(text)
                .foregroundColor(.primary)
        }
        .font(.subheadline)
    }
}

struct TagView: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.caption)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Color.blue.opacity(0.08))
            .foregroundColor(.blue)
            .cornerRadius(8)
    }
}

struct CalloutBox: View {
    let icon: String
    let title: String
    let message: String
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .foregroundColor(.orange)
                .font(.title3)
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.headline)
                    .foregroundColor(.primary)
                Text(message)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
        }
        .padding(16)
        .background(Color.orange.opacity(0.08))
        .cornerRadius(12)
    }
}
