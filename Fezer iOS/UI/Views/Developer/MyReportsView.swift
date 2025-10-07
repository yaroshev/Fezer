import SwiftUI

// Keep AdminView link stable, route into feature view hierarchy
struct MyReportsView: View {
    var body: some View { MyReportsRootView() }
}

#Preview { NavigationView { MyReportsView() } }
