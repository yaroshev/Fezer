-- Add company_id to projects for company-scoped ownership.
-- NULL = personal project (no company), non-NULL = company-owned.
-- Idempotent: safe to re-run.

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'api'
      AND table_name = 'projects'
      AND column_name = 'company_id'
  ) THEN
    ALTER TABLE api.projects
    ADD COLUMN company_id uuid REFERENCES api.companies(id) ON DELETE SET NULL;

    CREATE INDEX idx_projects_company_id ON api.projects (company_id)
      WHERE company_id IS NOT NULL;

    COMMENT ON COLUMN api.projects.company_id
      IS 'Owning company. NULL = personal project.';
  END IF;
END $$;
