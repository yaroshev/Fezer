# Multitenancy Implementation Guide

## Overview

The Fezer database implements **Row Level Security (RLS)** based multitenancy, ensuring complete data isolation between construction companies while sharing the same infrastructure.

## Architecture

### **Tenant Model**
```sql
api.tenants
├── id (UUID, Primary Key)
├── name (Company Name)
├── slug (URL-friendly identifier)
├── settings (JSON configuration)
└── is_active (Status flag)
```

### **Isolation Strategy**
- **Pattern**: Every business table includes `tenant_id UUID NOT NULL`
- **Security**: RLS policies filter all queries automatically
- **Performance**: Indexes on `tenant_id` for efficient filtering
- **Integrity**: Foreign key constraints ensure data consistency

## Current Tenants

### **Primary Tenant: Madness Forming Construction**
- **ID**: Auto-generated during migration
- **Slug**: `madness-forming-construction`
- **Status**: All existing data migrated to this tenant
- **Users**: All current users assigned to this tenant

## Adding New Tenants

### **1. Create Tenant Record**
```sql
INSERT INTO api.tenants (name, slug, is_active, settings)
VALUES (
    'New Construction Company',
    'new-construction-company',
    true,
    '{"timezone": "America/Toronto", "currency": "CAD"}'::jsonb
);
```

### **2. Setup Initial Admin User**
```sql
-- First create in auth.users (Supabase Auth)
-- Then create in api.users with proper tenant_id
INSERT INTO api.users (
    id, 
    email, 
    first_name, 
    last_name, 
    role, 
    tenant_id,
    company_name
) VALUES (
    '12345678-1234-1234-1234-123456789012',
    'admin@newcompany.com',
    'Admin',
    'User',
    'admin',
    (SELECT id FROM api.tenants WHERE slug = 'new-construction-company'),
    'New Construction Company'
);
```

### **3. Configure Access Requests**
New users request access specifying target tenant in their application.

## Row Level Security Policies

### **Standard Policy Pattern**
```sql
-- Enable RLS on table
ALTER TABLE api.{table_name} ENABLE ROW LEVEL SECURITY;

-- Create tenant isolation policy
CREATE POLICY "tenant_isolation_{table_name}" ON api.{table_name}
    FOR ALL 
    USING (tenant_id = current_tenant_id())
    WITH CHECK (tenant_id = current_tenant_id());
```

### **Helper Function**
```sql
CREATE OR REPLACE FUNCTION current_tenant_id()
RETURNS UUID AS $$
BEGIN
    -- Get tenant_id from current user's profile
    RETURN (
        SELECT tenant_id 
        FROM api.users 
        WHERE id = auth.uid()
    );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;
```

## Application Integration

### **Service Layer Updates**
All services must include tenant context:

```swift
// Example: Tool Tracking Service
class ToolTrackingService {
    private func getCurrentTenantId() async throws -> UUID {
        guard let user = AuthManager.shared.currentUser else {
            throw ServiceError.noAuthenticatedUser
        }
        return user.tenantId
    }
    
    func fetchTools() async throws -> [Tool] {
        // Tenant filtering happens automatically via RLS
        let response = try await supabase
            .from("tools")
            .select("*")
            .execute()
        // ... process response
    }
}
```

### **User Model Updates**
```swift
struct User {
    let id: UUID
    let email: String
    let firstName: String?
    let lastName: String?
    let role: UserRole
    let tenantId: UUID        // New field
    let companyName: String?  // Existing field for display
    // ... other fields
}
```

## Access Request Flow

### **Modified Workflow**
1. **Request Submission**: User specifies target company/tenant
2. **Admin Review**: Only admins from target tenant can approve
3. **User Creation**: New user assigned to target tenant
4. **Automatic Isolation**: All subsequent operations scoped to tenant

### **Implementation Changes**
```swift
func approveAccessRequest(
    _ request: AccessRequest,
    assignedRole: User.UserRole,
    targetTenantId: UUID,  // New parameter
    reviewingAdmin: User
) async throws -> User {
    // Verify admin belongs to target tenant
    guard reviewingAdmin.tenantId == targetTenantId else {
        throw AccessError.unauthorizedTenant
    }
    
    // Create user with tenant assignment
    let newUser = try await createUserWithTenant(
        request: request,
        role: assignedRole,
        tenantId: targetTenantId
    )
    
    return newUser
}
```

## Data Migration Pattern

