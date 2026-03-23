import SwiftUI

struct ParticleGlobeView: View {
    let onTap: () -> Void

    @State private var particles: [GlobeParticle] = []
    @State private var animationTimer: Timer?
    @State private var frozenCenter: CGPoint = .zero
    @State private var isInitialized = false

    private let particleCount = 300
    private let globeRadius: CGFloat = 130

    var body: some View {
        GeometryReader { geometry in
            let center = CGPoint(
                x: geometry.size.width / 2,
                y: geometry.size.height / 2
            )
            ZStack {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [.blue.opacity(0.08), .purple.opacity(0.04), .clear],
                            center: .center,
                            startRadius: 30,
                            endRadius: globeRadius + 20
                        )
                    )
                    .frame(width: globeRadius * 2.2, height: globeRadius * 2.2)
                    .position(center)

                ForEach(particles) { particle in
                    Circle()
                        .fill(particle.color)
                        .frame(width: particle.size, height: particle.size)
                        .position(particle.position)
                        .opacity(particle.opacity)
                        .blur(radius: particle.size < 3 ? 0.5 : 0)
                }

                Circle()
                    .fill(Color.clear)
                    .frame(width: globeRadius * 2, height: globeRadius * 2)
                    .contentShape(Circle())
                    .position(center)
                    .onTapGesture {
                        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                        onTap()
                    }

                Text("Tap to discover")
                    .font(.caption2)
                    .foregroundStyle(.quaternary)
                    .position(x: center.x, y: center.y + globeRadius + 16)
            }
            .onAppear {
                guard !isInitialized else { return }
                isInitialized = true
                guard geometry.size.width > 1, geometry.size.height > 1 else { return }
                frozenCenter = center
                generateParticles(center: center)
                startAnimation()
            }
            .onChange(of: geometry.size) { _, newSize in
                guard newSize.width > 1, newSize.height > 1 else { return }
                let newCenter = CGPoint(x: newSize.width / 2, y: newSize.height / 2)
                if particles.isEmpty {
                    frozenCenter = newCenter
                    generateParticles(center: newCenter)
                    startAnimation()
                } else {
                    let offset = CGPoint(
                        x: newCenter.x - frozenCenter.x,
                        y: newCenter.y - frozenCenter.y
                    )
                    frozenCenter = newCenter
                    for i in particles.indices {
                        particles[i].position.x += offset.x
                        particles[i].position.y += offset.y
                    }
                }
            }
        }
        .frame(maxWidth: .infinity)
        .onDisappear { stopAnimation() }
    }

    // MARK: - Animation

    private func generateParticles(center: CGPoint) {
        particles = (0..<particleCount).map { _ in
            GlobeParticle(
                id: UUID(),
                position: randomPosition(around: center),
                color: randomColor(),
                size: CGFloat.random(in: 1.8...5.5),
                opacity: Double.random(in: 0.25...0.75),
                velocity: CGPoint(
                    x: CGFloat.random(in: -0.4...0.4),
                    y: CGFloat.random(in: -0.4...0.4)
                )
            )
        }
    }

    private func startAnimation() {
        animationTimer = Timer.scheduledTimer(
            withTimeInterval: 1.0 / 30.0,
            repeats: true
        ) { [self] _ in
            updateParticles()
        }
    }

    private func stopAnimation() {
        animationTimer?.invalidate()
        animationTimer = nil
    }

    private func updateParticles() {
        let center = frozenCenter
        let time = Date().timeIntervalSince1970

        for i in particles.indices {
            particles[i].position.x += particles[i].velocity.x
            particles[i].position.y += particles[i].velocity.y

            let dx = particles[i].position.x - center.x
            let dy = particles[i].position.y - center.y
            let dist = sqrt(dx * dx + dy * dy)

            if dist > globeRadius {
                let angle = atan2(dy, dx)
                particles[i].position.x = center.x + cos(angle) * globeRadius
                particles[i].position.y = center.y + sin(angle) * globeRadius
                particles[i].velocity.x = -particles[i].velocity.x * 0.5 + CGFloat.random(in: -0.15...0.15)
                particles[i].velocity.y = -particles[i].velocity.y * 0.5 + CGFloat.random(in: -0.15...0.15)
            }

            particles[i].opacity = 0.25 + 0.5 * (0.5 + 0.5 * sin(time * 1.5 + Double(i) * 0.05))
        }
    }

    // MARK: - Helpers

    private func randomPosition(around center: CGPoint) -> CGPoint {
        let angle = CGFloat.random(in: 0...(2 * .pi))
        let radius = CGFloat.random(in: 0...globeRadius)
        return CGPoint(
            x: center.x + cos(angle) * radius,
            y: center.y + sin(angle) * radius
        )
    }

    private func randomColor() -> Color {
        [Color.blue, .purple, .cyan, .mint, .indigo,
         .blue.opacity(0.7), .purple.opacity(0.8)]
            .randomElement() ?? .blue
    }
}

// MARK: - Particle Model

private struct GlobeParticle: Identifiable {
    let id: UUID
    var position: CGPoint
    let color: Color
    let size: CGFloat
    var opacity: Double
    var velocity: CGPoint
}

#Preview {
    ParticleGlobeView { }
        .frame(height: 280)
        .background(Color(.systemGroupedBackground))
}
