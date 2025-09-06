import SwiftUI

struct FillControlsCard: View {
    @EnvironmentObject private var vm: ShapeControlsToolBarViewModel
    var body: some View {
        VStack(spacing: 16) {
            ColorPicker("", selection: Binding(get: {
                vm.currentStyle.fillColor ?? .clear
            }, set: { newVal in
                vm.updateFillColor(newVal == .clear ? nil : newVal)
            }))
                .labelsHidden()
                .frame(width: 24, height: 24)
            Menu {
                ForEach(FillPattern.allCases, id: \.self) { pattern in
                    Button(action: {
                        vm.setFillPattern(pattern)
                    }) {
                        HStack {
                            Image(systemName: fillPatternIcon(pattern))
                            Text(displayName(for: pattern))
                            if vm.currentStyle.fillPattern == pattern {
                                Spacer()
                                Image(systemName: "checkmark")
                            }
                        }
                    }
                }
            } label: {
                Image(systemName: "line.3.horizontal.decrease")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.green)
                    .frame(width: 36, height: 36)
            }
        }
    }

    private func displayName(for pattern: FillPattern) -> String {
        switch pattern {
        case .solid: return "Solid"
        case .hatch45: return "Hatch 45°"
        case .crossHatch: return "Cross Hatch"
        case .dots: return "Dots"
        }
    }

    private func fillPatternIcon(_ pattern: FillPattern) -> String {
        switch pattern {
        case .solid: return "square.fill"
        case .hatch45: return "square.slash" // approximate
        case .crossHatch: return "square.split.2x2"
        case .dots: return "circle.grid.2x2.fill"
        }
    }
} 