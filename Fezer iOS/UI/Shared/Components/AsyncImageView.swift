import SwiftUI

// MARK: - Initials helper (shared by avatar views)

enum AvatarInitials {
    static func fromDisplayName(_ name: String) -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let parts = trimmed.split(separator: " ").filter { !$0.isEmpty }
        if parts.count >= 2 {
            return String(parts[0].prefix(1) + parts[1].prefix(1)).uppercased()
        }
        if trimmed.count >= 2 {
            return String(trimmed.prefix(2)).uppercased()
        }
        return trimmed.isEmpty ? "?" : String(trimmed.prefix(1)).uppercased()
    }
}

struct AsyncImageView: View {
    let url: String?
    let size: CGFloat
    let cornerRadius: CGFloat
    /// Shown when URL is missing, load fails, or image decode fails (keeps shape consistent with successful loads).
    var initials: String?
    var initialsTextColor: Color
    var initialsFill: AnyShapeStyle

    init(
        url: String?,
        size: CGFloat = 80,
        cornerRadius: CGFloat = 40,
        initials: String? = nil,
        initialsTextColor: Color = .blue,
        initialsFill: AnyShapeStyle = AnyShapeStyle(Color.blue.opacity(0.15))
    ) {
        self.url = url
        self.size = size
        self.cornerRadius = cornerRadius
        self.initials = initials
        self.initialsTextColor = initialsTextColor
        self.initialsFill = initialsFill
    }

    private var isCircular: Bool {
        cornerRadius * 2 >= size - 0.5
    }

    @ViewBuilder
    private func shape(fill: AnyShapeStyle) -> some View {
        if isCircular {
            Circle().fill(fill)
        } else {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous).fill(fill)
        }
    }

    private func clipShape(_ content: some View) -> some View {
        Group {
            if isCircular {
                content.clipShape(Circle())
            } else {
                content.clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            }
        }
    }

    private var fontSize: CGFloat {
        min(size * 0.4, 22)
    }

    private var resolvedInitials: String {
        let s = initials?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return s.isEmpty ? "?" : s
    }

    private var initialsView: some View {
        shape(fill: initialsFill)
            .frame(width: size, height: size)
            .overlay(
                Text(resolvedInitials)
                    .font(.system(size: fontSize, weight: .bold, design: .rounded))
                    .foregroundStyle(initialsTextColor)
            )
    }

    private var genericPlaceholder: some View {
        shape(fill: AnyShapeStyle(Color.blue.opacity(0.1)))
            .frame(width: size, height: size)
            .overlay(
                Image(systemName: "person.crop.circle.fill")
                    .font(.system(size: size * 0.55))
                    .foregroundStyle(.blue)
            )
    }

    private var loadingPlaceholder: some View {
        shape(fill: AnyShapeStyle(Color.gray.opacity(0.25)))
            .frame(width: size, height: size)
            .overlay(
                ProgressView()
                    .progressViewStyle(CircularProgressViewStyle(tint: .blue))
            )
    }

    var body: some View {
        Group {
            if let url = url?.trimmingCharacters(in: .whitespacesAndNewlines), !url.isEmpty,
               let imageURL = URL(string: url) {
                AsyncImage(url: imageURL) { phase in
                    switch phase {
                    case .empty:
                        loadingPlaceholder
                    case .success(let image):
                        clipShape(
                            image
                                .resizable()
                                .aspectRatio(contentMode: .fill)
                                .frame(width: size, height: size)
                        )
                    case .failure:
                        if initials != nil {
                            initialsView
                        } else {
                            genericPlaceholder
                        }
                    @unknown default:
                        if initials != nil {
                            initialsView
                        } else {
                            genericPlaceholder
                        }
                    }
                }
            } else if initials != nil {
                initialsView
            } else {
                genericPlaceholder
            }
        }
        .frame(width: size, height: size)
    }
}

struct AsyncImageView_Previews: PreviewProvider {
    static var previews: some View {
        VStack(spacing: 20) {
            AsyncImageView(url: nil, size: 80, initials: "AB")
            AsyncImageView(url: "https://example.com/avatar.jpg", size: 120, initials: "CD")
        }
        .padding()
    }
}
