# Fezer Database Documentation

## Overview

This directory contains comprehensive documentation for the Fezer construction management system database. The system has been designed with **multitenancy** support to allow multiple construction companies to use the same infrastructure while maintaining complete data isolation.

## Database Architecture

### **Multitenancy Model**
- **Strategy**: Row Level Security (RLS) with `tenant_id` foreign keys
- **Primary Tenant**: Madness Forming Construction (all existing data)
- **Isolation Level**: Complete data separation between tenants
- **Schema**: PostgreSQL with Supabase extensions

### **Key Components**
1. **Core Business Tables** - Projects, tasks, tools, users
2. **Security Layer** - RLS policies for tenant isolation  
3. **Audit System** - Comprehensive logging and tracking
4. **File Management** - Drawings, attachments, credentials

## Quick Navigation

- [Schema Overview](./schema-overview.md) - High-level table relationships
- [Table Reference](./table-reference.md) - Detailed table documentation
- [Multitenancy Guide](./multitenancy-guide.md) - Tenant isolation implementation
- [Security Policies](./security-policies.md) - RLS and permissions
- [Migration History](./migrations/) - Database change tracking
- [API Reference](./api-reference.md) - Database functions and views

## File Structure

```
fezer database/
├── README.md                 # This file
├── database_schema.ts        # TypeScript type definitions
├── schema-overview.md        # Visual schema relationships
├── table-reference.md        # Detailed table documentation
├── multitenancy-guide.md     # Tenant implementation guide
├── security-policies.md      # RLS policies documentation
├── api-reference.md          # Functions and views
├── migrations/               # Migration scripts
│   ├── 001_initial_schema.sql
│   ├── 002_multitenancy.sql
│   └── migration-log.md
└── diagrams/                 # ERD and relationship diagrams
    ├── schema-erd.png
    └── tenant-isolation.png
```

## Database Schemas

### **api** (Primary Schema)
Contains all main application tables with tenant isolation:
- User management (users, positions, credentials)
- Project management (projects, phases, drawings)
- Task management (tasks, categories, templates, updates)
- Team management (teams, members, squads)
- Tool management (tools, logs)
- Administrative (access_requests, notifications)

### **public** (Utility Schema)  
Contains shared utilities and cross-tenant data:
- swap_requests
- access_request_stats (view)
- Utility functions

## Tenant Isolation

Every tenant-isolated table includes:
```sql
tenant_id UUID NOT NULL REFERENCES api.tenants(id)
```

**RLS Policies** ensure users can only access data for their tenant:
```sql
CREATE POLICY "tenant_isolation" ON api.{table_name}
    FOR ALL USING (tenant_id = current_tenant_id());
```

## Quick Start

### **For Developers**
1. Import types: `import { Database } from './fezer database/database_schema'`
2. Review [Table Reference](./table-reference.md) for field details
3. Check [Security Policies](./security-policies.md) for access patterns

### **For Database Admins**
1. Review [Migration History](./migrations/migration-log.md)
2. Check [Security Policies](./security-policies.md) for RLS implementation
3. Use [Multitenancy Guide](./multitenancy-guide.md) for new tenant setup

### **For API Developers**
1. Always include tenant context in queries
2. Use [API Reference](./api-reference.md) for available functions
3. Follow tenant isolation patterns in code

## Key Tables by Category

### **👥 User Management**
- `users` - User accounts and profiles
- `positions` - Job positions and roles  
- `user_positions` - Position assignments
- `user_credentials` - Certifications and licenses
- `access_requests` - New user approval workflow

### **🏗️ Project Management**  
- `projects` - Construction projects
- `project_phases` - Project timeline phases
- `project_drawings` - Technical drawings and blueprints
- `project_teams` - Team assignments to projects

### **✅ Task Management**
- `tasks` - Work items and assignments
- `task_categories` - Task classification
- `task_templates` - Reusable task templates
- `task_updates` - Progress tracking
- `task_attachments` - File attachments
- `task_checklist_items` - Subtask checklists

### **👥 Team Management**
- `teams` - Work teams
- `team_members` - Team membership
- `squads` - Sub-teams within teams

### **🔧 Tool Management**
- `tools` - Equipment and tool inventory
- `tool_logs` - Usage and maintenance history

### **🔔 System Tables**
- `tenants` - Company/tenant definitions
- `notifications` - User notifications
- `attendance` - Clock in/out tracking

## Data Relationships

The database follows a hierarchical structure:
```
tenant → users → teams → projects → tasks → attachments
     ↓          ↓              ↓
   tools    positions    drawings
```

## Security & Compliance

- **Row Level Security**: All tenant data is automatically filtered
- **Audit Logging**: All changes tracked with user attribution  
- **Data Encryption**: Sensitive data encrypted at rest and in transit
- **Access Control**: Role-based permissions with admin oversight

## Performance Considerations

- **Indexes**: All `tenant_id` columns are indexed for performance
- **Partitioning**: Large tables can be partitioned by tenant
- **Caching**: Frequent queries optimized with appropriate indexes
- **Monitoring**: Query performance tracked per tenant

---

**Last Updated**: January 2025  
**Database Version**: PostgreSQL 15 with Supabase  
**Multitenancy Status**: ✅ Implemented  
**Default Tenant**: Madness Forming Construction

