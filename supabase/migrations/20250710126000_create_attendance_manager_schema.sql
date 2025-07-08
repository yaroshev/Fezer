-- ATTENDANCE MANAGER SCHEMA MIGRATION

-- 1. Create schema
CREATE SCHEMA IF NOT EXISTS attendance_manager;

-- 2. Clock-in sessions table
CREATE TABLE attendance_manager.clock_in_sessions (
    id UUID PRIMARY KEY,
    user_id UUID NOT NULL REFERENCES user_management.users(id) ON DELETE CASCADE,
    project_id UUID NOT NULL REFERENCES project_management.projects(id) ON DELETE CASCADE,
    clock_in_time TIMESTAMPTZ NOT NULL,
    clock_out_time TIMESTAMPTZ,
    selfie_photo_url TEXT,
    clock_out_photo_url TEXT,
    is_equipped BOOLEAN DEFAULT FALSE,
    notes TEXT,
    work_photo_urls TEXT[],
    created_at TIMESTAMPTZ DEFAULT now()
);

-- 3. Indexes for performance
CREATE INDEX idx_clock_in_sessions_user_id ON attendance_manager.clock_in_sessions(user_id);
CREATE INDEX idx_clock_in_sessions_project_id ON attendance_manager.clock_in_sessions(project_id);
CREATE INDEX idx_clock_in_sessions_clock_in_time ON attendance_manager.clock_in_sessions(clock_in_time); 