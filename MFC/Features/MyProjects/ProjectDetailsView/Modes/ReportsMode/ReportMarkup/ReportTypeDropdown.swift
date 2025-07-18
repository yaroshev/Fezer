import SwiftUI

/// Dropdown menu used inside the top toolbar that lets a user pick the report category
/// (Progress / Inspection / Safety). Mirrors the appearance of the project-title dropdown
/// in `ProjectDetailsView`.
struct ReportTypeDropdown: View {
    @Binding var selectedType: ReportType
    var onSelect: (ReportType) -> Void

    var body: some View {
        Menu {
            ForEach(ReportType.allCases) { type in
                Button {
                    selectedType = type
                    onSelect(type)
                } label: {
                    if type == selectedType {
                        Label(type.displayName, systemImage: "checkmark")
                    } else {
                        Text(type.displayName)
                    }
                }
            }
        } label: {
            HStack(spacing: 4) {
                Text(selectedType.displayName)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(.primary)
                Image(systemName: "chevron.down")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(.primary)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color(.systemBackground).opacity(0.001)) // invisible hit area
            )
        }
        .menuStyle(.automatic)
    }
} 