//
//  SessionRestorationView.swift
//  Fezer
//

import SwiftUI

struct SessionRestorationView: View {
    var body: some View {
        GeometryReader { geometry in
            ZStack {
                Color(UIColor.systemBackground)
                    .ignoresSafeArea(.all)

                VStack(spacing: 0) {
                    Spacer(minLength: 60)

                    Image("Logo")
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(maxWidth: min(geometry.size.width * 0.9, 600))
                        .padding(.horizontal, 20)

                    Spacer(minLength: 80)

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
}
