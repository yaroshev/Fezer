//
//  FezerApp.swift
//  Fezer
//

import SwiftUI

@main
struct FezerApp: App {
    @StateObject private var authManager = AuthManager.shared
    
    var body: some Scene {
        WindowGroup {
            Group {
                if authManager.isRestoringSession {
                    // Show loading screen while checking for existing session
                    SessionRestorationView()
                } else if authManager.isAuthenticated {
                    authManager.routeToUserView()
                } else {
                    WelcomeView()
                }
            }
        }
    }
}

struct SessionRestorationView: View {
    @Environment(\.colorScheme) var colorScheme
    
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
                
                // Loading indicator at bottom
                VStack(spacing: 20) {
                    ProgressView()
                        .scaleEffect(1.5)
                    
                    Text("Loading...")
                        .font(.headline)
                        .foregroundColor(.secondary)
                }
                .padding(.bottom, 60)
            }
        }
    }
} 
