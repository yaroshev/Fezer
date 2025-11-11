import SwiftUI

struct AIView: View {
    let user: User
    
    var body: some View {
        AIChatView(user: user)
            .toolbar(.hidden, for: .navigationBar)
    }
}