-- USER MANAGEMENT SCHEMA MIGRATION

-- 1. Create schema
CREATE SCHEMA IF NOT EXISTS user_management;

-- 2. User roles enum
CREATE TYPE user_management.user_role AS ENUM ('admin', 'client', 'employee');

-- 3. Users table
CREATE TABLE user_management.users (
    id UUID PRIMARY KEY,
    email TEXT NOT NULL UNIQUE,
    first_name TEXT,
    last_name TEXT,
    role user_management.user_role NOT NULL,
    avatar_url TEXT,
    date_of_birth DATE,
    bio TEXT,
    department TEXT,
    company_name TEXT,
    start_date DATE,
    created_at TIMESTAMPTZ DEFAULT now(),
    updated_at TIMESTAMPTZ DEFAULT now()
);

-- 4. Position levels enum
CREATE TYPE user_management.position_level AS ENUM ('entry', 'mid', 'senior', 'executive');

-- 5. Positions table
CREATE TABLE user_management.positions (
    id UUID PRIMARY KEY,
    title TEXT NOT NULL,
    description TEXT,
    department TEXT,
    level user_management.position_level NOT NULL,
    created_by UUID REFERENCES user_management.users(id),
    created_at TIMESTAMPTZ DEFAULT now(),
    updated_at TIMESTAMPTZ DEFAULT now(),
    is_active BOOLEAN DEFAULT TRUE
);

-- 6. User position assignments table
CREATE TABLE user_management.user_position_assignments (
    id UUID PRIMARY KEY,
    user_id UUID NOT NULL REFERENCES user_management.users(id) ON DELETE CASCADE,
    position_id UUID NOT NULL REFERENCES user_management.positions(id) ON DELETE CASCADE,
    assigned_by UUID REFERENCES user_management.users(id),
    assigned_at TIMESTAMPTZ DEFAULT now(),
    is_primary BOOLEAN DEFAULT FALSE
);

-- 7. Phone type enum
CREATE TYPE user_management.phone_type AS ENUM ('mobile', 'work', 'home', 'other');

-- 8. Phone numbers table
CREATE TABLE user_management.phone_numbers (
    id UUID PRIMARY KEY,
    user_id UUID NOT NULL REFERENCES user_management.users(id) ON DELETE CASCADE,
    phone_number TEXT NOT NULL,
    phone_type user_management.phone_type NOT NULL DEFAULT 'mobile',
    is_primary BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMPTZ DEFAULT now(),
    updated_at TIMESTAMPTZ DEFAULT now()
);

-- 9. Credentials table
CREATE TABLE user_management.credentials (
    id UUID PRIMARY KEY,
    user_id UUID NOT NULL REFERENCES user_management.users(id) ON DELETE CASCADE,
    title TEXT NOT NULL,
    description TEXT,
    file_path TEXT NOT NULL,
    file_name TEXT NOT NULL,
    file_type TEXT NOT NULL,
    file_size INTEGER,
    issue_date DATE,
    expiry_date DATE,
    issuing_organization TEXT,
    created_at TIMESTAMPTZ DEFAULT now(),
    updated_at TIMESTAMPTZ DEFAULT now()
);

-- 10. Sessions table (optional, for login/session tracking)
CREATE TABLE user_management.sessions (
    id UUID PRIMARY KEY,
    user_id UUID NOT NULL REFERENCES user_management.users(id) ON DELETE CASCADE,
    session_token TEXT NOT NULL,
    created_at TIMESTAMPTZ DEFAULT now(),
    expires_at TIMESTAMPTZ
);

-- 11. Indexes for performance
CREATE INDEX idx_users_email ON user_management.users(email);
CREATE INDEX idx_phone_numbers_user_id ON user_management.phone_numbers(user_id);
CREATE INDEX idx_credentials_user_id ON user_management.credentials(user_id);
CREATE INDEX idx_user_position_assignments_user_id ON user_management.user_position_assignments(user_id); 