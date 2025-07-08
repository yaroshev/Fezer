-- SUPPLIES MANAGEMENT SCHEMA MIGRATION

-- 1. Create schema
CREATE SCHEMA IF NOT EXISTS supplies_management;

-- 2. Supply category enum
CREATE TYPE supplies_management.supply_category AS ENUM (
    'Lumber', 'Fasteners', 'Concrete', 'Electrical', 'Plumbing', 'Safety', 'Equipment', 'Other'
);

-- 3. Supply unit enum
CREATE TYPE supplies_management.supply_unit AS ENUM (
    'pcs', 'ft', 'lbs', 'bags', 'rolls', 'boxes', 'gal', 'yd', 'sheets', 'each'
);

-- 4. Supplies table
CREATE TABLE supplies_management.supplies (
    id UUID PRIMARY KEY,
    name TEXT NOT NULL,
    category supplies_management.supply_category NOT NULL,
    unit supplies_management.supply_unit NOT NULL,
    total_quantity DOUBLE PRECISION NOT NULL DEFAULT 0,
    reserved_quantity DOUBLE PRECISION NOT NULL DEFAULT 0,
    cost_per_unit DOUBLE PRECISION NOT NULL DEFAULT 0,
    reorder_level DOUBLE PRECISION NOT NULL DEFAULT 0,
    supplier TEXT,
    notes TEXT,
    last_updated TIMESTAMPTZ DEFAULT now()
);

-- 5. Project allocations table
CREATE TABLE supplies_management.project_allocations (
    id UUID PRIMARY KEY,
    supply_id UUID NOT NULL REFERENCES supplies_management.supplies(id) ON DELETE CASCADE,
    project_id UUID NOT NULL REFERENCES project_management.projects(id) ON DELETE CASCADE,
    allocated_quantity DOUBLE PRECISION NOT NULL DEFAULT 0,
    used_quantity DOUBLE PRECISION NOT NULL DEFAULT 0,
    date_allocated TIMESTAMPTZ DEFAULT now()
);

-- 6. Indexes for performance
CREATE INDEX idx_supplies_category ON supplies_management.supplies(category);
CREATE INDEX idx_project_allocations_supply_id ON supplies_management.project_allocations(supply_id);
CREATE INDEX idx_project_allocations_project_id ON supplies_management.project_allocations(project_id); 