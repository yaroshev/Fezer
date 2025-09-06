# Database Schema Overview

## High-Level Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                        FEZER DATABASE                          │
│                   (Multitenant Architecture)                   │
└─────────────────────────────────────────────────────────────────┘

┌─────────────────┐    ┌─────────────────────────────────────────┐
│   api SCHEMA    │    │            public SCHEMA                │
│  (Main Tables)  │    │         (Shared Utilities)              │
│                 │    │                                         │
│ • tenants       │    │ • swap_requests                         │
│ • users         │    │ • access_request_stats (view)           │
│ • projects      │    │ • utility functions                     │
│ • tasks         │    │                                         │
│ • teams         │    │                                         │
│ • tools         │    │                                         │
│ • ...           │    │                                         │
└─────────────────┘    └─────────────────────────────────────────┘
```

## Entity Relationship Diagram

### **Core Business Entities**

```
                    ┌──────────────┐
                    │   TENANTS    │
                    │              │
                    │ • id         │
                    │ • name       │
                    │ • slug       │
                    │ • settings   │
                    └──────┬───────┘
                           │
                           │ (1:N) All business data
                           │
         ┌─────────────────┼─────────────────┐
         │                 │                 │
         ▼                 ▼                 ▼
┌──────────────┐  ┌─────────────┐   ┌─────────────┐
│    USERS     │  │  PROJECTS   │   │    TEAMS    │
│              │  │             │   │             │
│ • id         │  │ • id        │   │ • id        │
│ • email      │  │ • name      │   │ • name      │
│ • role       │  │ • location  │   │ • created_by│
│ • tenant_id  │  │ • tenant_id │   │ • tenant_id │
└──────┬───────┘  └──────┬──────┘   └──────┬──────┘
       │                 │                 │
       │ (1:N)           │ (1:N)           │ (N:M via team_members)
       │                 │                 │
       ▼                 ▼                 ▼
┌──────────────┐  ┌─────────────┐   ┌─────────────┐
│    TASKS     │  │    TOOLS    │   │TEAM_MEMBERS │
│              │  │             │   │             │
│ • id         │  │ • id        │   │ • team_id   │
│ • title      │  │ • name      │   │ • user_id   │
│ • project_id │  │ • status    │   │ • role      │
│ • assigned_to│  │ • tenant_id │   │ • tenant_id │
│ • tenant_id  │  │             │   │             │
└──────────────┘  └─────────────┘   └─────────────┘
```

## Table Categories

### **🏗️ Foundation Layer**
Core system tables that establish the multitenant foundation:

```
api.tenants          ← Root of all tenant data
├── api.users        ← User accounts and profiles  
├── api.positions    ← Job positions and roles
└── api.access_requests ← User onboarding workflow
```

### **📋 Project Management Layer**
Construction project organization and tracking:

```
api.projects
├── api.project_phases    ← Timeline phases
├── api.project_drawings  ← Technical blueprints
├── api.project_teams     ← Team assignments
└── api.project_stats     ← Analytics data
```

### **✅ Task Management Layer**  
Work breakdown and assignment system:

```
api.tasks                 ← Core work items
├── api.task_categories   ← Classification system
├── api.task_templates    ← Reusable templates
├── api.task_updates      ← Progress tracking
├── api.task_attachments  ← File attachments
├── api.task_checklist_items ← Subtasks
├── api.task_checklist_templates ← Template checklists
└── api.task_drawings     ← Technical drawings
```

### **👥 Team Management Layer**
Organizational structure and collaboration:

```
api.teams
├── api.team_members      ← Team membership
├── api.squads           ← Sub-teams
└── api.squad_members    ← Squad membership
```

### **🔧 Asset Management Layer**
Equipment and tool tracking:

```
api.tools                ← Equipment inventory
└── api.tool_logs        ← Usage history
```

### **👤 User Management Layer**
Extended user data and credentials:

```
api.user_credentials     ← Certifications
├── api.user_positions   ← Position assignments
└── api.attendance       ← Time tracking
```

### **🔔 System Layer**
Platform utilities and notifications:

```
api.notifications        ← User alerts
├── api.drawing_annotations ← Drawing markups
└── public.swap_requests  ← Tool exchange requests
```

## Data Flow Patterns

### **Hierarchical Relationships**
```
tenant → company → users → teams → projects → tasks → attachments
     ↓                   ↓              ↓
   settings          credentials     drawings
