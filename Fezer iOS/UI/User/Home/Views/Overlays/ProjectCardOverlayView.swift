import SwiftUI

struct ProjectCardOverlayView: View {
    let pin: HomeMapPin
    var namespace: Namespace.ID?
    let onNavigate: (String) -> Void
    let onViewProject: (Project) -> Void
    let onTapPeople: () -> Void
    let onTapInventory: () -> Void
    let onTapAttention: () -> Void

    var body: some View {
        if pin.kind == .project, let project = pin.project {
            VStack {
                Spacer()
                ProjectPinQuickStatsCard(
                    project: project,
                    onNavigate: { address in onNavigate(address) },
                    onViewProject: { proj in onViewProject(proj) },
                    onTapPeople: { onTapPeople() },
                    onTapInventory: { onTapInventory() },
                    onTapAttention: { onTapAttention() }
                )
                .ifLet(namespace) { view, ns in
                    view.matchedGeometryEffect(id: pin.id, in: ns)
                }
                Spacer()
            }
            .transition(.identity)
            .zIndex(1000)
        }
    }
}

private extension View {
    @ViewBuilder
    func ifLet<T, Content: View>(_ value: T?, transform: (Self, T) -> Content) -> some View {
        if let value = value {
            transform(self, value)
        } else {
            self
        }
    }
}


