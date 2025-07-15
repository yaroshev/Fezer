import SwiftUI

struct WelcomeView: View {
    @Environment(\.colorScheme) var colorScheme
    @State private var showingLoginSheet = false
    @State private var showingRequestAccessSheet = false
    
    var body: some View {
        ZStack {
            Color(UIColor.systemBackground)
                .edgesIgnoringSafeArea(.all)
            
            VStack(spacing: 0) {
                Spacer(minLength: 60)
                
                // Logo - Better sized and positioned
                Image("Logo")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(maxWidth: UIScreen.main.bounds.width * 0.9)
                    .padding(.horizontal, 20)
                
                Spacer(minLength: 80)
                
                // Action buttons
                VStack(spacing: 16) {
                    Button(action: { showingLoginSheet = true }) {
                        Text("Login")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color.blue)
                            .foregroundColor(.white)
                            .cornerRadius(12)
                    }
                    
                    Button(action: { showingRequestAccessSheet = true }) {
                        Text("Request Access")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color(UIColor.systemBackground))
                            .foregroundColor(.blue)
                            .cornerRadius(12)
                            .overlay(
                                RoundedRectangle(cornerRadius: 12)
                                    .stroke(Color.blue, lineWidth: 2)
                            )
                    }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 40)
            }
        }
        .sheet(isPresented: $showingLoginSheet) {
            LoginSheet()
        }
        .sheet(isPresented: $showingRequestAccessSheet) {
            RequestAccessSheet()
        }
    }
}

#Preview {
    WelcomeView()
} 