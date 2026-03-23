import SwiftUI

struct BatchQuantityCard: View {
    let label: String
    @Binding var quantity: Int
    @Binding var quantityText: String
    @Binding var isEditingQuantity: Bool
    var focusBinding: FocusState<BatchFocusField?>.Binding
    let accentColor: Color
    let presets: [Int]
    let range: ClosedRange<Int>

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Label(label, systemImage: "number")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
                .padding(.bottom, 16)

            quantityDisplay
                .padding(.bottom, 20)
            quantityStepper
                .padding(.bottom, 16)
            quantityPresets
        }
        .sectionCard()
    }

    private var quantityDisplay: some View {
        HStack {
            Spacer()
            ZStack {
                if isEditingQuantity {
                    TextField("", text: $quantityText)
                        .font(.system(size: 72, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .multilineTextAlignment(.center)
                        .keyboardType(.numberPad)
                        .focused(focusBinding, equals: .quantity)
                        .frame(width: 200)
                        .onChange(of: quantityText) { _, newVal in
                            let digits = newVal.filter(\.isNumber)
                            if digits != newVal { quantityText = digits }
                            if let n = Int(digits), range.contains(n) {
                                withAnimation(.snappy(duration: 0.12)) { quantity = n }
                            }
                        }
                } else {
                    Button {
                        quantityText = "\(quantity)"
                        isEditingQuantity = true
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                            focusBinding.wrappedValue = .quantity
                        }
                        lightImpact()
                    } label: {
                        VStack(spacing: 4) {
                            Text("\(quantity)")
                                .font(.system(size: 72, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .contentTransition(.numericText())
                                .foregroundStyle(.primary)
                            Text("tap to type")
                                .font(.caption2.weight(.medium))
                                .foregroundStyle(.quaternary)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            Spacer()
        }
        .frame(minHeight: 100)
    }

    private var quantityStepper: some View {
        HStack(spacing: 0) {
            Spacer()
            stepperButton(systemName: "minus", disabled: quantity <= range.lowerBound) {
                guard quantity > range.lowerBound else { return }
                withAnimation(.snappy(duration: 0.12)) { quantity -= 1 }
                quantityText = "\(quantity)"
                isEditingQuantity = false
                lightImpact()
            }
            Spacer(); Spacer()
            stepperButton(systemName: "plus", disabled: quantity >= range.upperBound) {
                guard quantity < range.upperBound else { return }
                withAnimation(.snappy(duration: 0.12)) { quantity += 1 }
                quantityText = "\(quantity)"
                isEditingQuantity = false
                lightImpact()
            }
            Spacer()
        }
    }

    private func stepperButton(systemName: String, disabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(disabled ? Color(.tertiaryLabel) : .primary)
                .frame(width: 52, height: 52)
                .background(Color(.tertiarySystemGroupedBackground), in: Circle())
        }
        .buttonStyle(.plain)
        .disabled(disabled)
    }

    private var quantityPresets: some View {
        HStack(spacing: 8) {
            ForEach(presets, id: \.self) { count in
                Button {
                    withAnimation(.snappy(duration: 0.18)) { quantity = count }
                    quantityText = "\(count)"
                    isEditingQuantity = false
                    lightImpact()
                } label: {
                    Text("\(count)")
                        .font(.body.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .fill(quantity == count ? accentColor : Color(.tertiarySystemGroupedBackground))
                        )
                        .foregroundStyle(quantity == count ? .white : .primary)
                }
                .buttonStyle(.plain)
            }
        }
    }

    func commitEdit() {
        let digits = quantityText.filter(\.isNumber)
        if let n = Int(digits), n >= range.lowerBound {
            quantity = min(range.upperBound, n)
        }
        quantityText = "\(quantity)"
        isEditingQuantity = false
    }
}

enum BatchFocusField: Hashable {
    case name, quantity
}
