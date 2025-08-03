import SwiftUI

struct MyReportsView: View {
    var body: some View {
        VStack {
            Image(systemName: "chart.bar")
                .font(.system(size: 60))
                .foregroundColor(.purple)
                .padding(.bottom, 16)
            Text("My Reports")
                .font(.largeTitle)
                .fontWeight(.bold)
                .padding(.bottom, 8)
            Text("This is a placeholder for the My Reports screen. Implement your reports UI here.")
                .font(.body)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemBackground))
    }
}

#Preview {
    MyReportsView()
} 