import Foundation
import Supabase

// MARK: - Custom Errors
enum AccessRequestError: LocalizedError {
    case duplicateEmail
    case submitFailed(String)
    
    var errorDescription: String? {
        switch self {
        case .duplicateEmail:
            return "You have already submitted an access request with this email address. Please wait for our review or contact support if you need to update your request."
        case .submitFailed(let message):
            return "Failed to submit access request: \(message)"
        }
    }
}

// MARK: - Access Request Service
class AccessRequestService: ObservableObject {
    static let shared = AccessRequestService()
    
    private let supabase = SupabaseService.shared.supabaseClient
    
    private init() {}
    
    // MARK: - Submit Access Request
    
    /// Submit a new access request
    func submitAccessRequest(
        firstName: String,
        lastName: String,
        email: String,
        phoneNumber: String?,
        requestedRole: String,
        message: String?
    ) async throws {
        print("AccessRequestService: Submitting access request for \(email)")
        
        let accessRequestData = AccessRequestInsert(
            id: UUID().uuidString,
            first_name: firstName,
            last_name: lastName,
            email: email,
            phone_number: phoneNumber,
            requested_role: requestedRole,
            message: message,
            status: "pending",
            created_at: ISO8601DateFormatter().string(from: Date())
        )
        
        print("AccessRequestService: Inserting with data: \(accessRequestData)")
        
        do {
        let _ = try await supabase
            .from("access_requests")
            .insert(accessRequestData)
            .execute()
        
        print("AccessRequestService: Successfully submitted access request")
            
            // Send confirmation email to user
            try await sendConfirmationEmail(
                to: email,
                name: "\(firstName) \(lastName)",
                requestedRole: requestedRole
            )
            
        } catch {
            print("AccessRequestService: Error submitting access request: \(error)")
            
            // Check for duplicate email error
            if error.localizedDescription.contains("duplicate key") || 
               error.localizedDescription.contains("unique constraint") ||
               error.localizedDescription.contains("access_requests_email_key") {
                throw AccessRequestError.duplicateEmail
            }
            
            // Other database errors
            throw AccessRequestError.submitFailed(error.localizedDescription)
        }
    }
    
    // MARK: - Test Database Connection
    
    /// Test if we can connect to the access_requests table
    func testDatabaseConnection() async throws {
        print("AccessRequestService: Testing database connection...")
        
        // Try a simple select to test connectivity and RLS policies
        let _ = try await supabase
            .from("access_requests")
            .select("id")
            .limit(1)
            .execute()
        
        print("AccessRequestService: Database connection test successful")
    }
    
    // MARK: - Confirmation Email
    
    /// Send confirmation email to user after request submission
    private func sendConfirmationEmail(
        to email: String,
        name: String,
        requestedRole: String
    ) async throws {
        print("AccessRequestService: Sending confirmation email to \(email)")
        
        let emailData = buildConfirmationEmailData(
            email: email,
            name: name,
            requestedRole: requestedRole
        )
        
        do {
            let _ = try await supabase.functions.invoke(
                "send-email",
                options: .init(body: emailData)
            )
            
            print("AccessRequestService: ✅ Confirmation email sent successfully")
            
        } catch {
            print("AccessRequestService: ⚠️ Failed to send confirmation email: \(error)")
            // Don't fail the entire request submission if email fails
        }
    }
    
