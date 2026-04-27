import SwiftUI
import CoreImage.CIFilterBuiltins

struct SupplyDetailView: View {
    let supplyId: UUID
    var initialSupply: Supply? = nil
    var autoLoad: Bool = true
    var onDelete: ((UUID) -> Void)?
    var onUpdate: (() -> Void)?

    @Environment(\.dismiss) private var dismiss

    // MARK: - State

    @State private var supply: Supply?
    @State private var editedName = ""
    @State private var editedCategory = ""
    @State private var editedSerialNumber = ""
    @State private var editedPriceText = ""
    @State private var editedQuantityText = ""
    @State private var editedUnit = ""
    @State private var editedMaxQuantityText = ""
    @State private var editedUnitCountText = ""
    @State private var editedUnitCapacityText = ""

    @State private var logs: [SupplyLog] = []
    @State private var showAllHistory = false
    @State private var showConsumeSheet = false
    @State private var showRestockSheet = false
    @State private var consumeAmount = "1"
    @State private var consumeFromBoxIndex: Int? = nil
    @State private var restockAmount = ""
    @State private var consumeNotes = ""
    @State private var restockNotes = ""

    @State private var isLoading = true
    @State private var isSaving = false
    @State private var errorMessage: String?
    @State private var showDeleteConfirm = false
    @State private var isDeleting = false

    @State private var showingProjectPicker = false
    @State private var pendingProject: Obj?
    @State private var projects: [Obj] = []

    @State private var selectedImage: UIImage?
    @State private var remoteImage: UIImage?
    @State private var isLoadingRemoteImage = false
    @State private var isUploadingImage = false
    @State private var showingImageSource = false
    @State private var showingImagePicker = false
    @State private var imagePickerSourceType: UIImagePickerController.SourceType = .photoLibrary

    @State private var showQRViewer = false
    @State private var boxQRIndex: Int? = nil
    @State private var editedContainerUnit = "boxes"
    @State private var showCustomContainerSheet = false
    @State private var showCustomUnitSheet = false
    @State private var customContainerInput = ""
    @State private var customUnitInput = ""

    private static let containerTypes = ["boxes", "bundles", "pallets", "rolls", "bags", "crates"]
    private static let perContainerUnits = ["lbs", "kg", "pcs", "sheets", "rolls", "gallons", "liters", "bags", "tubes", "buckets", "bundles", "ft"]
    private static let commonUnits = [
        "pcs", "lbs", "kg", "boxes", "bundles", "rolls",
        "bags", "gallons", "liters", "tubes", "sheets",
        "ft", "blades", "cartridges", "buckets", "pairs"
    ]

    init(
        supplyId: UUID,
        initialSupply: Supply? = nil,
        autoLoad: Bool = true,
        onDelete: ((UUID) -> Void)? = nil,
        onUpdate: (() -> Void)? = nil
    ) {
        self.supplyId = supplyId
        self.initialSupply = initialSupply
        self.autoLoad = autoLoad
        self.onDelete = onDelete
        self.onUpdate = onUpdate

        _supply = State(initialValue: initialSupply)
        _editedName = State(initialValue: initialSupply?.name ?? "")
        _editedCategory = State(initialValue: initialSupply?.category ?? "")
        _editedSerialNumber = State(initialValue: initialSupply?.serialNumber ?? "")
        _editedPriceText = State(initialValue: initialSupply?.purchasePrice.map { String(format: "%.2f", $0) } ?? "")
        _editedQuantityText = State(initialValue: initialSupply.map { "\($0.quantity)" } ?? "")
        _editedUnit = State(initialValue: initialSupply?.unit ?? "")
        _editedMaxQuantityText = State(initialValue: initialSupply?.maxQuantity.map { "\($0)" } ?? "")
        _editedUnitCountText = State(initialValue: initialSupply?.unitCount.map { "\($0)" } ?? "")
        _editedUnitCapacityText = State(initialValue: initialSupply?.unitCapacity.map { "\($0)" } ?? "")
        _editedContainerUnit = State(initialValue: initialSupply?.containerUnit ?? "boxes")
        _isLoading = State(initialValue: initialSupply == nil)
    }

