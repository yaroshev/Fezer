import SwiftUI

struct AIView: View {
    let user: User
    @State private var prompt: String = ""
    @State private var messages: [String] = []

    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                // Placeholder chat list
                List(messages, id: \.self) { message in
                    Text(message)
                }
                .listStyle(PlainListStyle())

                // Composer (client end only)
                HStack(alignment: .bottom, spacing: 8) {
                    TextField("Ask AI...", text: $prompt, axis: .vertical)
                        .lineLimit(1...4)
                        .padding(10)
                        .background(Color(.systemGray6))
                        .cornerRadius(10)

                    Button {
                        let trimmed = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !trimmed.isEmpty else { return }
                        messages.append("You: \(trimmed)")
                        prompt = ""
                    } label: {
                        Image(systemName: "paperplane.fill")
                            .foregroundColor(.white)
                            .padding(10)
                            .background(Color.blue)
                            .cornerRadius(10)
                    }
                }
                .padding()
            }
            .navigationTitle("AI")
        }
    }
}

struct AIView_Previews: PreviewProvider {
    static var previews: some View {
        AIView(user: User(
            id: UUID(),
            email: "user@example.com",
            firstName: "John",
            lastName: "Doe",
            role: .user
        ))
    }
}