```

### **Cross-Cutting Concerns**
```
Users ←→ Tasks (assignments)
Users ←→ Tools (assignments) 
Users ←→ Projects (management)
Users ←→ Teams (membership)
```

## Tenant Isolation Implementation

### **Every Business Table Pattern**
```sql
CREATE TABLE api.{table_name} (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    -- ... business columns ...
    tenant_id UUID NOT NULL REFERENCES api.tenants(id),
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- Automatic tenant filtering
CREATE POLICY "tenant_isolation" ON api.{table_name}
    FOR ALL USING (tenant_id = current_tenant_id());

-- Performance optimization  
CREATE INDEX idx_{table_name}_tenant_id ON api.{table_name}(tenant_id);
```

## Key Relationships

### **Foreign Key Constraints**
All cross-table references enforce same-tenant validation:

```sql
-- Example: Task assignment must be same tenant
ALTER TABLE api.tasks 
ADD CONSTRAINT fk_tasks_assigned_user_same_tenant
CHECK (
    (SELECT tenant_id FROM api.users WHERE id = assigned_to) = tenant_id
);
```

### **Reference Integrity**
- Users can only be assigned to projects/tasks within their tenant
- Tools can only be assigned to users within their tenant  
- Team memberships respect tenant boundaries
- All file attachments scoped to tenant

## Views and Functions

### **api.tasks_detailed** (View)
Denormalized task view with related data:
```sql
CREATE VIEW api.tasks_detailed AS
SELECT 
    t.*,
    u_assigned.first_name || ' ' || u_assigned.last_name AS assigned_full_name,
    u_creator.first_name || ' ' || u_creator.last_name AS creator_full_name,
    p.name AS project_name,
    tc.name AS category_name,
    tc.color AS category_color,
    tc.icon AS category_icon
FROM api.tasks t
LEFT JOIN api.users u_assigned ON t.assigned_to = u_assigned.id
LEFT JOIN api.users u_creator ON t.created_by = u_creator.id  
LEFT JOIN api.projects p ON t.project_id = p.id
LEFT JOIN api.task_categories tc ON t.category_id = tc.id;
```

### **Helper Functions**
```sql
-- Get current user's tenant
current_tenant_id() → UUID

-- Check admin privileges  
is_admin(user_id) → BOOLEAN

-- File URL generators
get_avatar_url(user_id) → TEXT
get_credential_url(file_path) → TEXT
```

## Indexing Strategy

### **Primary Indexes**
Every tenant-isolated table:
```sql
-- Tenant filtering (most important)
CREATE INDEX idx_{table}_tenant_id ON api.{table}(tenant_id);

-- Common query patterns
CREATE INDEX idx_{table}_tenant_created ON api.{table}(tenant_id, created_at DESC);
CREATE INDEX idx_{table}_tenant_status ON api.{table}(tenant_id, status);
```

### **Specialized Indexes**
```sql
-- Users
CREATE INDEX idx_users_tenant_email ON api.users(tenant_id, email);
CREATE INDEX idx_users_tenant_role ON api.users(tenant_id, role);

-- Tasks  
CREATE INDEX idx_tasks_tenant_project ON api.tasks(tenant_id, project_id);
CREATE INDEX idx_tasks_tenant_assigned ON api.tasks(tenant_id, assigned_to);
CREATE INDEX idx_tasks_tenant_status ON api.tasks(tenant_id, status);

-- Tools
CREATE INDEX idx_tools_tenant_status ON api.tools(tenant_id, status);
CREATE INDEX idx_tools_qr_code ON api.tools(qr_code) WHERE qr_code IS NOT NULL;
```

## Security Model

### **Row Level Security (RLS)**
```
┌─────────────────────────────────────┐
│           APPLICATION LAYER          │
│  (Services, Controllers, Views)     │
└─────────────────┬───────────────────┘
                  │ All queries include user context
                  ▼
┌─────────────────────────────────────┐
│           SUPABASE AUTH             │
│        (User Authentication)       │
└─────────────────┬───────────────────┘
                  │ Sets auth.uid()
                  ▼
┌─────────────────────────────────────┐
│           RLS POLICIES              │
│     (Automatic Tenant Filtering)   │
│                                     │
│ current_tenant_id() = user.tenant_id│
└─────────────────┬───────────────────┘
                  │ Filtered queries only
                  ▼
┌─────────────────────────────────────┐
│           DATABASE TABLES           │
│        (Tenant-Isolated Data)      │
└─────────────────────────────────────┘
```

### **Permission Levels**
1. **Tenant Isolation**: Complete data separation via RLS
2. **Role-Based Access**: Admin/Manager/Employee permissions within tenant
3. **Resource-Specific**: Project/team/task level permissions

---

## Migration History

### **v1.0 → v2.0 (Multitenancy)**
- Added `api.tenants` table
- Added `tenant_id` to all business tables  
- Migrated existing data to "Madness Forming Construction" tenant
- Implemented RLS policies
- Created tenant-aware indexes
- Updated application services for tenant context

### **Current State**
- **Schema Version**: v2.0 (Multitenant)
- **Tables**: 23 core tables + 3 views
- **Tenant Isolation**: ✅ Complete
- **Default Tenant**: Madness Forming Construction
- **Performance**: ✅ Optimized with proper indexing

---

**Last Updated**: January 2025  
**Database Engine**: PostgreSQL 15 + Supabase  
**Architecture**: Multitenant with RLS  
**Status**: Production Ready

