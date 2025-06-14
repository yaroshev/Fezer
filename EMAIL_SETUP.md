# Email Notification Setup Guide

## Overview

Your app now has a comprehensive email notification system that automatically sends welcome emails to approved users and denial notifications to rejected applicants.

## What's Implemented

### ✅ EmailService (`MFC/Core/Services/EmailService.swift`)
- **Welcome Emails**: Beautiful HTML emails with login credentials for approved users
- **Denial Emails**: Professional notifications for rejected requests
- **Password Reset**: Integration with Supabase auth for password resets
- **In-app Notifications**: Backup notifications if email fails

### ✅ Integration Points
- **AccessRequestManagementService**: Automatically sends emails on approval/denial
- **AccessRequestApprovalSheet**: Updated to pass admin user information
- **Supabase Edge Function**: Backend email processing

### ✅ Email Templates
- **Welcome Email Features**:
  - Professional HTML design with gradients and styling
  - Clear display of temporary password
  - Security instructions and password change reminders
  - Role-based feature lists
  - Deep link to open the app
  - Admin contact information

- **Denial Email Features**:
  - Professional notification
  - Optional reason for denial
  - Encouragement to reapply if circumstances change

## Setup Instructions

### 1. Deploy the Email Edge Function

```bash
# Deploy the edge function to Supabase
supabase functions deploy send-email

# Or deploy all functions
supabase functions deploy
```

### 2. Configure Environment Variables

In your Supabase Dashboard → Project Settings → Edge Functions, add these environment variables:

```bash
# Optional: SMTP Configuration (for production)
SMTP_HOSTNAME=smtp.gmail.com
SMTP_PORT=587
SMTP_USERNAME=your-email@gmail.com
SMTP_PASSWORD=your-app-password
FROM_EMAIL=noreply@yourdomain.com
```

### 3. Enable Edge Functions

Make sure Edge Functions are enabled in your Supabase project:
- Go to Edge Functions in your Supabase dashboard
- Enable the service if not already enabled

### 4. Test the System

1. **Submit an Access Request** from the app
2. **Approve the Request** as an admin
3. **Check the logs** in Supabase Functions dashboard to see the email output

## Current Behavior

### Development Mode (Default)
- **Email Content**: Logged to console/function logs
- **No Actual Sending**: SMTP is not configured by default
- **In-app Notifications**: Still created as backup
- **User Account**: Still created successfully

### Production Mode (With SMTP)
- **Real Emails**: Sent via configured SMTP server
- **Professional Templates**: Beautiful HTML emails
- **Backup Notifications**: In-app notifications as fallback

## Email Content Preview

### Welcome Email Includes:
- 🎉 Welcome header with app branding
- 👤 Personalized greeting with admin who approved
- 🔐 Login credentials (email + temporary password)
- 🔒 Security instructions and password change reminders
- 🚀 Step-by-step getting started guide
- 📱 Role-specific feature list
- 🔗 Deep link button to open the app
- 💬 Contact information for support

### Denial Email Includes:
- 📋 Professional notification
- 👤 Personalized with requester's name
- 📝 Optional reason for denial
- 🔄 Encouragement to reapply in the future
- 📞 Contact information

## Production Email Services

For production, replace the edge function's email logic with one of these services:

### Recommended Services:
1. **Resend** (Developer-friendly)
   ```bash
   npm install resend
   ```

2. **SendGrid** (Enterprise-ready)
   ```bash
   npm install @sendgrid/mail
   ```

3. **Mailgun** (Reliable delivery)
   ```bash
   npm install mailgun.js
   ```

4. **AWS SES** (Cost-effective)
   ```bash
   npm install @aws-sdk/client-ses
   ```

## Customization

### Update Email Templates
Edit the HTML templates in `EmailService.swift`:
- `buildWelcomeEmailData()` for welcome emails
- `buildDenialEmailData()` for denial emails

### Add More Email Types
1. Add new methods to `EmailService`
2. Update the edge function to handle new email types
3. Call from appropriate services

### Modify Styling
Update the CSS in the HTML templates to match your brand:
- Colors and gradients
- Fonts and typography
- Logo and branding elements

## Troubleshooting

### Email Not Sending
1. Check Supabase Functions logs
2. Verify edge function is deployed
3. Ensure environment variables are set
4. Check function authentication

### Email Content Issues
1. Check the function logs for email content
2. Verify HTML template formatting
3. Test with different email clients

### User Not Receiving Emails
1. Check spam/junk folders
2. Verify email address is correct
3. Check SMTP configuration
4. Look for bounce notifications

## Security Considerations

### Temporary Passwords
- 12-character secure passwords
- Include letters, numbers, and symbols
- Expire after 7 days (configurable in Supabase Auth)

### Email Security
- No passwords in email logs
- HTTPS for all email API calls
- Authenticated requests only
- Rate limiting in production

## Monitoring

### Key Metrics to Track
- Email delivery success rate
- Time from approval to email sent
- User login success after receiving email
- Bounce and complaint rates

### Logging
- All email attempts logged
- Success/failure status tracked
- Error details for debugging
- User actions tracked

## Future Enhancements

### Possible Additions
- 📧 Email templates for password resets
- 🔔 Weekly digest emails for admins
- 📊 Email analytics and tracking
- 🎨 Visual email template builder
- 🌐 Multi-language support
- 📱 SMS notifications as backup

Your email notification system is now ready to provide a professional onboarding experience for your users! 