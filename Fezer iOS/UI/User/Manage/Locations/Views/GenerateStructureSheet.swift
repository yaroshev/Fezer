import SwiftUI

struct GenerateStructureSheet: View {
    @ObservedObject var viewModel: LocationViewModel
    let parentId: UUID?
    @Environment(\.dismiss) private var dismiss

    @State private var parentType: LocationType = .level
    @State private var parentPrefix = "Floor"
    @State private var parentCount = 10
    @State private var parentStart = 1

    @State private var addChildren = true
    @State private var childType: LocationType = .unit
    @State private var childPrefix = "Unit"
    @State private var childCount = 30
    @State private var childStart = 1
    @State private var numbering: ChildNumberingStyle = .floorBased

    @State private var isGenerating = false
    @State private var generatedCount = 0
    @State private var showSuccess = false

    private var totalCount: Int {
        parentCount + (addChildren && canAddChildren ? parentCount * childCount : 0)
    }

    private var parentTypes: [LocationType] {
        if let pid = parentId,
           let p = viewModel.locations.first(where: { $0.id == pid }) {
            let allowed = p.locationTypeEnum.allowedChildTypes
            return allowed.isEmpty ? LocationType.allCases : allowed
        }
        return [.site, .building, .level, .zone, .area]
    }

    private var childTypes: [LocationType] {
        let allowed = parentType.allowedChildTypes
        return allowed.isEmpty ? LocationType.allCases : allowed
    }

