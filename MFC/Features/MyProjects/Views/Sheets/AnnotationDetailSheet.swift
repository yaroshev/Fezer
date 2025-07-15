import SwiftUI

struct AnnotationDetailSheet: View {
    let annotation: Annotation
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationView {
            Form {
                Section("Annotation Info") {
                    Text("Type: \(annotation.kindText)")
                    Text("Created: \(annotation.createdAt.formatted(.dateTime))")
                }
            }
            .navigationTitle("Annotation")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}

private extension Annotation.Kind {
    var text: String {
        switch self {
        case .pin: return "Pin"
        case .line: return "Line"
        case .doubleLine: return "Double Line"
        case .square: return "Pad"
        }
    }
}

private extension Annotation {
    var kindText: String { kind.text }
}

#if DEBUG
#Preview {
    AnnotationDetailSheet(annotation: Annotation(pinAt: CGPoint(x: 0.5, y: 0.5)))
}
#endif 