import SwiftUI

struct DividerView: View {
    var body: some View {
        Rectangle()
            .frame(width: 1, height: 28)
            .foregroundColor(Color(.systemGray3))
            .padding(.horizontal, 4)
    }
} 