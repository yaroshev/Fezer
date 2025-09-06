import Foundation
import Supabase

// MARK: - Email Service
class EmailService: ObservableObject {
    static let shared = EmailService()
    
    private let supabase = SupabaseService.shared.supabaseClient
    
    private init() {}
    
    // MARK: - Welcome Email for Approved Users
    
    /// Send welcome email with login credentials to newly approved user
    func sendWelcomeEmail(
        to user: User,
        temporaryPassword: String,
        approvedBy adminUser: User
    ) async throws {
        print("EmailService: Sending welcome email to \(user.email)")
        
        let emailData = try await buildWelcomeEmailData(
            user: user,
            temporaryPassword: temporaryPassword,
            approvedBy: adminUser
        )
        
        do {
            // Send email via Supabase Edge Function
            let response = try await supabase.functions.invoke(
                "send-email",
                options: FunctionInvokeOptions(
                    body: emailData
                )
            )
            
            print("EmailService: Successfully sent welcome email to \(user.email)")
            
            // Create in-app notification as backup
            try await createWelcomeNotification(for: user)
            
        } catch {
            print("EmailService: Error sending welcome email: \(error)")
            
            // If email fails, at least create an in-app notification
            try await createWelcomeNotification(for: user)
            
            throw EmailError.sendFailed("Failed to send welcome email: \(error.localizedDescription)")
        }
    }
    
    /// Send access request denial notification
    func sendDenialEmail(
        to request: AccessRequest,
        deniedBy adminUser: User,
        reason: String? = nil
    ) async throws {
        print("EmailService: Sending denial email to \(request.email)")
        
        let emailData = try await buildDenialEmailData(
            request: request,
            deniedBy: adminUser,
            reason: reason
        )
        
        do {
            let response = try await supabase.functions.invoke(
                "send-email",
                options: FunctionInvokeOptions(
                    body: emailData
                )
            )
            
            print("EmailService: Successfully sent denial email to \(request.email)")
            
        } catch {
            print("EmailService: Error sending denial email: \(error)")
            throw EmailError.sendFailed("Failed to send denial email: \(error.localizedDescription)")
        }
    }
    
    // MARK: - Password Reset Email
    
    /// Send password reset instructions
    func sendPasswordResetEmail(to email: String) async throws {
        print("EmailService: Sending password reset email to \(email)")
        
        do {
            try await supabase.auth.resetPasswordForEmail(email)
            print("EmailService: Successfully sent password reset email")
        } catch {
            print("EmailService: Error sending password reset email: \(error)")
            throw EmailError.sendFailed("Failed to send password reset email: \(error.localizedDescription)")
        }
    }
    
    // MARK: - Private Helper Methods
    
