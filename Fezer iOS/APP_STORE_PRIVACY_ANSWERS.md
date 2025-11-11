# App Privacy Answers (Fezer iOS)

Use this as the source for App Store Connect “App Privacy” questionnaire.

## Data Collection
- Contact Info: Email (account), optional phone (profile)
- Identifiers: User ID (account), device identifiers for security/diagnostics (no advertising ID)
- User Content: Photos/videos you attach to tasks/reports; chat prompts in AI
- Contacts: Only contacts you select for invites/participants (not full address book)
- Location: Approx/precise location When In Use (map recentering, optional attendance verification)
- Usage Data: Product interaction, performance, diagnostics, crash logs

## Data Linked to the User
Linked: Account identifiers, contact info, user content, usage data, diagnostics.
Not linked: Aggregated analytics as configured by the org.

## Tracking
- We do not use data for tracking or cross‑app advertising.
- We do not use the advertising identifier (IDFA).
- NSUserTrackingUsageDescription is not present; Privacy Manifest `NSPrivacyTracking` is false.

## Third-Party Partners
- Supabase (US): primary application database and storage; access controlled with RLS and org policies.
- Google Generative Language API (Gemini): processes AI prompts and conversation context solely to return responses. No advertising usage. Configured to avoid provider-side training where supported.

## Purposes
- App Functionality: authentication, tasks, teams, projects, time, attachments, attendance.
- Product Improvement: performance and diagnostics to keep the service reliable and secure.
- Communications: account/service notices, support.

## User Options and Controls
- Permissions: Camera, Photos, Contacts, and Location are opt-in; revoke in iOS Settings.
- AI: Organizations can disable AI. If disabled or no runtime key is provisioned, the app remains functional without AI responses.
- Deletion: From iOS Settings → Delete Account triggers server-side deletion process; subject to legal retention and organizational policy.

## Data Retention
- Retained while providing services and as required by law. Organization admins govern retention of project/task records.
- Upon account deletion, personal data is removed/anonymized except where retention is required (e.g., audit/security).

## Contact
hello@fezer.app


