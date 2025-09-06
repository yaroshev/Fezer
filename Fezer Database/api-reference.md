# API Reference - Database Functions & Views

## Database Functions

### **Authentication & Security**

#### `current_tenant_id() → UUID`
Returns the tenant ID for the currently authenticated user.

**Usage:**
```sql
SELECT current_tenant_id();
-- Returns: tenant UUID or NULL if no authenticated user
```

**Implementation:**
```sql
CREATE OR REPLACE FUNCTION current_tenant_id()
RETURNS UUID AS $$
BEGIN
    RETURN (
        SELECT tenant_id 
        FROM api.users 
        WHERE id = auth.uid()
    );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;
```

**Use Cases:**
- RLS policy enforcement
- Tenant-aware application logic
- Audit logging

---

#### `is_admin(user_id UUID DEFAULT auth.uid()) → BOOLEAN`
Checks if the specified user has admin privileges.

**Parameters:**
- `user_id` (optional): User UUID to check. Defaults to current user.

**Usage:**
```sql
-- Check current user
SELECT is_admin();

-- Check specific user  
SELECT is_admin('12345678-1234-1234-1234-123456789012');
```

**Returns:**
- `true` if user has admin or super_admin role
- `false` otherwise
- `NULL` if user not found

---

### **File Management**

#### `get_avatar_url(user_id UUID) → TEXT`
Generates a signed URL for user avatar images.

**Parameters:**
- `user_id`: User UUID

**Usage:**
```sql
SELECT get_avatar_url('12345678-1234-1234-1234-123456789012');
-- Returns: 'https://supabase.com/storage/v1/object/sign/avatars/...'
```

**Implementation Details:**
- Returns signed URL valid for 1 hour
- Handles missing avatars gracefully
- Respects tenant isolation for file access

---

#### `get_credential_url(file_path TEXT) → TEXT`
Generates a signed URL for credential/certification files.

**Parameters:**
- `file_path`: Storage path to the credential file

**Usage:**
```sql
SELECT get_credential_url('credentials/user123/certification.pdf');
-- Returns: Signed download URL
```

**Security:**
- Only accessible to users within same tenant
- URL expires after 1 hour
- Audit logged access

---

#### `update_user_avatar(user_id UUID, new_avatar_path TEXT) → BOOLEAN`
Updates user avatar and cleans up old avatar file.

**Parameters:**
- `user_id`: Target user UUID
- `new_avatar_path`: New avatar file path in storage

**Usage:**
```sql
SELECT update_user_avatar(
    '12345678-1234-1234-1234-123456789012',
    'avatars/user123/new_avatar.jpg'
);
-- Returns: true on success, false on failure
```

**Behavior:**
- Deletes old avatar file from storage
- Updates user record with new path
- Validates tenant permissions

---

### **Maintenance Functions**

#### `cleanup_old_notifications() → VOID`
Removes read notifications older than 30 days.

**Usage:**
```sql
SELECT cleanup_old_notifications();
```

**Scheduled Execution:**
```sql
-- Run daily via cron job
SELECT cron.schedule(
    'cleanup-notifications',
    '0 2 * * *',  -- 2 AM daily
    'SELECT cleanup_old_notifications();'
);
```

**Impact:**
- Improves query performance
- Reduces storage usage
- Maintains notification history for 30 days

---

## Database Views

### **api.tasks_detailed**
Comprehensive task view with related entity information.

**Columns:**
```sql
-- Base task fields
id, title, description, status, priority, due_date, 
estimated_hours, actual_hours, location, instructions,
materials_needed, safety_requirements, dependencies,
annotation_x, annotation_y, is_active, completed_at,
created_at, updated_at, tenant_id,

-- Related entity IDs
project_id, assigned_to, created_by, category_id, 
template_id, layer_id, task_photo_id,

-- Joined information
assigned_full_name,     -- From users table
creator_full_name,      -- From users table  
project_name,          -- From projects table
category_name,         -- From task_categories table
category_color,        -- From task_categories table
category_icon          -- From task_categories table
```

**Usage Examples:**
```sql
-- Get all tasks with full details for current tenant
SELECT * FROM api.tasks_detailed 
WHERE status = 'in_progress'
ORDER BY due_date ASC;

-- Tasks assigned to specific user
SELECT * FROM api.tasks_detailed
WHERE assigned_to = '12345678-1234-1234-1234-123456789012';

-- Project task summary
SELECT 
    project_name,
    COUNT(*) as total_tasks,
    COUNT(*) FILTER (WHERE status = 'completed') as completed_tasks,
    AVG(actual_hours) as avg_hours
FROM api.tasks_detailed
GROUP BY project_id, project_name;
```

**Performance Notes:**
- View includes appropriate indexes from underlying tables
- Tenant filtering applied automatically via RLS
- Optimized for common task listing queries

---

### **public.access_request_stats** 
Aggregated statistics for access request management.