    private func buildWelcomeEmailData(
        user: User,
        temporaryPassword: String,
        approvedBy adminUser: User
    ) async throws -> EmailRequest {
        let appName = "Fezer Management System"
        let loginURL = "mfc://login" // Deep link to your app
        
        let subject = "Welcome to \(appName) - Your Account is Ready!"
        
        let htmlContent = """
        <!DOCTYPE html>
        <html>
        <head>
            <meta charset="utf-8">
            <meta name="viewport" content="width=device-width, initial-scale=1.0">
            <title>Welcome to \(appName)</title>
            <style>
                body { font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, Arial, sans-serif; line-height: 1.6; color: #333; margin: 0; padding: 0; }
                .container { max-width: 600px; margin: 0 auto; padding: 20px; }
                .header { background: linear-gradient(135deg, #667eea 0%, #764ba2 100%); color: white; padding: 30px 20px; text-align: center; border-radius: 8px 8px 0 0; }
                .content { background: white; padding: 30px; border: 1px solid #e1e5e9; }
                .credentials { background: #f8f9fa; padding: 20px; border-radius: 8px; margin: 20px 0; border-left: 4px solid #28a745; }
                .btn { display: inline-block; padding: 12px 24px; background: #007bff; color: white; text-decoration: none; border-radius: 6px; font-weight: 600; margin: 10px 0; }
                .footer { background: #f8f9fa; padding: 20px; text-align: center; color: #6c757d; font-size: 14px; border-radius: 0 0 8px 8px; }
                .security-note { background: #fff3cd; padding: 15px; border-radius: 6px; border-left: 4px solid #ffc107; margin: 20px 0; }
                .role-badge { display: inline-block; padding: 4px 12px; background: #6f42c1; color: white; border-radius: 12px; font-size: 12px; font-weight: 600; text-transform: uppercase; }
            </style>
        </head>
        <body>
            <div class="container">
                <div class="header">
                    <h1>🎉 Welcome to \(appName)!</h1>
                    <p>Your access request has been approved</p>
                </div>
                
                <div class="content">
                    <h2>Hello \(user.displayName),</h2>
                    
                    <p>Great news! Your access request has been approved by <strong>\(adminUser.displayName)</strong>.</p>
                    
                    <p>You've been granted <span class="role-badge">\(user.role.displayName)</span> access to our system.</p>
                    
                    <div class="credentials">
                        <h3>🔐 Your Login Credentials</h3>
                        <p><strong>Email:</strong> \(user.email)</p>
                        <p><strong>Temporary Password:</strong> <code style="background: #e9ecef; padding: 4px 8px; border-radius: 4px; font-family: monospace;">\(temporaryPassword)</code></p>
                    </div>
                    
                    <div class="security-note">
                        <h4>🔒 Important Security Information</h4>
                        <ul>
                            <li><strong>Change your password immediately</strong> after your first login</li>
                            <li>This temporary password will expire in 7 days</li>
                            <li>Never share your login credentials with others</li>
                            <li>Use a strong, unique password for your account</li>
                        </ul>
                    </div>
                    
                    <h3>🚀 Getting Started</h3>
                    <ol>
                        <li>Open the \(appName) mobile app</li>
                        <li>Tap "Sign In" and enter your credentials above</li>
                        <li>You'll be prompted to change your password on first login</li>
                        <li>Complete your profile setup</li>
                        <li>Start using the app!</li>
                    </ol>
                    
                    <div style="text-align: center; margin: 30px 0;">
                        <a href="\(loginURL)" class="btn">Open App & Sign In</a>
                    </div>
                    
                    <h3>📱 App Features You Can Access</h3>
                    <ul>
                        \(getRoleFeatures(for: user.role))
                    </ul>
                    
                    <p>If you have any questions or need assistance, please contact your administrator or reply to this email.</p>
                    
                    <p>Welcome aboard!</p>
                    <p><strong>The \(appName) Team</strong></p>
                </div>
                
                <div class="footer">
                    <p>This email was sent because your access request was approved by \(adminUser.displayName).</p>
                    <p>For security reasons, please do not reply to this email with your password.</p>
                </div>
            </div>
        </body>
        </html>
        """
        
        let textContent = """
        Welcome to \(appName)!
        
        Hello \(user.displayName),
        
        Your access request has been approved by \(adminUser.displayName).
        You've been granted \(user.role.displayName) access to our system.
        
        LOGIN CREDENTIALS:
        Email: \(user.email)
        Temporary Password: \(temporaryPassword)
        
        IMPORTANT SECURITY INFORMATION:
        - Change your password immediately after your first login
        - This temporary password will expire in 7 days
        - Never share your login credentials with others
        - Use a strong, unique password for your account
        
        GETTING STARTED:
        1. Open the \(appName) mobile app
        2. Tap "Sign In" and enter your credentials above
        3. You'll be prompted to change your password on first login
        4. Complete your profile setup
        5. Start using the app!
        
        If you have any questions or need assistance, please contact your administrator.
        
        Welcome aboard!
        The \(appName) Team
        """
        
        return EmailRequest(
            to: user.email,
            subject: subject,
            html: htmlContent,
            text: textContent,
            fromName: appName,
            replyTo: adminUser.email
        )
    }
    
