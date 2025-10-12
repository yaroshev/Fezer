import SwiftUI

struct WelcomeOverlayView: View {
    @ObservedObject var viewModel: WelcomeViewModel

    var body: some View {
        Group {
            switch viewModel.phase {
            case .hidden:
                EmptyView()
            case .welcomeCard:
                welcomeCard
                    .transition(.opacity.combined(with: .scale))
            case .tour:
                tourOverlay
                    .transition(.opacity)
            }
        }
        .animation(.spring(response: 0.3, dampingFraction: 0.9), value: viewModel.phase)
    }

    private var welcomeCard: some View {
        ZStack {
            Color.black.opacity(0.25).ignoresSafeArea()
            VStack(spacing: 14) {
                Text("Welcome to Fezer")
                    .font(.title2).fontWeight(.semibold)
                Text("It is good to have you here. We hope this app is truly a great experience for you.")
                    .font(.subheadline).foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                HStack(spacing: 12) {
                    Button(action: { viewModel.dismissWelcomeCard(markSeen: true) }) {
                        Text("No thanks")
                            .font(.subheadline).fontWeight(.medium)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(Color(.systemGray6))
                            .foregroundColor(.primary)
                            .cornerRadius(10)
                    }
                    Button(action: { viewModel.startTour() }) {
                        Text("Take the Tour")
                            .font(.subheadline).fontWeight(.semibold)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(Color.blue)
                            .foregroundColor(.white)
                            .cornerRadius(10)
                    }
                }
            }
            .padding(20)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(Color.primary.opacity(0.06), lineWidth: 1)
            )
            .padding(.horizontal, 28)
        }
    }

    private var tourOverlay: some View {
        GeometryReader { proxy in
            let step = viewModel.steps[safe: viewModel.currentStepIndex]
            let localHole: CGRect? = {
                guard let h = step?.highlightRect else { return nil }
                let container = proxy.frame(in: .global)
                return CGRect(x: h.origin.x - container.origin.x,
                              y: h.origin.y - container.origin.y,
                              width: h.size.width,
                              height: h.size.height)
            }()

            ZStack(alignment: .topLeading) {
                dimmingLayer(in: proxy.size, hole: localHole)
                    .ignoresSafeArea()
                VStack(alignment: .leading, spacing: 10) {
                    Text(step?.title ?? "Welcome Tour")
                        .font(.headline)
                    Text(step?.message ?? "")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    HStack(spacing: 12) {
                        Button("Skip") { viewModel.skipTour() }
                            .buttonStyle(.bordered)
                        Button(viewModel.currentStepIndex + 1 >= viewModel.steps.count ? "Done" : "Next") {
                            viewModel.nextStep()
                        }
                        .buttonStyle(.borderedProminent)
                    }
                }
                .padding(14)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(Color.primary.opacity(0.06), lineWidth: 1)
                )
                .padding(.horizontal, 16)
                .padding(.top, max(((localHole?.maxY ?? 80) + 12), 80))
            }
        }
    }

    private func dimmingLayer(in size: CGSize, hole: CGRect?) -> some View {
        Canvas { ctx, canvasSize in
            let bg = CGRect(origin: .zero, size: canvasSize)
            ctx.fill(Path(bg), with: .color(Color.black.opacity(0.45)))
            if let hole = hole {
                let rounded = Path(roundedRect: hole, cornerRadius: 12)
                ctx.blendMode = .destinationOut
                ctx.fill(rounded, with: .color(.black))
            }
        }
        .compositingGroup()
    }
}

private extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}


