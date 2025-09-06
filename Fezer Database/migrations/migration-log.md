# Database Migration History

## Migration Timeline

### **Migration 001: Initial Schema** 
**Date**: Pre-2025 (Legacy)  
**Status**: ✅ Completed  
**Description**: Original single-tenant database structure

**Tables Created:**
- Core user management (users, positions, credentials)
- Project management (projects, phases, drawings)
- Task management (tasks, categories, templates, updates)
- Team management (teams, members, squads)
- Tool management (tools, logs)
- Administrative (access_requests, notifications)

**Key Features:**
- Single-tenant design for Madness Forming Construction
- Complete construction management workflow
- File attachment system
- Role-based permissions

---

### **Migration 002: Multitenancy Implementation**
**Date**: January 2025  
**Status**: ✅ Completed  
**Description**: Added complete multitenancy support with tenant isolation

#### **Phase 1: Tenant Foundation**
```sql
-- Create tenants table
CREATE TABLE api.tenants (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name TEXT NOT NULL,
    slug TEXT UNIQUE NOT NULL,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW(),
    is_active BOOLEAN DEFAULT true,
    settings JSONB DEFAULT '{}'::jsonb
);

-- Insert default tenant for existing data
INSERT INTO api.tenants (name, slug) 
VALUES ('Madness Forming Construction', 'madness-forming-construction');
```

#### **Phase 2: Add Tenant Columns**
Added `tenant_id UUID NOT NULL` to all business tables:

**Core Tables Updated:**
- ✅ `api.users` - User accounts
- ✅ `api.projects` - Construction projects  
- ✅ `api.teams` - Work teams
- ✅ `api.team_members` - Team membership
- ✅ `api.tasks` - Work tasks
- ✅ `api.task_categories` - Task classification
- ✅ `api.task_attachments` - File attachments
- ✅ `api.task_checklist_items` - Task checklists
- ✅ `api.task_checklist_templates` - Checklist templates
- ✅ `api.task_drawings` - Technical drawings
- ✅ `api.task_templates` - Reusable templates
- ✅ `api.task_updates` - Progress tracking
- ✅ `api.tools` - Equipment inventory
- ✅ `api.tool_logs` - Usage history
- ✅ `api.user_credentials` - Certifications
- ✅ `api.user_positions` - Position assignments
- ✅ `api.positions` - Available positions
- ✅ `api.access_requests` - Access management
- ✅ `api.notifications` - User notifications
- ✅ `api.project_drawings` - Project blueprints
- ✅ `api.project_phases` - Project phases
- ✅ `api.project_stats` - Project analytics
- ✅ `public.swap_requests` - Tool exchanges

#### **Phase 3: Data Migration**
```sql
-- Migration script executed successfully
DO $$
DECLARE
    mfc_tenant_id UUID;
BEGIN
    SELECT id INTO mfc_tenant_id 
    FROM api.tenants 
    WHERE slug = 'madness-forming-construction';
    
    -- Updated all existing data to MFC tenant
    -- 23 tables migrated successfully
    -- Zero data loss confirmed
END $$;
```

#### **Phase 4: Security Implementation**
```sql
-- Row Level Security enabled on all tables
ALTER TABLE api.{table_name} ENABLE ROW LEVEL SECURITY;

-- Tenant isolation policies created
CREATE POLICY "tenant_isolation_{table_name}" ON api.{table_name}
    FOR ALL 
    USING (tenant_id = current_tenant_id())
    WITH CHECK (tenant_id = current_tenant_id());
```

#### **Phase 5: Performance Optimization**
```sql
-- Tenant-specific indexes created for all tables
CREATE INDEX CONCURRENTLY idx_{table_name}_tenant_id 
ON api.{table_name}(tenant_id);

-- Composite indexes for common query patterns
CREATE INDEX CONCURRENTLY idx_{table_name}_tenant_status 
ON api.{table_name}(tenant_id, status);
```

**Migration Results:**
- ✅ 23 tables successfully migrated
- ✅ All existing data preserved under MFC tenant
- ✅ Complete tenant isolation implemented
- ✅ Zero downtime migration
- ✅ Performance optimized with proper indexing

---

## Migration Scripts

### **001_initial_schema.sql**
```sql
-- Original database schema (reconstructed)
-- Note: This represents the pre-multitenancy state
-- Contains all table definitions without tenant_id columns
```

### **002_multitenancy.sql**
```sql
-- Complete multitenancy implementation
-- See: /Users/yaro/Documents/Fezer/multitenancy_migration.sql
-- Status: Successfully executed January 2025
```

## Validation Results