    private func buildDenialEmailData(
        request: AccessRequest,
        deniedBy adminUser: User,
        reason: String?
    ) async throws -> EmailRequest {
        let appName = "Fezer Management System"
        let subject = "Access Request Update - \(appName)"
        
        let reasonSection = reason.map { reason in
            """
            <div style="background: #f8d7da; padding: 15px; border-radius: 6px; border-left: 4px solid #dc3545; margin: 20px 0;">
                <h4>Reason:</h4>
                <p>\(reason)</p>
            </div>
            """
        } ?? ""
        
        let htmlContent = """
        <!DOCTYPE html>
        <html>
        <head>
            <meta charset="utf-8">
            <meta name="viewport" content="width=device-width, initial-scale=1.0">
            <title>Access Request Update</title>
            <style>
                body { font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, Arial, sans-serif; line-height: 1.6; color: #333; margin: 0; padding: 0; }
                .container { max-width: 600px; margin: 0 auto; padding: 20px; }
                .header { background: #6c757d; color: white; padding: 30px 20px; text-align: center; border-radius: 8px 8px 0 0; }
                .content { background: white; padding: 30px; border: 1px solid #e1e5e9; }
                .footer { background: #f8f9fa; padding: 20px; text-align: center; color: #6c757d; font-size: 14px; border-radius: 0 0 8px 8px; }
            </style>
        </head>
        <body>
            <div class="container">
                <div class="header">
                    <h1>Access Request Update</h1>
                </div>
                
                <div class="content">
                    <h2>Hello \(request.displayName),</h2>
                    
                    <p>Thank you for your interest in accessing our \(appName).</p>
                    
                    <p>After careful review, we are unable to approve your access request at this time.</p>
                    
                    \(reasonSection)
                    
                    <p>If you believe this decision was made in error or if your circumstances have changed, you're welcome to submit a new access request in the future.</p>
                    
                    <p>Thank you for your understanding.</p>
                    <p><strong>The \(appName) Team</strong></p>
                </div>
                
                <div class="footer">
                    <p>This email was sent regarding your access request submitted on \(request.formattedCreatedAt).</p>
                </div>
            </div>
        </body>
        </html>
        """
        
        let textContent = """
        Access Request Update - \(appName)
        
        Hello \(request.displayName),
        
        Thank you for your interest in accessing our \(appName).
        
        After careful review, we are unable to approve your access request at this time.
        
        \(reason.map { "Reason: \($0)" } ?? "")
        
        If you believe this decision was made in error or if your circumstances have changed, you're welcome to submit a new access request in the future.
        
        Thank you for your understanding.
        The \(appName) Team
        """
        
        return EmailRequest(
            to: request.email,
            subject: subject,
            html: htmlContent,
            text: textContent,
            fromName: appName,
            replyTo: adminUser.email
        )
    }
    
    private func getRoleFeatures(for role: User.UserRole) -> String {
        switch role {
        case .admin:
            return """
            <li>Full system administration</li>
            <li>User management and access control</li>
            <li>Project oversight and reporting</li>
            <li>Tool and equipment management</li>
            <li>Financial tracking and budgets</li>
            <li>System settings and configuration</li>
            """
        case .developer:
            return """
            <li>Full admin-level access for configuration</li>
            <li>Feature flags and environment toggles</li>
            <li>Diagnostics and error logs</li>
            <li>Data model and schema insights</li>
            <li>Test data seeding tools</li>
            <li>Internal dashboards and performance metrics</li>
            """
        case .employee:
            return """
            <li>Time tracking and attendance</li>
            <li>Tool checkout and management</li>
            <li>Task and project assignments</li>
            <li>Progress reporting</li>
            <li>Team communication</li>
            <li>Document access and sharing</li>
            """
        case .client:
            return """
            <li>Project progress viewing</li>
            <li>Document and report access</li>
            <li>Communication with project team</li>
            <li>Invoice and billing information</li>
            <li>Project timeline updates</li>
            """
        }
    }
    
    private func createWelcomeNotification(for user: User) async throws {
        let notification = Notification(
            userId: user.id,
            title: "Welcome to Fezer!",
            message: "Your account has been activated. Check your email for login instructions.",
            type: .accessRequest
        )
        
        _ = try await NotificationService.shared.createNotification(notification)
    }
}

// MARK: - Email Errors
enum EmailError: LocalizedError {
    case sendFailed(String)
    case invalidTemplate
    case missingCredentials
    case configurationError
    
    var errorDescription: String? {
        switch self {
        case .sendFailed(let message):
            return "Failed to send email: \(message)"
        case .invalidTemplate:
            return "Invalid email template"
        case .missingCredentials:
            return "Email service credentials not configured"
        case .configurationError:
            return "Email service configuration error"
        }
    }
}

// MARK: - Email Models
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