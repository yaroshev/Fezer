import SwiftUI

struct MyReportsRootView: View {
    @StateObject private var viewModel = MyReportsRootViewModel()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("My Reports")
                    .font(.largeTitle)
                    .fontWeight(.bold)
                    .padding(.top, 8)

                Text("Choose a report type")
                    .font(.subheadline)
                    .foregroundColor(.secondary)

                LazyVStack(spacing: 12) {
                    ForEach(viewModel.availableTypes, id: \.self) { type in
                        NavigationLink(destination: ReportsTypeListView(type: type)) {
                            ReportTypeRow(type: type)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.top, 8)
            }
            .padding(.horizontal, 20)
        }
        .background(Color(.systemBackground))
        .navigationTitle("My Reports")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct ReportTypeRow: View {
    let type: ReportType

    var iconName: String {
        switch type {
        case .progress: return "chart.bar.doc.horizontal"
        case .safety: return "shield.checkerboard"
        case .inspection: return "doc.text.magnifyingglass"
        }
    }

    var color: Color {
        switch type {
        case .progress: return .purple
        case .safety: return .orange
        case .inspection: return .blue
        }
    }

    var body: some View {
        HStack(spacing: 16) {
            RoundedRectangle(cornerRadius: 12)
                .fill(color)
                .frame(width: 50, height: 50)
                .overlay(
                    Image(systemName: iconName)
                        .foregroundColor(.white)
                        .font(.system(size: 22, weight: .medium))
                )

            VStack(alignment: .leading, spacing: 4) {
                Text(type.displayName)
                    .font(.headline)
                    .foregroundColor(.primary)
                Text("View \(type.displayName.lowercased()) reports")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }

            Spacer()
            Image(systemName: "chevron.right")
                .foregroundColor(Color(UIColor.tertiaryLabel))
                .font(.system(size: 14, weight: .medium))
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
        .background(Color(.systemGray6))
        .cornerRadius(16)
    }
}

