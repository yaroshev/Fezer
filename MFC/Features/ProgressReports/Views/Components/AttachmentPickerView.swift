import SwiftUI
import UniformTypeIdentifiers

struct AttachmentPickerView: View {
    @Binding var urls: [URL]
    @State private var showingPicker = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if urls.isEmpty {
                Text("No attachments")
                    .font(.caption)
                    .foregroundColor(.secondary)
            } else {
                ForEach(urls, id: \.self) { url in
                    Label(url.lastPathComponent, systemImage: "doc")
                        .font(.subheadline)
                }
            }

            Button(action: { showingPicker = true }) {
                Label("Add Attachment", systemImage: "paperclip")
            }
            .buttonStyle(.bordered)
            .fileImporter(
                isPresented: $showingPicker,
                allowedContentTypes: [.pdf, .image],
                allowsMultipleSelection: true
            ) { result in
                switch result {
                case .success(let selected):
                    urls.append(contentsOf: selected)
                case .failure(let error):
                    print("Attachment picker error: \(error.localizedDescription)")
                }
            }
        }
    }
}

#if DEBUG
#Preview {
    AttachmentPickerView(urls: .constant([]))
}
#endif 