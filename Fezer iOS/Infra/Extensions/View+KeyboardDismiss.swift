import SwiftUI
import UIKit

extension UIApplication {
    func dismissKeyboard() {
        sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }
}

extension View {
    /// Publishes the height of the keyboard overlapping the key window’s bottom edge (0 when hidden).
    func onKeyboardBottomOverlap(_ overlap: Binding<CGFloat>) -> some View {
        onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillChangeFrameNotification)) { notification in
            guard let frame = notification.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect else { return }
            let newOverlap = keyboardBottomOverlapHeight(from: frame)
            let duration = (notification.userInfo?[UIResponder.keyboardAnimationDurationUserInfoKey] as? NSNumber)?.doubleValue ?? 0.25
            let curveRaw = (notification.userInfo?[UIResponder.keyboardAnimationCurveUserInfoKey] as? NSNumber)?.intValue
                ?? UIView.AnimationCurve.easeInOut.rawValue
            let curve = UIView.AnimationCurve(rawValue: curveRaw) ?? .easeInOut
            let animation = Animation.from(uikitCurve: curve, duration: duration)
            withAnimation(animation) {
                overlap.wrappedValue = newOverlap
            }
        }
    }

    func dismissKeyboardOnTap() -> some View {
        contentShape(Rectangle())
            .simultaneousGesture(
                TapGesture().onEnded {
                    UIApplication.shared.dismissKeyboard()
                }
            )
    }

    func keyboardToolbarDoneButton() -> some View {
        toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") {
                    UIApplication.shared.dismissKeyboard()
                }
            }
        }
    }
}

private func keyboardBottomOverlapHeight(from frame: CGRect) -> CGFloat {
    guard let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
          let window = scene.windows.first(where: { $0.isKeyWindow }) ?? scene.windows.first
    else {
        return max(0, UIScreen.main.bounds.height - frame.origin.y)
    }
    let converted = window.convert(frame, from: nil)
    return max(0, window.bounds.maxY - converted.minY)
}

private extension Animation {
    static func from(uikitCurve: UIView.AnimationCurve, duration: TimeInterval) -> Animation {
        switch uikitCurve {
        case .easeInOut: return .easeInOut(duration: duration)
        case .easeIn: return .easeIn(duration: duration)
        case .easeOut: return .easeOut(duration: duration)
        case .linear: return .linear(duration: duration)
        @unknown default: return .easeInOut(duration: duration)
        }
    }
}