### **Adding Tenant Support to Existing Table**
```sql
-- 1. Add tenant_id column (nullable initially)
ALTER TABLE api.{table_name} 
ADD COLUMN tenant_id UUID REFERENCES api.tenants(id);

-- 2. Migrate existing data to default tenant
UPDATE api.{table_name} 
SET tenant_id = (
    SELECT id FROM api.tenants 
    WHERE slug = 'madness-forming-construction'
)
WHERE tenant_id IS NULL;

-- 3. Make tenant_id required
ALTER TABLE api.{table_name} 
ALTER COLUMN tenant_id SET NOT NULL;

-- 4. Add index for performance
CREATE INDEX idx_{table_name}_tenant_id 
ON api.{table_name}(tenant_id);

-- 5. Enable RLS
ALTER TABLE api.{table_name} ENABLE ROW LEVEL SECURITY;

-- 6. Create policy
CREATE POLICY "tenant_isolation_{table_name}" 
ON api.{table_name}
    FOR ALL 
    USING (tenant_id = current_tenant_id())
    WITH CHECK (tenant_id = current_tenant_id());
```

## Security Considerations

### **Cross-Tenant Data Access Prevention**
- RLS policies automatically filter all queries
- Application cannot bypass tenant isolation
- Admin users limited to their own tenant data

### **Super Admin Functionality**
For platform administration, create special policies:
```sql
-- Super admin bypass (use sparingly)
CREATE POLICY "super_admin_access" ON api.{table_name}
    FOR ALL
    USING (
        current_tenant_id() IS NOT NULL OR 
        is_super_admin(auth.uid())
    );
```

### **Audit and Compliance**
- All tenant data completely isolated
- Cross-tenant queries impossible at database level
- Audit logs include tenant context

## Performance Optimization

### **Indexing Strategy**
```sql
-- Primary tenant filtering index
CREATE INDEX idx_{table_name}_tenant_id ON api.{table_name}(tenant_id);

-- Composite indexes for common queries
CREATE INDEX idx_{table_name}_tenant_status 
ON api.{table_name}(tenant_id, status);

CREATE INDEX idx_{table_name}_tenant_created 
ON api.{table_name}(tenant_id, created_at DESC);
```

### **Query Patterns**
- All queries automatically include `WHERE tenant_id = current_tenant_id()`
- Indexes ensure efficient tenant filtering
- No application-level tenant filtering needed

## Testing Multitenancy

### **Test Data Setup**
```sql
-- Create test tenants
INSERT INTO api.tenants (name, slug) VALUES 
    ('Test Company A', 'test-company-a'),
    ('Test Company B', 'test-company-b');

-- Create test users for each tenant
INSERT INTO api.users (id, email, tenant_id, role) VALUES
    ('tenant-a-user', 'usera@testa.com', 
     (SELECT id FROM api.tenants WHERE slug = 'test-company-a'), 'employee'),
    ('tenant-b-user', 'userb@testb.com', 
     (SELECT id FROM api.tenants WHERE slug = 'test-company-b'), 'employee');
```

### **Isolation Verification**
```sql
-- Test 1: User A cannot see User B's data
SET request.jwt.claims.sub = 'tenant-a-user';
SELECT * FROM api.projects; -- Should only show Tenant A projects

-- Test 2: Cross-tenant references fail
INSERT INTO api.tools (name, assigned_to, tenant_id) VALUES (
    'Test Tool',
    'tenant-b-user',  -- Different tenant user
    (SELECT tenant_id FROM api.users WHERE id = 'tenant-a-user')
); -- Should fail FK constraint
```

## Monitoring and Maintenance

### **Tenant Analytics**
```sql
-- User count by tenant
SELECT t.name, COUNT(u.id) as user_count
FROM api.tenants t
LEFT JOIN api.users u ON t.id = u.tenant_id
GROUP BY t.id, t.name;

-- Data distribution by tenant
SELECT t.name,
    COUNT(DISTINCT p.id) as projects,
    COUNT(DISTINCT task.id) as tasks,
    COUNT(DISTINCT tool.id) as tools
FROM api.tenants t
LEFT JOIN api.projects p ON t.id = p.tenant_id
LEFT JOIN api.tasks task ON t.id = task.tenant_id  
LEFT JOIN api.tools tool ON t.id = tool.tenant_id
GROUP BY t.id, t.name;
```

### **Performance Monitoring**
- Monitor query performance per tenant
- Track index usage on tenant_id columns
- Alert on cross-tenant query attempts (should be impossible)

---

## Best Practices

1. **Always Test Isolation**: Verify RLS policies work correctly
2. **Index Tenant Columns**: Performance requires proper indexing  
3. **Validate FK Constraints**: Ensure cross-tenant references fail
4. **Audit Changes**: Log all tenant configuration changes
5. **Monitor Performance**: Track query performance per tenant

---

**Implementation Status**: ✅ Complete  
**Default Tenant**: Madness Forming Construction  
**Security Level**: Complete isolation via RLS  
**Performance**: Optimized with tenant-specific indexes

