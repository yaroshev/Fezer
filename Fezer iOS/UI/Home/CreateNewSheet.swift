import SwiftUI

struct CreateNewAction: Identifiable {
    let id = UUID()
    let title: String
    let systemImage: String
    let tint: Color
    let action: () -> Void
}

struct CreateNewSheet: View {
    let actions: [CreateNewAction]
    private let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

    var body: some View {
        NavigationView {
            ScrollView {
                LazyVGrid(columns: columns, spacing: 12) {
                    ForEach(actions) { action in
                        Button(action: action.action) {
                            VStack(spacing: 12) {
                                Image(systemName: action.systemImage)
                                    .font(.system(size: 28, weight: .regular))
                                    .foregroundColor(.blue)

                                Text(action.title)
                                    .font(.headline)
                                    .foregroundColor(.primary)
                                    .multilineTextAlignment(.center)
                                    .lineLimit(2)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(16)
                            .background(Color(.systemGray6))
                            .cornerRadius(16)
                            .overlay(
                                RoundedRectangle(cornerRadius: 16)
                                    .stroke(Color.blue.opacity(0.25), lineWidth: 1)
                            )
                        }
                    }
                }
                .padding(16)
            }
            .navigationTitle("Create New")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

struct CreateNewSheet_Previews: PreviewProvider {
    static var previews: some View {
        CreateNewSheet(actions: [
            CreateNewAction(title: "Enterprise", systemImage: "building.2.fill", tint: .indigo, action: {}),
            CreateNewAction(title: "Team", systemImage: "person.3.fill", tint: .blue, action: {}),
            CreateNewAction(title: "Task", systemImage: "checkmark.circle.fill", tint: .green, action: {})
        ])
    }
}


