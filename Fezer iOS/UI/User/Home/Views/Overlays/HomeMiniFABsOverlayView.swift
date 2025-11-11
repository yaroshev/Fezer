import SwiftUI

struct HomeMiniFABsOverlayView: View {
    let onRecenter: () -> Void
    @Binding var showPinsToolbar: Bool
    let onPinsToolbarOpened: () -> Void

    var body: some View {
        VStack {
            Spacer()
            HStack {
                Spacer()
                VStack(spacing: 10) {
                    Button(action: onRecenter) {
                        Image(systemName: "location.fill")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(.white)
                            .frame(width: 42, height: 42)
                            .background(Color.blue)
                            .clipShape(Circle())
                            .shadow(color: Color.black.opacity(0.2), radius: 8, x: 0, y: 4)
                    }
                    Button(action: {
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                            let willOpen = !showPinsToolbar
                            showPinsToolbar.toggle()
                            if willOpen { onPinsToolbarOpened() }
                        }
                    }) {
                        Image(systemName: "mappin.and.ellipse")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(.white)
                            .frame(width: 42, height: 42)
                            .background(showPinsToolbar ? Color.red : Color.blue)
                            .clipShape(Circle())
                            .shadow(color: Color.black.opacity(0.2), radius: 8, x: 0, y: 4)
                    }
                }
                .padding(.trailing, 16)
                .padding(.bottom, 92)
            }
        }
    }
}


