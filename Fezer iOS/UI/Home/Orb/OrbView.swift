import SwiftUI

struct OrbView: View {
    let state: OrbState
    var diameter: CGFloat = 220
    var particleBudgetDiameter: CGFloat = 0
    var expansionBlend: CGFloat = 0
    var miniParticleReferenceDiameter: CGFloat = 44
    var audioLevel: CGFloat = 0
    var onTap: (() -> Void)? = nil
    /// V2 in-orb assistant (parent expands sheet + assistant pane).
    var onLongPress: (() -> Void)? = nil

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.scenePhase) private var scenePhase
    @State private var tickScheduleStart = Date()

    /// Single moving gradient: clock-driven, not display-synced at ProMotion.
    private var tickInterval: TimeInterval {
        if scenePhase != .active { return 3_600 }
        /// Listening: smooth redraw — fast enough to follow voice, not so fast it looks procedural.
        if state == .listening { return 1.0 / 32.0 }
        return usesFullRateOrbAnimation ? 1.0 / 24.0 : 1.0 / 4.0
    }

    private var shouldAnimateContinuously: Bool {
        guard scenePhase == .active else { return false }
        switch state {
        case .listening, .talking, .waiting:
            return true
        case .idle, .offline:
            return audioLevel >= 0.02
        }
    }

    private var usesFullRateOrbAnimation: Bool {
        switch state {
        case .listening, .talking, .waiting: true
        case .idle, .offline: audioLevel >= 0.02
        }
    }

    /// 1 = full-size home orb, 0 = sheet **mini** orb (glyph hidden; see `OrbContainerView` `expansionBlend`).
    private var micIconVisibility: CGFloat {
        if expansionBlend <= 0.64 { return 1 }
        if expansionBlend >= 0.98 { return 0 }
        let t = (expansionBlend - 0.64) / (0.98 - 0.64)
        let s = t * t * (3 - 2 * t)
        return 1 - s
    }

    var body: some View {
        Group {
            if shouldAnimateContinuously {
                TimelineView(.periodic(from: tickScheduleStart, by: tickInterval)) { timeline in
                    orbLayers(time: timeline.date.timeIntervalSinceReferenceDate)
                }
            } else {
                orbLayers(time: tickScheduleStart.timeIntervalSinceReferenceDate)
            }
        }
        .frame(width: diameter, height: diameter)
        .contentShape(Circle())
        .highPriorityGesture(
            LongPressGesture(minimumDuration: 0.5)
                .onEnded { _ in onLongPress?() }
        )
        .onTapGesture {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            onTap?()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { tickScheduleStart = Date() }
        }
    }

    @ViewBuilder
    private func orbLayers(time: TimeInterval) -> some View {
        let clampedLevel = min(max(audioLevel, 0), 1)

        ZStack {
            movingGradientAura(level: clampedLevel, time: time)
            orbCore(level: clampedLevel)
            deepLensRim(level: clampedLevel)
            orbEdge(level: clampedLevel)

            voiceWaveCenterGlyph(clampedLevel: clampedLevel, time: time)
        }
    }

    private var iconColor: Color {
        switch state {
        case .offline:
            return colorScheme == .dark ? .white.opacity(0.4) : .black.opacity(0.32)
        default:
            return colorScheme == .dark ? .white.opacity(0.92) : Color(red: 0.12, green: 0.14, blue: 0.22)
        }
    }

    @ViewBuilder
    private func voiceWaveCenterGlyph(clampedLevel: CGFloat, time: TimeInterval) -> some View {
        let v = micIconVisibility
        if v < 0.004 {
            EmptyView()
        } else if state == .listening {
            listeningWaveBars(clampedLevel: clampedLevel, time: time, visibility: v)
        } else {
            micCenterGlyph(visibility: v)
        }
    }

    @ViewBuilder
    private func micCenterGlyph(visibility: CGFloat) -> some View {
        let s = max(7, min(diameter * 0.166, 52))
        Image(systemName: "mic.fill")
            .font(.system(size: s, weight: .regular, design: .rounded))
            .foregroundStyle(
                LinearGradient(
                    colors: [
                        iconColor,
                        iconColor.opacity(colorScheme == .dark ? 0.55 : 0.72)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .shadow(color: OrbPalette.mind.opacity(colorScheme == .dark ? 0.22 : 0.12), radius: s * 0.25, y: s * 0.08)
            .shadow(color: Color.white.opacity(colorScheme == .dark ? 0.08 : 0.1), radius: s * 0.15)
            .offset(y: diameter * 0.01)
            .opacity(visibility)
            .accessibilityLabel("Voice input")
            .accessibilityHidden(visibility < 0.15)
    }

    @ViewBuilder
    private func listeningWaveBars(clampedLevel: CGFloat, time: TimeInterval, visibility: CGFloat) -> some View {
        let maxBarH = diameter * 0.26
        let minBarH = diameter * 0.046
        let barW = max(2.5, diameter * 0.035)
        let gap = diameter * 0.03
        let t = time
        let raw = Double(clampedLevel)
        /// Smoothstep: soft knee at low level, gentle near full scale — avoids “digital” jumps.
        let shaped = raw * raw * (3 - 2 * raw)
        let envelope = min(1.0, max(0, shaped * 1.12))
        let golden = 1.618033988749895

        HStack(alignment: .center, spacing: gap) {
            ForEach(0..<4, id: \.self) { i in
                let fi = Double(i)
                // Bars share the same voice envelope but drift slightly out of phase — reads human, not an EQ demo.
                let driftA = sin(t * (2.15 + fi * 0.22) + golden * fi)
                let driftB = sin(t * 0.95 + fi * 1.37) * 0.5
                let flutter = 0.94 + 0.06 * sin(t * 4.2 + driftA + envelope * 1.8)
                let stagger = 0.92 + 0.08 * sin(t * 3.1 + fi * 2.1 + driftB)
                let level = min(1.0, max(0, envelope * stagger * flutter))
                let h = minBarH + (maxBarH - minBarH) * CGFloat(level)

                Capsule(style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                OrbPalette.pulse.opacity(colorScheme == .dark ? 0.95 : 0.88),
                                OrbPalette.mind.opacity(colorScheme == .dark ? 0.88 : 0.78),
                                iconColor.opacity(colorScheme == .dark ? 0.75 : 0.65)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: barW, height: h)
                    .shadow(color: OrbPalette.pulse.opacity(colorScheme == .dark ? 0.35 : 0.22), radius: barW * 0.9, y: barW * 0.2)
            }
        }
        .offset(y: diameter * 0.01)
        .scaleEffect(1 + clampedLevel * 0.045)
        .opacity(visibility)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Listening")
        .accessibilityHidden(visibility < 0.15)
    }

    /// Sole orb motion: one angular gradient, slightly faster than the old `movingAura` (was 5.2°/s).
    private func movingGradientAura(level: CGFloat, time: TimeInterval) -> some View {
        let isDark = colorScheme == .dark
        // Dark: vivid ring; light: higher chroma + deeper anchors so the band reads on the pale core.
        let colors: [Color] = isDark
            ? [
                OrbPalette.mind.opacity(0.62),
                Color(red: 0.12, green: 0.16, blue: 0.42).opacity(0.48),
                OrbPalette.focus.opacity(0.68),
                Color(red: 0.2, green: 0.32, blue: 0.62).opacity(0.22),
                OrbPalette.pulse.opacity(0.44),
                Color(red: 0.1, green: 0.32, blue: 0.55).opacity(0.46),
                OrbPalette.mind.opacity(0.62)
            ]
            : [
                OrbPalette.mind.opacity(0.92),
                Color(red: 0.1, green: 0.2, blue: 0.72).opacity(0.78),
                OrbPalette.focus.opacity(0.88),
                Color(red: 0.32, green: 0.4, blue: 0.85).opacity(0.64),
                OrbPalette.pulse.opacity(0.72),
                Color(red: 0.12, green: 0.36, blue: 0.88).opacity(0.68),
                OrbPalette.mind.opacity(0.92)
            ]
        let ringW = diameter * (state == .listening ? 0.11 : 0.095)
        /// Slightly tighter blur so the band stays pigmented — heavy blur + low opacity read as a pale wash.
        let softBlur = diameter * (isDark ? 0.076 : 0.09)
        return Circle()
            .fill(
                AngularGradient(
                    colors: colors,
                    center: .center,
                    angle: .degrees((time * 7.4).truncatingRemainder(dividingBy: 360))
                )
            )
            .blur(radius: softBlur)
            .mask(
                Circle()
                    .stroke(lineWidth: ringW)
                    .blur(radius: diameter * (isDark ? 0.02 : 0.018))
            )
            .opacity(state == .offline ? 0.32 : 1.0)
            .shadow(color: OrbPalette.mind.opacity(isDark ? 0.64 : 0.56), radius: diameter * 0.1, y: diameter * 0.024)
            .shadow(color: OrbPalette.pulse.opacity(isDark ? 0.44 : 0.5), radius: diameter * 0.07)
            .shadow(color: OrbPalette.focus.opacity(isDark ? 0.36 : 0.4), radius: diameter * 0.05)
            .shadow(color: OrbPalette.mind.opacity(isDark ? 0.22 : 0.26), radius: diameter * 0.16, y: diameter * 0.04)
            .scaleEffect(1 + level * 0.028)
    }

    private func orbCore(level: CGFloat) -> some View {
        let center = UnitPoint(x: 0.46, y: 0.44)
        let bodyGradient = RadialGradient(
            colors: coreColors,
            center: center,
            startRadius: diameter * 0.02,
            endRadius: diameter * 0.48
        )
        let sheenGradient = RadialGradient(
            colors: [
                Color.white.opacity(colorScheme == .dark ? 0.16 : 0.23),
                Color.white.opacity(0.023),
                .clear
            ],
            center: UnitPoint(x: 0.35, y: 0.32),
            startRadius: 0,
            endRadius: diameter * 0.55
        )
        let rimColors: [Color] = [
            Color.white.opacity(colorScheme == .dark ? 0.08 : 0.16),
            Color.white.opacity(0.023)
        ]
        let rim = LinearGradient(colors: rimColors, startPoint: .topLeading, endPoint: .bottomTrailing)

        return Circle()
            .fill(bodyGradient)
            .overlay { Circle().fill(sheenGradient).mask(Circle()) }
            .overlay {
                Circle()
                    .inset(by: diameter * 0.045)
                    .strokeBorder(rim, lineWidth: 1.38)
                    .blur(radius: 0.5)
            }
            .shadow(color: .black.opacity(colorScheme == .dark ? 0.55 : 0.12), radius: diameter * 0.1, y: diameter * 0.045)
            .shadow(
                color: OrbPalette.mind.opacity(colorScheme == .dark ? 0.28 : 0.2),
                radius: diameter * 0.1
            )
            .shadow(
                color: OrbPalette.pulse.opacity(colorScheme == .dark ? 0.18 : 0.16),
                radius: diameter * 0.14, y: diameter * 0.02
            )
            .scaleEffect(1 + level * 0.012)
    }

    private var coreColors: [Color] {
        if colorScheme == .dark {
            return [
                OrbPalette.voidTop,
                OrbPalette.voidMid,
                OrbPalette.voidDeep
            ]
        }

        return [
            OrbPalette.lightTop,
            OrbPalette.lightMid,
            OrbPalette.lightBottom
        ]
    }

    private func deepLensRim(level: CGFloat) -> some View {
        let isDark = colorScheme == .dark
        return Circle()
            .strokeBorder(
                LinearGradient(
                    colors: [
                        Color.white.opacity(isDark ? 0.12 : 0.18),
                        OrbPalette.mind.opacity(isDark ? 0.14 : 0.09),
                        Color.white.opacity(0.046)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                ),
                lineWidth: max(0.92, diameter * 0.0046)
            )
            .padding(diameter * 0.005)
            .blur(radius: 0.4)
            .opacity(0.86 + level * 0.1)
    }

    private func orbEdge(level: CGFloat) -> some View {
        let lineWidth = max(1.38, diameter * 0.0161 + level * 3.45)
        let o = edgeOpacity

        return Circle()
            .strokeBorder(
                LinearGradient(
                    colors: [
                        OrbPalette.mind.opacity(o * 1.0),
                        Color.white.opacity(o * 0.44),
                        OrbPalette.focus.opacity(o),
                        OrbPalette.pulse.opacity(o * 0.98),
                        Color.white.opacity(o * 0.37),
                        OrbPalette.mind.opacity(o * 1.0)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                lineWidth: lineWidth
            )
            .blur(radius: diameter * 0.01)
            .shadow(color: OrbPalette.mind.opacity(0.39), radius: diameter * 0.07)
            .shadow(color: OrbPalette.focus.opacity(0.28), radius: diameter * 0.06, y: diameter * 0.02)
            .shadow(color: OrbPalette.pulse.opacity(0.16), radius: diameter * 0.1)
    }

    private var edgeOpacity: Double {
        switch state {
        case .idle:
            return colorScheme == .dark ? 0.9 : 0.78
        case .listening:
            return colorScheme == .dark ? 0.98 : 0.88
        case .talking:
            return colorScheme == .dark ? 0.92 : 0.82
        case .waiting:
            return colorScheme == .dark ? 0.78 : 0.68
        case .offline:
            return colorScheme == .dark ? 0.36 : 0.28
        }
    }
}

#Preview {
    ZStack {
        LinearGradient(
            colors: [Color.black, OrbPalette.voidDeep],
            startPoint: .top,
            endPoint: .bottom
        )
        .ignoresSafeArea()

        OrbView(state: .listening, diameter: 300, audioLevel: 0.7)
    }
}