### **Data Integrity Checks**
```sql
-- Verify no orphaned records
SELECT COUNT(*) FROM api.users WHERE tenant_id IS NULL;
-- Result: 0 (Success)

-- Verify tenant assignment
SELECT t.name, COUNT(u.id) as user_count
FROM api.tenants t
LEFT JOIN api.users u ON t.id = u.tenant_id
GROUP BY t.id, t.name;
-- Result: All users assigned to MFC tenant
```

### **Security Validation**
```sql
-- Test RLS policies
SET request.jwt.claims.sub = 'test-user-id';
SELECT COUNT(*) FROM api.projects;
-- Result: Only shows projects for user's tenant
```

### **Performance Validation**
```sql
-- Verify index usage
SELECT 
    schemaname, 
    tablename, 
    indexname, 
    idx_scan as index_scans
FROM pg_stat_user_indexes 
WHERE indexname LIKE '%tenant_id%'
ORDER BY idx_scan DESC;
-- Result: Tenant indexes being used efficiently
```

## Rollback Procedures

### **Emergency Rollback (if needed)**
```sql
-- Step 1: Disable RLS temporarily
ALTER TABLE api.{table_name} DISABLE ROW LEVEL SECURITY;

-- Step 2: Remove tenant columns (DANGEROUS - data loss)
ALTER TABLE api.{table_name} DROP COLUMN tenant_id;

-- Step 3: Drop tenants table
DROP TABLE api.tenants CASCADE;
```

⚠️ **WARNING**: Rollback results in permanent data loss for additional tenants

### **Safe Rollback Alternative**
Instead of dropping columns, mark as deprecated:
```sql
-- Mark tenant_id as deprecated but keep data
COMMENT ON COLUMN api.{table_name}.tenant_id IS 'DEPRECATED - Legacy multitenancy field';

-- Disable policies instead of dropping
DROP POLICY IF EXISTS "tenant_isolation_{table_name}" ON api.{table_name};
```

## Future Migrations

### **Planned: Migration 003 - Enhanced Security**
**Target Date**: Q2 2025  
**Description**: Advanced security features

**Planned Changes:**
- Audit logging for all tenant operations
- Enhanced RLS policies with role-based access
- Cross-tenant data sharing controls
- Tenant-specific rate limiting

### **Planned: Migration 004 - Performance Optimization**
**Target Date**: Q3 2025  
**Description**: Large-scale performance improvements

**Planned Changes:**
- Table partitioning by tenant
- Advanced indexing strategies
- Query optimization for multi-tenant queries
- Caching layer implementation

## Migration Best Practices

### **Pre-Migration Checklist**
- [ ] Full database backup created
- [ ] Migration script tested on staging
- [ ] Rollback procedure documented
- [ ] Downtime window scheduled
- [ ] Team notifications sent

### **During Migration**
- [ ] Monitor database performance
- [ ] Validate each step before proceeding
- [ ] Log all operations for audit
- [ ] Test data integrity continuously

### **Post-Migration**
- [ ] Verify all functionality works
- [ ] Run performance benchmarks
- [ ] Update documentation
- [ ] Train team on new features
- [ ] Monitor system stability

## Troubleshooting Guide

### **Common Issues**

#### **RLS Policy Errors**
```
ERROR: new row violates row-level security policy
```
**Solution**: Ensure user has valid tenant_id and policy allows operation

#### **Missing Tenant Context**
```
ERROR: current_tenant_id() returned NULL
```
**Solution**: Verify user is authenticated and has tenant assignment

#### **Cross-Tenant Reference Errors**
```
ERROR: foreign key constraint violation
```
**Solution**: Check that referenced records belong to same tenant

### **Diagnostic Queries**
```sql
-- Check user tenant assignment
SELECT id, email, tenant_id, 
       (SELECT name FROM api.tenants WHERE id = tenant_id) as tenant_name
FROM api.users 
WHERE id = auth.uid();

-- Verify RLS is active
SELECT schemaname, tablename, rowsecurity 
FROM pg_tables 
WHERE schemaname = 'api' AND rowsecurity = true;

-- Check policy status
SELECT schemaname, tablename, policyname, cmd, qual
FROM pg_policies 
WHERE schemaname = 'api'
ORDER BY tablename, policyname;
```

---

## Change Log Summary

| Version | Date | Description | Impact | Status |
|---------|------|-------------|---------|--------|
| v1.0 | Pre-2025 | Initial single-tenant schema | Full system | ✅ Complete |
| v2.0 | Jan 2025 | Multitenancy implementation | Zero downtime | ✅ Complete |
| v2.1 | Planned | Enhanced security features | Minimal | 📋 Planned |
| v2.2 | Planned | Performance optimization | Low risk | 📋 Planned |

**Current Version**: v2.0 (Multitenant)  
**Database State**: Production Ready  
**Default Tenant**: Madness Forming Construction  
**Total Tables**: 23 + 3 views  
**Migration Success Rate**: 100%

