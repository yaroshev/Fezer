import SwiftUI

struct CompanyPickerSheet: View {
    let myCompanies: [Company]
    var onPick: (Company) -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Group {
                if myCompanies.isEmpty {
                    ContentUnavailableView("No Companies", systemImage: "building.2",
                                          description: Text("Join or create a company first to transfer tools."))
                } else {
                    List(myCompanies) { company in
						Button {
							onPick(company)
							dismiss()
						} label: {
							HStack(spacing: 14) {
								CompanyAvatarView(company: company, size: 44)

								Text(company.name)
                                    .font(.body.weight(.medium))
                                    .foregroundStyle(.primary)

                                Spacer()
                            }
                            .padding(.vertical, 4)
                        }
                        .buttonStyle(.plain)
                    }
                    .listStyle(.insetGrouped)
                }
            }
            .navigationTitle("Transfer to Company")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }
}
