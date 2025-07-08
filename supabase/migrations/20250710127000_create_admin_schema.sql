-- ADMIN SCHEMA MIGRATION

-- 1. Create schema
CREATE SCHEMA IF NOT EXISTS admin;

-- 2. Access requests table
CREATE TABLE admin.access_requests (
    id UUID PRIMARY KEY,
    first_name TEXT NOT NULL,
    last_name TEXT NOT NULL,
    email TEXT NOT NULL,
    phone_number TEXT,
    requested_role TEXT NOT NULL,
    message TEXT,
    status TEXT NOT NULL DEFAULT 'pending',
    created_at TIMESTAMPTZ DEFAULT now(),
    reviewed_at TIMESTAMPTZ,
    reviewed_by UUID REFERENCES user_management.users(id),
    admin_notes TEXT
);

-- 3. Approvals table (for tracking admin approvals/denials)
CREATE TABLE admin.approvals (
    id UUID PRIMARY KEY,
    access_request_id UUID NOT NULL REFERENCES admin.access_requests(id) ON DELETE CASCADE,
    approved BOOLEAN NOT NULL,
    reviewed_by UUID REFERENCES user_management.users(id),
    reviewed_at TIMESTAMPTZ DEFAULT now(),
    notes TEXT
);

-- 4. Audit logs table (for admin actions)
CREATE TABLE admin.audit_logs (
    id UUID PRIMARY KEY,
    user_id UUID REFERENCES user_management.users(id),
    action TEXT NOT NULL,
    target_id UUID,
    target_table TEXT,
    details TEXT,
    created_at TIMESTAMPTZ DEFAULT now()
);

-- 5. Indexes for performance
CREATE INDEX idx_access_requests_status ON admin.access_requests(status);
CREATE INDEX idx_approvals_access_request_id ON admin.approvals(access_request_id);
CREATE INDEX idx_audit_logs_user_id ON admin.audit_logs(user_id); 