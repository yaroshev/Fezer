import SwiftUI
import CoreImage.CIFilterBuiltins

private struct InspectionSheetItem: Identifiable, Hashable {
    let id = UUID()
    let tool: Tool
    let template: ToolInspectionTemplate

    func hash(into hasher: inout Hasher) { hasher.combine(id) }
    static func == (lhs: InspectionSheetItem, rhs: InspectionSheetItem) -> Bool { lhs.id == rhs.id }
}

struct ToolDetailView: View {
    let toolId: UUID
    var initialTool: Tool? = nil
    /// When false, skips fetching the tool from network (used when initialTool is provided). Inspection history and activity always load.
    var autoLoad: Bool = true
    /// When true, this view does not set a navigation title (parent pager controls it).
    var suppressNavigationTitle: Bool = false
    var onDelete: ((UUID) -> Void)?
    var onUpdate: (() -> Void)?
    var isArchiveMode: Bool = false

    @Environment(\.dismiss) private var dismiss

    @State private var tool: Tool?
    @State private var editedName = ""
    @State private var selectedCategory: ToolCategory?
    @State private var selectedTags: Set<ToolTag> = []
    @State private var editedSerialNumber = ""
    @State private var editedPriceText = ""

    @StateObject private var categoryService = ToolCategoryService.shared
    @StateObject private var tagService = ToolTagService.shared

    @State private var isLoading = true
    @State private var isSaving = false
    @State private var errorMessage: String?
    @State private var showDeleteConfirm = false
    @State private var isDeleting = false
    @State private var showShareSheet = false

    @State private var logs: [ToolLog] = []
    @State private var showAllHistory = false
    @State private var inspectionTemplate: ToolInspectionTemplate?
    @State private var inspectionCount: Int = 0
    @State private var inspectionSheetItem: InspectionSheetItem?
    @State private var showInspectionFormBuilder = false
    @State private var showInspectionHistory = false
    @State private var latestInspection: ToolInspection?
    @State private var isStartingInspection = false

    @State private var showQRViewer = false
    @State private var showingProjectPicker = false
    @State private var pendingProject: Project?
    @StateObject private var projectManager = ProjectManager.shared

    @State private var assignedUser: User?
    @State private var logUsers: [UUID: User] = [:]
    @State private var profileUserDestination: User?

    @State private var selectedImage: UIImage?
    @State private var remoteImage: UIImage?
    @State private var imageLoadFailed = false
    @State private var isLoadingRemoteImage = false
    @State private var showingImageSource = false
    @State private var showingImagePicker = false
    @State private var imagePickerSourceType: UIImagePickerController.SourceType = .photoLibrary
    @State private var isUploadingImage = false

    init(
        toolId: UUID,
        initialTool: Tool? = nil,
        autoLoad: Bool = true,
        suppressNavigationTitle: Bool = false,
        onDelete: ((UUID) -> Void)? = nil,
        onUpdate: (() -> Void)? = nil,
        isArchiveMode: Bool = false
    ) {
        self.toolId = toolId
        self.initialTool = initialTool
        self.autoLoad = autoLoad
        self.suppressNavigationTitle = suppressNavigationTitle
        self.onDelete = onDelete
        self.onUpdate = onUpdate
        self.isArchiveMode = isArchiveMode

        _tool = State(initialValue: initialTool)
        _editedName = State(initialValue: initialTool?.name ?? "")
        _editedSerialNumber = State(initialValue: initialTool?.serialNumber ?? "")
        _editedPriceText = State(initialValue: initialTool?.purchasePrice.map { String(format: "%.2f", $0) } ?? "")
        _isLoading = State(initialValue: initialTool == nil)
    }

