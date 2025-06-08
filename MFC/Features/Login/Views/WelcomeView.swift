import SwiftUI

struct WelcomeView: View {
    @Environment(\.colorScheme) var colorScheme
    @State private var showingLoginSheet = false
    @State private var showingRequestAccessSheet = false
    
    var body: some View {
        ZStack {
            Color(UIColor.systemBackground)
                .edgesIgnoringSafeArea(.all)
            
            VStack(spacing: 32) {
                Spacer()
                
                // Logo and company name in horizontal layout
                HStack(spacing: 16) {
                    // Logo
                    ZStack {
                        // Black square frame
                        Rectangle()
                            .fill(colorScheme == .dark ? .white : .black)
                            .frame(width: 80, height: 80)
                        
                        // White/Black background
                        Rectangle()
                            .fill(colorScheme == .dark ? .black : .white)
                            .frame(width: 74, height: 74)
                        
                        // MFC text
                        Text("MFC")
                            .font(.system(size: 24, weight: .heavy, design: .default))
                            .foregroundColor(colorScheme == .dark ? .white : .black)
                            .kerning(1)
                    }
                    
                    // Company name
                    Text("MADNESS\nFORMING &\nCONSTRUCTION")
                        .font(.system(size: 28, weight: .heavy, design: .default))
                        .multilineTextAlignment(.leading)
                        .foregroundColor(colorScheme == .dark ? .white : .black)
                }
                .padding(.horizontal, 24)
                
                Spacer()
                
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