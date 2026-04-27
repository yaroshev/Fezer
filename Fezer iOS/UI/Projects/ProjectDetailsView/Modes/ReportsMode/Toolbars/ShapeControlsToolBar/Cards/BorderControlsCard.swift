import SwiftUI

struct BorderControlsCard: View {
    @EnvironmentObject private var vm: ShapeControlsToolBarViewModel
    @State private var showWidthSlider = false

    var body: some View {
        VStack(spacing: 12) {
            // Stroke color
            ColorPicker("", selection: Binding(get: {
                vm.currentStyle.strokeColor
            }, set: { newColor in
                vm.updateStrokeColor(newColor)
            }))
                .labelsHidden()
                .frame(width: 24, height: 24)

            // Stroke width button & conditional slider
            ToolbarIconButton(systemName: "scribble.variable", color: .blue, size: 16) {
                withAnimation { showWidthSlider.toggle() }
            }
            .overlay(alignment: .trailing) {
                if showWidthSlider {
                    ControlCard {
                        Slider(value: Binding(get: {
                            Double(vm.currentStyle.lineWidth)
                        }, set: { newVal in
                            vm.setStrokeWidth(newVal)
                        }), in: 0.5...10, step: 0.5)
                            .frame(width: 120)
                    }
                    .offset(x: 160) // push further right of drawer
                    .transition(.move(edge: .trailing).combined(with: .opacity))
                }
            }

            // Stroke pattern menu
            Menu {
                ForEach(StrokePattern.allCases, id: \.self) { pattern in
                    Button(action: {
                        vm.setStrokePattern(pattern)
                    }) {
                        HStack {
                            Image(systemName: strokePatternIcon(pattern))
                            Text(patternDisplayName(pattern))
                            if vm.currentStyle.strokePattern == pattern {
                                Spacer()
                                Image(systemName: "checkmark")
                            }
                        }
                    }
                }
            } label: {
                Image(systemName: "line.3.horizontal.decrease")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.blue)
                    .frame(width: 36, height: 36)
            }
        }
    }

    private func patternDisplayName(_ pattern: StrokePattern) -> String {
        switch pattern {
        case .solid: return "Solid"
        case .dashed: return "Dashed"
        case .dotted: return "Dotted"
        }
    }

    private func strokePatternIcon(_ pattern: StrokePattern) -> String {
        switch pattern {
        case .solid: return "square.fill"
        case .dashed: return "square.dashed"
        case .dotted: return "circle.grid.2x2"
        }
    }
} 