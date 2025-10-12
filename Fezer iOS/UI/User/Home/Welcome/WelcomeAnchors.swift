import SwiftUI

struct AnchorKey: PreferenceKey {
    static var defaultValue: [WelcomeAnchor: CGRect] = [:]
    static func reduce(value: inout [WelcomeAnchor: CGRect], nextValue: () -> [WelcomeAnchor: CGRect]) {
        value.merge(nextValue(), uniquingKeysWith: { $1 })
    }
}

struct AnchorReader: ViewModifier {
    let anchor: WelcomeAnchor
    let onChange: (CGRect) -> Void

    func body(content: Content) -> some View {
        content
            .background(
                GeometryReader { proxy in
                    Color.clear
                        .preference(key: AnchorKey.self, value: [anchor: proxy.frame(in: .global)])
                }
            )
            .onPreferenceChange(AnchorKey.self) { dict in
                if let rect = dict[anchor] {
                    onChange(rect)
                }
            }
    }
}

extension View {
    func welcomeAnchor(_ anchor: WelcomeAnchor, onChange: @escaping (CGRect) -> Void) -> some View {
        modifier(AnchorReader(anchor: anchor, onChange: onChange))
    }
}


