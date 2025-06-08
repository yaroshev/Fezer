//
//  MFCApp.swift
//  MFC
//

import SwiftUI

@main
struct MFCApp: App {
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
            
            VStack(spacing: 32) {
                Spacer()
                
                // Logo and company name in horizontal layout (same as WelcomeView)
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
                
                // Loading indicator at bottom
                VStack(spacing: 20) {
                    ProgressView()
                        .scaleEffect(1.5)
                    
                    Text("Loading...")
                        .font(.headline)
                        .foregroundColor(.secondary)
                }
                .padding(.bottom, 40)
            }
        }
    }
} 