    var body: some View {
        Group {
            if isLoading {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let tool {
                detailForm(tool)
            } else {
                ContentUnavailableView("Tool Not Found", systemImage: "wrench.and.screwdriver", description: Text("This tool may have been deleted."))
            }
        }
        .navigationTitle(suppressNavigationTitle ? "Details" : (tool?.name ?? "Details"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                if hasChanges {
                    Button {
                        Task { await save() }
                    } label: {
                        Text(isSaving ? "Saving…" : "Save")
                    }
                    .disabled(isSaving || editedName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .fontWeight(.semibold)
                }
            }
            ToolbarItem(placement: .primaryAction) {
                if let tool, !suppressNavigationTitle {
                    Menu {
                        Button { Task { await duplicateTool(tool) } } label: {
                            Label("Duplicate", systemImage: "doc.on.doc")
                        }
                        Button { showShareSheet = true } label: {
                            Label("Share", systemImage: "square.and.arrow.up")
                        }
                        Button { printToolQRCode() } label: {
                            Label("Print QR Code", systemImage: "printer")
                        }
                        Button {
                            showAllHistory = true
                        } label: {
                            Label("History", systemImage: "clock")
                        }
                        Button {
                            Task { await startInspection(tool) }
                        } label: {
                            Label("Inspect", systemImage: "checkmark.shield")
                        }
                        reassignMenu(tool)
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }
            }
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") {
                    UIApplication.shared.dismissKeyboard()
                }
                .fontWeight(.semibold)
            }
        }
        .task {
            if let preloaded = initialTool, tool == nil {
                tool = preloaded
                isLoading = false
            }
            if let t = tool {
                if editedName.isEmpty { syncEditorFields(from: t) }
                syncCategoryAndTags(from: t)
            }
            await loadAuxiliaryData()
            if autoLoad {
                await loadToolSilently()
            }
        }
        .sheet(isPresented: $showAllHistory) {
            ToolHistoryView(forTool: toolId)
        }
        .navigationDestination(item: $inspectionSheetItem) { item in
            LogInspectionSheet(tool: item.tool, template: item.template, onSubmitted: {
                inspectionSheetItem = nil
                Task { await loadInspectionData() }
                onUpdate?()
            }, onDismiss: { inspectionSheetItem = nil })
        }
        .navigationDestination(item: $profileUserDestination) { user in
            ProfileView(user: user)
        }
        .sheet(isPresented: $showInspectionFormBuilder) {
            if let tool {
                InspectionFormBuilderSheet(tool: tool, existingTemplate: inspectionTemplate, onSaved: {
                    showInspectionFormBuilder = false
                    Task { await loadInspectionData() }
                    onUpdate?()
                }, onDismiss: { showInspectionFormBuilder = false })
            }
        }
        .sheet(isPresented: $showInspectionHistory) {
            ToolInspectionHistoryView(toolId: toolId, toolName: tool?.name, onDismiss: { showInspectionHistory = false })
        }
        .sheet(isPresented: $showQRViewer) {
            if let tool {
                QRCodeViewerView(tool: tool)
            }
        }
        .sheet(isPresented: $showingImagePicker) {
            ProfileImagePicker(selectedImage: $selectedImage, sourceType: imagePickerSourceType)
        }
        .sheet(isPresented: $showShareSheet) {
            if let tool {
                ShareToolSheet(tool: tool)
            }
        }
        .confirmationDialog("Tool Photo", isPresented: $showingImageSource) {
            Button("Camera") {
                imagePickerSourceType = .camera
                showingImagePicker = true
            }
            Button("Photo Library") {
                imagePickerSourceType = .photoLibrary
                showingImagePicker = true
            }
            if tool?.imageUrl != nil || selectedImage != nil {
                Button("Remove Photo", role: .destructive) {
                    Task { await removeToolImage() }
                }
            }
            Button("Cancel", role: .cancel) {}
        }
        .onChange(of: tool?.id) { _, _ in
            if let t = tool, !hasChanges { syncEditorFields(from: t) }
        }
        .onChange(of: tool?.assignedTo) { assignedUser = nil }
        .task(id: tool?.imageUrl) {
            await loadRemoteToolImageIfNeeded()
        }
        .onChange(of: selectedImage) { newImage in
            guard let newImage else { return }
            Task { await uploadToolImage(newImage) }
        }
        .alert("Change Project", isPresented: $showingProjectPicker) {
            Button("Cancel", role: .cancel) { pendingProject = nil }
            Button("Confirm") { Task { await updateProject() } }
        } message: {
            Text(pendingProject != nil
                 ? "Reassign this tool to \(pendingProject!.name)?"
                 : "Remove this tool from its current project?")
        }
        .confirmationDialog(isArchiveMode ? "Delete this tool permanently?" : "Archive this tool?", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
            if isArchiveMode {
                Button("Delete Permanently", role: .destructive) {
                    Task { await performDelete() }
                }
            } else {
                ForEach(ToolArchiveReason.allCases) { reason in
                    Button(reason.displayName) {
                        Task { await performArchive(reason: reason) }
                    }
                }
                Button("Cancel", role: .cancel) {}
            }
        } message: {
            Text(isArchiveMode ? "This will permanently remove the tool and all its history. This cannot be undone." : "Choose a reason for archiving.")
        }
        .alert("Error", isPresented: Binding(
            get: { errorMessage != nil },
            set: { isPresented in
                if !isPresented { errorMessage = nil }
            }
        )) {
            Button("OK", role: .cancel) { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "Unknown error")
        }
    }

    private func reassignMenu(_ tool: Tool) -> some View {
        Menu {
            Button {
                pendingProject = nil
                showingProjectPicker = true
            } label: {
                Label("No Project", systemImage: "xmark.circle")
                if tool.projectName == nil { Image(systemName: "checkmark") }
            }
            let activeProjects = projectManager.projects.filter(\.isActive)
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

    // MARK: - Detail Form

    private func detailForm(_ tool: Tool) -> some View {
        Form {
            heroSection(tool)
            quickActionsRow(tool)
            productDetailsSection(tool)
            assignmentSection(tool)
            inspectionsSection(tool)
            activitySection
            deleteSection
        }
        .listStyle(.insetGrouped)
        .contentMargins(.bottom, 40, for: .scrollContent)
        .scrollDismissesKeyboard(.immediately)
        .refreshable {
            await loadToolSilently()
            await loadAuxiliaryData()
        }
    }

    // MARK: - Hero

    private func heroSection(_ tool: Tool) -> some View {
        Section {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top, spacing: 14) {
                    toolAvatarView(tool)

                    VStack(alignment: .leading, spacing: 6) {
                        TextField("Tool Name", text: $editedName)
                            .font(.title2)
                            .fontWeight(.bold)
                            .multilineTextAlignment(.leading)
                            .textInputAutocapitalization(.words)

                        HStack(spacing: 8) {
                            statusMenuPill(tool)

                            if let price = tool.purchasePrice, price > 0 {
                                Text(tool.formattedPrice)
                                    .font(.caption)
                                    .fontWeight(.semibold)
                                    .monospacedDigit()
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(Capsule().fill(Color(.tertiarySystemFill)))
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                if tool.status == .checkedOut, let userId = tool.assignedTo {
                    assignedUserRow(userId: userId)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 12)
            .listRowBackground(Color(.secondarySystemGroupedBackground))
        }
    }

    private func assignedUserRow(userId: UUID) -> some View {
        Button {
            if let u = assignedUser ?? logUsers[userId] {
                profileUserDestination = u
            } else {
                Task {
                    if let u = try? await ProfileService.shared.fetchUserProfile(userId: userId) {
                        await MainActor.run {
                            assignedUser = u
                            profileUserDestination = u
                        }
                    }
                }
            }
        } label: {
            HStack(spacing: 10) {
                if let u = assignedUser ?? logUsers[userId] {
                    AsyncImageView(url: u.fullAvatarUrl, size: 36, cornerRadius: 18)
                    Text("Used by \(u.displayName)")
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundStyle(.primary)
                } else {
                    Circle()
                        .fill(Color(.tertiarySystemFill))
                        .frame(width: 36, height: 36)
                        .overlay(ProgressView().controlSize(.small))
                    Text("Loading…")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Color(.tertiarySystemFill).opacity(0.5))
            .cornerRadius(10)
        }
        .buttonStyle(.plain)
        .task(id: userId) {
            guard assignedUser == nil || assignedUser?.id != userId else { return }
            if let u = try? await ProfileService.shared.fetchUserProfile(userId: userId) {
                assignedUser = u
            }
        }
    }

    private func toolAvatarView(_ tool: Tool) -> some View {
        Button { showingImageSource = true } label: {
            ZStack(alignment: .bottomTrailing) {
                Group {
                    if let selectedImage {
                        Image(uiImage: selectedImage)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                    } else if let remoteImage {
                        Image(uiImage: remoteImage)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                    } else if isLoadingRemoteImage {
                        toolIconPlaceholder(tool)
                            .overlay(ProgressView().controlSize(.small))
                    } else {
                        toolIconPlaceholder(tool)
                    }
                }
                .frame(width: 96, height: 96)
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))

                if isUploadingImage {
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .fill(.black.opacity(0.45))
                        .frame(width: 96, height: 96)
                        .overlay(ProgressView().tint(.white).controlSize(.small))
                }

                Image(systemName: "camera.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(6)
                    .background(Circle().fill(Color.accentColor))
                    .offset(x: 4, y: 4)
            }
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func toolIconPlaceholder(_ tool: Tool) -> some View {
        RoundedRectangle(cornerRadius: 22, style: .continuous)
            .fill(tool.status.color.opacity(0.1))
            .overlay {
                Image(systemName: tool.iconSystemName)
                    .font(.system(size: 32, weight: .medium))
                    .foregroundStyle(tool.status.color)
            }
    }

    private func statusMenuPill(_ tool: Tool) -> some View {
        Menu {
            ForEach(ItemStatus.toolRelevant, id: \.self) { status in
                Button {
                    Task { await updateStatus(status) }
                } label: {
                    Label(status.displayName, systemImage: status.icon)
                    if self.tool?.status == status {
                        Image(systemName: "checkmark")
                    }
                }
            }
        } label: {
            HStack(spacing: 6) {
                Circle()
                    .fill(tool.status.color)
                    .frame(width: 7, height: 7)
                Text(tool.status.displayName)
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundStyle(tool.status.color)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(Capsule().fill(tool.status.color.opacity(0.12)))
        }
    }

    // MARK: - Quick Actions

    private func quickActionsRow(_ tool: Tool) -> some View {
        Section {
            HStack(spacing: 0) {
                actionButton(icon: "qrcode.viewfinder", label: "QR Code") {
                    showQRViewer = true
                }
                Divider().frame(height: 44)
                actionButton(icon: "checkmark.shield", label: "Inspect") {
                    Task { await startInspection(tool) }
                }
                .disabled(isStartingInspection)
                Divider().frame(height: 44)
                actionButton(icon: "printer", label: "Print") {
                    printToolQRCode()
                }
            }
            .padding(.vertical, 8)

            if tool.status != .maintenance && tool.status != .lost {
                reportIssueRow(tool)
            }
        }
    }

    @ViewBuilder
    private func reportIssueRow(_ tool: Tool) -> some View {
        HStack(spacing: 12) {
            if tool.status != .maintenance {
                Button {
                    Task { await updateStatus(.maintenance) }
                } label: {
                    Label("Report damaged", systemImage: "wrench.and.screwdriver")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Color(red: 0.9, green: 0.55, blue: 0.1))
                }
                .buttonStyle(.plain)
            }
            if tool.status != .lost {
                Button {
                    Task { await updateStatus(.lost) }
                } label: {
                    Label("Report missing", systemImage: "exclamationmark.triangle")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.red)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.vertical, 4)
    }

    private func actionButton(icon: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 22, weight: .medium))
                    .frame(height: 32)
                Text(label)
                    .font(.caption)
                    .fontWeight(.medium)
            }
            .frame(maxWidth: .infinity, minHeight: 54)
            .foregroundStyle(.blue)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Project Info

    private func projectRow(_ tool: Tool) -> some View {
        LabeledContent("Project") {
            Group {
                if let name = tool.projectName {
                    let loc = tool.projectLocation?.trimmingCharacters(in: .whitespacesAndNewlines)
                    let hasDistinctLocation = loc.map { !$0.isEmpty && $0.caseInsensitiveCompare(name) != .orderedSame } ?? false
                    if hasDistinctLocation, let loc {
                        Text("\(name) · \(loc)")
                    } else {
                        Text(name)
                    }
                } else {
                    Text("None")
                }
            }
            .foregroundStyle(.secondary)
            .lineLimit(1)
        }
    }

    // MARK: - Bundle Info

    @State private var showBundlePicker = false
    @State private var showCompanyPicker = false
    @State private var myCompanies: [Company] = []

    private func ownershipRow(_ tool: Tool) -> some View {
        Menu {
            if tool.companyId == nil {
                Button {
                    showCompanyPicker = true
                } label: {
                    Label("Transfer to Company", systemImage: "building.2")
                }
            } else {
                Button {
                    Task { await transferToPersonal(tool) }
                } label: {
                    Label("Transfer to My Tools", systemImage: "person.fill")
                }
            }
        } label: {
            LabeledContent("Ownership") {
                HStack(spacing: 4) {
                    Image(systemName: tool.companyId == nil ? "person.fill" : "building.2")
                        .font(.caption)
                        .foregroundStyle(tool.companyId == nil ? .green : .blue)
                    Text(tool.companyId == nil ? "My Tools" : (tool.companyName ?? "Company"))
                }
                .foregroundStyle(.secondary)
                .lineLimit(1)
            }
        }
        .sheet(isPresented: $showCompanyPicker) {
            CompanyPickerSheet(myCompanies: myCompanies) { company in
                showCompanyPicker = false
                Task { await transferToCompany(tool, company: company) }
            }
            .presentationDetents([.medium])
        }
    }

    private func transferToCompany(_ tool: Tool, company: Company) async {
        guard tool.companyId == nil else { return }
        do {
            var updated = tool
            updated.companyId = company.id
            updated.companyName = company.name
            _ = try await ToolService.shared.update(updated)
            if let refreshed = try await ToolService.shared.fetch(byId: tool.id) {
                self.tool = refreshed
            }
            onUpdate?()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func transferToPersonal(_ tool: Tool) async {
        guard tool.companyId != nil else { return }
        do {
            var updated = tool
            updated.companyId = nil
            updated.companyName = nil
            _ = try await ToolService.shared.update(updated)
            if let refreshed = try await ToolService.shared.fetch(byId: tool.id) {
                self.tool = refreshed
            }
            onUpdate?()
        } catch {
            errorMessage = error.localizedDescription
        }
    }


    private func bundleRow(_ tool: Tool) -> some View {
        Menu {
            if tool.bundleId != nil {
                Button {
                    Task { await removeFromBundle() }
                } label: {
                    Label("Remove from Bundle", systemImage: "tray.and.arrow.up")
                }
            }
            Button {
                showBundlePicker = true
            } label: {
                Label(tool.bundleId != nil ? "Move to Another Bundle" : "Add to Bundle", systemImage: "tray.2.fill")
            }
        } label: {
            LabeledContent("Bundle") {
                HStack(spacing: 4) {
                    if let name = tool.bundleName {
                        Image(systemName: "tray.2.fill")
                            .font(.caption)
                            .foregroundStyle(.orange)
                        Text(name)
                    } else {
                        Text("None")
                    }
                }
                .foregroundStyle(.secondary)
                .lineLimit(1)
            }
        }
        .sheet(isPresented: $showBundlePicker) {
            BundlePickerSheet(
                currentBundleId: tool.bundleId,
                toolId: tool.id,
                toolCompanyId: tool.companyId
            ) { pickedBundleId in
                Task { await assignToBundle(pickedBundleId) }
            }
        }
    }

    private func removeFromBundle() async {
        guard let tool, let bundleId = tool.bundleId else { return }
        do {
            try await ToolBundleService.shared.removeTools([tool.id], fromBundleId: bundleId)
            self.tool?.bundleId = nil
            self.tool?.bundleName = nil
            onUpdate?()
        } catch {
            errorMessage = "Failed to remove from bundle: \(error.localizedDescription)"
        }
    }

    private func assignToBundle(_ bundleId: UUID) async {
        guard let tool else { return }
        do {
            if let oldBundleId = tool.bundleId {
                try await ToolBundleService.shared.removeTools([tool.id], fromBundleId: oldBundleId)
            }
            try await ToolBundleService.shared.assignTools([tool.id], toBundleId: bundleId)
            if let refreshed = try await ToolService.shared.fetch(byId: tool.id) {
                self.tool = refreshed
            }
            onUpdate?()
        } catch {
            errorMessage = "Failed to assign to bundle: \(error.localizedDescription)"
        }
    }

    // MARK: - Product Details

    private func productDetailsSection(_ tool: Tool) -> some View {
        Section {
            categoryPicker
            tagsSection
            serialNumberRow
            purchasePriceRow
        } header: {
            Text("Product")
                .font(.subheadline)
                .fontWeight(.medium)
                .foregroundStyle(.secondary)
                .textCase(nil)
                .padding(.bottom, 12)
        }
    }

    // MARK: - Assignment

    private func assignmentSection(_ tool: Tool) -> some View {
        Section {
            ownershipRow(tool)
            projectRow(tool)
            bundleRow(tool)
        } header: {
            Text("Assignment")
                .font(.subheadline)
                .fontWeight(.medium)
                .foregroundStyle(.secondary)
                .textCase(nil)
                .padding(.bottom, 12)
        }
    }

    private var nameField: some View {
        TextField("Name", text: $editedName)
            .textInputAutocapitalization(.words)
    }

    private var serialNumberRow: some View {
        TextField("Serial Number", text: $editedSerialNumber)
            .textInputAutocapitalization(.characters)
            .autocorrectionDisabled()
    }

    private var purchasePriceRow: some View {
        TextField("Purchase Price", text: $editedPriceText)
            .keyboardType(.decimalPad)
    }

    private var categoryPicker: some View {
        CategoryPickerView(
            selectedCategory: $selectedCategory,
            categoryService: categoryService,
            onError: { errorMessage = $0 }
        )
    }

    private var tagsSection: some View {
        TagsPickerView(
            selectedTags: $selectedTags,
            tagService: tagService,
            onError: { errorMessage = $0 }
        )
    }

    // MARK: - Inspections

    private var lastCondition: String? {
        guard let template = inspectionTemplate,
              let inspection = latestInspection else { return nil }
        let condField = template.fields.first { $0.type == .dropdown && $0.label.localizedCaseInsensitiveContains("condition") }
        guard let fieldId = condField?.id.uuidString else { return nil }
        return inspection.state[fieldId]?.asText
    }

    private func inspectionsSection(_ tool: Tool) -> some View {
        Section {
            inspectionStatusCard

            if inspectionCount > 0 {
                Button {
                    showInspectionHistory = true
                } label: {
                    HStack {
                        Text("History")
                        Spacer()
                        Text("\(inspectionCount)")
                            .foregroundStyle(.tertiary)
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.tertiary)
                    }
                }
            }

            if inspectionTemplate != nil {
                Button {
                    showInspectionFormBuilder = true
                } label: {
                    Label("Customize Form", systemImage: "slider.horizontal.3")
                        .foregroundStyle(.secondary)
                }
            }
        } header: {
            Text("Inspection")
                .font(.subheadline)
                .fontWeight(.medium)
                .foregroundStyle(.secondary)
                .textCase(nil)
        }
    }

    private var inspectionStatusCard: some View {
        let condition = lastCondition
        let color = inspectionConditionColor(condition)

        return HStack(spacing: 14) {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(color.opacity(0.12))
                .frame(width: 44, height: 44)
                .overlay {
                    Image(systemName: inspectionConditionIcon(condition))
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(color)
                }

            VStack(alignment: .leading, spacing: 4) {
                Text(condition ?? "Not Yet Inspected")
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundStyle(condition != nil ? .primary : .secondary)

                if let date = latestInspection?.performedAt {
                    Text("Last: \(date, format: .relative(presentation: .named))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                if let due = latestInspection?.nextInspectionDue {
                    let isOverdue = due < Date()
                    HStack(spacing: 4) {
                        if isOverdue {
                            Image(systemName: "exclamationmark.circle.fill")
                                .font(.caption2)
                        }
                        Text(isOverdue ? "Overdue" : "Due \(due, format: .dateTime.month(.abbreviated).day())")
                    }
                    .font(.caption)
                    .foregroundStyle(isOverdue ? .red : .secondary)
                }
            }

            Spacer(minLength: 0)
        }
        .padding(.vertical, 4)
    }

    private func inspectionConditionColor(_ condition: String?) -> Color {
        switch condition?.lowercased() {
        case "good", "excellent": return .green
        case "fair", "acceptable": return .orange
        case "poor", "bad", "damaged": return .red
        case "needs repair", "repair": return .purple
        default: return .gray
        }
    }

    private func inspectionConditionIcon(_ condition: String?) -> String {
        switch condition?.lowercased() {
        case "good", "excellent": return "checkmark.circle.fill"
        case "fair", "acceptable": return "exclamationmark.triangle.fill"
        case "poor", "bad", "damaged": return "xmark.circle.fill"
        case "needs repair", "repair": return "wrench.and.screwdriver"
        default: return "circle.dashed"
        }
    }

    private func startInspection(_ tool: Tool) async {
        isStartingInspection = true
        defer { isStartingInspection = false }
        do {
            let template: ToolInspectionTemplate
            if let existing = inspectionTemplate {
                template = existing
            } else {
                template = try await ToolInspectionService.shared.fetchOrCreateDefaultTemplate(forTool: tool.id, toolName: tool.name)
                await MainActor.run { inspectionTemplate = template }
            }
            await MainActor.run {
                inspectionSheetItem = InspectionSheetItem(tool: tool, template: template)
            }
        } catch {
            errorMessage = "Failed to prepare inspection: \(error.localizedDescription)"
        }
    }

    // MARK: - Activity

    private var activitySection: some View {
        Section {
            if logs.isEmpty {
                HStack(spacing: 12) {
                    Image(systemName: "clock")
                        .font(.body)
                        .foregroundStyle(.tertiary)
                    Text("No activity yet")
                        .foregroundStyle(.secondary)
                }
            } else {
                ForEach(logs.prefix(3)) { log in
                    logRow(log)
                }
                if logs.count > 3 {
                    Button {
                        showAllHistory = true
                    } label: {
                        HStack {
                            Text("See All")
                            Spacer()
                            Text("\(logs.count)")
                                .foregroundStyle(.tertiary)
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.tertiary)
                        }
                    }
                }
            }
        } header: {
            Text("Activity")
                .font(.subheadline)
                .fontWeight(.medium)
                .foregroundStyle(.secondary)
                .textCase(nil)
        }
    }

    private func logRow(_ log: ToolLog) -> some View {
        HStack(spacing: 12) {
            Button {
                if let u = logUsers[log.userId] {
                    profileUserDestination = u
                } else {
                    Task {
                        if let u = try? await ProfileService.shared.fetchUserProfile(userId: log.userId) {
                            await MainActor.run {
                                logUsers[log.userId] = u
                                profileUserDestination = u
                            }
                        }
                    }
                }
            } label: {
                if let u = logUsers[log.userId] {
                    AsyncImageView(url: u.fullAvatarUrl, size: 36, cornerRadius: 18)
                } else {
                    Circle()
                        .fill(Color(.tertiarySystemFill))
                        .frame(width: 36, height: 36)
                        .overlay(ProgressView().controlSize(.small))
                }
            }
            .buttonStyle(.plain)

            Image(systemName: log.action.icon)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(logColor(log.action))
                .frame(width: 24, height: 24)
                .background(logColor(log.action).opacity(0.12), in: Circle())

            VStack(alignment: .leading, spacing: 2) {
                Text(log.actionDescription)
                    .font(.subheadline)
                    .fontWeight(.medium)
                HStack(spacing: 4) {
                    if let u = logUsers[log.userId] {
                        Text(u.displayName)
                            .font(.caption)
                            .fontWeight(.medium)
                            .foregroundStyle(.secondary)
                        Text("·")
                            .font(.caption)
                            .foregroundStyle(.quaternary)
                    }
                    Text(log.locationDisplay != "Unknown Location"
                         ? "\(log.formattedTimestamp) · \(log.locationDisplay)"
                         : log.formattedTimestamp)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 2)
    }

    // MARK: - Delete

    private var deleteSection: some View {
        Section {
            if isArchiveMode {
                Button {
                    Task { await performRestore() }
                } label: {
                    HStack(spacing: 10) {
                        if isDeleting {
                            ProgressView()
                                .tint(.green)
                        } else {
                            Image(systemName: "arrow.uturn.backward")
                                .font(.system(size: 16, weight: .semibold))
                            Text("Restore to Active")
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                }
                .disabled(isDeleting)
                .foregroundStyle(.green)
            }
            Button(role: isArchiveMode ? .destructive : nil) {
                showDeleteConfirm = true
            } label: {
                HStack(spacing: 10) {
                    if isDeleting, !isArchiveMode {
                        ProgressView()
                            .tint(.red)
                    } else {
                        Image(systemName: isArchiveMode ? "trash" : "archivebox")
                            .font(.system(size: 16, weight: .semibold))
                        Text(isArchiveMode ? "Delete Permanently" : "Archive Tool")
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
            }
            .disabled(isDeleting)
        }
        .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
        .listRowBackground(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(isArchiveMode ? Color(.systemRed).opacity(0.08) : Color(.tertiarySystemFill).opacity(0.5))
        )
    }

    // MARK: - Helpers

    private var hasChanges: Bool {
        guard let tool else { return false }
        let trimmedName = editedName.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedSerial = editedSerialNumber.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedPrice = editedPriceText.trimmingCharacters(in: .whitespacesAndNewlines)

        if trimmedName != tool.name { return true }
        if selectedCategory?.id != tool.categoryId { return true }
        if selectedCategory == nil && tool.categoryId != nil { return true }
        let currentTagNames = Set(selectedTags.map(\.name))
        let existingTagNames = Set(tool.tagNames)
        if currentTagNames != existingTagNames { return true }
        if trimmedSerial != (tool.serialNumber ?? "") { return true }

        let currentPrice = tool.purchasePrice.map { String(format: "%.2f", $0) } ?? ""
        if trimmedPrice != currentPrice { return true }

        return false
    }

    private func logColor(_ action: ToolAction) -> Color {
        switch action {
        case .checkOut: return .orange
        case .checkIn, .found: return .green
        case .transfer, .created: return .blue
        case .maintenance: return Color(red: 0.9, green: 0.55, blue: 0.1)
        case .lost: return .red
        case .updated: return .gray
        }
    }

    private func statusPill(_ status: ItemStatus) -> some View {
        Text(status.displayName)
            .font(.caption)
            .fontWeight(.medium)
            .foregroundStyle(status.color)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Capsule().fill(status.color.opacity(0.15)))
    }

    // MARK: - Tool Image

    @MainActor
    private func loadRemoteToolImageIfNeeded() async {
        guard selectedImage == nil else { return }
        guard let urlString = tool?.imageUrl?.trimmingCharacters(in: .whitespacesAndNewlines),
              !urlString.isEmpty else {
            imageLoadFailed = false
            isLoadingRemoteImage = false
            remoteImage = nil
            return
        }

        // If the URL changes, reset previous state so we don't show a stale spinner forever.
        imageLoadFailed = false
        remoteImage = nil

        isLoadingRemoteImage = true
        defer { isLoadingRemoteImage = false }

        let img = await ToolService.shared.loadToolImage(from: urlString)
        guard let img else {
            imageLoadFailed = true
            return
        }
        remoteImage = img
    }

    private func uploadToolImage(_ image: UIImage) async {
        isUploadingImage = true
        defer { isUploadingImage = false }
        do {
            let url = try await ToolService.shared.uploadToolImage(image, for: toolId)
            tool?.imageUrl = url + "?t=\(Int(Date().timeIntervalSince1970))"
            remoteImage = image
            onUpdate?()
        } catch {
            errorMessage = "Failed to upload image: \(error.localizedDescription)"
            selectedImage = nil
        }
    }

    private func removeToolImage() async {
        isUploadingImage = true
        defer { isUploadingImage = false }
        do {
            try await ToolService.shared.deleteToolImage(for: toolId)
            selectedImage = nil
            remoteImage = nil
            tool?.imageUrl = nil
            onUpdate?()
        } catch {
            errorMessage = "Failed to remove image: \(error.localizedDescription)"
        }
    }

    // MARK: - Print

    private func printToolQRCode() {
        guard let tool else { return }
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

    // MARK: - Data Operations

    private func loadToolSilently() async {
        let showSpinner = tool == nil
        if showSpinner { isLoading = true }
        do {
            if let fetched = try await ToolService.shared.fetch(byId: toolId) {
                tool = fetched
                if !hasChanges { syncEditorFields(from: fetched) }
            }
        } catch {
            if showSpinner {
                errorMessage = "Failed to load tool: \(error.localizedDescription)"
            }
        }
        if showSpinner { isLoading = false }
    }

    private func loadAuxiliaryData() async {
        async let logsTask: () = loadLogs()
        async let projTask: () = loadProjectsIfNeeded()
        async let inspectTask: () = loadInspectionData()

        if categoryService.categories.isEmpty {
            await categoryService.refresh()
        }
        if tagService.tags.isEmpty {
            await tagService.refresh()
        }
        if myCompanies.isEmpty {
            myCompanies = (try? await CompanySupabaseService.shared.fetchMyCompanies()) ?? []
        }

        _ = await (logsTask, projTask, inspectTask)
        if let t = tool {
            await MainActor.run { syncCategoryAndTags(from: t) }
        }
    }

    private func loadInspectionData() async {
        inspectionTemplate = try? await ToolInspectionService.shared.fetchTemplate(forTool: toolId)
        let inspections = (try? await ToolInspectionService.shared.fetchInspections(forTool: toolId)) ?? []
        await MainActor.run {
            inspectionCount = inspections.count
            latestInspection = inspections.first
        }
    }

    private func loadProjectsIfNeeded() async {
        guard projectManager.projects.isEmpty else { return }
        await projectManager.loadProjects()
    }

    private func loadLogs() async {
        logs = (try? await ToolService.shared.fetchLogs(forTool: toolId)) ?? []
        let userIds = Set(logs.map(\.userId))
        for id in userIds where logUsers[id] == nil {
            if let u = try? await ProfileService.shared.fetchUserProfile(userId: id) {
                await MainActor.run { logUsers[id] = u }
            }
        }
    }

    private func syncEditorFields(from tool: Tool) {
        editedName = tool.name
        syncCategoryAndTags(from: tool)
        editedSerialNumber = tool.serialNumber ?? ""
        editedPriceText = tool.purchasePrice.map { String(format: "%.2f", $0) } ?? ""
    }

    private func syncCategoryAndTags(from tool: Tool) {
        selectedCategory = categoryService.categories.first { $0.id == tool.categoryId }
            ?? (tool.category.flatMap { name in categoryService.categories.first { $0.name == name } })
        selectedTags = Set(tool.tagNames.compactMap { name in tagService.tags.first { $0.name == name } })
    }

    private func save() async {
        guard var updated = tool else { return }
        isSaving = true
        defer { isSaving = false }

        let trimmedName = editedName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else {
            errorMessage = "Name cannot be empty"
            return
        }

        updated.name = trimmedName
        updated.category = selectedCategory?.name
        updated.categoryId = selectedCategory?.id
        updated.tagNames = selectedTags.map(\.name).sorted()
        updated.serialNumber = editedSerialNumber.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty

        let priceText = editedPriceText.trimmingCharacters(in: .whitespacesAndNewlines)
        if priceText.isEmpty {
            updated.purchasePrice = nil
        } else if let price = Double(priceText.replacingOccurrences(of: ",", with: ".")) {
            updated.purchasePrice = price
        } else {
            errorMessage = "Invalid price format"
            return
        }

        do {
            let tagIds = Array(selectedTags).map(\.id)
            let result = try await ToolService.shared.update(updated, syncTagIds: tagIds)
            tool = result
            syncEditorFields(from: result)
            onUpdate?()
        } catch {
            errorMessage = "Failed to save: \(error.localizedDescription)"
        }
    }


    private func updateStatus(_ newStatus: ItemStatus) async {
        guard var updated = tool else { return }
        updated.status = newStatus
        do {
            let result = try await ToolService.shared.update(updated)
            tool = result
            onUpdate?()
            await notifyOnStatusChange(to: newStatus, tool: result)
        } catch {
            errorMessage = "Failed to update status: \(error.localizedDescription)"
        }
    }

    private func notifyOnStatusChange(to newStatus: ItemStatus, tool: Tool) async {
        guard let reporterId = AuthManager.shared.currentUser?.id else { return }
        guard let recipientId = tool.createdBy, recipientId != reporterId else { return }
        let (type, title, message): (NotificationType, String, String) = {
            switch newStatus {
            case .maintenance:
                return (.toolDamaged, "Tool marked damaged", "\(tool.name) was reported as damaged and needs repair.")
            case .lost:
                return (.toolReportedLost, "Tool reported missing", "\(tool.name) was reported as missing.")
            default:
                return (.systemAlert, "", "")
            }
        }()
        guard type != .systemAlert else { return }
        let notification = Notification(
            userId: recipientId,
            title: title,
            message: message,
            type: type,
            relatedId: tool.id.uuidString
        )
        _ = try? await NotificationService.shared.createNotification(notification)
    }

    private func updateProject() async {
        guard var updated = tool else { return }
        updated.projectId = pendingProject?.id
        updated.projectName = pendingProject?.name
        updated.projectLocation = pendingProject?.location
        do {
            let result = try await ToolService.shared.update(updated)
            tool = result
            pendingProject = nil
            onUpdate?()
        } catch {
            errorMessage = "Failed to update project: \(error.localizedDescription)"
        }
    }

    private func performDelete() async {
        guard let tool else { return }
        isDeleting = true
        do {
            try await ToolService.shared.delete(tool)
            onDelete?(tool.id)
            dismiss()
        } catch {
            errorMessage = "Failed to delete: \(error.localizedDescription)"
        }
        isDeleting = false
    }

    private func performArchive(reason: ToolArchiveReason) async {
        guard let tool else { return }
        isDeleting = true
        do {
            try await ToolService.shared.archive(tool, reason: reason)
            onDelete?(tool.id)
            dismiss()
        } catch {
            errorMessage = "Failed to archive: \(error.localizedDescription)"
        }
        isDeleting = false
    }

    private func performRestore() async {
        guard let tool else { return }
        isDeleting = true
        do {
            try await ToolService.shared.unarchive(tool)
            onDelete?(tool.id)
            dismiss()
        } catch {
            errorMessage = "Failed to restore: \(error.localizedDescription)"
        }
        isDeleting = false
    }

    private func duplicateTool(_ tool: Tool) async {
        do {
            _ = try await ToolService.shared.duplicate(tool)
            onUpdate?()
        } catch {
            errorMessage = "Failed to duplicate: \(error.localizedDescription)"
        }
    }
}

// MARK: - QR Code Image

struct QRCodeImageView: View {
    let qrCode: String
    var includeLogo: Bool = true

    var body: some View {
        if let img = QRCodeService.generateImage(for: qrCode, size: 200, includeLogo: includeLogo) {
            Image(uiImage: img).interpolation(.none).resizable().aspectRatio(contentMode: .fit)
        } else {
            RoundedRectangle(cornerRadius: 8).fill(Color(.systemGray4))
                .overlay(VStack {
                    Image(systemName: "qrcode").font(.system(size: 40)).foregroundColor(.secondary)
                    Text("QR Code").font(.caption).foregroundColor(.secondary)
                })
        }
    }
}

// MARK: - String Extension

private extension String {
    var nilIfEmpty: String? {
        let trimmed = trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}

// MARK: - Tool Detail Pager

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
    @State private var pendingProject: Project?
    @State private var errorMessage: String?
    @StateObject private var projectManager = ProjectManager.shared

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
                    .containerRelativeFrame([.horizontal, .vertical], count: 1, spacing: 0)
                    .id(tool.id)
                }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.viewAligned)
        .ignoresSafeArea(.keyboard)
        .scrollPosition(id: $scrollPosition)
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
            if projectManager.projects.isEmpty { await projectManager.loadProjects() }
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
            let activeProjects = projectManager.projects.filter(\.isActive)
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
        tool.projectLocation = pendingProject?.location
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
