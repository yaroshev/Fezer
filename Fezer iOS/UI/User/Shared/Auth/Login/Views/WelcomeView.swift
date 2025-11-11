import SwiftUI

struct WelcomeView: View {
    @Environment(\.colorScheme) var colorScheme
    @State private var showingLoginSheet = false
    @State private var showingSignupSheet = false
    
    var body: some View {
        GeometryReader { geometry in
            ZStack {
                Color(UIColor.systemBackground)
                    .ignoresSafeArea(.all)
                
                VStack(spacing: 0) {
                    Spacer(minLength: 60)
                    
                    // Logo - Better sized and positioned
                    Image("Logo")
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(maxWidth: min(geometry.size.width * 0.9, 600))
                        .padding(.horizontal, 8)
                    
                    Spacer(minLength: 40)
                    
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
                        
                        Button(action: { showingSignupSheet = true }) {
                            Text("Sign Up")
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
                    .padding(.bottom, 10)
                }
            }
        }
        .dismissKeyboardOnTap()
        .sheet(isPresented: $showingLoginSheet) {
            LoginSheet()
        }
        .sheet(isPresented: $showingSignupSheet) {
            MinimalSignUpSheet()
        }
    }
}

#Preview {
    WelcomeView()
} 