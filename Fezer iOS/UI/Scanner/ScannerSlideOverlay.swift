import SwiftUI

/// Full-screen scanner presented over the tab shell, sliding in from the trailing edge (see `UserTabView` / `DeveloperView`).
struct ScannerSlideOverlay: View {
    let user: User
    let destination: ScannerDeepLinkDestination
    let onDismiss: () -> Void

    var body: some View {
        NavigationStack {
            ScannerView(user: user, initialScanCode: destination.code)
                .navigationBarBackButtonHidden(true)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button {
                            onDismiss()
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "chevron.backward")
                                    .font(.system(size: 17, weight: .semibold))
                                Text("Back")
                                    .font(.system(size: 17))
                            }
                        }
                        .accessibilityLabel("Back")
                    }
                }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemGroupedBackground).ignoresSafeArea())
    }
}
