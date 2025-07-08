-- NOTIFICATION MANAGEMENT SCHEMA MIGRATION

-- 1. Create schema
CREATE SCHEMA IF NOT EXISTS notification_management;

-- 2. Notification type enum
CREATE TYPE notification_management.notification_type AS ENUM (
    'swap_request', 'swap_response', 'tool_reminder', 'system_alert', 'access_request',
    'task_assigned', 'task_due_reminder', 'task_completed', 'task_overdue', 'task_updated',
    'task_comment', 'access_approved', 'access_denied', 'team_invite', 'project_assigned'
);

-- 3. Notifications table
CREATE TABLE notification_management.notifications (
    id UUID PRIMARY KEY,
    user_id UUID NOT NULL REFERENCES user_management.users(id) ON DELETE CASCADE,
    title TEXT NOT NULL,
    message TEXT NOT NULL,
    type notification_management.notification_type NOT NULL,
    related_id UUID,
    is_read BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMPTZ DEFAULT now()
);

-- 4. Notification settings table (per user, per type)
CREATE TABLE notification_management.notification_settings (
    id UUID PRIMARY KEY,
    user_id UUID NOT NULL REFERENCES user_management.users(id) ON DELETE CASCADE,
    type notification_management.notification_type NOT NULL,
    enabled BOOLEAN DEFAULT TRUE,
    updated_at TIMESTAMPTZ DEFAULT now(),
    UNIQUE (user_id, type)
);

-- 5. Indexes for performance
CREATE INDEX idx_notifications_user_id ON notification_management.notifications(user_id);
CREATE INDEX idx_notifications_type ON notification_management.notifications(type);
CREATE INDEX idx_notification_settings_user_id ON notification_management.notification_settings(user_id); 