    var body: some View {
        Group {
            if isLoading {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let supply {
                detailForm(supply)
            } else {
                ContentUnavailableView(
                    "Supply Not Found",
                    systemImage: "shippingbox",
                    description: Text("This supply may have been deleted.")
                )
            }
        }
        .navigationTitle("Details")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                if hasChanges {
                    Button {
                        Task { await save() }
                    } label: {
                        Text(isSaving ? "Saving…" : "Save")
                    }
                    .disabled(isSaving || editedName.trimmed.isEmpty)
                    .fontWeight(.semibold)
                }
            }
            ToolbarItem(placement: .primaryAction) {
                if supply != nil {
                    Menu {
                        Button {
                            showQRViewer = true
                        } label: {
                            Label("QR Code", systemImage: "qrcode.viewfinder")
                        }
                        Button {
                            printSupplyQRCode()
                        } label: {
                            Label("Print QR Code", systemImage: "printer")
                        }
                        Button {
                            showAllHistory = true
                        } label: {
                            Label("History", systemImage: "clock")
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }
            }
        }
        .task {
            if let preloaded = initialSupply, supply == nil {
                supply = preloaded
                syncFields(from: preloaded)
                isLoading = false
            }
            if supply == nil {
                await loadSupply()
            }
            guard autoLoad else { return }
            await loadLogs()
            if projects.isEmpty {
                projects = (try? await Store.shared.projects()) ?? []
            }
        }
        .task(id: supply?.imageUrl) {
            await loadRemoteImageIfNeeded()
        }
        .onChange(of: selectedImage) { _, _ in
            guard let selectedImage else { return }
            Task { await uploadImage(selectedImage) }
        }
        .sheet(isPresented: $showConsumeSheet) {
            if let supply { consumeSheet(supply) }
        }
        .sheet(isPresented: $showRestockSheet) {
            if let supply { restockSheet(supply) }
        }
        .sheet(isPresented: $showAllHistory) {
            SupplyHistoryView(supplyId: supplyId, unit: supply?.unit)
        }
        .sheet(isPresented: $showQRViewer) {
            if let supply {
                supplyQRSheet(supply)
            }
        }
        .sheet(isPresented: Binding(
            get: { boxQRIndex != nil },
            set: { if !$0 { boxQRIndex = nil } }
        )) {
            if let supply, let idx = boxQRIndex {
                boxQRSheet(supply, boxIndex: idx)
            }
        }
        .sheet(isPresented: $showingImagePicker) {
            ProfileImagePicker(selectedImage: $selectedImage, sourceType: imagePickerSourceType)
        }
        .confirmationDialog("Supply Photo", isPresented: $showingImageSource) {
            Button("Camera") {
                imagePickerSourceType = .camera
                showingImagePicker = true
            }
            Button("Photo Library") {
                imagePickerSourceType = .photoLibrary
                showingImagePicker = true
            }
            if supply?.imageUrl != nil || selectedImage != nil {
                Button("Remove Photo", role: .destructive) {
                    Task { await removeImage() }
                }
            }
            Button("Cancel", role: .cancel) {}
        }
        .alert("Change Project", isPresented: $showingProjectPicker) {
            Button("Cancel", role: .cancel) { pendingProject = nil }
            Button("Confirm") { Task { await updateProject() } }
        } message: {
            Text(pendingProject != nil
                 ? "Assign this supply to \(pendingProject!.name)?"
                 : "Remove this supply from its current project?")
        }
        .confirmationDialog("Delete this supply?", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
            Button("Delete Supply", role: .destructive) {
                Task { await performDelete() }
            }
        } message: {
            Text("This will permanently remove the supply. This action cannot be undone.")
        }
        .alert("Error", isPresented: .constant(errorMessage != nil)) {
            Button("OK") { errorMessage = nil }
        } message: {
            if let msg = errorMessage { Text(msg) }
        }
    }

    // MARK: - Detail Form

    private func detailForm(_ supply: Supply) -> some View {
        Form {
            heroSection(supply)
            stockSection(supply)
            boxesSection(supply)
            if supply.hasCompartments {
                compartmentProgressSection(supply)
            }
            quickActionsSection(supply)
            detailsSection(supply)
            projectSection(supply)
            historySection
            deleteSection
        }
        .listStyle(.insetGrouped)
        .contentMargins(.bottom, 40, for: .scrollContent)
        .refreshable {
            await loadSupply()
            await loadLogs()
        }
    }

    // MARK: - Hero

    private func heroSection(_ supply: Supply) -> some View {
        Section {
            VStack(spacing: 14) {
                supplyAvatarButton(supply)

                TextField("Supply Name", text: $editedName)
                    .font(.title2)
                    .fontWeight(.bold)
                    .multilineTextAlignment(.center)
                    .textInputAutocapitalization(.words)

                HStack(spacing: 8) {
                    statusMenuPill(supply)

                    if let price = supply.purchasePrice, price > 0 {
                        Text(supply.formattedPrice)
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
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .listRowBackground(Color.clear)
        }
    }

    private func supplyAvatarButton(_ supply: Supply) -> some View {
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
                        supplyIconPlaceholder(supply)
                            .overlay(ProgressView().controlSize(.small))
                    } else {
                        supplyIconPlaceholder(supply)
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

    private func supplyIconPlaceholder(_ supply: Supply) -> some View {
        RoundedRectangle(cornerRadius: 22, style: .continuous)
            .fill(supply.itemStatus.color.opacity(0.1))
            .overlay {
                Image(systemName: supply.iconSystemName)
                    .font(.system(size: 32, weight: .medium))
                    .foregroundStyle(supply.itemStatus.color)
            }
    }

    private func statusMenuPill(_ supply: Supply) -> some View {
        Menu {
            ForEach(ItemStatus.supplyRelevant, id: \.self) { status in
                Button {
                    Task { await updateStatus(status) }
                } label: {
                    Label(status.displayName, systemImage: status.icon)
                    if self.supply?.itemStatus == status {
                        Image(systemName: "checkmark")
                    }
                }
            }
        } label: {
            HStack(spacing: 6) {
                Circle()
                    .fill(supply.itemStatus.color)
                    .frame(width: 7, height: 7)
                Text(supply.itemStatus.displayName)
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundStyle(supply.itemStatus.color)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(Capsule().fill(supply.itemStatus.color.opacity(0.12)))
        }
    }

    // MARK: - Stock

    private func stockSection(_ supply: Supply) -> some View {
        Section {
            HStack(alignment: .firstTextBaseline) {
                if let comp = supply.compartmentProgress {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(comp.compactDisplay)
                            .font(.system(size: 28, weight: .bold, design: .rounded))
                            .foregroundStyle(supply.quantity > 0 ? Color.primary : Color.orange)
                        Text("\(supply.quantity) remaining")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                } else {
                    Text("\(supply.quantity)")
                        .font(.system(size: 44, weight: .bold, design: .rounded))
                        .foregroundStyle(supply.quantity > 0 ? Color.primary : Color.orange)
                        .contentTransition(.numericText())

                    Text(supply.unit ?? "units")
                        .font(.title3.weight(.medium))
                        .foregroundStyle(.secondary)
                }

                Spacer()

                if supply.showsProgressBar, let frac = supply.progressFraction {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("\(Int(frac * 100))%")
                            .font(.system(size: 24, weight: .semibold, design: .rounded))
                            .foregroundStyle(stockColor(frac))
                        Text("capacity")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .padding(.vertical, 4)

            if supply.showsProgressBar, let frac = supply.progressFraction {
                ProgressView(value: frac)
                    .tint(stockColor(frac))
                    .scaleEffect(x: 1, y: 2, anchor: .center)
            }

            HStack(spacing: 0) {
                Button {
                    consumeAmount = "1"
                    consumeNotes = ""
                    showConsumeSheet = true
                } label: {
                    VStack(spacing: 6) {
                        Image(systemName: "minus.circle.fill")
                            .font(.system(size: 22, weight: .medium))
                            .frame(height: 32)
                        Text("Use")
                            .font(.caption)
                            .fontWeight(.medium)
                    }
                    .frame(maxWidth: .infinity, minHeight: 54)
                    .foregroundStyle(supply.quantity > 0 ? Color.orange : Color(.quaternaryLabel))
                    .contentShape(Rectangle())
                }
                .disabled(supply.quantity <= 0)

                Divider().frame(height: 44)

                Button {
                    if let max = supply.maxQuantity, max > supply.quantity {
                        restockAmount = "\(max - supply.quantity)"
                    } else {
                        restockAmount = ""
                    }
                    restockNotes = ""
                    showRestockSheet = true
                } label: {
                    VStack(spacing: 6) {
                        Image(systemName: "plus.circle.fill")
                            .font(.system(size: 22, weight: .medium))
                            .frame(height: 32)
                        Text("Restock")
                            .font(.caption)
                            .fontWeight(.medium)
                    }
                    .frame(maxWidth: .infinity, minHeight: 54)
                    .foregroundStyle(.green)
                    .contentShape(Rectangle())
                }
            }
            .buttonStyle(.plain)
            .padding(.vertical, 4)
        } header: {
            Text("Stock")
                .font(.subheadline)
                .fontWeight(.medium)
                .foregroundStyle(.secondary)
                .textCase(nil)
        }
    }

    private func stockColor(_ fraction: Double) -> Color {
        if fraction > 0.5 { return .green }
        if fraction > 0.2 { return .orange }
        return .red
    }

    // MARK: - Boxes Setup

    private func boxesSection(_ supply: Supply) -> some View {
        let containerLabel = editedContainerUnit
        let perUnitLabel = editedUnit.isEmpty ? "lbs" : editedUnit
        return Section {
            HStack(spacing: 0) {
                VStack(spacing: 8) {
                    TextField("0", text: $editedUnitCountText)
                        .keyboardType(.numberPad)
                        .font(.system(size: 32, weight: .semibold, design: .rounded))
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                    containerTypeMenu(label: containerLabel)
                }
                .frame(maxWidth: .infinity)

                Rectangle()
                    .fill(Color(.separator))
                    .frame(width: 1)
                    .padding(.vertical, 8)

                VStack(spacing: 8) {
                    TextField("0", text: $editedUnitCapacityText)
                        .keyboardType(.numberPad)
                        .font(.system(size: 32, weight: .semibold, design: .rounded))
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                    VStack(spacing: 2) {
                        perContainerUnitMenu(label: perUnitLabel)
                        Text("each")
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                    }
                }
                .frame(maxWidth: .infinity)
            }
            .padding(.vertical, 16)
            .padding(.horizontal, 8)
        } header: {
            HStack(spacing: 0) {
                Text("Count")
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text("Amount")
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .font(.subheadline)
            .fontWeight(.medium)
            .foregroundStyle(.secondary)
            .textCase(nil)
        } footer: {
            Text(supply.hasCompartments
                ? "Tap a \(containerLabel) to use from it. Tap QR to view per-container code."
                : "e.g. 3 \(containerLabel) × 25 \(perUnitLabel) each = 75 \(perUnitLabel) total. Save to enable.")
                .font(.footnote)
        }
        .sheet(isPresented: $showCustomContainerSheet) {
            customContainerSheet
        }
        .sheet(isPresented: $showCustomUnitSheet) {
            customUnitSheet
        }
    }

    private func containerTypeMenu(label: String) -> some View {
        Menu {
            ForEach(Self.containerTypes, id: \.self) { type in
                Button {
                    editedContainerUnit = type
                } label: {
                    HStack {
                        Text(type.capitalized)
                        if editedContainerUnit == type { Image(systemName: "checkmark") }
                    }
                }
            }
            Divider()
            Button {
                customContainerInput = editedContainerUnit
                showCustomContainerSheet = true
            } label: {
                HStack {
                    Text("Custom…")
                    if !Self.containerTypes.contains(editedContainerUnit) { Image(systemName: "checkmark") }
                }
            }
        } label: {
            HStack(spacing: 4) {
                Text(label.capitalized)
                    .font(.subheadline)
                Image(systemName: "chevron.down")
                    .font(.caption2)
            }
            .foregroundStyle(.secondary)
        }
        .buttonStyle(.plain)
    }

    private func perContainerUnitMenu(label: String) -> some View {
        Menu {
            ForEach(Self.perContainerUnits, id: \.self) { u in
                Button {
                    editedUnit = u
                } label: {
                    HStack {
                        Text(u)
                        if editedUnit == u { Image(systemName: "checkmark") }
                    }
                }
            }
            Divider()
            Button {
                customUnitInput = editedUnit
                showCustomUnitSheet = true
            } label: {
                HStack {
                    Text("Custom…")
                    if !Self.perContainerUnits.contains(editedUnit) && !editedUnit.isEmpty { Image(systemName: "checkmark") }
                }
            }
        } label: {
            HStack(spacing: 4) {
                Text(label)
                    .font(.subheadline)
                Image(systemName: "chevron.down")
                    .font(.caption2)
            }
            .foregroundStyle(.secondary)
        }
        .buttonStyle(.plain)
    }

    private var customContainerSheet: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Container type", text: $customContainerInput)
                        .textInputAutocapitalization(.words)
                        .autocorrectionDisabled()
                } footer: {
                    Text("e.g. drums, cartons, cases")
                }
            }
            .navigationTitle("Custom Container")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { showCustomContainerSheet = false }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        let trimmed = customContainerInput.trimmingCharacters(in: .whitespacesAndNewlines)
                        if !trimmed.isEmpty {
                            editedContainerUnit = trimmed.lowercased()
                        }
                        showCustomContainerSheet = false
                    }
                }
            }
        }
    }

    private var customUnitSheet: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Unit", text: $customUnitInput)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                } footer: {
                    Text("e.g. oz, sq ft, linear ft")
                }
            }
            .navigationTitle("Custom Unit")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { showCustomUnitSheet = false }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        let trimmed = customUnitInput.trimmingCharacters(in: .whitespacesAndNewlines)
                        if !trimmed.isEmpty {
                            editedUnit = trimmed.lowercased()
                        }
                        showCustomUnitSheet = false
                    }
                }
            }
        }
    }

    // MARK: - Compartment Progress List

    private func compartmentProgressSection(_ supply: Supply) -> some View {
        let rows = compartmentRows(supply: supply)
        let uq = supply.resolvedUnitQuantities ?? []
        _ = supply.unitQrCodes ?? []
        return Section {
            if let prog = supply.compartmentProgress {
                Text(prog.compactDisplay)
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundStyle(.secondary)
            }
            ForEach(rows, id: \.index) { row in
                let boxIdx = row.index - 1
                let hasQty = boxIdx < uq.count && uq[boxIdx] > 0
                HStack(spacing: 12) {
                    Button {
                        guard hasQty else { return }
                        consumeFromBoxIndex = boxIdx
                        consumeAmount = "1"
                        consumeNotes = ""
                        showConsumeSheet = true
                    } label: {
                        HStack(spacing: 12) {
                            Text(row.label)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .frame(width: 72, alignment: .leading)
                            ProgressView(value: row.fillFraction)
                                .tint(row.fillFraction > 0.2 ? .blue : .orange)
                                .scaleEffect(x: 1, y: 1.4, anchor: .center)
                        }
                    }
                    .disabled(!hasQty)
                    .buttonStyle(.plain)
                    Spacer(minLength: 8)
                    Button {
                        boxQRIndex = boxIdx
                    } label: {
                        Image(systemName: "qrcode")
                            .font(.subheadline)
                            .foregroundStyle(.blue)
                    }
                    .buttonStyle(.plain)
                }
            }
        } header: {
            Text((supply.containerUnit ?? "boxes").capitalized)
                .font(.subheadline)
                .fontWeight(.medium)
                .foregroundStyle(.secondary)
                .textCase(nil)
        }
    }

    private struct CompartmentRow {
        let index: Int
        let label: String
        let fillFraction: Double
    }

    private func compartmentRows(supply: Supply) -> [CompartmentRow] {
        guard let uq = supply.resolvedUnitQuantities, let cap = supply.unitCapacity, cap > 0 else { return [] }
        let container = supply.containerUnit ?? "boxes"
        return uq.enumerated().map { i, q in
            let fill = Double(q) / Double(cap)
            return CompartmentRow(index: i + 1, label: "\(ordinal(i + 1)) \(singularize(container))", fillFraction: fill)
        }
    }

    private func syncQrCodesCount(_ codes: [String]?, toCount count: Int) -> [String]? {
        guard count > 0 else { return nil }
        var arr = codes ?? []
        while arr.count > count { arr.removeLast() }
        while arr.count < count { arr.append("") }
        return arr.allSatisfy { $0.isEmpty } ? nil : arr
    }

    private func singularize(_ word: String) -> String {
        let s = word.lowercased()
        if s == "boxes" { return "box" }
        if s == "bundles" { return "bundle" }
        if s == "pallets" { return "pallet" }
        if s == "rolls" { return "roll" }
        if s == "bags" { return "bag" }
        if s == "crates" { return "crate" }
        if s.hasSuffix("s") { return String(s.dropLast()) }
        return s
    }

    private func ordinal(_ n: Int) -> String {
        let s = "\(n)"
        guard s.count >= 1 else { return "\(n)th" }
        let lastTwo = s.count >= 2 ? String(s.suffix(2)) : ""
        if lastTwo == "11" || lastTwo == "12" || lastTwo == "13" { return "\(n)th" }
        switch s.suffix(1) {
        case "1": return "\(n)st"
        case "2": return "\(n)nd"
        case "3": return "\(n)rd"
        default: return "\(n)th"
        }
    }

    // MARK: - Quick Actions

    private func quickActionsSection(_ supply: Supply) -> some View {
        Section {
            HStack(spacing: 0) {
                actionButton(icon: "qrcode.viewfinder", label: "QR Code") {
                    showQRViewer = true
                }
                Divider().frame(height: 44)
                actionButton(icon: "printer", label: "Print") {
                    printSupplyQRCode()
                }
            }
            .padding(.vertical, 8)
        }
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

    // MARK: - Details

    private func detailsSection(_ supply: Supply) -> some View {
        Section {
            detailRow(icon: "tag.fill", label: "Category", text: $editedCategory)
                .textInputAutocapitalization(.words)

            if !supply.hasCompartments { unitDetailRow }

            detailRow(icon: "dollarsign", label: "Unit Price", text: $editedPriceText)
                .keyboardType(.decimalPad)

            detailRow(icon: "barcode", label: "Lot / Batch Number", text: $editedSerialNumber)
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()

            if !supply.hasCompartments {
                detailRow(icon: "number", label: "Total Remaining", text: $editedQuantityText)
                    .keyboardType(.numberPad)
                detailRow(icon: "chart.bar", label: "Max Capacity", text: $editedMaxQuantityText)
                    .keyboardType(.numberPad)
            }
        } header: {
            Text("Details")
                .font(.subheadline)
                .fontWeight(.medium)
                .foregroundStyle(.secondary)
                .textCase(nil)
        }
    }

    private func detailRow(icon: String, label: String, text: Binding<String>) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(.secondary)
                .frame(width: 22, alignment: .center)

            Text(label)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .frame(width: 110, alignment: .leading)

            TextField(label, text: text)
                .textFieldStyle(.plain)
                .font(.subheadline)
                .multilineTextAlignment(.trailing)
        }
        .padding(.vertical, 4)
    }

    private var unitDetailRow: some View {
        HStack(spacing: 14) {
            Image(systemName: "ruler")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(.secondary)
                .frame(width: 22, alignment: .center)

            Text("Unit")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .frame(width: 110, alignment: .leading)

            TextField("Unit", text: $editedUnit)
                .textFieldStyle(.plain)
                .font(.subheadline)
                .multilineTextAlignment(.trailing)
                .textInputAutocapitalization(.never)

            Menu {
                ForEach(Self.commonUnits, id: \.self) { unit in
                    Button {
                        editedUnit = unit
                    } label: {
                        HStack {
                            Text(unit)
                            if editedUnit == unit {
                                Image(systemName: "checkmark")
                            }
                        }
                    }
                }
            } label: {
                Image(systemName: "list.bullet")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(.secondary)
                    .padding(6)
                    .background(Circle().fill(Color(.tertiarySystemFill)))
            }
        }
        .padding(.vertical, 4)
    }

    // MARK: - Project

    private func projectSection(_ supply: Supply) -> some View {
        Section {
            Menu {
                Button {
                    pendingProject = nil
                    showingProjectPicker = true
                } label: {
                    HStack {
                        Text("No Project")
                        if supply.projectName == nil { Image(systemName: "checkmark") }
                    }
                }

                let activeProjects = projects.filter(\.isProjectActive)
                if !activeProjects.isEmpty {
                    Divider()
                    ForEach(activeProjects) { project in
                        Button {
                            pendingProject = project
                            showingProjectPicker = true
                        } label: {
                            HStack {
                                Text(project.name)
                                if supply.projectName == project.name {
                                    Image(systemName: "checkmark")
                                }
                            }
                        }
                    }
                }
            } label: {
                HStack {
                    Label("Project", systemImage: "building.2")
                        .foregroundStyle(.primary)
                    Spacer()
                    Text(supply.projectName ?? "None")
                        .foregroundStyle(.secondary)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
            }
        } header: {
            Text("Project")
                .font(.subheadline)
                .fontWeight(.medium)
                .foregroundStyle(.secondary)
                .textCase(nil)
        }
    }

    // MARK: - History

    private var historySection: some View {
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
                    supplyLogRow(log)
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

    private func supplyLogRow(_ log: SupplyLog) -> some View {
        HStack(spacing: 12) {
            Image(systemName: log.supplyAction.icon)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(supplyLogColor(log.supplyAction))
                .frame(width: 28, height: 28)
                .background(supplyLogColor(log.supplyAction).opacity(0.12), in: RoundedRectangle(cornerRadius: 7, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(log.actionDescription)
                    .font(.subheadline)
                    .fontWeight(.medium)
                HStack(spacing: 4) {
                    Text(log.formattedTimestamp)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    if let notes = log.notes, !notes.isEmpty {
                        Text("·")
                            .font(.caption)
                            .foregroundStyle(.quaternary)
                        Text(notes)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 2)
    }

    private func supplyLogColor(_ action: SupplyAction) -> Color {
        switch action {
        case .restock: return .green
        case .consume: return .orange
        case .created: return .blue
        case .updated, .adjust: return .gray
        case .deleted: return .red
        }
    }

    // MARK: - Delete

    private var deleteSection: some View {
        Section {
            Button(role: .destructive) {
                showDeleteConfirm = true
            } label: {
                HStack {
                    Spacer()
                    if isDeleting {
                        ProgressView().tint(.red)
                    } else {
                        Label("Delete Supply", systemImage: "trash")
                    }
                    Spacer()
                }
                .font(.subheadline)
            }
            .disabled(isDeleting || !PermissionEngine.shared.can(.inventoryDelete))
        }
        .listRowBackground(Color(.systemRed).opacity(0.08))
    }

    // MARK: - Consume / Restock Sheets

    private func consumeSheet(_ supply: Supply) -> some View {
        let uq = supply.resolvedUnitQuantities ?? []
        let boxOptions = uq.enumerated().filter { $0.element > 0 }.map { ($0.offset, $0.element) }
        let showBoxPicker = boxOptions.count > 1
        let unitLabel = supply.unit ?? "units"
        return NavigationStack {
            List {
                Section {
                    HStack(spacing: 0) {
                        Text("Taking")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Spacer(minLength: 16)
                        consumeQuantityStepper(supply: supply, unitLabel: unitLabel)
                    }
                    .frame(maxWidth: .infinity)
                    .listRowBackground(Color(.secondarySystemGroupedBackground))

                    if showBoxPicker {
                        HStack(spacing: 0) {
                            Text("From")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            Spacer(minLength: 16)
                            Picker("", selection: Binding(
                                get: {
                                    let idx = consumeFromBoxIndex ?? boxOptions.first!.0
                                    return boxOptions.contains(where: { $0.0 == idx }) ? idx : boxOptions.first!.0
                                },
                                set: { consumeFromBoxIndex = $0 }
                            )) {
                                ForEach(boxOptions, id: \.0) { idx, qty in
                                    Text("\(ordinal(idx + 1)) \(singularize(supply.containerUnit ?? "boxes"))")
                                        .tag(idx)
                                }
                            }
                            .pickerStyle(.menu)
                            .labelsHidden()
                        }
                        .frame(maxWidth: .infinity)
                        .listRowBackground(Color(.secondarySystemGroupedBackground))
                    }

                    HStack(alignment: .top, spacing: 0) {
                        Text("Note")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Spacer(minLength: 16)
                        TextField("Optional", text: $consumeNotes, axis: .vertical)
                            .font(.subheadline)
                            .lineLimit(2...4)
                            .textFieldStyle(.plain)
                            .multilineTextAlignment(.trailing)
                    }
                    .frame(maxWidth: .infinity)
                    .listRowBackground(Color(.secondarySystemGroupedBackground))
                } header: {
                    HStack(spacing: 12) {
                        SupplyAvatarView(supply: supply, size: 40)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(supply.name)
                                .font(.headline)
                                .fontWeight(.semibold)
                            Text("\(supply.quantityDisplay) available")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                    }
                    .padding(.vertical, 4)
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(Color(.systemGroupedBackground))
            .safeAreaInset(edge: .bottom) {
                consumeSubmitBar(supply)
            }
            .navigationTitle("Use Supply")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { showConsumeSheet = false }
                }
            }
            .onAppear {
                let valid = consumeFromBoxIndex.map { idx in boxOptions.contains { $0.0 == idx } } ?? false
                if !valid { consumeFromBoxIndex = boxOptions.first?.0 }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private func consumeSubmitBar(_ supply: Supply) -> some View {
        VStack(spacing: 0) {
            Divider()
            Button {
                Task { await performConsume(supply) }
            } label: {
                Text("Use Supply")
                    .font(.body.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
            }
            .buttonStyle(.borderedProminent)
            .tint(.orange)
            .disabled(!consumeSheetIsValid(supply))
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 8)
        }
        .background(.ultraThinMaterial)
    }

    private func consumeQuantityStepper(supply: Supply, unitLabel: String) -> some View {
        let maxAmount: Int = {
            if let uq = supply.resolvedUnitQuantities, let idx = consumeFromBoxIndex, idx >= 0, idx < uq.count {
                return uq[idx]
            }
            return supply.quantity
        }()
        let current = Int(consumeAmount) ?? 0
        return HStack(spacing: 20) {
            Button {
                let next = max(0, current - 1)
                consumeAmount = "\(next)"
            } label: {
                Image(systemName: "minus.circle.fill")
                    .font(.system(size: 40))
                    .foregroundStyle(current > 0 ? .orange : Color(.quaternaryLabel))
            }
            .buttonStyle(.plain)
            .disabled(current <= 0)

            TextField("0", text: $consumeAmount)
                .font(.system(size: 36, weight: .bold, design: .rounded))
                .keyboardType(.numberPad)
                .multilineTextAlignment(.center)
                .frame(width: 80)

            Button {
                let next = min(maxAmount, current + 1)
                consumeAmount = "\(next)"
            } label: {
                Image(systemName: "plus.circle.fill")
                    .font(.system(size: 40))
                    .foregroundStyle(current < maxAmount ? .orange : Color(.quaternaryLabel))
            }
            .buttonStyle(.plain)
            .disabled(current >= maxAmount)

            Text(unitLabel)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .frame(width: 48, alignment: .leading)
        }
    }

    private func consumeSheetIsValid(_ supply: Supply) -> Bool {
        let amt = Int(consumeAmount) ?? 0
        guard amt > 0 else { return false }
        if let uq = supply.resolvedUnitQuantities, let idx = consumeFromBoxIndex, idx >= 0, idx < uq.count {
            return amt <= uq[idx]
        }
        return amt <= supply.quantity
    }

    private func restockSheet(_ supply: Supply) -> some View {
        let amountToFull = supply.maxQuantity.flatMap { max in
            let diff = max - supply.quantity
            return diff > 0 ? diff : nil
        }
        let cap = supply.unitCapacity ?? 0
        let canAddBox = supply.hasCompartments && cap > 0
        return NavigationStack {
            VStack(spacing: 24) {
                Spacer()

                VStack(spacing: 8) {
                    Text("Restock")
                        .font(.headline)
                    Text("Current: \(supply.quantityDisplay)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                if let toFull = amountToFull {
                    Button {
                        Task { await performRestock(supply, amount: toFull) }
                    } label: {
                        Label("Restock to full (+\(toFull))", systemImage: "arrow.up.circle.fill")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.green)
                }

                if canAddBox {
                    Button {
                        Task { await performAddBox(supply, capacity: cap) }
                    } label: {
                        Label("Add new \(singularize(supply.containerUnit ?? "boxes")) (+\(cap) \(supply.unit ?? ""))", systemImage: "plus.circle.fill")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                    }
                    .buttonStyle(.bordered)
                    .tint(.green)
                }

                TextField("0", text: $restockAmount)
                    .font(.system(size: 56, weight: .bold, design: .rounded))
                    .multilineTextAlignment(.center)
                    .keyboardType(.numberPad)
                    .frame(maxWidth: 200)

                TextField("Notes (optional)", text: $restockNotes)
                    .textFieldStyle(.roundedBorder)
                    .padding(.horizontal, 32)

                Spacer()

                Button {
                    Task { await performRestock(supply) }
                } label: {
                    Text("Confirm")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                }
                .buttonStyle(.borderedProminent)
                .tint(.green)
                .disabled((Int(restockAmount) ?? 0) <= 0)
                .padding(.horizontal, 24)
                .padding(.bottom, 8)
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { showRestockSheet = false }
                }
            }
        }
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
    }

    // MARK: - QR Sheet

    private func boxQRSheet(_ supply: Supply, boxIndex: Int) -> some View {
        let qrString = supply.qrCode(forBoxIndex: boxIndex)
        return NavigationStack {
            VStack(spacing: 24) {
                Spacer()
                if let img = QRCodeService.generateImage(for: qrString, size: 200, includeLogo: true) {
                    Image(uiImage: img)
                        .interpolation(.none)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 200, height: 200)
                } else {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(Color(.systemGray5))
                        .frame(width: 200, height: 200)
                        .overlay { Image(systemName: "qrcode").font(.system(size: 48)).foregroundStyle(.secondary) }
                }
                VStack(spacing: 4) {
                    Text("\(supply.name) · \(ordinal(boxIndex + 1)) \(singularize(supply.containerUnit ?? "boxes"))")
                        .font(.headline)
                    Text(qrString)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .monospaced()
                }
                Spacer()
            }
            .navigationTitle("\(singularize(supply.containerUnit ?? "boxes").capitalized) QR")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { boxQRIndex = nil }
                }
            }
        }
    }

    private func supplyQRSheet(_ supply: Supply) -> some View {
        NavigationStack {
            VStack(spacing: 24) {
                Spacer()

                let qrString = supply.qrCode ?? "SPLY-\(supply.id.uuidString.prefix(8))"
                if let img = QRCodeService.generateImage(for: qrString, size: 200, includeLogo: true) {
                    Image(uiImage: img)
                        .interpolation(.none)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 200, height: 200)
                } else {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(Color(.systemGray5))
                        .frame(width: 200, height: 200)
                        .overlay {
                            Image(systemName: "qrcode")
                                .font(.system(size: 48))
                                .foregroundStyle(.secondary)
                        }
                }

                VStack(spacing: 4) {
                    Text(supply.name)
                        .font(.headline)
                    Text(supply.qrCode ?? "")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .monospaced()
                }

                Spacer()
            }
            .navigationTitle("QR Code")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { showQRViewer = false }
                }
                ToolbarItem(placement: .bottomBar) {
                    Button {
                        printSupplyQRCode()
                    } label: {
                        Label("Print", systemImage: "printer")
                    }
                }
            }
        }
    }

    // MARK: - Change Detection

    private var hasChanges: Bool {
        guard let supply else { return false }

        if editedName.trimmed != supply.name { return true }
        if editedCategory.trimmed != (supply.category ?? "") { return true }
        if editedSerialNumber.trimmed != (supply.serialNumber ?? "") { return true }
        if editedUnit.trimmed != (supply.unit ?? "") { return true }
        if editedQuantityText.trimmed != "\(supply.quantity)" { return true }
        if editedMaxQuantityText.trimmed != (supply.maxQuantity.map { "\($0)" } ?? "") { return true }
        if editedUnitCountText.trimmed != (supply.unitCount.map { "\($0)" } ?? "") { return true }
        if editedUnitCapacityText.trimmed != (supply.unitCapacity.map { "\($0)" } ?? "") { return true }
        if editedContainerUnit != (supply.containerUnit ?? "boxes") { return true }

        let currentPrice = supply.purchasePrice.map { String(format: "%.2f", $0) } ?? ""
        if editedPriceText.trimmed != currentPrice { return true }

        return false
    }

    // MARK: - Data

    private func loadSupply() async {
        isLoading = supply == nil
        do {
            if let fetched = try await SupplyService.shared.fetch(byId: supplyId) {
                supply = fetched
                syncFields(from: fetched)
            }
        } catch {
            errorMessage = "Failed to load supply: \(error.localizedDescription)"
        }
        isLoading = false
    }

    private func syncFields(from supply: Supply) {
        editedName = supply.name
        editedCategory = supply.category ?? ""
        editedSerialNumber = supply.serialNumber ?? ""
        editedPriceText = supply.purchasePrice.map { String(format: "%.2f", $0) } ?? ""
        editedQuantityText = "\(supply.quantity)"
        editedMaxQuantityText = supply.maxQuantity.map { "\($0)" } ?? ""
        editedUnitCountText = supply.unitCount.map { "\($0)" } ?? ""
        editedUnitCapacityText = supply.unitCapacity.map { "\($0)" } ?? ""
        editedContainerUnit = supply.containerUnit ?? "boxes"
        editedUnit = supply.unit ?? ""
    }

    private func loadLogs() async {
        logs = (try? await SupplyService.shared.fetchLogs(forSupply: supplyId)) ?? []
    }

    private func save() async {
        guard var updated = supply else { return }
        isSaving = true
        defer { isSaving = false }

        let name = editedName.trimmed
        guard !name.isEmpty else {
            errorMessage = "Name cannot be empty"
            return
        }

        updated.name = name
        updated.category = editedCategory.trimmedIfNotEmpty
        updated.serialNumber = editedSerialNumber.trimmedIfNotEmpty
        updated.unit = editedUnit.trimmedIfNotEmpty
        updated.quantity = Int(editedQuantityText.trimmed) ?? 0
        let editedMax = editedMaxQuantityText.trimmed.isEmpty ? nil : Int(editedMaxQuantityText.trimmed)
        updated.maxQuantity = editedMax
        let editedUnitCount = editedUnitCountText.trimmed.isEmpty ? nil : Int(editedUnitCountText.trimmed)
        let editedUnitCap = editedUnitCapacityText.trimmed.isEmpty ? nil : Int(editedUnitCapacityText.trimmed)
        updated.unitCount = editedUnitCount
        updated.unitCapacity = editedUnitCap
        updated.containerUnit = editedContainerUnit.trimmed.isEmpty ? "boxes" : editedContainerUnit
        // Sync maxQuantity and unitQuantities when compartments are set
        if let uc = editedUnitCount, let cap = editedUnitCap, uc > 0, cap > 0 {
            updated.maxQuantity = uc * cap
            let currentUq = updated.unitQuantities
            let currentCount = currentUq?.count ?? 0
            if currentUq == nil || currentCount != uc {
                if uc < currentCount {
                    let toRemove = currentUq!.suffix(currentCount - uc)
                    let removedQty = toRemove.reduce(0, +)
                    if removedQty > 0 {
                        errorMessage = "Empty \(editedContainerUnit) before removing. \(removedQty) \(updated.unit ?? "") left."
                        return
                    }
                }
                var newUq: [Int] = []
                var remaining = updated.quantity
                for _ in 0..<uc {
                    let inThis = min(remaining, cap)
                    newUq.append(inThis)
                    remaining -= inThis
                }
                updated.unitQuantities = newUq
                updated.quantity = newUq.reduce(0, +)
                updated.unitQrCodes = syncQrCodesCount(updated.unitQrCodes, toCount: uc)
            } else {
                updated.quantity = currentUq!.reduce(0, +)
            }
        } else {
            updated.unitQuantities = nil
            updated.unitQrCodes = nil
        }
        if let max = updated.maxQuantity, updated.quantity > max {
            updated.maxQuantity = updated.quantity
        }

        let priceText = editedPriceText.trimmed
        if priceText.isEmpty {
            updated.purchasePrice = nil
        } else if let price = Double(priceText.replacingOccurrences(of: ",", with: ".")) {
            updated.purchasePrice = price
        } else {
            errorMessage = "Invalid price format"
            return
        }

        do {
            let result = try await SupplyService.shared.update(updated)
            supply = result
            syncFields(from: result)
            onUpdate?()
        } catch {
            errorMessage = "Failed to save: \(error.localizedDescription)"
        }
    }

    private func updateStatus(_ newStatus: ItemStatus) async {
        guard var updated = supply else { return }
        updated.itemStatus = newStatus
        do {
            let result = try await SupplyService.shared.update(updated)
            supply = result
            onUpdate?()
        } catch {
            errorMessage = "Failed to update status: \(error.localizedDescription)"
        }
    }

    private func performConsume(_ supply: Supply) async {
        guard let amount = Int(consumeAmount), amount > 0 else { return }
        if let uq = supply.resolvedUnitQuantities, let idx = consumeFromBoxIndex, idx < uq.count {
            guard amount <= uq[idx] else { return }
        } else {
            guard amount <= supply.quantity else { return }
        }
        showConsumeSheet = false
        do {
            let updated = try await SupplyService.shared.consume(
                supply,
                amount: amount,
                fromContainerIndex: supply.unitQuantities != nil ? consumeFromBoxIndex : nil,
                notes: consumeNotes.trimmedIfNotEmpty
            )
            self.supply = updated
            syncFields(from: updated)
            await loadLogs()
            onUpdate?()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func performRestock(_ supply: Supply, amount: Int? = nil) async {
        let amt = amount ?? Int(restockAmount) ?? 0
        guard amt > 0 else { return }
        showRestockSheet = false
        do {
            let updated = try await SupplyService.shared.restock(supply, amount: amt, notes: restockNotes.trimmedIfNotEmpty)
            self.supply = updated
            syncFields(from: updated)
            await loadLogs()
            onUpdate?()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func performAddBox(_ supply: Supply, capacity: Int) async {
        showRestockSheet = false
        do {
            let updated = try await SupplyService.shared.addBox(supply, capacity: capacity)
            self.supply = updated
            syncFields(from: updated)
            await loadLogs()
            onUpdate?()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func updateProject() async {
        guard var updated = supply else { return }
        updated.projectId = pendingProject?.id
        updated.projectName = pendingProject?.name
        updated.projectLocation = pendingProject?.meta.string("location")
        do {
            let result = try await SupplyService.shared.update(updated)
            supply = result
            pendingProject = nil
            onUpdate?()
        } catch {
            errorMessage = "Failed to update project: \(error.localizedDescription)"
        }
    }

    private func performDelete() async {
        guard let supply else { return }
        isDeleting = true
        do {
            try await SupplyService.shared.delete(supply)
            onDelete?(supply.id)
            dismiss()
        } catch {
            errorMessage = "Failed to delete: \(error.localizedDescription)"
        }
        isDeleting = false
    }

    // MARK: - Image

    @MainActor
    private func loadRemoteImageIfNeeded() async {
        guard selectedImage == nil else { return }
        guard let urlString = supply?.imageUrl?.trimmingCharacters(in: .whitespacesAndNewlines),
              !urlString.isEmpty else {
            isLoadingRemoteImage = false
            remoteImage = nil
            return
        }

        remoteImage = nil
        isLoadingRemoteImage = true
        defer { isLoadingRemoteImage = false }

        let img = await SupplyService.shared.loadSupplyImage(from: urlString)
        guard let img else { return }
        remoteImage = img
    }

    private func uploadImage(_ image: UIImage) async {
        isUploadingImage = true
        defer { isUploadingImage = false }
        do {
            let url = try await SupplyService.shared.uploadSupplyImage(image, for: supplyId)
            supply?.imageUrl = url + "?t=\(Int(Date().timeIntervalSince1970))"
            remoteImage = image
            onUpdate?()
        } catch {
            errorMessage = "Failed to upload image: \(error.localizedDescription)"
            selectedImage = nil
        }
    }

    private func removeImage() async {
        isUploadingImage = true
        defer { isUploadingImage = false }
        do {
            try await SupplyService.shared.deleteSupplyImage(for: supplyId)
            selectedImage = nil
            remoteImage = nil
            supply?.imageUrl = nil
            onUpdate?()
        } catch {
            errorMessage = "Failed to remove image: \(error.localizedDescription)"
        }
    }

    // MARK: - Print

    private func printSupplyQRCode() {
        guard let supply else { return }
        let qrString = supply.qrCode ?? "SPLY-\(supply.id.uuidString.prefix(8))"
        guard let data = qrString.data(using: .ascii),
              let filter = CIFilter(name: "CIQRCodeGenerator") else { return }
        filter.setValue(data, forKey: "inputMessage")
        guard let output = filter.outputImage?.transformed(by: CGAffineTransform(scaleX: 10, y: 10)),
              let cgImage = CIContext().createCGImage(output, from: output.extent) else { return }

        let printInfo = UIPrintInfo(dictionary: nil)
        printInfo.jobName = "QR Code – \(supply.name)"
        printInfo.outputType = .photo

        let controller = UIPrintInteractionController.shared
        controller.printInfo = printInfo
        controller.printingItem = UIImage(cgImage: cgImage)
        controller.present(animated: true)
    }
}
