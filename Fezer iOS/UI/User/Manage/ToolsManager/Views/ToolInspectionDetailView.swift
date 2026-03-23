import SwiftUI

/// Detail view for a single submitted inspection.
struct ToolInspectionDetailView: View {
    let inspection: ToolInspection
    var toolName: String?
    var template: ToolInspectionTemplate?

    @State private var loadedTemplate: ToolInspectionTemplate?
    private var effectiveTemplate: ToolInspectionTemplate? { template ?? loadedTemplate }

    var body: some View {
        List {
            Section {
                HStack(spacing: 12) {
                    Image(systemName: "clipboard.checklist")
                        .font(.title2)
                        .foregroundStyle(.blue)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(Formatters.dateTimeShort.string(from: inspection.performedAt))
                            .font(.headline)
                        if let due = inspection.nextInspectionDue {
                            Text("Next due: \(Formatters.dateMedium.string(from: due))")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .padding(.vertical, 8)
            }

            if !inspection.state.isEmpty, let tpl = effectiveTemplate {
                Section("Details") {
                    ForEach(tpl.fields) { field in
                        if let value = inspection.state[field.id.uuidString] {
                            fieldValueRow(field: field, value: value)
                        }
                    }
                }
            } else if !inspection.state.isEmpty {
                Section("Details") {
                    ForEach(Array(inspection.state.keys.sorted()), id: \.self) { key in
                        if let value = inspection.state[key] {
                            GenericFieldRow(key: key, value: value)
                        }
                    }
                }
            }

            if !inspection.photoUrls.isEmpty {
                Section("Photos") {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 8)], spacing: 8) {
                        ForEach(inspection.photoUrls, id: \.self) { urlString in
                            AsyncImage(url: URL(string: urlString)) { phase in
                                switch phase {
                                case .success(let img):
                                    img.resizable().aspectRatio(contentMode: .fill)
                                case .failure:
                                    RoundedRectangle(cornerRadius: 8)
                                        .fill(Color(.systemGray5))
                                        .overlay { Image(systemName: "photo").foregroundStyle(.secondary) }
                                default:
                                    ProgressView()
                                }
                            }
                            .frame(width: 100, height: 100)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                    }
                    .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
                    .listRowBackground(Color.clear)
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Inspection")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            if template == nil, let t = try? await ToolInspectionService.shared.fetchTemplate(forTool: inspection.toolId) {
                if t.id == inspection.templateId {
                    loadedTemplate = t
                }
            }
        }
    }

    private func fieldValueRow(field: InspectionFieldDefinition, value: InspectionFieldValue) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(field.label)
                .font(.caption)
                .foregroundStyle(.secondary)
            switch value {
            case .text(let s):
                Text(s)
            case .number(let n):
                Text(n.truncatingRemainder(dividingBy: 1) == 0 ? "\(Int(n))" : "\(n)")
            case .photos(let urls):
                Text("\(urls.count) photo(s)")
                    .font(.subheadline)
            }
        }
        .padding(.vertical, 2)
    }
}

private struct GenericFieldRow: View {
    let key: String
    let value: InspectionFieldValue

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(key)
                .font(.caption)
                .foregroundStyle(.secondary)
            switch value {
            case .text(let s): Text(s)
            case .number(let n): Text("\(n)")
            case .photos(let a): Text("\(a.count) photos")
            }
        }
    }
}
