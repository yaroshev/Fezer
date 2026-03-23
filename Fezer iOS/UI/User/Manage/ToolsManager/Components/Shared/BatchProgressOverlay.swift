import SwiftUI

struct BatchProgressOverlay: View {
    let current: Int
    let total: Int
    var accentColor: Color = .blue
    var verb: String = "Adding"

    var body: some View {
        ZStack {
            Color.black.opacity(0.2).ignoresSafeArea()
            VStack(spacing: 14) {
                ProgressView(value: Double(current), total: Double(max(total, 1)))
                    .progressViewStyle(.linear)
                    .tint(accentColor)
                    .frame(width: 200)
                Text("\(verb) \(current) of \(total)…")
                    .font(.subheadline.weight(.medium))
            }
            .padding(24)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
    }
}

struct BatchCTABar: View {
    let canCreate: Bool
    let isCreating: Bool
    let buttonTitle: String
    let accentColor: Color
    var addToBatchTitle: String?
    let onAddToBatch: (() -> Void)?
    let onCreate: () -> Void

    var body: some View {
        VStack(spacing: 10) {
            if let title = addToBatchTitle, let action = onAddToBatch {
                Button(action: action) {
                    HStack(spacing: 6) {
                        Image(systemName: "plus.circle.fill")
                        Text(title)
                    }
                    .font(.body.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(Color(.secondarySystemGroupedBackground))
                    )
                    .foregroundStyle(accentColor)
                }
                .buttonStyle(.plain)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            Button {
                lightImpact()
                onCreate()
            } label: {
                Text(buttonTitle)
                    .font(.body.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
            }
            .buttonStyle(.plain)
            .foregroundStyle(.white)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(canCreate ? accentColor : Color(.systemGray3))
            )
            .disabled(!canCreate || isCreating)
        }
        .animation(.snappy(duration: 0.2), value: addToBatchTitle != nil)
        .padding(.horizontal, 20)
        .padding(.top, 10)
        .padding(.bottom, 12)
        .background(.ultraThinMaterial)
    }
}

struct BatchNameSection: View {
    @Binding var baseName: String
    var focusBinding: FocusState<BatchFocusField?>.Binding
    let placeholder: String
    let suggestions: [String]
    let accentColor: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Name", systemImage: "character.cursor.ibeam")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)

            TextField(placeholder, text: $baseName)
                .font(.body)
                .textInputAutocapitalization(.words)
                .focused(focusBinding, equals: .name)
                .submitLabel(.next)
                .onSubmit { focusBinding.wrappedValue = nil }
                .padding(14)
                .background(
                    Color(.secondarySystemGroupedBackground),
                    in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                )

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(suggestions, id: \.self) { name in
                        Button {
                            baseName = name
                            focusBinding.wrappedValue = nil
                            lightImpact()
                        } label: {
                            Text(name)
                                .font(.subheadline)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .background(
                                    Capsule(style: .continuous)
                                        .fill(
                                            baseName == name
                                                ? accentColor.opacity(0.12)
                                                : Color(.tertiarySystemGroupedBackground)
                                        )
                                )
                                .foregroundStyle(baseName == name ? accentColor : .primary)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }
}

func lightImpact() {
    #if canImport(UIKit)
    UIImpactFeedbackGenerator(style: .light).impactOccurred()
    #endif
}
