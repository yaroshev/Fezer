import Foundation

// MARK: - Credential Model
struct Credential: Identifiable, Codable, Hashable {
    let id: UUID
    let userId: UUID
    var title: String
    var description: String?
    var filePath: String
    var fileName: String
    var fileType: String
    var fileSize: Int?
    var issueDate: Date?
    var expiryDate: Date?
    var issuingOrganization: String?
    let createdAt: Date
    var updatedAt: Date
    
    init(
        id: UUID = UUID(),
        userId: UUID,
        title: String,
        description: String? = nil,
        filePath: String,
        fileName: String,
        fileType: String,
        fileSize: Int? = nil,
        issueDate: Date? = nil,
        expiryDate: Date? = nil,
        issuingOrganization: String? = nil,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.userId = userId
        self.title = title
        self.description = description
        self.filePath = filePath
        self.fileName = fileName
        self.fileType = fileType
        self.fileSize = fileSize
        self.issueDate = issueDate
        self.expiryDate = expiryDate
        self.issuingOrganization = issuingOrganization
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
    
    // Computed properties
    var fileExtension: String {
        return String(fileName.split(separator: ".").last ?? "")
    }
    
    var isExpired: Bool {
        guard let expiryDate = expiryDate else { return false }
        return expiryDate < Date()
    }
    
    var isExpiringSoon: Bool {
        guard let expiryDate = expiryDate else { return false }
        let thirtyDaysFromNow = Calendar.current.date(byAdding: .day, value: 30, to: Date()) ?? Date()
        return expiryDate <= thirtyDaysFromNow && expiryDate >= Date()
    }
    
    var statusColor: String {
        if isExpired {
            return "red"
        } else if isExpiringSoon {
            return "orange"
        } else {
            return "green"
        }
    }
    
    var statusText: String {
        if isExpired {
            return "Expired"
        } else if isExpiringSoon {
            return "Expiring Soon"
        } else {
            return "Valid"
        }
    }
    
    var formattedFileSize: String {
        guard let size = fileSize else { return "Unknown size" }
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useKB, .useMB, .useGB]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: Int64(size))
    }
    
    var fileTypeIcon: String {
        switch fileType.lowercased() {
        case "pdf":
            return "doc.fill"
        case "jpg", "jpeg", "png", "gif", "tiff", "bmp":
            return "photo.fill"
        case "doc", "docx":
            return "doc.text.fill"
        case "xls", "xlsx":
            return "tablecells.fill"
        case "ppt", "pptx":
            return "slider.horizontal.3"
        default:
            return "doc.fill"
        }
    }
    
    var fullFileUrl: String {
        return "https://bpnwodgubpmhhkpoygip.supabase.co/storage/v1/object/public/credentials/\(filePath)"
    }
}

// MARK: - Database Response Models
struct CredentialResponse: Codable {
    let id: String
    let user_id: String
    let title: String
    let description: String?
    let file_path: String
    let file_name: String
    let file_type: String
    let file_size: Int?
    let issue_date: String?
    let expiry_date: String?
    let issuing_organization: String?
    let created_at: String
    let updated_at: String
    
    func toCredential() -> Credential? {
        guard let credentialId = UUID(uuidString: id),
              let userId = UUID(uuidString: user_id) else { return nil }
        
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd"
        
        let issueDate = issue_date != nil ? dateFormatter.date(from: issue_date!) : nil
        let expiryDate = expiry_date != nil ? dateFormatter.date(from: expiry_date!) : nil
        let createdDate = ISO8601DateFormatter().date(from: created_at) ?? Date()
        let updatedDate = ISO8601DateFormatter().date(from: updated_at) ?? Date()
        
        return Credential(
            id: credentialId,
            userId: userId,
            title: title,
            description: description,
            filePath: file_path,
            fileName: file_name,
            fileType: file_type,
            fileSize: file_size,
            issueDate: issueDate,
            expiryDate: expiryDate,
            issuingOrganization: issuing_organization,
            createdAt: createdDate,
            updatedAt: updatedDate
        )
    }
}

// MARK: - Database Insert/Update Models
struct CredentialInsert: Codable {
    let id: String
    let user_id: String
    let title: String
    let description: String?
    let file_path: String
    let file_name: String
    let file_type: String
    let file_size: Int?
    let issue_date: String?
    let expiry_date: String?
    let issuing_organization: String?
    let created_at: String
    let updated_at: String
    
    init(from credential: Credential) {
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd"
        
        self.id = credential.id.uuidString
        self.user_id = credential.userId.uuidString
        self.title = credential.title
        self.description = credential.description
        self.file_path = credential.filePath
        self.file_name = credential.fileName
        self.file_type = credential.fileType
        self.file_size = credential.fileSize
        self.issue_date = credential.issueDate != nil ? dateFormatter.string(from: credential.issueDate!) : nil
        self.expiry_date = credential.expiryDate != nil ? dateFormatter.string(from: credential.expiryDate!) : nil
        self.issuing_organization = credential.issuingOrganization
        self.created_at = ISO8601DateFormatter().string(from: credential.createdAt)
        self.updated_at = ISO8601DateFormatter().string(from: credential.updatedAt)
    }
}

struct CredentialUpdate: Codable {
    let title: String?
    let description: String?
    let issue_date: String?
    let expiry_date: String?
    let issuing_organization: String?
    let updated_at: String
    
    init(
        title: String? = nil,
        description: String? = nil,
        issueDate: Date? = nil,
        expiryDate: Date? = nil,
        issuingOrganization: String? = nil
    ) {
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd"
        
        self.title = title
        self.description = description
        self.issue_date = issueDate != nil ? dateFormatter.string(from: issueDate!) : nil
        self.expiry_date = expiryDate != nil ? dateFormatter.string(from: expiryDate!) : nil
        self.issuing_organization = issuingOrganization
        self.updated_at = ISO8601DateFormatter().string(from: Date())
    }
} 