**Columns:**
```sql
pending_requests     -- Count of unprocessed requests
approved_requests    -- Count of approved requests  
denied_requests      -- Count of denied requests
requests_this_week   -- Requests submitted in past 7 days
requests_this_month  -- Requests submitted in past 30 days
```

**Usage:**
```sql
-- Dashboard metrics
SELECT * FROM public.access_request_stats;

-- Returns:
-- pending_requests | approved_requests | denied_requests | requests_this_week | requests_this_month
--        5         |        23         |        2        |         3          |        15
```

**Refresh Pattern:**
- View is materialized and refreshed hourly
- Real-time queries use base `access_requests` table
- Used for admin dashboards and reporting

---

## Utility Functions

### **Tenant Management**

#### `create_tenant(name TEXT, slug TEXT) → UUID`
Creates a new tenant with proper initialization.

**Parameters:**
- `name`: Company display name
- `slug`: URL-friendly identifier (must be unique)

**Usage:**
```sql
SELECT create_tenant('New Construction Co', 'new-construction-co');
-- Returns: new tenant UUID
```

**Actions Performed:**
- Creates tenant record
- Sets up default settings
- Initializes default task categories
- Creates audit log entry

---

#### `get_tenant_stats(tenant_id UUID) → JSON`
Returns comprehensive statistics for a tenant.

**Usage:**
```sql
SELECT get_tenant_stats(current_tenant_id());
```

**Returns:**
```json
{
  "users": 15,
  "projects": 8,
  "active_projects": 5,
  "tasks": 142,
  "completed_tasks": 89,
  "tools": 35,
  "storage_used_mb": 2841
}
```

---

### **Data Validation**

#### `validate_tenant_reference(table_name TEXT, record_id UUID, tenant_id UUID) → BOOLEAN`
Validates that a record belongs to the specified tenant.

**Parameters:**
- `table_name`: Table to check
- `record_id`: Record UUID
- `tenant_id`: Expected tenant UUID

**Usage:**
```sql
-- Validate project belongs to user's tenant
SELECT validate_tenant_reference(
    'projects', 
    '12345678-1234-1234-1234-123456789012',
    current_tenant_id()
);
```

---

## Performance Monitoring

### **Query Performance Functions**

#### `get_slow_queries(threshold_ms INTEGER DEFAULT 1000) → TABLE`
Returns queries exceeding the specified duration threshold.

**Usage:**
```sql
-- Find queries slower than 500ms
SELECT * FROM get_slow_queries(500)
ORDER BY avg_duration DESC
LIMIT 10;
```

**Returns:**
- `query_text`: Normalized query
- `avg_duration`: Average execution time (ms)
- `call_count`: Number of executions
- `tenant_id`: Tenant context (if applicable)

---

### **Index Usage Analysis**

#### `analyze_index_usage(schema_name TEXT DEFAULT 'api') → TABLE`
Reports on index usage statistics.

**Usage:**
```sql
SELECT * FROM analyze_index_usage('api')
WHERE usage_ratio < 0.1  -- Find unused indexes
ORDER BY size_mb DESC;
```

**Returns:**
- `table_name`: Table name
- `index_name`: Index name  
- `usage_ratio`: Usage percentage (0-1)
- `size_mb`: Index size in MB
- `recommendation`: Optimization suggestion

---

## Error Handling

### **Custom Exception Types**
```sql
-- Tenant validation errors
EXCEPTION tenant_mismatch: 'Record does not belong to user tenant'
EXCEPTION invalid_tenant: 'Tenant does not exist or is inactive'

-- Permission errors  
EXCEPTION insufficient_privileges: 'User lacks required permissions'
EXCEPTION admin_required: 'Admin privileges required for this operation'

-- Data validation errors
EXCEPTION invalid_reference: 'Referenced record not found or inaccessible'
EXCEPTION business_rule_violation: 'Operation violates business rules'
```

### **Error Logging**
All database functions log errors to `audit_logs` table:
```sql
INSERT INTO audit_logs (
    tenant_id,
    user_id, 
    action,
    table_name,
    error_message,
    context
) VALUES (
    current_tenant_id(),
    auth.uid(),
    'function_error',
    function_name,
    error_details,
    error_context::jsonb
);
```

---

## Best Practices

### **Function Usage**
1. **Always use `current_tenant_id()`** for tenant-aware operations
2. **Check `is_admin()`** before privileged operations  
3. **Use signed URLs** for file access (`get_avatar_url`, `get_credential_url`)
4. **Handle NULL returns** gracefully in application code

### **View Optimization**
1. **Use `tasks_detailed`** instead of joining tasks manually
2. **Filter early** in WHERE clauses for better performance
3. **Limit result sets** with LIMIT/OFFSET for pagination

### **Security**
1. **Never bypass RLS** in custom functions
2. **Validate tenant context** in all operations
3. **Use SECURITY DEFINER** sparingly and only when needed
4. **Log sensitive operations** for audit trail

---

**Last Updated**: January 2025  
**Database Version**: PostgreSQL 15 + Supabase  
**Function Count**: 12 core functions  
**View Count**: 2 optimized views

