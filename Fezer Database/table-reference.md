# Table Reference Guide

## Core Tables Documentation

### **api.tenants**
**Purpose**: Company/organization management for multitenancy

| Column | Type | Constraints | Description |
|--------|------|-------------|-------------|
| id | UUID | PRIMARY KEY | Unique tenant identifier |
| name | TEXT | NOT NULL | Company display name |
| slug | TEXT | UNIQUE, NOT NULL | URL-friendly identifier |
| created_at | TIMESTAMPTZ | DEFAULT NOW() | Creation timestamp |
| updated_at | TIMESTAMPTZ | DEFAULT NOW() | Last update timestamp |
| is_active | BOOLEAN | DEFAULT true | Tenant status |
| settings | JSONB | DEFAULT '{}' | Tenant configuration |

**Relationships**: Referenced by all tenant-isolated tables
**Indexes**: Primary key, unique on slug

---

### **api.users**
**Purpose**: User accounts and profiles

| Column | Type | Constraints | Description |
|--------|------|-------------|-------------|
| id | STRING | PRIMARY KEY | User UUID (matches auth.users) |
| email | STRING | NOT NULL | User email address |
| first_name | STRING | NULL | User first name |
| last_name | STRING | NULL | User last name |
| role | STRING | NOT NULL | User role (admin, manager, employee) |
| company_name | STRING | NULL | Company name (for display) |
| phone_number | STRING | NULL | Contact phone number |
| avatar_url | STRING | NULL | Profile image URL |
| date_of_birth | STRING | NULL | Birth date (YYYY-MM-DD) |
| bio | STRING | NULL | User biography |
| department | STRING | NULL | Department/division |
| position | STRING | NULL | Job position title |
| start_date | STRING | NULL | Employment start date |
| is_active | BOOLEAN | DEFAULT true | User active status |
| created_at | TIMESTAMPTZ | DEFAULT NOW() | Account creation |
| updated_at | TIMESTAMPTZ | DEFAULT NOW() | Last profile update |
| **tenant_id** | **UUID** | **NOT NULL, FK** | **Tenant association** |

**Key Relationships**:
- `tenant_id` → `api.tenants(id)`
- Referenced by most tables via user assignments

**Indexes**: 
- Primary key on id
- Index on tenant_id
- Index on email

---

### **api.projects**
**Purpose**: Construction project management

| Column | Type | Constraints | Description |
|--------|------|-------------|-------------|
| id | STRING | PRIMARY KEY | Project UUID |
| name | STRING | NOT NULL | Project name |
| description | STRING | NULL | Project description |
| location | STRING | NULL | Physical location/address |
| assigned_manager_id | STRING | FK | Project manager user ID |
| client_id | STRING | FK | Client user ID |
| is_active | BOOLEAN | DEFAULT true | Project status |
| created_at | TIMESTAMPTZ | DEFAULT NOW() | Creation timestamp |
| **tenant_id** | **UUID** | **NOT NULL, FK** | **Tenant association** |

**Key Relationships**:
- `tenant_id` → `api.tenants(id)`
- `assigned_manager_id` → `api.users(id)`
- `client_id` → `api.users(id)`
- Referenced by: tasks, project_phases, project_drawings, tools

**Business Rules**:
- Manager and client must belong to same tenant
- Soft delete via is_active flag

---

### **api.tasks**
**Purpose**: Work items and task management

| Column | Type | Constraints | Description |
|--------|------|-------------|-------------|
| id | STRING | PRIMARY KEY | Task UUID |
| title | STRING | NOT NULL | Task title |
| description | STRING | NULL | Detailed description |
| status | STRING | DEFAULT 'pending' | Task status |
| priority | STRING | NULL | Priority level |
| project_id | STRING | FK | Associated project |
| assigned_to | STRING | FK | Assigned user |
| created_by | STRING | NOT NULL, FK | Task creator |
| category_id | STRING | FK | Task category |
| template_id | STRING | FK | Source template |
| due_date | STRING | NULL | Due date (ISO format) |
| estimated_hours | NUMBER | NULL | Time estimate |
| actual_hours | NUMBER | NULL | Actual time spent |
| location | STRING | NULL | Work location |
| instructions | STRING | NULL | Work instructions |
| materials_needed | STRING | NULL | Required materials |
| safety_requirements | STRING | NULL | Safety notes |
| dependencies | STRING | NULL | Task dependencies |
| annotation_x | NUMBER | NULL | Drawing annotation X |
| annotation_y | NUMBER | NULL | Drawing annotation Y |
| layer_id | STRING | FK | Drawing layer reference |
| task_photo_id | STRING | FK | Reference photo |
| is_active | BOOLEAN | DEFAULT true | Task status |
| completed_at | TIMESTAMPTZ | NULL | Completion timestamp |
| created_at | TIMESTAMPTZ | DEFAULT NOW() | Creation timestamp |
| updated_at | TIMESTAMPTZ | DEFAULT NOW() | Last update |
| **tenant_id** | **UUID** | **NOT NULL, FK** | **Tenant association** |

**Key Relationships**:
- `tenant_id` → `api.tenants(id)`
- `project_id` → `api.projects(id)`
- `assigned_to` → `api.users(id)`
- `created_by` → `api.users(id)`
- `category_id` → `api.task_categories(id)`
- `template_id` → `api.task_templates(id)`

