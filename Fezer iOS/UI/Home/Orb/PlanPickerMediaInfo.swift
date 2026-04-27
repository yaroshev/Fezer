import UniformTypeIdentifiers

enum PlanPickerMediaInfo {
    static func fileExtension(for contentType: UTType?) -> String {
        guard let contentType else { return "dat" }

        switch contentType.identifier {
        case "public.jpeg": return "jpg"
        case "public.png": return "png"
        case "com.compuserve.gif": return "gif"
        case "public.tiff": return "tiff"
        case "com.microsoft.bmp": return "bmp"
        case "public.heic": return "heic"
        case "public.heif": return "heif"
        case "public.mpeg-4": return "mp4"
        case "com.apple.quicktime-movie": return "mov"
        default:
            if contentType.conforms(to: .image) { return "jpg" }
            if contentType.conforms(to: .movie) { return "mp4" }
            return "dat"
        }
    }

    static func mimeType(for contentType: UTType?, fallbackExtension: String) -> String {
        if let identifier = contentType?.identifier {
            return identifier
        }

        switch fallbackExtension {
        case "mp4": return "video/mp4"
        case "mov": return "video/quicktime"
        case "png": return "image/png"
        default: return "image/jpeg"
        }
    }
}
