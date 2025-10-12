import SwiftUI

struct ReportDetailView: View {
    let report: SubmittedReport

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text(report.title)
                    .font(.title2)
                    .fontWeight(.semibold)
                ReportDetailRow(label: "Type", value: report.type.displayName)
                ReportDetailRow(label: "Project", value: report.projectName ?? "Unknown")
                ReportDetailRow(label: "Submitted", value: DateFormatter.localizedString(from: report.createdAt, dateStyle: .medium, timeStyle: .short))
                ReportDetailRow(label: "Author", value: report.authorName ?? "Unknown")
                ReportDetailRow(label: "Client", value: report.clientName ?? "—")

                GroupBox {
                    Text("Report preview and annotations will be shown here once data is connected.")
                        .foregroundColor(.secondary)
                }
                .padding(.top, 8)
            }
            .padding(16)
        }
        .navigationTitle("Report Details")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct ReportDetailRow: View {
    let label: String
    let value: String
    var body: some View {
        HStack {
            Text(label).foregroundColor(.secondary)
            Spacer()
            Text(value)
        }
        .font(.subheadline)
    }
}