    private func buildConfirmationEmailData(
        email: String,
        name: String,
        requestedRole: String
    ) -> EmailRequest {
        let appName = "Fezer Management System"
        let subject = "Access Request Received - \(appName)"
        
        let htmlContent = """
        <!DOCTYPE html>
        <html>
        <head>
            <meta charset="utf-8">
            <meta name="viewport" content="width=device-width, initial-scale=1.0">
            <title>Access Request Received</title>
            <style>
                body { font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, Arial, sans-serif; line-height: 1.6; color: #333; margin: 0; padding: 0; }
                .container { max-width: 600px; margin: 0 auto; padding: 20px; }
                .header { background: linear-gradient(135deg, #667eea 0%, #764ba2 100%); color: white; padding: 30px 20px; text-align: center; border-radius: 8px 8px 0 0; }
                .content { background: white; padding: 30px; border: 1px solid #e1e5e9; }
                .info-box { background: #f8f9fa; padding: 20px; border-radius: 8px; margin: 20px 0; border-left: 4px solid #007bff; }
                .footer { background: #f8f9fa; padding: 20px; text-align: center; color: #6c757d; font-size: 14px; border-radius: 0 0 8px 8px; }
                .role-badge { display: inline-block; padding: 4px 12px; background: #6f42c1; color: white; border-radius: 12px; font-size: 12px; font-weight: 600; text-transform: uppercase; }
            </style>
        </head>
        <body>
            <div class="container">
                <div class="header">
                    <h1>📋 Request Received!</h1>
                    <p>Thank you for your interest in \(appName)</p>
                </div>
                
                <div class="content">
                    <h2>Hello \(name),</h2>
                    
                    <p>We've successfully received your access request for our \(appName).</p>
                    
                    <div class="info-box">
                        <h3>📝 Your Request Details</h3>
                        <p><strong>Email:</strong> \(email)</p>
                        <p><strong>Requested Role:</strong> <span class="role-badge">\(requestedRole.capitalized)</span></p>
                        <p><strong>Status:</strong> Pending Review</p>
                        <p><strong>Submitted:</strong> \(DateFormatter.localizedString(from: Date(), dateStyle: .medium, timeStyle: .short))</p>
                    </div>
                    
                    <h3>⏳ What Happens Next?</h3>
                    <ol>
                        <li><strong>Review Process</strong> - Our administrators will review your request</li>
                        <li><strong>Background Check</strong> - We may verify your information and references</li>
                        <li><strong>Decision</strong> - You'll receive an email with the approval decision</li>
                        <li><strong>Account Setup</strong> - If approved, you'll get login credentials and instructions</li>
                    </ol>
                    
                    <p><strong>⏱ Expected Timeline:</strong> Most requests are processed within 1-3 business days.</p>
                    
                    <p>If you have any questions or need to provide additional information, please don't hesitate to contact us.</p>
                    
                    <p>Thank you for your patience!</p>
                    <p><strong>The \(appName) Team</strong></p>
                </div>
                
                <div class="footer">
                    <p>This email was sent because you submitted an access request on \(DateFormatter.localizedString(from: Date(), dateStyle: .full, timeStyle: .none)).</p>
                    <p>If you didn't make this request, please ignore this email.</p>
                </div>
            </div>
        </body>
        </html>
        """
        
        let textContent = """
        Access Request Received - \(appName)
        
        Hello \(name),
        
        We've successfully received your access request for our \(appName).
        
        YOUR REQUEST DETAILS:
        Email: \(email)
        Requested Role: \(requestedRole.capitalized)
        Status: Pending Review
        Submitted: \(DateFormatter.localizedString(from: Date(), dateStyle: .medium, timeStyle: .short))
        
        WHAT HAPPENS NEXT?
        1. Review Process - Our administrators will review your request
        2. Background Check - We may verify your information and references  
        3. Decision - You'll receive an email with the approval decision
        4. Account Setup - If approved, you'll get login credentials and instructions
        
        Expected Timeline: Most requests are processed within 1-3 business days.
        
        If you have any questions or need to provide additional information, please don't hesitate to contact us.
        
        Thank you for your patience!
        The \(appName) Team
        """
        
        return EmailRequest(
            to: email,
            subject: subject,
            html: htmlContent,
            text: textContent,
            fromName: appName,
            replyTo: nil
        )
    }
}

// MARK: - Database Models

struct AccessRequestInsert: Codable {
    let id: String
    let first_name: String
    let last_name: String
    let email: String
    let phone_number: String?
    let requested_role: String
    let message: String?
    let status: String
    let created_at: String
}

/// Payload for Supabase `send-email` edge function.
struct EmailRequest: Codable {
    let to: String
    let subject: String
    let html: String
    let text: String
    let fromName: String?
    let replyTo: String?

    enum CodingKeys: String, CodingKey {
        case to, subject, html, text
        case fromName = "from_name"
        case replyTo = "reply_to"
    }
}



 