**Business Rules**:
- All referenced users must belong to same tenant
- Project must belong to same tenant
- Status transitions logged in task_updates

---

### **api.teams**
**Purpose**: Work team organization

| Column | Type | Constraints | Description |
|--------|------|-------------|-------------|
| id | STRING | PRIMARY KEY | Team UUID |
| name | STRING | NOT NULL | Team name |
| description | STRING | NULL | Team description |
| created_by | STRING | NOT NULL, FK | Team creator |
| created_at | TIMESTAMPTZ | DEFAULT NOW() | Creation timestamp |
| updated_at | TIMESTAMPTZ | DEFAULT NOW() | Last update |
| **tenant_id** | **UUID** | **NOT NULL, FK** | **Tenant association** |

**Key Relationships**:
- `tenant_id` → `api.tenants(id)`
- `created_by` → `api.users(id)`
- Referenced by: team_members, squads, project_teams

---

### **api.team_members**
**Purpose**: Team membership management

| Column | Type | Constraints | Description |
|--------|------|-------------|-------------|
| id | STRING | PRIMARY KEY | Membership UUID |
| team_id | STRING | NOT NULL, FK | Team reference |
| user_id | STRING | NOT NULL, FK | User reference |
| role | ENUM | DEFAULT 'member' | Team role (leader/member) |
| joined_at | TIMESTAMPTZ | DEFAULT NOW() | Join timestamp |
| **tenant_id** | **UUID** | **NOT NULL, FK** | **Tenant association** |

**Key Relationships**:
- `tenant_id` → `api.tenants(id)`
- `team_id` → `api.teams(id)`
- `user_id` → `api.users(id)`

**Business Rules**:
- User and team must belong to same tenant
- Unique constraint on (team_id, user_id)

---

### **api.tools**
**Purpose**: Tool and equipment inventory

| Column | Type | Constraints | Description |
|--------|------|-------------|-------------|
| id | STRING | PRIMARY KEY | Tool UUID |
| name | STRING | NOT NULL | Tool name |
| category | STRING | NULL | Tool category |
| qr_code | STRING | UNIQUE | QR code identifier |
| serial_number | STRING | NULL | Manufacturer serial |
| status | STRING | DEFAULT 'available' | Tool status |
| assigned_to | STRING | FK | Current assignee |
| project_id | STRING | FK | Current project |
| purchase_price | NUMBER | NULL | Purchase cost |
| created_at | TIMESTAMPTZ | DEFAULT NOW() | Creation timestamp |
| **tenant_id** | **UUID** | **NOT NULL, FK** | **Tenant association** |

**Key Relationships**:
- `tenant_id` → `api.tenants(id)`
- `assigned_to` → `api.users(id)`
- `project_id` → `api.projects(id)`
- Referenced by: tool_logs

**Business Rules**:
- QR codes must be unique across system
- Assigned user and project must belong to same tenant

---

### **api.access_requests**
**Purpose**: New user access request workflow

| Column | Type | Constraints | Description |
|--------|------|-------------|-------------|
| id | STRING | PRIMARY KEY | Request UUID |
| email | STRING | NOT NULL | Requester email |
| first_name | STRING | NOT NULL | First name |
| last_name | STRING | NOT NULL | Last name |
| message | STRING | NOT NULL | Request message |
| phone_number | STRING | NULL | Contact phone |
| requested_role | STRING | NOT NULL | Desired role |
| status | STRING | DEFAULT 'pending' | Request status |
| reviewed_by | STRING | FK | Reviewing admin |
| reviewed_at | TIMESTAMPTZ | NULL | Review timestamp |
| admin_notes | STRING | NULL | Admin comments |
| created_at | TIMESTAMPTZ | DEFAULT NOW() | Request timestamp |
| **tenant_id** | **UUID** | **NOT NULL, FK** | **Target tenant** |

**Key Relationships**:
- `tenant_id` → `api.tenants(id)`
- `reviewed_by` → `api.users(id)`

**Business Rules**:
- Reviewing admin must belong to target tenant
- Status: pending → approved/denied

---

## Supporting Tables

### **api.task_categories**
Task classification system with tenant isolation.

### **api.task_templates**  
Reusable task templates for standardization.

### **api.task_updates**
Progress tracking and status change history.

### **api.task_attachments**
File attachments linked to tasks.

### **api.project_drawings**
Technical drawings and blueprints.

### **api.user_credentials**
Professional certifications and licenses.

### **api.notifications**
User notification system.

### **api.attendance**
Clock in/out tracking system.

---

## Views

### **api.tasks_detailed**
Denormalized view combining task data with user names, project info, and category details for efficient querying.

---

## Key Patterns

### **Tenant Isolation**
Every business table includes `tenant_id UUID NOT NULL` with foreign key to `api.tenants(id)`.

### **Audit Fields**
Standard timestamps: `created_at`, `updated_at`, and user attribution fields.

### **Soft Deletes**
Most tables use `is_active` boolean instead of hard deletes.

### **User References**
All user foreign keys reference `api.users(id)` with same-tenant validation.

---

**Last Updated**: January 2025  
**Schema Version**: v2.0 (Multitenant)