    private var canAddChildren: Bool {
        !parentType.allowedChildTypes.isEmpty
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    parentSection
                    if canAddChildren { childSection }
                    previewSection

                    if totalCount > 500 {
                        HStack(spacing: 6) {
                            Image(systemName: "clock")
                                .font(.system(size: 12))
                            Text("Creating \(totalCount) locations may take a minute")
                                .font(.system(size: 12))
                        }
                        .foregroundStyle(.orange)
                        .padding(10)
                        .frame(maxWidth: .infinity)
                        .background(Color.orange.opacity(0.1), in: RoundedRectangle(cornerRadius: 8))
                    }
                }
                .padding(16)
                .padding(.bottom, 40)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Generate Structure")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .disabled(isGenerating)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button { generate() } label: {
                        if isGenerating {
                            HStack(spacing: 4) {
                                ProgressView().scaleEffect(0.7)
                                if let progress = viewModel.generationProgress {
                                    Text("\(Int(progress * Double(totalCount)))/\(totalCount)")
                                        .font(.system(size: 12, design: .monospaced))
                                }
                            }
                        } else {
                            Text("Create \(totalCount)")
                                .fontWeight(.semibold)
                        }
                    }
                    .disabled(
                        isGenerating
                        || parentPrefix.trimmingCharacters(in: .whitespaces).isEmpty
                        || totalCount == 0
                        || totalCount > 2000
                    )
                }
            }
            .interactiveDismissDisabled(isGenerating)
            .alert("Structure Created", isPresented: $showSuccess) {
                Button("OK") { dismiss() }
            } message: {
                Text("\(generatedCount) locations created successfully.")
            }
        }
        .onAppear { applyDefaults() }
    }

    // MARK: - Parent Section

    private var parentSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("PARENTS")
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(.secondary)
                .tracking(0.5)

            VStack(spacing: 10) {
                HStack(spacing: 8) {
                    typeMenu(selection: $parentType, types: parentTypes) { newType in
                        parentPrefix = defaultPrefix(for: newType)
                        if let first = newType.allowedChildTypes.first {
                            childType = first
                            childPrefix = defaultPrefix(for: first)
                        }
                        if newType.allowedChildTypes.isEmpty { addChildren = false }
                    }

                    TextField("Name prefix", text: $parentPrefix)
                        .font(.system(size: 15))
                        .textFieldStyle(.plain)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(Color(.tertiarySystemGroupedBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                }

                HStack(spacing: 12) {
                    stepperField(label: "Count", value: $parentCount, range: 1...200)
                    stepperField(label: "Start at", value: $parentStart, range: 0...9999)
                    Spacer()
                }
            }
            .padding(12)
            .background(Color(.secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }

    // MARK: - Child Section

    private var childSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("CHILDREN INSIDE EACH")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.secondary)
                    .tracking(0.5)
                Spacer()
                Toggle("", isOn: $addChildren.animation(.easeInOut(duration: 0.2)))
                    .labelsHidden()
                    .scaleEffect(0.8)
            }

            if addChildren {
                VStack(spacing: 10) {
                    HStack(spacing: 8) {
                        typeMenu(selection: $childType, types: childTypes) {
                            childPrefix = defaultPrefix(for: $0)
                        }

                        TextField("Name prefix", text: $childPrefix)
                            .font(.system(size: 15))
                            .textFieldStyle(.plain)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(Color(.tertiarySystemGroupedBackground))
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                    }

                    HStack(spacing: 12) {
                        stepperField(label: "Per parent", value: $childCount, range: 1...500)
                        stepperField(label: "Start at", value: $childStart, range: 0...9999)
                        Spacer()
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Numbering")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.secondary)

                        HStack(spacing: 0) {
                            ForEach(ChildNumberingStyle.allCases, id: \.self) { style in
                                Button {
                                    withAnimation(.easeInOut(duration: 0.15)) { numbering = style }
                                } label: {
                                    VStack(spacing: 2) {
                                        Text(style.label)
                                            .font(.system(size: 12, weight: numbering == style ? .semibold : .regular))
                                        Text(style.hint)
                                            .font(.system(size: 9))
                                            .foregroundStyle(numbering == style ? .white.opacity(0.7) : .secondary)
                                    }
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 6)
                                    .background(numbering == style ? Color.accentColor : Color.clear)
                                    .clipShape(RoundedRectangle(cornerRadius: 6))
                                }
                                .foregroundStyle(numbering == style ? .white : .primary)
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(3)
                        .background(Color(.systemGray6))
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                }
                .padding(12)
                .background(Color(.secondarySystemGroupedBackground))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .transition(.opacity.combined(with: .scale(scale: 0.95, anchor: .top)))
            }
        }
    }

    // MARK: - Preview Section

    private var previewSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("PREVIEW")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.secondary)
                    .tracking(0.5)
                Spacer()
                Text("\(totalCount) locations")
                    .font(.system(size: 12, weight: .semibold, design: .monospaced))
                    .foregroundStyle(Color.accentColor)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Color.accentColor.opacity(0.1))
                    .clipShape(Capsule())
            }

            VStack(alignment: .leading, spacing: 2) {
                ForEach(Array(previewLines.enumerated()), id: \.offset) { _, line in
                    Text(line)
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundStyle(line.hasPrefix("  ") ? .secondary : .primary)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }

    // MARK: - Reusable Components

    private func typeMenu(
        selection: Binding<LocationType>,
        types: [LocationType],
        onChange: @escaping (LocationType) -> Void
    ) -> some View {
        Menu {
            ForEach(types, id: \.self) { type in
                Button {
                    selection.wrappedValue = type
                    onChange(type)
                } label: {
                    Label(type.displayName, systemImage: type.icon)
                }
            }
        } label: {
            HStack(spacing: 4) {
                Image(systemName: selection.wrappedValue.icon)
                    .font(.system(size: 11))
                Text(selection.wrappedValue.displayName)
                    .font(.system(size: 13, weight: .medium))
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 8))
            }
            .foregroundStyle(selection.wrappedValue.color)
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(selection.wrappedValue.color.opacity(0.1))
            .clipShape(RoundedRectangle(cornerRadius: 8))
        }
    }

    private func stepperField(label: String, value: Binding<Int>, range: ClosedRange<Int>) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.secondary)
            HStack(spacing: 0) {
                Button {
                    if value.wrappedValue > range.lowerBound { value.wrappedValue -= 1 }
                } label: {
                    Image(systemName: "minus")
                        .font(.system(size: 10, weight: .bold))
                        .frame(width: 28, height: 28)
                        .foregroundStyle(.secondary)
                }
                .disabled(value.wrappedValue <= range.lowerBound)

                TextField("", value: value, format: .number)
                    .font(.system(size: 15, weight: .semibold, design: .monospaced))
                    .multilineTextAlignment(.center)
                    .textFieldStyle(.plain)
                    .frame(width: 44)
                    .keyboardType(.numberPad)

                Button {
                    if value.wrappedValue < range.upperBound { value.wrappedValue += 1 }
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 10, weight: .bold))
                        .frame(width: 28, height: 28)
                        .foregroundStyle(.secondary)
                }
                .disabled(value.wrappedValue >= range.upperBound)
            }
            .background(Color(.tertiarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 8))
        }
    }

    // MARK: - Preview Logic

    private var previewLines: [String] {
        var lines: [String] = []

        let multiplier: Int = {
            guard addChildren && canAddChildren else { return 10 }
            let maxNum = childStart + childCount - 1
            var m = 10
            while m <= maxNum { m *= 10 }
            return m
        }()

        let showFirst = min(parentCount, 2)
        var globalIdx = 0

        for i in 0..<parentCount {
            let parentNum = parentStart + i
            let pName = parentPrefix.isEmpty ? "\(parentNum)" : "\(parentPrefix) \(parentNum)"
            let shouldShow = i < showFirst || i == parentCount - 1

            if i == showFirst && parentCount > showFirst + 1 {
                let skipped = parentCount - showFirst - 1
                lines.append("… \(skipped) more")
            }

            if shouldShow {
                lines.append(pName)

                if addChildren && canAddChildren {
                    let firstNum: Int
                    let lastNum: Int

                    switch numbering {
                    case .floorBased:
                        firstNum = parentNum * multiplier + childStart
                        lastNum  = parentNum * multiplier + childStart + childCount - 1
                    case .restart:
                        firstNum = childStart
                        lastNum  = childStart + childCount - 1
                    case .sequential:
                        firstNum = childStart + globalIdx
                        lastNum  = childStart + globalIdx + childCount - 1
                    }

                    let pfx = childPrefix.isEmpty ? "" : "\(childPrefix) "
                    if childCount <= 4 {
                        let names = (firstNum...lastNum).map { "\(pfx)\($0)" }.joined(separator: ", ")
                        lines.append("  \(names)")
                    } else {
                        lines.append("  \(pfx)\(firstNum), \(pfx)\(firstNum + 1) … \(pfx)\(lastNum)")
                    }
                }
            }

            if numbering == .sequential { globalIdx += childCount }
        }

        return lines
    }

    // MARK: - Helpers

    private func defaultPrefix(for type: LocationType) -> String {
        switch type {
        case .level: return "Floor"
        default: return type.displayName
        }
    }

    private func applyDefaults() {
        let types = parentTypes
        if types.contains(.level) {
            parentType = .level
            parentPrefix = "Floor"
        } else if let first = types.first {
            parentType = first
            parentPrefix = defaultPrefix(for: first)
        }
        if let firstChild = parentType.allowedChildTypes.first {
            childType = firstChild
            childPrefix = defaultPrefix(for: firstChild)
        }
    }

    private func generate() {
        isGenerating = true
        Task {
            generatedCount = await viewModel.generateStructure(
                parentType: parentType,
                parentPrefix: parentPrefix.trimmingCharacters(in: .whitespaces),
                parentCount: parentCount,
                parentStart: parentStart,
                addChildren: addChildren && canAddChildren,
                childType: childType,
                childPrefix: childPrefix.trimmingCharacters(in: .whitespaces),
                childCountPerParent: childCount,
                childStart: childStart,
                numberingStyle: numbering,
                underParentId: parentId
            )
            isGenerating = false
            if generatedCount > 0 { showSuccess = true }
        }
    }
}
